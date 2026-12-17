-- Embedded data must yield to legacy split providers without executing its payloads.
for _, providers in ipairs({{"QFXGearData"}, {"QFXConsumableData"}, {"QFXGearData","QFXConsumableData"}}) do
    QFXGearData, QFXConsumableData = nil, nil
    local originals = {}
    for _, name in ipairs(providers) do
        local api = {manifest={modules={}}, data={sentinel=true}, schemaVersion=1}
        function api:GetRecommendation() return nil end
        originals[name] = api
        _G[name] = api
    end
    local ns = {}
    assert(loadfile("GearData/core.lua"))("QFXGearBrief",ns)
    assert(ns.RecommendationData and not ns.RecommendationData.Load,
        "split providers leave a safe registration namespace and disable embedded loading")
    assert(loadfile("GearData/sources.lua"))("QFXGearBrief",ns)
    for _, path in ipairs(TEST_DATA_MODULES) do
        assert(loadfile(path))("QFXGearBrief",ns)
    end
    for name, api in pairs(originals) do
        assert(_G[name]==api and api.data.sentinel and not api.__gearSingle,
            "embedded registration never replaces an enabled split provider")
    end
end
print("PASS legacy gear/consumable providers alone and together; all embedded modules register safely")

QFXGearData, QFXConsumableData = nil, nil
local ns = {}
local function loadModule(path)
    assert(loadfile(path))("QFXGearBrief", ns)
end
loadModule("GearData/core.lua")
loadModule("GearData/sources.lua")
for _, path in ipairs(TEST_DATA_MODULES) do loadModule(path) end
local rd, gear, cons = ns.RecommendationData, QFXGearData, QFXConsumableData
assert(not next(gear.data) and not next(cons.data) and not rd.sourcesLoaded)
local ids = {}
for id in pairs(rd.specs) do ids[#ids+1] = id end
table.sort(ids)
local first = ids[1]
rd.Load(first, "raid")
assert(rd.sourcesLoaded and not gear.data[first].mythic_plus and not cons.data[first].mythic_plus)
local held = assert(gear.data[first].raid)
local function count(data)
    local n = 0
    for _, modes in pairs(data) do
        for _ in pairs(modes) do n = n + 1 end
    end
    return n
end
for i = 2, #ids do
    rd.Load(ids[i])
    assert(count(gear.data) <= 4 and count(cons.data) <= 4)
end
assert(not gear.data[first] and not cons.data[first])
local restored = assert(gear:GetRecommendation(first, "raid"))
assert(held ~= restored and held.schemaVersion == 1 and held.seasonID == restored.seasonID)
assert(cons:GetRecommendation(first, "raid"))
rd.Load(first)
assert(gear.data[first].mythic_plus and cons.data[first].mythic_plus)
assert(count(gear.data) == 4 and count(cons.data) == 4)
print("PASS lazy modes, bounded recommendation cache, eviction and reload")
