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
local slashArgument
SlashCmdList = {QFXGearBrief = function(msg)
    if msg and msg ~= "" then slashArgument = msg else nativeCalls = nativeCalls + 1 end
end}
local ns = {SettingsFrame = panel}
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
SlashCmdList.QFXGearBrief("")
assert(#calls == 1 and nativeCalls == 0, "Manual slash entry must route without a native settings window")
SlashCmdList.QFXGearBrief("threshold 5")
assert(#calls == 1 and slashArgument == "threshold 5", "Slash arguments reach the addon while the manager is installed")
assert(ns.TryOpenManager("gear") and calls[2].key == "gear", "Public settings tab request must be preserved")
assert(ns.OpenNativeSettings() and nativeCalls == 1 and #calls == 2,
    "Manager launcher must open native settings directly without routing back into the manager")
QFXAddonManagerAPI = nil
assert(not ns.TryOpenManager())
SlashCmdList.QFXGearBrief("")
assert(nativeCalls == 2, "Standalone slash fallback must remain")
InterfaceOptionsFrame:Show(); panel:Show()
assert(panel:IsShown() and #calls == 2, "Standalone canvas must stay available without the manager")
assert(ns.OpenNativeSettings() and nativeCalls == 3 and #calls == 2,
    "Standalone explicit native settings entry must remain")
QFXAddonManagerAPI = {OpenAddonSettings = function() return false end}
SlashCmdList.QFXGearBrief("")
assert(nativeCalls == 4, "A declined manager entry must fall back to native settings")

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
assert(SlashCmdList.QFXGearBrief == SlashCmdList.InspectForEllesmereUI,
    "Canonical and legacy slash handlers must share the same routed function")
assert(_G.QFXGearBriefManagerAPI == ns and _G.InspectForEllesmereUIManagerAPI == ns,
    "New and legacy public manager API names must point at the same bridge")

local frameOnly = {SettingsFrame = Frame(UIParent)}
SlashCmdList = {}
assert(loadfile(root .. "ManagerBridge.lua"))("QFXGearBrief", frameOnly)
frameOnly.SettingsFrame:Hide()
assert(frameOnly.OpenNativeSettings() and frameOnly.SettingsFrame:IsShown(),
    "Native settings must fall back to the frame when the slash handler is unavailable")
local noEntry = {}
assert(loadfile(root .. "ManagerBridge.lua"))("QFXGearBrief", noEntry)
assert(not noEntry.OpenNativeSettings(), "Unavailable native settings must report failure")
assert(ns.GetSettingsDefinition() == ns.GetSettingsDefinition(), "Settings definition caching must remain")
print("PASS: " .. GetLocale() .. " Inspect ancestor/orphan OnShow isolation, native settings visibility, launcher recursion isolation, slash/public entries and standalone fallback")
