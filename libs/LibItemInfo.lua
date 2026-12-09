
---------------------------------
-- 物品信息庫
---------------------------------

local MAJOR, MINOR = "LibItemInfo.7000", 9
local lib = LibStub:NewLibrary(MAJOR, MINOR)

local GetItemInfoAPI = C_Item and C_Item.GetItemInfo or GetItemInfo
local GetItemStats = C_Item and C_Item.GetItemStats
local GetDetailedItemLevelInfoAPI = C_Item and C_Item.GetDetailedItemLevelInfo

local function GetContainerItemLink(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    return info and info.hyperlink
end

if not lib then return end

local function Readable(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

local function GetItemInfo(item)
    local name, link, quality, level, minimum, class, subclass, stack, equipSlot, icon,
        price, classID, subclassID, bindType, expansionID, setID, reagent = GetItemInfoAPI(item)
    return Readable(name), Readable(link), Readable(quality), Readable(level), Readable(minimum),
        Readable(class), Readable(subclass), Readable(stack), Readable(equipSlot), Readable(icon),
        Readable(price), Readable(classID), Readable(subclassID), Readable(bindType),
        Readable(expansionID), Readable(setID), Readable(reagent)
end

local StatTokenToName = {
    ITEM_MOD_STRENGTH_SHORT = ITEM_MOD_STRENGTH_SHORT,
    ITEM_MOD_AGILITY_SHORT = ITEM_MOD_AGILITY_SHORT,
    ITEM_MOD_INTELLECT_SHORT = ITEM_MOD_INTELLECT_SHORT,
    ITEM_MOD_STAMINA_SHORT = ITEM_MOD_STAMINA_SHORT,
    ITEM_MOD_CRIT_RATING_SHORT = STAT_CRITICAL_STRIKE,
    ITEM_MOD_HASTE_RATING_SHORT = STAT_HASTE,
    ITEM_MOD_MASTERY_RATING_SHORT = STAT_MASTERY,
    ITEM_MOD_VERSATILITY = STAT_VERSATILITY,
    ITEM_MOD_VERSATILITY_RATING_SHORT = STAT_VERSATILITY,
    ITEM_MOD_CR_AVOIDANCE_SHORT = STAT_AVOIDANCE,
    ITEM_MOD_CR_SPEED_SHORT = STAT_SPEED,
    ITEM_MOD_CR_LIFESTEAL_SHORT = STAT_LIFESTEAL,
}

local function GetItemLevelViaAPI(link)
    local level = Readable(GetDetailedItemLevelInfoAPI(link))
    if (type(level) == "number") then
        return level
    end
    return nil
end

function lib:GetStatsViaAPI(link, stats)
    link = Readable(link)
    if type(link) ~= "string" then return stats end
    if (type(stats) ~= "table") then
        return stats
    end
    if (type(GetItemStats) ~= "function") then
        return stats
    end
    local itemStats = Readable(GetItemStats(link))
    if type(itemStats) == "table" and issecrettable and issecrettable(itemStats) then return stats end
    if (type(itemStats) ~= "table") then
        return stats
    end
    for token, statValue in pairs(itemStats) do
        token, statValue = Readable(token), Readable(statValue)
        if (type(token) == "string" and type(statValue) == "number" and statValue ~= 0) then
            local statName = StatTokenToName[token] or _G[token] or token
            if (not stats[statName]) then
                stats[statName] = { value = statValue, r = 0, g = 1, b = 0.2 }
            else
                stats[statName].value = stats[statName].value + statValue
            end
        end
    end
    return stats
end

--物品是否已經本地化
-- checkGems=true keeps legacy behavior; false speeds up ilevel/stat reads.
function lib:HasLocalCached(item, checkGems)
    item = Readable(item)
    if (checkGems == nil) then
        checkGems = true
    end
    if (not item or item == "" or item == "0") then return true end
    if (tonumber(item)) then
        return Readable(GetItemInfoAPI(tonumber(item))) ~= nil
    else
        local id, gem1, gem2, gem3 = string.match(item, "item:(%d+):[^:]*:(%d-):(%d-):(%d-):")
        if (not id) then
            return true
        end
        if (not checkGems) then
            return self:HasLocalCached(id, false)
        end
        return self:HasLocalCached(id, false) and self:HasLocalCached(gem1, false) and self:HasLocalCached(gem2, false) and self:HasLocalCached(gem3, false)
    end
end

--獲取物品實際等級信息
function lib:GetItemInfo(link, stats, withoutExtra)
    return self:GetItemInfoViaAPI(link, stats, withoutExtra)
end

--獲取物品實際等級信息通過API
function lib:GetItemInfoViaAPI(link, stats, withoutExtra)
    link = Readable(link)
    if (not link or link == "") then
        return 0, 0
    end
    if (not string.match(link, "item:%d+:")) then
        return 1, -1
    end
    if (not self:HasLocalCached(link, false)) then
        return 1, 0
    end
    local level = GetItemLevelViaAPI(link)
    if (not level) then
        return 1, 0
    end
    self:GetStatsViaAPI(link, stats)
    if (withoutExtra) then
        return 0, level
    else
        return 0, level, GetItemInfo(link)
    end
end

-- Deprecated compatibility alias. Item data comes from C_Item.
function lib:GetItemInfoViaTooltip(link, stats, withoutExtra)
    return self:GetItemInfoViaAPI(link, stats, withoutExtra)
end

-- Deprecated compatibility method for older callers.
function lib:GetContainerItemLevel(pid, id)
    local link
    if (pid and id) then
        link = GetContainerItemLink(pid, id)
    end
    if (link) then
        return self:GetItemInfo(link)
    end
    return 1, 0
end

--獲取UNIT物品實際等級信息（API）
local function GetEquippedLink(unit, index)
    local link = GetInventoryItemLink(unit, index)
    if issecretvalue and issecretvalue(link) then return false end
    if type(link) == "string" and link ~= "" then return link end
    local id = GetInventoryItemID(unit, index)
    if issecretvalue and issecretvalue(id) then return false end
    if id then return false end
end

local function GetUnitItemInfo(link, stats)
    if link == false then return 1, 0 end
    if not link then return 0, 0 end
    if not link:match("item:%d+:") then
        local level = GetItemLevelViaAPI(link)
        if not level then return 1, 0 end
        lib:GetStatsViaAPI(link, stats)
        return 0, level, link
    end
    local level = GetItemLevelViaAPI(link)
    if not level then return 1, 0 end
    local name, itemLink, quality, baseLevel, minimum, class, subclass, stack, equipSlot, icon,
        price, classID, subclassID, bindType, expansionID, setID, reagent = GetItemInfo(link)
    if not name then return 1, 0 end
    lib:GetStatsViaAPI(link, stats)
    return 0, level, name, itemLink, quality, baseLevel, minimum, class, subclass, stack,
        equipSlot, icon, price, classID, subclassID, bindType, expansionID, setID, reagent
end

function lib:GetUnitItemInfo(unit, index, stats, slot)
    if not Readable(UnitExists(unit)) then
        if slot then slot.inventoryLink = false end
        return 1, -1
    end
    local link = GetEquippedLink(unit, index)
    if slot then slot.inventoryLink = link or false end
    return GetUnitItemInfo(link, stats)
end

local playerScan, inspectScan

local function AddStats(stats, cached)
    if not stats then return end
    for key, stat in pairs(cached) do
        local entry = stats[key]
        if entry then
            entry.value = entry.value + stat.value
        else
            stats[key] = {value = stat.value, r = stat.r, g = stat.g, b = stat.b}
        end
    end
end

local function GetNativeItemLevel(unit)
    if unit == "player" then
        if GetAverageItemLevel then return Readable(select(2, GetAverageItemLevel())) end
    elseif C_PaperDollInfo and C_PaperDollInfo.GetInspectItemLevel then
        return Readable(C_PaperDollInfo.GetInspectItemLevel(unit))
    end
end

--獲取UNIT的裝備等級
--@return unknownCount, 平均装等, 装等总和, 最大武器等级, 是否神器, 最大装等
function lib:GetUnitItemLevel(unit, stats)
    if not Readable(UnitExists(unit)) then return 16, 0, 0, 0, false, 0 end
    local guid = UnitGUID and Readable(UnitGUID(unit))
    local now = GetTime()
    local scan = unit == "player" and playerScan or (unit ~= "player" and inspectScan)
    local links, same = {}, guid and scan and scan.guid == guid and now < scan.expires
    for index = 1, 17 do
        if index ~= 4 then
            local link = GetEquippedLink(unit, index)
            links[index] = link
            if same and link ~= scan.links[index] then same = false end
        end
    end
    local nativeLevel = (unit == "player" or guid) and GetNativeItemLevel(unit)
    if same then
        AddStats(stats, scan.stats)
        return 0, nativeLevel and nativeLevel > 0 and nativeLevel or scan.average,
            scan.total, scan.weapon, scan.artifact, scan.maximum
    end

    local scanStats = {}
    local total, counts, maxlevel = 0, 0, 0
    local _, count, level
    for i = 1, 15 do
        if (i ~= 4) then
            count, level = GetUnitItemInfo(links[i], scanStats)
            total = total + level
            counts = counts + count
            maxlevel = max(maxlevel, level)
        end
    end
    local mcount, mlevel, mquality, mslot, ocount, olevel, oquality, oslot
    mcount, mlevel, _, _, mquality, _, _, _, _, _, mslot = GetUnitItemInfo(links[16], scanStats)
    ocount, olevel, _, _, oquality, _, _, _, _, _, oslot = GetUnitItemInfo(links[17], scanStats)
    counts = counts + mcount + ocount
    if (mquality == 6 or oquality == 6) then
        total = total + max(mlevel, olevel) * 2
    elseif (oslot == "INVTYPE_2HWEAPON" or mslot == "INVTYPE_2HWEAPON" or mslot == "INVTYPE_RANGED" or mslot == "INVTYPE_RANGEDRIGHT") then 
        total = total + max(mlevel, olevel) * 2
    else
        total = total + mlevel + olevel
    end
    maxlevel = max(maxlevel, mlevel, olevel)
    local average, weapon = total / max(16 - counts, 1), max(mlevel, olevel)
    local artifact = mquality == 6 or oquality == 6
    if guid and counts == 0 then
        scan = {guid = guid, expires = now + 1, links = links, stats = scanStats,
            average = average, total = total, weapon = weapon, artifact = artifact, maximum = maxlevel}
        if unit == "player" then playerScan = scan else inspectScan = scan end
    elseif unit == "player" then
        playerScan = nil
    else
        inspectScan = nil
    end
    AddStats(stats, scanStats)
    return counts, nativeLevel and nativeLevel > 0 and nativeLevel or average, total, weapon, artifact, maxlevel
end

--獲取任务物品實際link（12.x API only，無Tooltip）
function lib:GetQuestItemlink(questType, id)
    return GetQuestLogItemLink(questType, id) or GetQuestItemLink(questType, id)
end
