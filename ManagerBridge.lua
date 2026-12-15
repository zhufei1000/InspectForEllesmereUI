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
    definition = { external = true, tabs = {
        { key = "itemlevel", title = Text("Item level", "物品等级", "物品等級"), build = function(page)
            local levelOn = function() return Get("EnableItemLevel") end
            local child = { getEnabled = levelOn }
            local s = page:NewSection(Text("Item level", "物品等级", "物品等級"))
            s:Check(L.EnableItemLevel or "EnableItemLevel", levelOn,
                function(on) Set("EnableItemLevel", on) end)
            s:Check(L.ShowColoredItemLevelString or "ShowColoredItemLevelString",
                function() return Get("ShowColoredItemLevelString") end,
                function(on) Set("ShowColoredItemLevelString", on) end, nil, child)
            s:Check(L.ShowItemSlotString or "ShowItemSlotString",
                function() return Get("ShowItemSlotString") end,
                function(on) Set("ShowItemSlotString", on) end, nil, child)
            s:Check(L.Other or "Other",
                function() return Get("EnableItemLevelOther") end,
                function(on) Set("EnableItemLevelOther", on) end, nil, child)
            s:Check(L.AltEquipment or "AltEquipment",
                function() return Get("EnableItemLevelAltEquipment") end,
                function(on) Set("EnableItemLevelAltEquipment", on) end, nil, child)
            s:Check(L.GuildNews or "GuildNews",
                function() return Get("EnableItemLevelGuildNews") end,
                function(on) Set("EnableItemLevelGuildNews", on) end, nil, child)
            page:AddSection(s)
        end },
        { key = "panel", title = Text("Inspect panel", "观察面板", "觀察面板"), build = function(page)
            local sheetOn = function() return Get("ShowInspectItemSheet") end
            local child = { getEnabled = sheetOn }
            local s = page:NewSection(Text("Inspect panel", "观察面板", "觀察面板"))
            s:Check(L.ShowInspectAngularBorder or "ShowInspectAngularBorder",
                function() return Get("ShowInspectAngularBorder") end,
                function(on) Set("ShowInspectAngularBorder", on) end)
            s:Check(L.ShowInspectColoredLabel or "ShowInspectColoredLabel",
                function() return Get("ShowInspectColoredLabel") end,
                function(on) Set("ShowInspectColoredLabel", on) end)
            s:Check(L.ShowCharacterItemSheet or "ShowCharacterItemSheet",
                function() return Get("ShowCharacterItemSheet") end,
                function(on) Set("ShowCharacterItemSheet", on) end)
            s:Check(L.ShowInspectItemSheet or "ShowInspectItemSheet", sheetOn,
                function(on) Set("ShowInspectItemSheet", on) end)
            s:Check(L.ShowOwnFrameWhenInspecting or "ShowOwnFrameWhenInspecting",
                function() return Get("ShowOwnFrameWhenInspecting") end,
                function(on) Set("ShowOwnFrameWhenInspecting", on) end, nil, child)
            s:Check(L.ShowItemStats or "ShowItemStats",
                function() return Get("ShowItemStats") end,
                function(on) Set("ShowItemStats", on) end, nil, child)
            s:Check(L.ShowUpgradeInfo or "ShowUpgradeInfo",
                function() return Get("ShowUpgradeInfo") end,
                function(on) Set("ShowUpgradeInfo", on) end, nil, child)
            s:Check(L.ShowInspectItemSetSummary or "ShowInspectItemSetSummary",
                function() return Get("ShowInspectItemSetSummary") end,
                function(on) Set("ShowInspectItemSetSummary", on) end, nil, child)
            page:AddSection(s)
        end },
        { key = "gear", title = Text("Gear info", "装备信息", "裝備資訊"), build = function(page)
            local s = page:NewSection(Text("Gear info", "装备信息", "裝備資訊"))
            s:Check(L.ShowGemAndEnchant or "ShowGemAndEnchant",
                function() return Get("ShowGemAndEnchant") end,
                function(on) Set("ShowGemAndEnchant", on) end)
            s:Check(L.ShowGearDurability or "ShowGearDurability",
                function() return Get("ShowGearDurability") end,
                function(on) Set("ShowGearDurability", on) end)
            s:Dropdown(L.GearDurabilityAnchorPoint or "GearDurabilityAnchorPoint",
                function() return Get("GearDurabilityAnchorPoint") end,
                function(value) Set("GearDurabilityAnchorPoint", value) end, GetAnchorOptions())
            if (GetLocale and GetLocale():sub(1, 2) == "zh") then
                s:Check(L.ShowPluginGreenState or "ShowPluginGreenState",
                    function() return Get("ShowPluginGreenState") end,
                    function(on) Set("ShowPluginGreenState", on) end)
            end
            page:AddSection(s)
        end },
    } }
    return definition
end

-- 斜杠命令接管：管理中心可用时打开右侧扩展栏，否则保留原设置窗口。
local nativeSlash = SlashCmdList and (SlashCmdList.QFXGearBrief or SlashCmdList.InspectForEllesmereUI)
if type(nativeSlash) == "function" then
    local routedSlash = function(msg, editbox)
        if not (msg and msg:find("%S")) and ns.TryOpenManager() then return end
        return nativeSlash(msg, editbox)
    end
    SlashCmdList.QFXGearBrief = routedSlash
    -- Register the legacy command-table key on old handler stubs as well;
    -- Options.lua points both names at the same native function.
    SlashCmdList.InspectForEllesmereUI = routedSlash
end

-- 显式原生入口：适配器只做启动器时直接打开原设置窗口。
function ns.OpenNativeSettings()
    if type(nativeSlash) == "function" then
        local ok = pcall(nativeSlash, "", nil)
        if ok then return true end
    end
    if ns.SettingsFrame then ns.SettingsFrame:Show(); return true end
    return false
end

-- 游戏设置分类保持原生显示；管理中心只提供启动入口，不隐藏原设置页。
