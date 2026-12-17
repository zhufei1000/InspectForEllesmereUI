------------------------------------------------------------------
-- QFX 插件管理中心桥：设置定义导出与入口接管
------------------------------------------------------------------

local addon, ns = ...

local function Manager()
    local api = rawget(_G, "QFXAddonManagerAPI")
    if api and type(api.OpenAddonSettings) == "function" then return api end
    return nil
end

function ns.TryOpenManager(key)
    local manager = Manager()
    if not manager then return false end
    -- Prefer the new registration key; older manager builds only know the
    -- legacy key, so fall back to it instead of making settings unreachable.
    local ok, opened = pcall(manager.OpenAddonSettings, "QFXGearBrief", key)
    if ok and opened then return true end
    local legacyOk, legacyOpened = pcall(manager.OpenAddonSettings, "InspectForEllesmereUI", key)
    return legacyOk and legacyOpened == true
end

-- 管理中心适配器通过此表读取设置定义。
_G.QFXGearBriefManagerAPI = ns
-- Compatibility alias for earlier manager adapters; new adapters should use
-- QFXGearBriefManagerAPI.
_G.InspectForEllesmereUIManagerAPI = ns

local L = ns.L or {}

local function Text(en, cn, tw)
    local locale = GetLocale and GetLocale() or "enUS"
    return locale == "zhCN" and cn or locale == "zhTW" and tw or en
end

local function Get(key)
    return ns.GetSetting(key)
end

local function Set(key, value)
    ns.SetSetting(key, value)
end

local AnchorOptions
local function GetAnchorOptions()
    if AnchorOptions then return AnchorOptions end
    AnchorOptions = {}
    for _, pair in ipairs({
        { "TOPLEFT", "Top left", "左上", "左上" },
        { "TOP", "Top", "上", "上" },
        { "TOPRIGHT", "Top right", "右上", "右上" },
        { "LEFT", "Left", "左", "左" },
        { "CENTER", "Center", "居中", "居中" },
        { "RIGHT", "Right", "右", "右" },
        { "BOTTOMLEFT", "Bottom left", "左下", "左下" },
        { "BOTTOM", "Bottom", "下", "下" },
        { "BOTTOMRIGHT", "Bottom right", "右下", "右下" },
    }) do
        AnchorOptions[#AnchorOptions + 1] = { value = pair[1], text = Text(pair[2], pair[3], pair[4]) }
    end
    return AnchorOptions
end

local definition

function ns.GetSettingsDefinition(context)
    if definition then return definition end
    local function section(page, en, cn, tw)
        return page:NewSection(Text(en, cn, tw))
    end
    local locationLabels = {
        EnableItemLevelOther = L.Other,
        EnableItemLevelAltEquipment = L.AltEquipment,
        EnableItemLevelGuildNews = L.GuildNews,
    }
    local function check(s, key, tip, options)
        local label = locationLabels[key] or L[key]
        s:Check(label or key, function() return Get(key) end,
            function(on) Set(key, on) end, tip, options)
    end
    local function dropdown(s, key, choices, tip, options)
        s:Dropdown(L[key] or key, function() return Get(key) end,
            function(value) Set(key, value) end, choices, nil, nil,
            options and {getEnabled = options.getEnabled, note = tip} or nil)
    end
    local function requires(key, extra)
        return {getEnabled = function() return Get(key) == true and (not extra or extra()) end}
    end
    local level = requires("EnableItemLevel")
    local lists = requires("EnableGearLists")
    local inspected = requires("EnableGearLists", function() return Get("ShowInspectItemSheet") end)
    local mouse = requires("EnableItemLevel", function() return Get("EnableMouseItemLevel") end)
    local sizes = {}
    for size = 8, 20 do sizes[#sizes+1] = {value = size, text = tostring(size)} end
    local anchors = {{value = "DEFAULT", text = Text("Use default", "跟随通用", "跟隨通用")}}
    for _, entry in ipairs(GetAnchorOptions()) do anchors[#anchors+1] = entry end

    local tabs = {}
    local function tab(key, title, master, build)
        tabs[#tabs+1] = {key = key, title = title, master = master, build = build}
    end
    tab("quick", Text("General", "常用", "常用"), nil, function(page)
        local s = section(page, "Display switches", "显示总开关", "顯示總開關")
        for _, feature in ipairs(tabs) do
            if feature.master then check(s, feature.master, nil, {destination = feature.key}) end
        end
        page:AddSection(s)
    end)
    tab("itemlevel", Text("Item levels", "装等", "裝等"), "EnableItemLevel", function(page)
        local s = section(page, "Default icon style", "图标通用样式", "圖示通用樣式")
        dropdown(s, "ItemLevelAnchorPoint", GetAnchorOptions(), nil, level)
        dropdown(s, "ItemLevelFontSize", sizes, nil, level)
        check(s, "ShowColoredItemLevelString", L.ItemLevelTrackColorTip, level)
        check(s, "ShowItemSlotString", L.SlotTip, level)
        page:AddSection(s)

        s = section(page, "Character and inspect icons", "角色与观察装备栏", "角色與觀察裝備欄")
        check(s, "EnableItemLevelPaperDoll", nil, level)
        check(s, "PaperDollItemLevelOutsideString", L.PaperDollOutsideTip,
            requires("EnableItemLevel", function() return Get("EnableItemLevelPaperDoll") end))
        dropdown(s, "PaperDollLevelPoint", anchors, nil, requires("EnableItemLevel", function()
            return Get("EnableItemLevelPaperDoll") and not Get("PaperDollItemLevelOutsideString")
        end))
        check(s, "EnableItemLevelInspect", L.InspectLevelTip, level)
        page:AddSection(s)

        s = section(page, "Gear lists", "装备清单", "裝備清單")
        check(s, "CharacterListLevel", L.ListHint, level)
        check(s, "InspectListLevel", L.ListHint, level)
        page:AddSection(s)

        s = section(page, "Bags and banks", "背包与银行", "背包與銀行")
        for _, key in ipairs({"EnableItemLevelBag", "EnableItemLevelBank", "EnableItemLevelGuildBank"}) do
            check(s, key, nil, level)
        end
        page:AddSection(s)

        s = section(page, "Other windows and links", "其他窗口与物品链接", "其他視窗與物品連結")
        for _, key in ipairs({"EnableItemLevelMerchant", "EnableItemLevelTrade", "EnableItemLevelLoot",
            "EnableItemLevelAuction", "EnableItemLevelAltEquipment", "EnableItemLevelOther",
            "EnableItemLevelGuildNews", "EnableItemLevelChat"}) do
            local link = key == "EnableItemLevelChat" or key == "EnableItemLevelGuildNews"
            check(s, key, link and L.NewLinksTip or nil, level)
        end
        page:AddSection(s)

        s = section(page, "Player tooltips", "玩家鼠标提示", "玩家滑鼠提示")
        check(s, "EnableMouseItemLevel", L.MouseRefreshTip, level)
        check(s, "EnableMouseSpecialization", L.MouseRefreshTip, mouse)
        check(s, "EnableMouseWeaponLevel", L.MouseRefreshTip, mouse)
        page:AddSection(s)
    end)
    tab("durability", Text("Durability", "耐久", "耐久"), "ShowGearDurability", function(page)
        local s = section(page, "Character gear", "角色装备栏", "角色裝備欄")
        dropdown(s, "GearDurabilityAnchorPoint", GetAnchorOptions(), L.GearDurabilityTip, requires("ShowGearDurability"))
        page:AddSection(s)
    end)
    local function detail(key, title, master, paperKey, tip, ownKey, targetKey)
        local child = requires(master)
        tab(key, title, master, function(page)
            local s = section(page, "Character gear", "角色装备栏", "角色裝備欄")
            check(s, paperKey, tip, child)
            page:AddSection(s)
            s = section(page, "Gear lists", "装备清单", "裝備清單")
            check(s, ownKey, L.ListHint, child)
            check(s, targetKey, L.ListHint, child)
            page:AddSection(s)
        end)
    end
    detail("progress", Text("Upgrade progress", "升级进度", "升級進度"), "EnableUpgradeProgress",
        "PaperDollOutsideTrack", L.PaperDollTrackModeTip, "ShowUpgradeInfo", "InspectListTrack")
    detail("enchants", Text("Enchants", "附魔", "附魔"), "EnableEnchants",
        "PaperDollEnchant", L.PaperDollEnchantTip, "CharacterListEnchants", "InspectListEnchants")
    detail("gems", Text("Gems", "宝石", "寶石"), "EnableGems",
        "PaperDollSockets", L.PaperDollSocketsTip, "CharacterListGems", "InspectListGems")
    tab("panel", Text("Gear lists", "装备清单", "裝備清單"), "EnableGearLists", function(page)
        local s = section(page, "Character and inspect panels", "角色与观察面板", "角色與觀察面板")
        check(s, "ShowCharacterItemSheet", L.CharacterSheetTip, lists)
        check(s, "ShowInspectItemSheet", nil, lists)
        check(s, "ShowOwnFrameWhenInspecting", nil, inspected)
        check(s, "ShowItemStats", L.StatsTip, inspected)
        page:AddSection(s)

        s = section(page, "Contents and appearance", "清单内容与外观", "清單內容與外觀")
        check(s, "ShowInspectItemSetSummary", nil, lists)
        if GetLocale():sub(1, 2) == "zh" then check(s, "ShowPluginGreenState", nil, lists) end
        if not (ns.Skin and ns.Skin.IsEnabled()) then check(s, "ShowInspectAngularBorder", nil, lists) end
        check(s, "ShowInspectColoredLabel", L.LabelTip, requires("EnableGearLists", function()
            return GetLocale():sub(1, 2) ~= "zh" or not Get("ShowPluginGreenState")
        end))
        page:AddSection(s)

        s = section(page, "Fonts", "字体", "字型")
        local fonts = ns.InspectFontChoices()
        dropdown(s, "InspectNameFont", fonts, nil, lists)
        dropdown(s, "InspectItemFont", fonts, nil, lists)
        page:AddSection(s)
    end)
    definition = {external = true, tabs = tabs}
    return definition
end

-- Keep the manager launcher independent of slash routing.
function ns.OpenNativeSettings(key)
    if not ns.OpenSettingsWindow then return false end
    return ns.OpenSettingsWindow(key)
end
