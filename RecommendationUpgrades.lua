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
local mainHand, offHand = 16, 17
local weaponSlots = {[mainHand] = true, [offHand] = true}
local armorSlots = {[1] = true, [3] = true, [5] = true, [6] = true,
    [7] = true, [8] = true, [9] = true, [10] = true}
local preferredArmor = {
    MAGE = 1, PRIEST = 1, WARLOCK = 1,
    ROGUE = 2, MONK = 2, DRUID = 2, DEMONHUNTER = 2,
    HUNTER = 3, SHAMAN = 3, EVOKER = 3,
    WARRIOR = 4, PALADIN = 4, DEATHKNIGHT = 4,
}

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

-- A player's bags fit inside this limit. Older links encountered in tooltips
-- and completed item-data requests cannot accumulate for the whole session.
local cacheLimit = 512
local function NewCache()
    return {values = {}, keys = {}, nextIndex = 1}
end

local function CacheValue(cache, key, value)
    local values = cache.values
    if values[key] == nil then
        local index = cache.nextIndex
        local previous = cache.keys[index]
        if previous ~= nil then values[previous] = nil end
        cache.keys[index] = key
        cache.nextIndex = index % cacheLimit + 1
    end
    values[key] = value
end

local items = NewCache()
local context, generation = nil, 0
local catalyst = ns.upgradeCatalyst

local function IsReadableTable(value)
    return C.Safe(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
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
    if (itemLevel or C.Number(Item.GetDetailedItemLevelInfo(link))) ~= track.levels[rank] then return end
    info = info or Item.GetItemUpgradeInfo(link)
    if not IsReadableTable(info) then return end
    local reportedCap = C.Number(info.maxItemLevel)
    local baseRanks = track.baseRanks or #track.ids
    local baseCap = track.levels[baseRanks]
    -- Retail can return 0 for the cap, and Venomforged levels still display /6.
    return C.Number(info.currentLevel) == rank
        and C.Number(info.maxLevel) == baseRanks
        and (reportedCap == 0 or reportedCap == baseCap
            or (rank > baseRanks and reportedCap == track.levels[rank]))
end

local function MaxRankLink(fields, track, position)
    local capRank = track.baseRanks or #track.ids
    fields[position] = tostring(track.ids[capRank])
    local link = "item:" .. table.concat(fields, ":")
    if UpgradeMatches(link, track, capRank) then return link end

    -- Some links carry a separate item-level offset. Preserve the original bonuses
    -- and let the client verify the rank and level after adding the missing delta.
    local level = C.Number(Item.GetDetailedItemLevelInfo(link))
    local cap = track.levels[capRank]
    if not level or level == cap or math.abs(cap - level) > 30 then return end
    local count = tonumber(fields[13])
    table.insert(fields, 14 + count, tostring(1472 + cap - level))
    fields[13] = tostring(count + 1)
    link = "item:" .. table.concat(fields, ":")
    if UpgradeMatches(link, track, capRank) then return link end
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
        if not C.Safe(value) then return false end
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
        if not IsReadableTable(line) then return false end
        local kind = C.Number(line.type)
        if not kind or kind == lineType.ItemSpellTriggerOnUse or kind == lineType.ItemSpellTriggerOnEquip
            or kind == lineType.ItemSpellTriggerOnProc or kind == lineType.ErrorLine then return false end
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
    local item = items.values[link]
    if item == nil then
        item = ReadItem(link)
        if item ~= nil then CacheValue(items, link, item) end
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
    if ratingLink then return WithPlainRatings(ratingLink, modifiers) end
end

local function GetRatings(item)
    if item.ratings == nil then item.ratings = ReadRatings(item) end
    return item.ratings or nil
end

local function GetContext()
    if context then return context end
    local equipped, occupied = {}, {}
    for _, slotInfo in ipairs(R.slots) do
        local slot = slotInfo[1]
        local link = GetInventoryItemLink("player", slot)
        equipped[slot] = ItemString(link)
        occupied[slot] = not C.Safe(link) or link ~= nil
    end
    local specID = C.Spec("player")
    local _, classFile = UnitClass("player")
    local profile = {
        equipped = equipped, occupied = occupied, specID = specID,
        level = C.Number(UnitLevel("player")), tolerance = R:GetUpgradeTolerance() / 100,
        armorSubclass = C.Safe(classFile) and preferredArmor[classFile] or nil,
        emptyChoices = {}, generation = generation,
    }
    local dualWield = CanDualWield and CanDualWield()
    profile.dualWield = C.Safe(dualWield) and dualWield == true
    local spellBook = C_SpellBook
    local titanGrip = spellBook and spellBook.IsSpellKnown and spellBook.IsSpellKnown(46917)
    profile.titanGrip = C.Safe(titanGrip) and titanGrip == true
    local data = specID and R:GetData(specID, R.mode)
    if data then
        profile.gearSlots = data.gearSlots
        local weights, total = {}, 0
        for _, key in ipairs(R.statKeys) do
            local range = data.statRanges and data.statRanges[key]
            local median = range and C.Number(range.median)
            if median and median > 0 then
                weights[key] = median
                total = total + median
            end
        end
        if total > 0 then
            for key, weight in pairs(weights) do weights[key] = weight / total end
            profile.weights = weights
        end
    end
    context = profile
    return profile
end

local function CanEquip(profile, item)
    if item.usabilityGeneration == profile.generation then return item.usable end

    local allowed = profile.level and item.requiredLevel and profile.level >= item.requiredLevel
        and (not armorSlots[item.slots[1]] or profile.armorSubclass == item.subclass)
    local playerInfo = C_PlayerInfo
    if allowed and playerInfo and playerInfo.CanUseItem then
        local usable = playerInfo.CanUseItem(item.id)
        allowed = C.Safe(usable) and usable == true
    end
    item.usabilityGeneration, item.usable = profile.generation, allowed == true
    return item.usable
end

local function SameLimit(candidate, id, category)
    local limitCategory = candidate.limitCategory
    return candidate.id == id or (limitCategory and limitCategory > 0 and limitCategory == category)
end

local function FitsUniqueLimit(candidate, equipped, removed, partner)
    local limit = candidate.limitMax
    if limit == nil then return false end
    if limit < 1 then return true end
    if partner and SameLimit(candidate, partner.id, partner.limitCategory) then limit = limit - 1 end

    for slot, itemLink in pairs(equipped) do
        if not removed[slot] then
            local equippedID = tonumber(itemLink:match("^item:(%d+)"))
            local equippedCategory = C.Number(Item.GetItemUniqueness(itemLink))
            if SameLimit(candidate, equippedID, equippedCategory) then limit = limit - 1 end
        end
    end
    return limit > 0
end

local function ImprovesWeightedStats(profile, oldRatings, newRatings, exact)
    if not (oldRatings and newRatings) then return false end
    local oldScore, difference = 0, 0
    for key, weight in pairs(profile.weights) do
        oldScore = oldScore + oldRatings[key] * weight
        difference = difference + (newRatings[key] - oldRatings[key]) * weight
    end
    local tolerance = exact and 0 or profile.tolerance
    return difference > oldScore * tolerance + 1e-9
end

local function ImprovesItemStats(profile, current, candidate, exact)
    if not profile.weights then return false end
    return ImprovesWeightedStats(profile, GetRatings(current), GetRatings(candidate), exact)
end

local function GetBagSlots(profile)
    if profile.bagSlots then return profile.bagSlots end
    local locations = {}
    if C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemLink then
        for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5) do
            local count = C.Number(C_Container.GetContainerNumSlots(bag)) or 0
            for bagSlot = 1, count do
                local key = ItemString(C_Container.GetContainerItemLink(bag, bagSlot))
                if key then
                    locations[key] = locations[key] or {}
                    local positions = locations[key]
                    positions[#positions + 1] = {bag, bagSlot}
                end
            end
        end
    end
    profile.bagSlots = locations
    return locations
end

local function CanConvertToSet(profile, link, slot, setID, item)
    if not (item.catalystBonus and catalyst.slots[slot] and catalyst.sets[setID]
        and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and Item.IsItemConvertibleAndValidForPlayer
        and C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemLink
        and ItemLocation and ItemLocation.CreateFromBagAndSlot) then return false end
    local currency = C_CurrencyInfo.GetCurrencyInfo(catalyst.currencyID)
    local quantity = IsReadableTable(currency) and C.Number(currency.quantity)
    -- The verified Season 2 class conversion costs one charge.
    if not quantity or quantity < 1 then return false end

    for _, position in ipairs(GetBagSlots(profile)[link] or {}) do
        local location = ItemLocation:CreateFromBagAndSlot(position[1], position[2])
        local convertible = Item.IsItemConvertibleAndValidForPlayer(location)
        if C.Safe(convertible) and convertible then return true end
    end
    return false
end

local function GetSetCounts(profile)
    if profile.setCounts then return profile.setCounts end
    local counts = {}
    for slot, occupied in pairs(profile.occupied) do
        if occupied then
            local link = profile.equipped[slot]
            if not link then return end
            local name, _, _, _, _, _, _, _, _, _, _, _, _, _, _, setID = Item.GetItemInfo(link)
            if not C.Safe(name) or not C.Safe(setID) then return end
            if not name then
                RequestItem(tonumber(link:match("^item:(%d+)")))
                return
            end
            setID = C.Number(setID)
            if setID and setID > 0 then counts[setID] = (counts[setID] or 0) + 1 end
        end
    end
    profile.setCounts = counts
    return counts
end

local function ChangeSet(changes, id, amount)
    if id and id ~= 0 then changes[id] = (changes[id] or 0) + amount end
end

local function EvaluateSetChanges(profile, changes)
    local gain = false
    for id, difference in pairs(changes) do
        if difference ~= 0 then
            local counts = GetSetCounts(profile)
            local thresholds = ns.upgradeSetThresholds[id]
            if not counts or (not thresholds and difference < 0) then return false, false end
            local before = counts[id] or 0
            local after = before + difference
            for _, threshold in ipairs(thresholds or {}) do
                if before >= threshold and after < threshold then return false, false end
                if after >= threshold and before < threshold then gain = true end
            end
        end
    end
    return true, gain
end

local function IsSlotUpgrade(profile, link, slot, current, candidate, improvement)
    local currentSet = current and current.setID or 0
    if currentSet == candidate.setID and (currentSet ~= 0 or not candidate.catalystBonus) then return improvement end
    local changes = {}
    ChangeSet(changes, currentSet, -1)
    ChangeSet(changes, candidate.setID, 1)
    local preserves, gains = EvaluateSetChanges(profile, changes)
    if preserves and (gains or improvement) then return true end
    if candidate.setID ~= 0 or not candidate.catalystBonus or not catalyst.slots[slot] then return false end

    local counts = GetSetCounts(profile)
    for id in pairs(counts or {}) do
        if catalyst.sets[id] then
            ChangeSet(changes, id, 1)
            preserves, gains = EvaluateSetChanges(profile, changes)
            if preserves and (gains or improvement) and CanConvertToSet(profile, link, slot, id, candidate) then
                return true
            end
            ChangeSet(changes, id, -1)
        end
    end
    return false
end

local function HasSlotRanking(gearSlots, slot)
    local function hasRanking(record)
        if not record then return false end
        local entries = record.rankedItems or record.top3
        return (entries and #entries > 0) or (record.bisItems and next(record.bisItems))
    end
    if not gearSlots then return false end
    if hasRanking(gearSlots[slot]) then return true end
    if slot == 11 or slot == 13 then return hasRanking(gearSlots[slot + 1]) end
    if slot == 12 or slot == 14 then return hasRanking(gearSlots[slot - 1]) end
end

local function ImprovesSlot(profile, slot, current, candidate, exact)
    local currentTrack, candidateTrack = current.trackLevel, candidate.trackLevel
    local kind = candidate.kind
    if (kind == "ring" or kind == "trinket") and candidate.limitMax == 1 and current.id == candidate.id then
        return currentTrack ~= nil and candidateTrack ~= nil and candidateTrack > currentTrack
    end

    local oldRank = R:UpgradeRank(profile.gearSlots, slot, current.id) or math.huge
    local newRank = R:UpgradeRank(profile.gearSlots, slot, candidate.id) or math.huge
    local jewelry = jewelryKinds[kind]
    if jewelry or kind == "trinket" then
        if newRank ~= oldRank then return newRank < oldRank end
        if newRank == math.huge then
            if jewelry then return ImprovesItemStats(profile, current, candidate, exact) end
            if HasSlotRanking(profile.gearSlots, slot) or current.unknownTrack or candidate.unknownTrack then
                return false
            end
        end
        if kind == "trinket" and currentTrack and candidateTrack and currentTrack ~= candidateTrack then
            return candidateTrack > currentTrack
        end
        return candidate.itemLevel > current.itemLevel
    end

    if current.unknownTrack or candidate.unknownTrack then return false end
    if not currentTrack or not candidateTrack then return candidate.itemLevel > current.itemLevel end
    if currentTrack ~= candidateTrack then return candidateTrack > currentTrack end
    if oldRank ~= newRank then return newRank < oldRank end
    if newRank < math.huge then return candidate.itemLevel > current.itemLevel end
    if ImprovesItemStats(profile, current, candidate, exact) then return true end
    if profile.weights or HasSlotRanking(profile.gearSlots, slot) then return false end
    return candidate.itemLevel > current.itemLevel
end

local function FitsSlot(profile, item, slot)
    for _, allowed in ipairs(item.slots) do
        if slot == allowed then
            if slot == mainHand or item.classID ~= 2 then return true end
            if not (profile.dualWield or profile.titanGrip) then return false end
            if item.kind ~= "twohand" then return true end
            local subclass = item.subclass
            return profile.titanGrip and (subclass == 1 or subclass == 5 or subclass == 6 or subclass == 8)
        end
    end
    return false
end

local function WeaponSpecMatches(profile, link, item, slot)
    if not profile.specID then return end
    local specs = Item.GetItemSpecInfo and Item.GetItemSpecInfo(link)
    if IsReadableTable(specs) and #specs > 0 then
        for _, spec in ipairs(specs) do
            if C.Number(spec) == profile.specID then return true end
        end
        return false
    end
    if R:UpgradeRank(profile.gearSlots, slot, item.id) then return true end
end

local function GetWeaponPartners(profile, slot)
    profile.weaponPartners = profile.weaponPartners or {}
    local partners = profile.weaponPartners[slot]
    if not partners then
        partners = {}
        for link, copies in pairs(GetBagSlots(profile)) do
            local item = GetItem(link)
            if item and FitsSlot(profile, item, slot) and CanEquip(profile, item)
                and WeaponSpecMatches(profile, link, item, slot) then
                partners[#partners + 1] = {link = link, count = #copies, item = item}
            end
        end
        profile.weaponPartners[slot] = partners
    end
    return partners
end

local function WeaponStyle(profile, main, off)
    if not main then return end
    if main.kind == "ranged" then return not off and "single" or nil end
    if main.kind == "twohand" then
        if not off then return profile.titanGrip and "partial" or "single" end
        if not FitsSlot(profile, main, offHand) or off.classID ~= 2 then return end
    end
    return off and "pair" or "partial"
end

local function EmptySlotChoice(profile, slot)
    if profile.emptyChoices[slot] ~= nil then return profile.emptyChoices[slot] end
    local removed = {[slot] = true}
    local bestLink, best, bestGains
    if not profile.sortedBagLinks then
        local links = {}
        for link in pairs(GetBagSlots(profile)) do links[#links + 1] = link end
        table.sort(links)
        profile.sortedBagLinks = links
    end
    for _, link in ipairs(profile.sortedBagLinks) do
        local item = GetItem(link)
        if item and FitsSlot(profile, item, slot) and CanEquip(profile, item)
            and FitsUniqueLimit(item, profile.equipped, removed)
            and (not weaponSlots[slot] or WeaponSpecMatches(profile, link, item, slot) ~= false) then
            local gains = IsSlotUpgrade(profile, link, slot, nil, item, false)
            local better = not best or (gains and not bestGains)
            if best and gains == bestGains then
                better = ImprovesSlot(profile, slot, best, item, true)
            end
            if better then bestLink, best, bestGains = link, item, gains end
        end
    end
    profile.emptyChoices[slot] = bestLink or false
    return profile.emptyChoices[slot]
end

local function WeaponLevels(main, off)
    if main.unknownTrack or (off and off.unknownTrack) then return end
    local mainLevel = main.trackLevel or main.itemLevel
    if not off then return 2 * mainLevel, 2 * main.itemLevel end
    return mainLevel + (off.trackLevel or off.itemLevel), main.itemLevel + off.itemLevel
end

local function CompareWeaponLayout(profile, previousMain, previousOff, oldStyle, main, off, slot)
    local style = WeaponStyle(profile, main, off)
    if not style or not FitsUniqueLimit(main, profile.equipped, weaponSlots, off)
        or (off and not FitsUniqueLimit(off, profile.equipped, weaponSlots, main)) then return false end

    local changes = {}
    ChangeSet(changes, previousMain and previousMain.setID, -1)
    ChangeSet(changes, previousOff and previousOff.setID, -1)
    ChangeSet(changes, main.setID, 1)
    ChangeSet(changes, off and off.setID, 1)
    local preserves, gains = EvaluateSetChanges(profile, changes)
    if not preserves then return false end
    if gains then return true end
    if not oldStyle then return not profile.occupied[mainHand] end

    local current, candidate = previousMain, main
    if slot == offHand then current, candidate = previousOff, off end
    local sameOtherHand = (slot == mainHand and off == previousOff) or (slot == offHand and main == previousMain)
    if sameOtherHand and style == oldStyle and current and current.kind == candidate.kind then
        return ImprovesSlot(profile, slot, current, candidate)
    end
    if not current and style == "pair" and oldStyle == "partial" and main == previousMain then return true end
    if style == "partial" or oldStyle == "partial" then return false end

    local oldCap, oldLevel = WeaponLevels(previousMain, previousOff)
    local newCap, newLevel = WeaponLevels(main, off)
    if oldCap == nil or newCap == nil then return false end
    if newCap ~= oldCap then return newCap > oldCap end
    if newLevel ~= oldLevel then return newLevel > oldLevel end
    if not profile.weights then return false end
    local oldMainRatings, newMainRatings = GetRatings(previousMain), GetRatings(main)
    local oldOffRatings = previousOff and GetRatings(previousOff)
    local newOffRatings = off and GetRatings(off)
    if not (oldMainRatings and newMainRatings and (not previousOff or oldOffRatings)
        and (not off or newOffRatings)) then return false end

    local oldRatings, newRatings = {}, {}
    for key in pairs(profile.weights) do
        oldRatings[key] = oldMainRatings[key] + (oldOffRatings and oldOffRatings[key] or 0)
        newRatings[key] = newMainRatings[key] + (newOffRatings and newOffRatings[key] or 0)
    end
    return ImprovesWeightedStats(profile, oldRatings, newRatings)
end

local function IsWeaponUpgrade(profile, link, candidate)
    local main = GetItem(profile.equipped[mainHand])
    local off = GetItem(profile.equipped[offHand])
    if (profile.occupied[mainHand] and not main) or (profile.occupied[offHand] and not off) then return false end
    local oldStyle = WeaponStyle(profile, main, off)

    for _, slot in ipairs(candidate.slots) do
        if FitsSlot(profile, candidate, slot) then
            local matches = WeaponSpecMatches(profile, link, candidate, slot)
            local current = main
            if slot == offHand then current = off end
            local sameType = current and current.kind == candidate.kind and current.subclass == candidate.subclass
            if matches or (matches == nil and sameType) then
                local newMain, newOff = main, off
                if slot == mainHand then
                    newMain = candidate
                    if candidate.kind == "ranged"
                        or (candidate.kind == "twohand" and not FitsSlot(profile, candidate, offHand)) then
                        newOff = nil
                    end
                else
                    newOff = candidate
                end
                local fill = not profile.occupied[slot] and (slot == mainHand or oldStyle == "partial")
                if (not fill or EmptySlotChoice(profile, slot) == link)
                    and newMain and CompareWeaponLayout(profile, main, off, oldStyle, newMain, newOff, slot) then
                    return true
                end

                -- A layout switch may require a compatible piece already in the bags.
                if matches and oldStyle == "single" and candidate.kind ~= "ranged"
                    and (slot == offHand or candidate.kind == "onehand") then
                    local partnerSlot = slot == mainHand and offHand or mainHand
                    for _, partner in ipairs(GetWeaponPartners(profile, partnerSlot)) do
                        if partner.link ~= link or partner.count >= 2 then
                            local pairMain, pairOff = candidate, partner.item
                            if slot == offHand then pairMain, pairOff = partner.item, candidate end
                            if WeaponStyle(profile, pairMain, pairOff) == "pair"
                                and CompareWeaponLayout(profile, main, off, oldStyle, pairMain, pairOff, slot) then
                                return true
                            end
                        end
                    end
                end
            end
        end
    end
    return false
end

local function IsCandidateUpgrade(profile, link, candidate)
    if not CanEquip(profile, candidate) then return false end
    if weaponSlots[candidate.slots[1]] then return IsWeaponUpgrade(profile, link, candidate) end

    for _, slot in ipairs(candidate.slots) do
        local current = GetItem(profile.equipped[slot])
        if current and current.classID == candidate.classID and current.subclass == candidate.subclass
            and current.kind == candidate.kind
            and FitsUniqueLimit(candidate, profile.equipped, {[slot] = true})
            and IsSlotUpgrade(profile, link, slot, current, candidate, ImprovesSlot(profile, slot, current, candidate)) then
            return true
        end
        if not profile.occupied[slot] and EmptySlotChoice(profile, slot) == link then return true end
    end
    return false
end

function R:IsGearUpgrade(itemLink)
    if InCombatLockdown() then return false end
    local link = ItemString(itemLink)
    local candidate = GetItem(link)
    if not candidate then return false end
    if candidate.upgradeGeneration ~= generation then
        local profile = GetContext()
        candidate.upgrade = IsCandidateUpgrade(profile, link, candidate)
        candidate.upgradeGeneration = profile.generation
    end
    return candidate.upgrade
end

function R:InvalidateGearUpgrades(clearItems)
    if clearItems then items = NewCache() end
    if context then generation, context = generation + 1, nil end
    if self.RequestGearUpgradeDisplay then self:RequestGearUpgradeDisplay() end
end
