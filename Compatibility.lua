---------------------------------------------------------------
-- QFX GearBrief: one-way database and public-name compatibility
---------------------------------------------------------------
-- The addon was previously published as Inspect for EllesmereUI.
-- Both SavedVariables are declared in the TOC: the new tables are used
-- from now on, and the legacy tables remain readable as a migration source.

local addon, ns = ...

local function CopyValue(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    local copy = seen[value]
    if copy then return copy end
    copy = {}
    seen[value] = copy
    for key, child in pairs(value) do
        copy[CopyValue(key, seen)] = CopyValue(child, seen)
    end
    return copy
end

local function CopyMissing(targetName, legacyName)
    local legacy = rawget(_G, legacyName)
    if type(legacy) ~= "table" then return end
    local target = rawget(_G, targetName)
    if type(target) ~= "table" then
        target = {}
        _G[targetName] = target
    end
    for key, value in pairs(legacy) do
        if target[key] == nil then target[key] = CopyValue(value) end
    end
end

function ns.MigrateLegacyDatabases()
    CopyMissing("QFXGearBriefDB", "InspectForEllesmereUIDB")
    CopyMissing("QFXGearBriefCharacterDB", "InspectForEllesmereUICharacterDB")
end

-- Preserve the old public manager API as a read-compatible alias.
_G.InspectForEllesmereUIManagerAPI = ns

local LibEvent = LibStub and LibStub:GetLibrary("LibEvent.7000")
if LibEvent and LibEvent.attachEvent then
    LibEvent:attachEvent("ADDON_LOADED", function(_, name)
        if name == addon or name == "QFXGearBrief" then ns.MigrateLegacyDatabases() end
    end)
    LibEvent:attachEvent("VARIABLES_LOADED", function() ns.MigrateLegacyDatabases() end)
end
