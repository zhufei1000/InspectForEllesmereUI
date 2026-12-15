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
