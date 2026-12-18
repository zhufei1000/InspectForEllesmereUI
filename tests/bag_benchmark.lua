-- Warm-cache bag-only refresh benchmark. The synthetic links vary by instance ID.
local R, link, ns = ...
local origInventory, origUse, origUnique, origRefresh = GetInventoryItemLink, C_PlayerInfo.CanUseItem, C_Item.GetItemUniqueness, R.RequestGearUpgradeDisplay
local inventory, usable, unique = 0, 0, 0
GetInventoryItemLink = function(...) inventory=inventory+1; return origInventory(...) end
C_PlayerInfo.CanUseItem = function(...) usable=usable+1; return origUse(...) end
C_Item.GetItemUniqueness = function(...) unique=unique+1; return origUnique(...) end
R.RequestGearUpgradeDisplay = function() end
local links, expected = {}, {}
R:InvalidateGearUpgrades(true)
for i=1,120 do
    local id = i%3==0 and 121 or (i%3==1 and 101 or 102)
    links[i] = link(id,12841):gsub(":0:90:64:", ":"..i..":90:64:")
    expected[i] = R:IsGearUpgrade(links[i])
end
inventory, usable, unique = 0, 0, 0
collectgarbage("collect")
collectgarbage("stop")
local before, start = collectgarbage("count"), os.clock()
for pass=1,100 do
    R:GearUpgradeOnEvent("BAG_UPDATE_DELAYED")
    for i=1,#links do assert(R:IsGearUpgrade(links[i])==expected[i]) end
end
local elapsed, allocated = os.clock()-start, collectgarbage("count")-before
collectgarbage("restart")
print(("Bag benchmark: reads=%d usability=%d unique=%d CPU=%.2fms allocated=%.1fKiB"):format(inventory,usable,unique,elapsed*1000,allocated))
assert(inventory==0 and usable==0 and unique==0, "bag-only refresh repeated stable equipment checks")
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(links[1])==expected[1] and inventory>0 and usable>0,
    "equipment changes must still rebuild the player profile")
-- Force multiple full cache rotations. No fixed byte budget across Lua builds.
local function churn(first, last)
    for i=first,last do
        local value = link(101,12841):gsub(":0:90:64:", ":"..i..":90:64:")
        assert(R:IsGearUpgrade(value))
    end
    collectgarbage("collect")
    return collectgarbage("count")
end
local retained = churn(1,2000)
local later = churn(2001,10000)
print(("Bag churn: retained Lua heap after 2000/10000 links = %.1f/%.1f KiB"):format(retained,later))
local values, store = ns.NewGearItemCache()
for i=1,10000 do store(i,false); store(i,i) end
local count = 0
for key in pairs(values) do assert(key>10000-512); count=count+1 end
assert(count==512, "only 512 unique keys survive repeated cache rotations")
GetInventoryItemLink, C_PlayerInfo.CanUseItem, C_Item.GetItemUniqueness, R.RequestGearUpgradeDisplay = origInventory, origUse, origUnique, origRefresh
R:InvalidateGearUpgrades(true)
