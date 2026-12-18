-- Parse complete item links, project ratings and own the bounded item cache.
local _, ns = ...
local R = ns.Recommendations
local C = R.C
local Item = C_Item

local equipSlots = {
    INVTYPE_HEAD = {1}, INVTYPE_NECK = {2}, INVTYPE_SHOULDER = {3},
    INVTYPE_CHEST = {5}, INVTYPE_ROBE = {5}, INVTYPE_WAIST = {6}, INVTYPE_LEGS = {7},
    INVTYPE_FEET = {8}, INVTYPE_WRIST = {9}, INVTYPE_HAND = {10},
    INVTYPE_FINGER = {11, 12}, INVTYPE_TRINKET = {13, 14}, INVTYPE_CLOAK = {15},
    INVTYPE_WEAPON = {16, 17}, INVTYPE_WEAPONMAINHAND = {16}, INVTYPE_WEAPONOFFHAND = {17},
    INVTYPE_2HWEAPON = {16, 17}, INVTYPE_RANGED = {16}, INVTYPE_RANGEDRIGHT = {16},
    INVTYPE_SHIELD = {17}, INVTYPE_HOLDABLE = {17},
}
local itemKinds = {
    INVTYPE_NECK = "neck", INVTYPE_FINGER = "ring", INVTYPE_TRINKET = "trinket",
    INVTYPE_WEAPON = "onehand", INVTYPE_WEAPONMAINHAND = "onehand", INVTYPE_WEAPONOFFHAND = "onehand",
    INVTYPE_2HWEAPON = "twohand", INVTYPE_RANGED = "ranged", INVTYPE_RANGEDRIGHT = "ranged",
    INVTYPE_SHIELD = "shield", INVTYPE_HOLDABLE = "held",
}
local jewelryKinds = {neck = true, ring = true}
local statTokens = {
    crit = "ITEM_MOD_CRIT_RATING_SHORT", haste = "ITEM_MOD_HASTE_RATING_SHORT",
    mastery = "ITEM_MOD_MASTERY_RATING_SHORT", versatility = "ITEM_MOD_VERSATILITY",
}
local rankForBonus, trackCaps = {}, {}
for _, track in ipairs(ns.upgradeTracks) do
    trackCaps[track.levels[track.baseRanks or #track.ids]] = true
    for rank, id in ipairs(track.ids) do
        rankForBonus[id] = {track = track, rank = rank}
    end
end

local items, storeItem = ns.NewGearItemCache()
local stale = {}
local catalyst = ns.upgradeCatalyst

local function IsReadableTable(value)
    return C.Safe(value) and type(value) == "table" and (not issecrettable or not issecrettable(value))
        and (not canaccesstable or canaccesstable(value))
end

local function ItemString(link)
    if C.Safe(link) and type(link) == "string" then
        return link:match("|H(item:[^|]+)|h") or link:match("^(item:[%d:%-]+)$")
    end
end

local function TrackFields(link)
    local fields = {}
    for field in (link:sub(6) .. ":"):gmatch("(.-):") do
        fields[#fields + 1] = field
    end
    local count = tonumber(fields[13]) or 0
    if count == 0 then return fields end
    if count < 0 or 13 + count > #fields then return end

    local entry, position, catalystBonus
    for i = 14, 13 + count do
        local bonus = tonumber(fields[i])
        local found = rankForBonus[bonus]
        if found then
            if entry then return end
            entry, position = found, i
        end
        if bonus == catalyst.bonusID then catalystBonus = true end
    end
    return fields, entry, position, catalystBonus
end

local function UpgradeMatches(link, track, rank, info, itemLevel)
    local level = itemLevel or C.Number(Item.GetDetailedItemLevelInfo(link))
    if not level or level <= 0 then return end
    if level ~= track.levels[rank] then return false end
    info = info or Item.GetItemUpgradeInfo(link)
    if not IsReadableTable(info) then return end
    local current, maximum, reportedCap = C.Number(info.currentLevel), C.Number(info.maxLevel), C.Number(info.maxItemLevel)
    if not current or not maximum or not reportedCap then return end
    local baseRanks = track.baseRanks or #track.ids
    local baseCap = track.levels[baseRanks]
    -- Retail can return 0 for the cap, and Venomforged levels still display /6.
    return current == rank and maximum == baseRanks
        and (reportedCap == 0 or reportedCap == baseCap
            or (rank > baseRanks and reportedCap == track.levels[rank]))
end

local function MaxRankLink(fields, track, position)
    local capRank = track.baseRanks or #track.ids
    fields[position] = tostring(track.ids[capRank])
    local link = "item:" .. table.concat(fields, ":")
    local level = C.Number(Item.GetDetailedItemLevelInfo(link))
    if not level or level <= 0 then return end
    local cap = track.levels[capRank]
    if level == cap then return UpgradeMatches(link, track, capRank, nil, level) and link end

    -- Some links carry a separate item-level offset. Preserve the original bonuses
    -- and let the client verify the rank and level after adding the missing delta.
    if math.abs(cap - level) > 30 then return false end
    local count = tonumber(fields[13])
    table.insert(fields, 14 + count, tostring(1472 + cap - level))
    fields[13] = tostring(count + 1)
    link = "item:" .. table.concat(fields, ":")
    return UpgradeMatches(link, track, capRank) and link
end

local function RequestItem(itemID)
    R:RequestItem(itemID, "upgrade")
end

local function WithPlainRatings(link, modifiers)
    local stats = Item.GetItemStats(link)
    if not IsReadableTable(stats) then return end
    local ratings = {}
    local found = false
    for key, token in pairs(statTokens) do
        local value = stats[token]
        if not C.Safe(value) then return end
        value = C.Number(value)
        if value and value > 0 then found = true end
        ratings[key] = (value or 0) + (modifiers[key] or 0)
    end
    if found then return ratings end
    return false
end

local function ExtractModifiers(fields)
    local totals = {}
    for index = 2, math.min(6, #fields) do
        local id = tonumber(fields[index]) or 0
        if id ~= 0 then
            local catalog = index == 2 and ns.upgradeEnchants or ns.upgradeGems
            local stats = catalog[id]
            if not stats then return end
            for key, amount in pairs(stats) do
                totals[key] = (totals[key] or 0) + amount
            end
        end
        fields[index] = "0"
    end
    return totals
end

local function IsPlainArmor(link)
    local tooltipAPI, lineType = C_TooltipInfo, Enum and Enum.TooltipDataLineType
    if not (tooltipAPI and tooltipAPI.GetHyperlink and lineType) then return false end
    local data = tooltipAPI.GetHyperlink(link)
    if not IsReadableTable(data) or not IsReadableTable(data.lines) or #data.lines == 0 then return end
    for _, line in ipairs(data.lines) do
        if not IsReadableTable(line) then return end
        local kind = C.Number(line.type)
        if not kind or kind == lineType.ErrorLine then return end
        if kind == lineType.ItemSpellTriggerOnUse or kind == lineType.ItemSpellTriggerOnEquip
            or kind == lineType.ItemSpellTriggerOnProc then return false end
    end
    return true
end

local function ReadItem(link)
    if not (Item and Item.GetItemInfo and Item.GetItemInfoInstant and Item.GetDetailedItemLevelInfo) then return end
    local shared = ns.CachedGearFacts and ns.CachedGearFacts(link)
    local id, location, classID, subclass
    if shared and shared.classID and shared.subclass then
        id, location, classID, subclass = shared.id, shared.slot, shared.classID, shared.subclass
    else
        local _, ignored
        id, _, ignored, location, _, classID, subclass = Item.GetItemInfoInstant(link)
    end
    id, classID, subclass = C.Number(id), C.Number(classID), C.Number(subclass)
    if not (id and classID and subclass and C.Safe(location)) then return end
    local slots = location and equipSlots[location]
    if not slots or (classID ~= 4 and classID ~= 2) then return false end

    local name, _, _, _, requiredLevel, _, _, _, _, _, _, _, _, _, _, setID = Item.GetItemInfo(link)
    if not (C.Safe(name) and name) then RequestItem(id); return end
    local itemLevel = (shared and shared.level) or C.Number(Item.GetDetailedItemLevelInfo(link))
    if not C.Safe(setID) or not itemLevel or itemLevel <= 0 then return end
    if not shared and ns.RememberGearFacts then
        ns.RememberGearFacts(link, id, location, classID, subclass, itemLevel)
    end

    local kind = classID == 2 and subclass == 19 and "onehand" or itemKinds[location]
    local item = {
        id = id, slots = slots, classID = classID, subclass = subclass, itemLevel = itemLevel,
        kind = kind, setID = C.Number(setID) or 0,
        requiredLevel = C.Number(requiredLevel), link = link,
    }
    if Item.GetItemUniqueness then
        local category, limit = Item.GetItemUniqueness(link)
        if C.Safe(category) and C.Safe(limit) then
            item.limitCategory, item.limitMax = C.Number(category), C.Number(limit) or 0
        end
    end
    local _, entry, _, catalystBonus = TrackFields(link)
    item.catalystBonus = catalystBonus
    local info = Item.GetItemUpgradeInfo and Item.GetItemUpgradeInfo(link)
    if entry and IsReadableTable(info) and UpgradeMatches(link, entry.track, entry.rank, info, itemLevel) then
        local track = entry.track
        local baseRanks = track.baseRanks or #track.ids
        item.trackLevel = track.levels[baseRanks]
    else
        local rank = IsReadableTable(info) and C.Number(info.currentLevel)
        item.unknownTrack = entry ~= nil or (rank and rank > 0)
        local craftedCap = itemLevel + 3
        if not item.unknownTrack and trackCaps[craftedCap] and C.CraftedQuality(id, link) then
            item.trackLevel = craftedCap
        end
    end
    return item
end

local function GetItem(link)
    if not link then return end
    local item = items[link]
    if item == nil or item == stale then
        item = ReadItem(link)
        if item ~= nil then storeItem(link, item) end
    end
    return item or nil
end

local function ReadRatings(item)
    if item.kind == "trinket" or item.unknownTrack or not Item.GetItemStats
        or (not item.trackLevel and not jewelryKinds[item.kind]) then return false end
    local fields, entry, position = TrackFields(item.link)
    if not fields then return false end
    local modifiers = ExtractModifiers(fields)
    if not modifiers then return false end
    local ratingLink = "item:" .. table.concat(fields, ":")
    local plain = IsPlainArmor(ratingLink)
    if not plain then return plain end

    -- Crafted gear and jewelry without a real upgrade track use their actual ratings.
    if entry and entry.rank < (entry.track.baseRanks or #entry.track.ids) then
        ratingLink = MaxRankLink(fields, entry.track, position)
    end
    if not ratingLink then return ratingLink end
    return WithPlainRatings(ratingLink, modifiers)
end

local function GetRatings(item)
    -- false is a confirmed exclusion. nil means this comparison needs another read.
    if item.ratings == nil then
        item.ratings = ReadRatings(item)
        if item.ratings == nil then
            ns.UpgradeItems.pendingReads = ns.UpgradeItems.pendingReads + 1
        end
    end
    return item.ratings or nil
end

ns.UpgradeItems = {
    pendingReads = 0,
    Get = GetItem, Ratings = GetRatings, Key = ItemString,
    IsReadableTable = IsReadableTable, Jewelry = jewelryKinds,
    Forget = function(key)
        if not key or items[key] == nil or items[key] == stale then return false end
        items[key] = stale
        return true
    end,
    Clear = function() items, storeItem = ns.NewGearItemCache() end,
}
