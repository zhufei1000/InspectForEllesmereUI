-- Legacy SavedVariables migration contract (no WoW client required).
local attached = {}
local libEvent = {}
function libEvent:attachEvent(name, callback)
    attached[name] = attached[name] or {}
    table.insert(attached[name], callback)
end
LibStub = { GetLibrary = function(self, name)
    assert(name == "LibEvent.7000")
    return libEvent
end }

QFXGearBriefDB = nil
QFXGearBriefCharacterDB = nil
InspectForEllesmereUIDB = nil
InspectForEllesmereUICharacterDB = nil
local ns = {}
local addonName = "QFXGearBrief"
assert(loadfile("Compatibility.lua"))(addonName, ns)
assert(type(ns.MigrateLegacyDatabases) == "function")
assert(_G.InspectForEllesmereUIManagerAPI == ns, "legacy manager API alias must remain")
assert(QFXGearBriefDB == nil and QFXGearBriefCharacterDB == nil,
    "loading the module before saved variables exist must not create placeholder tables")

-- Saved variables may arrive after file load. Only this addon's ADDON_LOADED migrates.
InspectForEllesmereUIDB = { EnableItemLevel = false, version = 2, ShowUpgradeInfo = false }
InspectForEllesmereUICharacterDB = { statTargets = { [71] = { mythic_plus = { crit = 2400 } } } }
for _, callback in ipairs(attached.ADDON_LOADED) do callback(nil, "SomeOtherAddon") end
assert(QFXGearBriefDB == nil, "other addons' ADDON_LOADED events must not migrate")
for _, callback in ipairs(attached.ADDON_LOADED) do callback(nil, "QFXGearBrief") end
assert(type(QFXGearBriefDB) == "table" and QFXGearBriefDB.EnableItemLevel == false
    and QFXGearBriefDB.version == 2 and QFXGearBriefDB.ShowUpgradeInfo == false,
    "all missing legacy account settings must be copied")
assert(type(QFXGearBriefCharacterDB) == "table"
    and QFXGearBriefCharacterDB.statTargets[71].mythic_plus.crit == 2400,
    "per-character stat targets must be copied")
assert(InspectForEllesmereUIDB.EnableItemLevel == false and InspectForEllesmereUIDB.version == 2,
    "legacy tables remain an untouched rollback source")
assert(QFXGearBriefCharacterDB.statTargets ~= InspectForEllesmereUICharacterDB.statTargets,
    "migrated nested tables must be independent copies of the legacy snapshot")
QFXGearBriefCharacterDB.statTargets[71].mythic_plus.crit = 999
QFXGearBriefCharacterDB.statTargets.auditProbe = { haste = 1 }
assert(InspectForEllesmereUICharacterDB.statTargets[71].mythic_plus.crit == 2400
    and InspectForEllesmereUICharacterDB.statTargets.auditProbe == nil,
    "writing migrated nested tables must not mutate the legacy rollback snapshot")
QFXGearBriefCharacterDB.statTargets[71].mythic_plus.crit = 2400
QFXGearBriefCharacterDB.statTargets.auditProbe = nil

-- Existing new settings win; only missing keys are filled in.
QFXGearBriefDB.EnableItemLevel = true
QFXGearBriefDB.ShowColoredItemLevelString = true
InspectForEllesmereUIDB.ShowUpgradeInfo = true
InspectForEllesmereUIDB.ShowItemStats = true
QFXGearBriefCharacterDB.statTargets[71].raid = { haste = 1800 }
ns.MigrateLegacyDatabases()
assert(QFXGearBriefDB.EnableItemLevel == true and QFXGearBriefDB.ShowUpgradeInfo == false,
    "new values must not be overwritten by legacy values")
assert(QFXGearBriefDB.ShowColoredItemLevelString == true and QFXGearBriefDB.ShowItemStats == true,
    "missing non-conflicting values must be backfilled")
assert(QFXGearBriefCharacterDB.statTargets[71].raid.haste == 1800,
    "nested tables already present in the new database must be preserved")
assert(InspectForEllesmereUIDB.ShowUpgradeInfo == true and InspectForEllesmereUIDB.ShowItemStats == true,
    "migration is one-way and keeps the legacy snapshot intact")

-- VARIABLES_LOADED runs the same idempotent migration.
QFXGearBriefDB = nil
for _, callback in ipairs(attached.VARIABLES_LOADED) do callback() end
assert(QFXGearBriefDB.EnableItemLevel == false, "VARIABLES_LOADED must also complete migration")
for _, callback in ipairs(attached.VARIABLES_LOADED) do callback() end
assert(QFXGearBriefDB.EnableItemLevel == false, "repeated migration must be idempotent")

print("PASS QFX GearBrief legacy SavedVariables and public API migration")

-- Settings defaults, legacy option seeding and change events (Options/DisplayStyles).
libEvent.triggered = {}
function libEvent:trigger(name, ...)
    self.triggered[#self.triggered + 1] = { name = name, args = { ... }, count = select("#", ...) }
end
function GetLocale() return "enUS" end
local interfaceCategory
InterfaceOptions_AddCategory = function(frame) interfaceCategory = frame end
UIParent = {}
CreateFrame = function()
    local frame = { shown = true }
    function frame:Hide() self.shown = false end
    function frame:CreateFontString()
        return { SetPoint = function() end, SetText = function() end }
    end
    function frame:HookScript(event, callback) self[event] = callback end
    return frame
end
SlashCmdList = {}
assert(loadfile("locales/enUS.lua"))("QFXGearBrief", ns)
assert(loadfile("DisplayStyles.lua"))("QFXGearBrief", ns)
assert(loadfile("Options.lua"))("QFXGearBrief", ns)
assert(interfaceCategory == ns.SettingsFrame and type(SlashCmdList.QFXGearBrief) == "function"
    and SlashCmdList.InspectForEllesmereUI == SlashCmdList.QFXGearBrief
    and SLASH_QFXGearBrief1 == "/gearbrief" and SLASH_QFXGearBrief4 == "/inspectforellesmereui")
local function fireVariablesLoaded()
    for _, callback in ipairs(attached.VARIABLES_LOADED or {}) do callback() end
end
local function fireAddonLoaded(name)
    for _, callback in ipairs(attached.ADDON_LOADED or {}) do callback(nil, name) end
end

-- A fresh account database receives every default, including per-location styles.
InspectForEllesmereUIDB = nil
InspectForEllesmereUICharacterDB = nil
QFXGearBriefDB = nil
QFXGearBriefCharacterDB = nil
fireVariablesLoaded()
assert(type(QFXGearBriefDB) == "table" and QFXGearBriefDB.version == 3.0)
local styleDefaults = 0
for _, kind in ipairs({ "ItemLevel", "SlotText", "Progress", "Durability" }) do
    local scopes = { false }
    if kind == "ItemLevel" then
        for _, location in ipairs(ns.DisplayStyles.Locations) do scopes[#scopes + 1] = location end
    elseif kind == "SlotText" then
        for _, location in ipairs(ns.DisplayStyles.SlotLocations) do scopes[#scopes + 1] = location end
    end
    for _, location in ipairs(scopes) do
        for _, property in ipairs({ "anchor", "size" }) do
            local key = ns.DisplayStyles.SettingKey(kind, property, location or nil)
            assert(type(key) == "string" and QFXGearBriefDB[key] ~= nil, "missing fresh default: " .. tostring(key))
            styleDefaults = styleDefaults + 1
        end
    end
end
assert(styleDefaults == 48, "expected every icon style key to be seeded")
assert(QFXGearBriefDB.PaperDollLevelPoint == "DEFAULT" and QFXGearBriefDB.PaperDollLevelFontSize == "DEFAULT"
    and QFXGearBriefDB.ItemLevelAnchorPointBag == "DEFAULT" and QFXGearBriefDB.ItemLevelFontSizeBag == "DEFAULT"
    and QFXGearBriefDB.SlotTextAnchorPointBag == "DEFAULT" and QFXGearBriefDB.SlotTextFontSizeBag == "DEFAULT"
    and QFXGearBriefDB.ProgressAnchorPoint == "AUTO" and QFXGearBriefDB.ProgressFontSize == "DEFAULT")
assert(QFXGearBriefDB.ItemLevelAnchorPoint == "TOP" and QFXGearBriefDB.ItemLevelFontSize == 12
    and QFXGearBriefDB.SlotTextAnchorPoint == "BOTTOMLEFT" and QFXGearBriefDB.SlotTextFontSize == 10
    and QFXGearBriefDB.GearDurabilityAnchorPoint == "BOTTOM" and QFXGearBriefDB.GearDurabilityFontSize == 9)
assert(QFXGearBriefDB.UpgradeArrowPoint == "AUTO" and QFXGearBriefDB.UpgradeArrowSize == 22
    and QFXGearBriefDB.UpgradeArrowLevel == 1 and QFXGearBriefDB.SlotTextColor == "ffffff"
    and QFXGearBriefDB.SlotTextOutline == "NONE")
assert(QFXGearBriefDB.EnableItemLevel == true and QFXGearBriefDB.EnableSlotText == true
    and QFXGearBriefDB.EnableItemLevelBag == true and QFXGearBriefDB.EnableItemLevelChat == false
    and QFXGearBriefDB.EnableSlotTextBag == true and QFXGearBriefDB.EnableSlotTextAuction == true
    and QFXGearBriefDB.EnableGearLists == true and QFXGearBriefDB.ShowInspectItemSheet == true
    and QFXGearBriefDB.ShowCharacterItemSheet == true and QFXGearBriefDB.PaperDollOutsideTrack == true
    and QFXGearBriefDB.PaperDollItemLevelOutsideString == true
    and QFXGearBriefDB.ShowUpgradeInfo == true and QFXGearBriefDB.InspectListTrack == true
    and QFXGearBriefDB.InspectListLevel == true and QFXGearBriefDB.EnableMouseItemLevel == false
    and QFXGearBriefDB.EnableMouseSpecialization == true and QFXGearBriefDB.InspectNameFont == "default")
assert(QFXGearBriefDB.CharacterListGems == true and QFXGearBriefDB.InspectListGems == true
    and QFXGearBriefDB.CharacterListEnchants == true and QFXGearBriefDB.InspectListEnchants == true)

-- Legacy values seed new split settings and slot text before defaults fill the gaps.
InspectForEllesmereUIDB = {
    version = 2, EnableItemLevel = true, ShowGemAndEnchant = false, ShowUpgradeInfo = false,
    ShowItemSlotString = true, ShowBagSlotString = false, ShowItemBorder = true,
    ShowCorruptedMark = true, EnchantParts = {},
    PaperDollItemLevelOutsideString = false, UpgradeArrowSize = 21,
}
InspectForEllesmereUICharacterDB = { statTargets = { [71] = { raid = { haste = 1800 } } } }
QFXGearBriefDB = nil
QFXGearBriefCharacterDB = nil
fireAddonLoaded("QFXGearBrief")
assert(QFXGearBriefDB.version == 2 and QFXGearBriefDB.ShowItemSlotString == true)
fireVariablesLoaded()
assert(QFXGearBriefDB.version == 3.0 and QFXGearBriefDB.EnableItemLevel == true)
assert(QFXGearBriefDB.PaperDollItemLevelOutsideString == false and QFXGearBriefDB.UpgradeArrowSize == 21,
    "saved inside placement and arrow size survive the new defaults")
assert(QFXGearBriefDB.CharacterListGems == false and QFXGearBriefDB.InspectListGems == false
    and QFXGearBriefDB.CharacterListEnchants == false and QFXGearBriefDB.InspectListEnchants == false,
    "legacy shared gem/enchant preference must seed each list setting once")
assert(QFXGearBriefDB.InspectListTrack == false and QFXGearBriefDB.CharacterListLevel == true
    and QFXGearBriefDB.InspectListLevel == true, "missing legacy keys keep their defaults")
assert(QFXGearBriefDB.EnableSlotText == true and QFXGearBriefDB.EnableSlotTextBag == false
    and QFXGearBriefDB.EnableSlotTextBank == true and QFXGearBriefDB.EnableSlotTextAuction == true,
    "legacy slot text toggles seed the per-location switches")
assert(QFXGearBriefDB.ShowItemBorder == nil and QFXGearBriefDB.ShowCorruptedMark == nil
    and QFXGearBriefDB.EnchantParts == nil, "removed legacy keys are cleared from the new account table")
assert(QFXGearBriefDB.ShowUpgradeInfo == false and QFXGearBriefDB.ShowItemSlotString == true
    and QFXGearBriefDB.ShowBagSlotString == false, "old preference keys stay available for rollback")
assert(QFXGearBriefCharacterDB.statTargets[71].raid.haste == 1800)
QFXGearBriefDB.SlotTextOutline = "THIN"
QFXGearBriefDB.EnableSlotTextBag = true
fireVariablesLoaded()
assert(QFXGearBriefDB.SlotTextOutline == "THIN" and QFXGearBriefDB.EnableSlotTextBag == true
    and QFXGearBriefDB.ShowGemAndEnchant == false, "repeated variable load must not overwrite saved choices")

-- Reset to a clean default database for route checks.
InspectForEllesmereUIDB = nil
InspectForEllesmereUICharacterDB = nil
QFXGearBriefDB = nil
QFXGearBriefCharacterDB = nil
fireVariablesLoaded()
local refreshed = 0
ns.RefreshSettings = function() refreshed = refreshed + 1 end
local function triggers(name)
    local found = {}
    for _, entry in ipairs(libEvent.triggered) do
        if entry.name == name then found[#found + 1] = entry end
    end
    return found
end
local function resetTriggers()
    libEvent.triggered = {}
    refreshed = 0
end
resetTriggers()
ns.SetSetting("SlotTextColor", "112233")
local colorEvent = triggers("SLOT_TEXT_COLOR_CHANGED")
assert(QFXGearBriefDB.SlotTextColor == "112233" and ns.GetSetting("SlotTextColor") == "112233"
    and refreshed == 1 and #colorEvent == 1 and colorEvent[1].args[1] == "SlotTextColor")
resetTriggers()
ns.SetSetting("SlotTextColor", "112233")
assert(#libEvent.triggered == 0 and refreshed == 0, "setting the current value again must be a no-op")
assert(ns.GetSetting("ShowItemStats") == false and QFXGearBriefDB.ShowItemStats ~= nil,
    "GetSetting falls back to seeded defaults")
local expectedEvents = {
    { "ShowPluginGreenState", true, "INSPECT_GREEN_STATE_CHANGED" },
    { "InspectNameFont", "ChatFontNormal", "INSPECT_FONTS_CHANGED" },
    { "EnableMouseItemLevel", true, "MOUSE_INSPECT_CHANGED" },
    { "CharacterListGems", false, "SIDEBAR_DISPLAY_CHANGED" },
    { "EnableGearLists", false, "SIDEBAR_DISPLAY_CHANGED" },
    { "EnableSlotText", false, "ITEMLEVEL_DISPLAY_CHANGED" },
    { "EnableSlotTextBag", false, "ITEMLEVEL_DISPLAY_CHANGED" },
    { "SlotTextAnchorPointBag", "CENTER", "ITEMLEVEL_DISPLAY_CHANGED" },
    { "SlotTextFontSizeBag", 14, "ITEMLEVEL_DISPLAY_CHANGED" },
    { "SlotTextOutline", "THIN", "SLOT_TEXT_OUTLINE_CHANGED" },
    { "ProgressAnchorPoint", "BOTTOM", "ITEMLEVEL_DISPLAY_CHANGED" },
    { "ProgressFontSize", 15, "ITEMLEVEL_DISPLAY_CHANGED" },
    { "PaperDollLevelPoint", "TOPRIGHT", "ITEMLEVEL_DISPLAY_CHANGED" },
    { "ItemLevelAnchorPointBag", "CENTER", "ITEMLEVEL_DISPLAY_CHANGED" },
    { "ItemLevelFontSizeBag", 18, "ITEMLEVEL_DISPLAY_CHANGED" },
    { "EnableItemLevelBag", false, "ITEMLEVEL_DISPLAY_CHANGED" },
    { "UpgradeArrowSize", 24, "UPGRADE_ARROW_STYLE_CHANGED" },
    { "UpgradeArrowPoint", "LEFT", "UPGRADE_ARROW_STYLE_CHANGED" },
    { "UpgradeArrowLevel", 3, "UPGRADE_ARROW_STYLE_CHANGED" },
    { "GearDurabilityFontSize", 15, "GEAR_DURABILITY_DISPLAY_CHANGED" },
}
for _, case in ipairs(expectedEvents) do
    resetTriggers()
    ns.SetSetting(case[1], case[2])
    local fired = triggers(case[3])
    assert(QFXGearBriefDB[case[1]] == case[2] and #fired == 1 and fired[1].args[1] == case[1]
        and refreshed == 1, "wrong change route for " .. case[1])
end
resetTriggers()
ns.SetSetting("EnableGems", false)
assert(#triggers("ITEMLEVEL_DISPLAY_CHANGED") == 1 and #triggers("SIDEBAR_DISPLAY_CHANGED") == 1,
    "feature masters update both icons and sidebars")
resetTriggers()
ns.SetSetting("GearDurabilityAnchorPoint", "TOP")
local durabilityEvents = triggers("GEAR_DURABILITY_DISPLAY_CHANGED")
local anchorEvents = triggers("ANCHOR_POINT_CHANGED")
assert(#anchorEvents == 1 and anchorEvents[1].args[1] == "GearDurabilityAnchorPoint"
    and anchorEvents[1].args[2] == "TOP" and #durabilityEvents == 0,
    "durability anchor changes repaint once through ANCHOR_POINT_CHANGED")

-- GetSetting/SetSetting must not rescan both legacy tables on every control refresh.
local realMigrate = ns.MigrateLegacyDatabases
local migrateCalls = 0
ns.MigrateLegacyDatabases = function(...)
    migrateCalls = migrateCalls + 1
    return realMigrate(...)
end
QFXGearBriefDB = nil
InspectForEllesmereUIDB = { version = 2, ShowItemStats = true }
assert(ns.GetSetting("ShowItemStats") == true and migrateCalls == 1 and type(QFXGearBriefDB) == "table",
    "a missing new database still migrates before the first read")
for _ = 1, 50 do assert(ns.GetSetting("ShowItemStats") == true) end
ns.SetSetting("ShowItemStats", false)
ns.SetSetting("ShowItemStats", true)
assert(migrateCalls == 1, "existing databases must not rerun legacy migration on every read or write")
ns.MigrateLegacyDatabases = realMigrate
InspectForEllesmereUIDB = nil
print("PASS QFX GearBrief settings defaults, legacy option seeding and change events")
