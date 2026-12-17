-- Real bridge under ancestor visibility changes, without loot or a settings click.
local locale, root = ...
root = root or ""
function GetLocale() return locale or "enUS" end
local frames, methods = {}, {}
local function visible(frame)
    return frame.shown and (not frame.parent or visible(frame.parent))
end
local function change(fn)
    local before = {}
    for _, frame in ipairs(frames) do before[frame] = visible(frame) end
    fn()
    for _, frame in ipairs(frames) do
        if visible(frame) and not before[frame] and frame.onShow then frame.onShow(frame) end
    end
end
local function Frame(parent)
    local frame = setmetatable({shown = true, parent = parent}, {__index = methods})
    frames[#frames + 1] = frame
    return frame
end
function methods:IsVisible() return visible(self) end
function methods:IsShown() return self.shown end
function methods:GetParent() return self.parent end
function methods:SetParent(parent) change(function() self.parent = parent end) end
function methods:Show() change(function() self.shown = true end) end
function methods:Hide() change(function() self.shown = false end) end
function methods:HookScript(event, callback) assert(event == "OnShow"); self.onShow = callback end

UIParent = Frame()
SettingsPanel = Frame(UIParent); SettingsPanel:Hide()
InterfaceOptionsFrame = Frame(UIParent); InterfaceOptionsFrame:Hide()
local canvas = Frame(SettingsPanel)
local panel = Frame(UIParent)
local calls, nativeCalls, selected = {}, 0, "QFXBeggar"
local manager = {OpenAddonSettings = function(name, key)
    assert(name == "QFXGearBrief")
    calls[#calls + 1] = {name = name, key = key}
    selected = name
    return true
end}
QFXAddonManagerAPI = manager
local ns = {SettingsFrame = panel, OpenSettingsWindow = function(key)
    nativeCalls = nativeCalls + 1
    selected = key
    return true
end}
assert(loadfile(root .. "ManagerBridge.lua"))("QFXGearBrief", ns)

-- Cinematic/UI restoration can deliver OnShow to a still-shown UIParent child.
for _ = 1, 5 do UIParent:Hide(); UIParent:Show() end
assert(#calls == 0 and selected == "QFXBeggar", "Ancestor visibility must not open the manager or select Inspect")
panel:Hide(); panel:Show()
assert(#calls == 0, "An orphan canvas OnShow is not a settings request")
SettingsPanel:Show()
panel:Hide(); panel:Show()
assert(#calls == 0, "An unrelated visible settings window must not authorize an orphan canvas")

-- Blizzard parents the selected category canvas before showing it.
panel:Hide(); panel:SetParent(canvas); panel:Show()
assert(#calls == 0 and panel:IsShown(), "Native settings category must remain visible without manager routing")
UIParent:Hide(); UIParent:Show()
assert(#calls == 0 and panel:IsVisible(), "Restoring the UI must preserve the native settings page without manager routing")
SettingsPanel:Hide(); panel:Show()
assert(#calls == 0, "Hidden native settings must not authorize routing")
UIParent:Hide(); SettingsPanel:Show()
assert(#calls == 0, "An IsShown settings window under a hidden ancestor is not visible")
panel:Hide(); SettingsPanel:Hide(); UIParent:Show()

-- Legacy settings and explicit slash/public entries keep working.
local legacyCanvas = Frame(InterfaceOptionsFrame)
panel:SetParent(legacyCanvas); InterfaceOptionsFrame:Show(); panel:Show()
assert(#calls == 0 and panel:IsVisible(), "Legacy native settings category must remain visible without manager routing")
InterfaceOptionsFrame:Hide()
assert(ns.OpenNativeSettings("panel") and selected == "panel" and nativeCalls == 1 and #calls == 0)
assert(ns.TryOpenManager("gear") and calls[1].key == "gear")
QFXAddonManagerAPI = nil
assert(not ns.TryOpenManager())
assert(ns.OpenNativeSettings() and nativeCalls == 2 and #calls == 1)

-- Older manager builds only know the legacy key: try the new key first, then fall back.
local legacyAttempts = {}
QFXAddonManagerAPI = {OpenAddonSettings = function(name, key)
    legacyAttempts[#legacyAttempts + 1] = { name = name, key = key }
    return name == "InspectForEllesmereUI"
end}
assert(ns.TryOpenManager("gear") and #legacyAttempts == 2 and legacyAttempts[1].name == "QFXGearBrief"
    and legacyAttempts[2].name == "InspectForEllesmereUI" and legacyAttempts[2].key == "gear",
    "Legacy manager key fallback must preserve settings access")
QFXAddonManagerAPI = {OpenAddonSettings = function(name, key)
    if name == "QFXGearBrief" then error("unknown addon key") end
    return name == "InspectForEllesmereUI"
end}
assert(ns.TryOpenManager("panel"), "A manager error on the new key must fall back to the legacy key")
assert(_G.QFXGearBriefManagerAPI == ns and _G.InspectForEllesmereUIManagerAPI == ns,
    "New and legacy public manager API names must point at the same bridge")

local noEntry = {}
assert(loadfile(root .. "ManagerBridge.lua"))("QFXGearBrief", noEntry)
assert(not noEntry.OpenNativeSettings(), "Unavailable native settings must report failure")
assert(ns.GetSettingsDefinition() == ns.GetSettingsDefinition(), "Settings definition caching must remain")

-- Each master owns a single feature page.
local values = {EnableItemLevel=true, EnableItemLevelPaperDoll=true, EnableItemLevelInspect=true,
    PaperDollItemLevelOutsideString=false, PaperDollOutsideTrack=true,
    PaperDollSockets=true, PaperDollEnchant=true, ShowGearDurability=true, ShowInspectItemSheet=true,
    EnableMouseItemLevel=true,EnableGearLists=true,EnableGems=true,EnableEnchants=true,EnableUpgradeProgress=true}
ns.GetSetting = function(key)
    if values[key] ~= nil then return values[key] end
    return false
end
ns.SetSetting = function(key, value) values[key] = value end
ns.InspectFontChoices = function() return {{value="default", text="Default"}} end
local definition = ns.GetSettingsDefinition()
local expectedKeys = {"quick","itemlevel","durability","progress","enchants","gems","panel"}
local controls, tabKeys = {}, {}
local expected = {
    quick = {"EnableItemLevel","ShowGearDurability","EnableUpgradeProgress","EnableEnchants","EnableGems","EnableGearLists"},
    itemlevel = {"ItemLevelAnchorPoint","ItemLevelFontSize","ShowColoredItemLevelString","ShowItemSlotString",
        "EnableItemLevelPaperDoll","PaperDollItemLevelOutsideString","PaperDollLevelPoint","EnableItemLevelInspect",
        "CharacterListLevel","InspectListLevel","EnableItemLevelBag","EnableItemLevelBank","EnableItemLevelGuildBank",
        "EnableItemLevelMerchant","EnableItemLevelTrade","EnableItemLevelLoot","EnableItemLevelAuction",
        "EnableItemLevelAltEquipment","EnableItemLevelOther","EnableItemLevelGuildNews","EnableItemLevelChat",
        "EnableMouseItemLevel","EnableMouseSpecialization","EnableMouseWeaponLevel"},
    durability = {"GearDurabilityAnchorPoint"},
    progress = {"PaperDollOutsideTrack","ShowUpgradeInfo","InspectListTrack"},
    enchants = {"PaperDollEnchant","CharacterListEnchants","InspectListEnchants"},
    gems = {"PaperDollSockets","CharacterListGems","InspectListGems"},
    panel = {"ShowCharacterItemSheet","ShowInspectItemSheet","ShowOwnFrameWhenInspecting","ShowItemStats",
        "ShowInspectItemSetSummary","ShowInspectAngularBorder","ShowInspectColoredLabel","InspectNameFont","InspectItemFont"},
}
if locale:sub(1,2)=="zh" then table.insert(expected.panel,6,"ShowPluginGreenState") end
assert(#definition.tabs==#expectedKeys)
local function FakePage()
    local page = {sections = {}}
    function page:NewSection(title)
        local section = {title = title, entries = {}}
        function section:Check(label, get, set, tip, opts)
            local entry = {label = label, get = get, set = set, opts = opts}
            self.entries[#self.entries + 1] = entry
            controls[label] = entry
        end
        function section:Dropdown(label, get, set, choices, labelWidth, width, opts)
            local entry = {label = label, get = get, set = set, opts = opts, choices = choices}
            self.entries[#self.entries + 1] = entry
            controls[label] = entry
        end
        return section
    end
    function page:AddSection(section) self.sections[#self.sections + 1] = section end
    return page
end
local function EnabledReason(control)
    if not control or not control.opts or not control.opts.getEnabled then return true end
    return control.opts.getEnabled() == true
end
local pages = {}
for index, tab in ipairs(definition.tabs) do
    assert(tab.title and tab.title~="" and tab.key==expectedKeys[index])
    tabKeys[#tabKeys + 1] = tab.key
    local page = FakePage()
    tab.build(page)
    pages[tab.key] = page
    for _, section in ipairs(page.sections) do assert(type(section.title) == "string" and section.title ~= "") end
    local actualList = {}
    for _, section in ipairs(page.sections) do
        for _, entry in ipairs(section.entries) do actualList[#actualList + 1] = entry.label end
    end
    assert(#actualList == #expected[tab.key], "Category should contain exactly its intended settings: " .. tab.key)
    for i, key in ipairs(expected[tab.key]) do
        assert(actualList[i] == key and controls[key] ~= nil, "Unexpected category order or missing option: " .. key)
    end
end
for i,master in ipairs(expected.quick) do
    local tab=definition.tabs[i+1]
    assert(tab.master==master and controls[master].opts.destination==tab.key)
    controls[master].set(false)
    for _,key in ipairs(expected[tab.key]) do assert(not EnabledReason(controls[key]),key) end
    controls[master].set(true)
end
assert(not controls.PaperDollUpgradeTrack and not controls.ShowGemAndEnchant)
values.PaperDollItemLevelOutsideString=true
assert(not EnabledReason(controls.PaperDollLevelPoint))
values.EnableItemLevel=false
assert(EnabledReason(controls.PaperDollOutsideTrack) and EnabledReason(controls.PaperDollEnchant)
    and EnabledReason(controls.PaperDollSockets))
values.EnableItemLevel=true
values.ShowInspectItemSheet=false
assert(not EnabledReason(controls.ShowOwnFrameWhenInspecting) and not EnabledReason(controls.ShowItemStats))
values.ShowPluginGreenState=true
assert(EnabledReason(controls.ShowInspectColoredLabel)==(locale:sub(1,2)~="zh"))
values.EnableMouseItemLevel=false
assert(not EnabledReason(controls.EnableMouseSpecialization) and not EnabledReason(controls.EnableMouseWeaponLevel))
print("PASS feature settings and manager entry "..locale)
