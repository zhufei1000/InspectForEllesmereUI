-- Retail item-link, stat projection and shared bag/tooltip regression.
local ns = {RecommendationLocale = {gearUpgrade = "Gear upgrade"}}
local function load(name)
    assert(loadfile("Recommendation" .. name .. ".lua"))("QFXGearBrief", ns)
end
local onEvent
function CreateFrame()
    return {RegisterEvent = function() end, SetScript = function(_, _, handler) onEvent = handler end}
end
assert(loadfile("DisplayStyles.lua"))("QFXGearBrief", ns)
load("Compat")
load("Core")
local R = ns.Recommendations

local combat = false
function InCombatLockdown() return combat end
function UnitLevel() return 90 end
function UnitClass() return "Hunter", "HUNTER", 3 end
C_SpecializationInfo = {
    GetSpecialization = function() return 1 end,
    GetSpecializationInfo = function() return 64, "Frost", nil, 123 end,
}
CR_CRIT_MELEE, CR_HASTE_MELEE, CR_MASTERY, CR_VERSATILITY_DAMAGE_DONE = 1, 2, 3, 4
local playerRatings = {930, 750, 300, 200}
function GetCombatRating(index) return playerRatings[index] end
local data = {
    statRanges = {crit = {median = 950}, haste = {median = 800}, mastery = {median = 600}, versatility = {median = 200}},
    statOrder = {"crit", "haste", "mastery", "versatility"},
}
function R:GetData() return data end

local function link(id, rankBonus, enchant, gem)
    return ("item:%d:%d:%d:0:0:0:0:0:90:64::16:2:6652:%d:1:28:3210:"):format(
        id, enchant or 0, gem or 0, rankBonus)
end
local oldCloak = "item:193763::::::::90:261::179:5:12835:42:13662:12699:11215:1:28:1279:::::"
local newCloak = "item:268253::::::::90:261::95:4:6652:13662:13334:12854:::::"
local wear = {
    [9] = link(100, 12846),
    [11] = link(110, 12846, 7964),
    [12] = link(120, 12846),
    [15] = oldCloak,
}
function GetInventoryItemLink(_, slot) return wear[slot] end
local fixtures = {
    [100] = {{160, 0, 80}, {160, 0, 80}},
    [101] = {{90, 45, 0}, {160, 85, 0}},
    [102] = {{80, 60, 0}, {115, 105, 0}},
    [103] = {{120, 50, 0}, {160, 85, 0}},
    [104] = {{210, 55, 0}}, [105] = {{155, 55, 0}}, [106] = {{155, 55, 0}},
    [107] = {{161, 0, 80}, {161, 0, 80}}, [108] = {{210, 100, 0}},
    [110] = {{170, 0, 150}, {170, 0, 150}},
    [120] = {{110, 0, 120}, {110, 0, 120}},
    [121] = {{120, 40, 0}, {150, 100, 0}},
    [122] = {{120, 40, 0}, {150, 100, 0}},
    [123] = {{140, 100, 0}},
    [130] = {}, [131] = {}, [132] = {},
    [140] = {{105, 35, 0}}, [141] = {{160, 100, 0}}, [142] = {{130, 20, 80}},
    [160] = {}, [161] = {}, [162] = {}, [163] = {}, [164] = {}, [165] = {},
    [301] = {}, [302] = {}, [303] = {}, [304] = {}, [305] = {}, [306] = {}, [307] = {},
    [193763] = {{36, 61, 0}, {40, 67, 0}},
    [268253] = {{0, 33, 80}, {0, 33, 80}},
}
local tokens = {"ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_HASTE_RATING_SHORT", "ITEM_MOD_MASTERY_RATING_SHORT"}
local function decode(value)
    local id = tonumber(value:match("^item:(%d+)"))
    local bonus = tonumber(value:match(":(128%d%d):"))
    return id, bonus
end
local function level(bonus)
    if bonus == 12841 then return 305, 1, 321 end
    if bonus == 12846 then return 321, 6, 321 end
    if bonus == 12833 then return 292, 1, 308 end
    if bonus == 12835 then return 298, 3, 308 end
    if bonus == 12838 then return 308, 6, 308 end
    if bonus == 12848 then return 328, 8, 0 end
    if bonus == 12849 then return 318, 1, 334 end
    if bonus == 12854 then return 334, 6, 334 end
    if bonus == 12855 then return 337, 7, 0 end
    if bonus == 12856 then return 341, 8, 0 end
end
local itemSets, requiredLevels = {}, {}
local blockedItems = {}
C_PlayerInfo = {CanUseItem = function(id) return not blockedItems[id] end}
C_TradeSkillUI = {GetItemCraftedQualityByItemInfo = function(value)
    if type(value) ~= "string" then return end
    local id, bonus = decode(value)
    if bonus == 12802 and (id == 104 or id == 105) then return 3 end
end}
local tierSlots = {[301] = "INVTYPE_LEGS", [302] = "INVTYPE_HEAD", [303] = "INVTYPE_SHOULDER",
    [304] = "INVTYPE_CHEST", [305] = "INVTYPE_HAND", [306] = "INVTYPE_LEGS", [307] = "INVTYPE_LEGS"}
C_Item = {
    GetItemInfoInstant = function(value)
        local id = decode(value)
        if id > 100000 then return id, nil, nil, "INVTYPE_CLOAK", nil, 4, 1 end
        if tierSlots[id] then return id, nil, nil, tierSlots[id], nil, 4, 3 end
        if id == 108 then return id, nil, nil, "INVTYPE_WRIST", nil, 4, 2 end
        if id == 163 then return id, nil, nil, "INVTYPE_HOLDABLE", nil, 4, 0 end
        if id >= 160 then return id, nil, nil, id == 162 and "INVTYPE_2HWEAPON" or "INVTYPE_WEAPON", nil, 2, 7 end
        if id >= 140 then return id, nil, nil, "INVTYPE_NECK", nil, 4, 0 end
        if id >= 130 then return id, nil, nil, "INVTYPE_TRINKET", nil, 4, 0 end
        return id, nil, nil, id >= 110 and "INVTYPE_FINGER" or "INVTYPE_WRIST", nil, 4, 3
    end,
    GetItemInfo = function(value)
        local id = decode(value)
        return fixtures[id] and "Gear", nil, 4, nil, requiredLevels[id] or 1, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, itemSets[id]
    end,
    GetDetailedItemLevelInfo = function(value)
        local id, bonus = decode(value)
        if id == 193763 and bonus == 12838 then return nil end
        if not bonus and id == 123 then return 180 end
        if bonus == 12801 then return 315 end
        if bonus == 12802 then return id == 104 and 318 or 331 end
        return level(bonus)
    end,
    GetItemUpgradeInfo = function(value)
        local id, bonus = decode(value)
        local _, rank, cap = level(bonus)
        if not rank then return end
        if id == 193763 or id == 268253 then cap = 0 end
        return {currentLevel = rank, maxLevel = 6, maxItemLevel = cap}
    end,
    GetItemStats = function(value)
        local id, bonus = decode(value)
        if value ~= "item:123" then
            assert(value:find(("item:%d:0:0:0:0:0:"):format(id), 1, true), "base stats exclude enchant and gems")
        end
        local preserved = id == 193763 and ":1:28:1279:"
            or (id == 268253 and ":13662:13334:" or ":1:28:3210:")
        assert(value == "item:123" or value:find(preserved, 1, true), "projected link retains its item modifiers")
        local stats, values = {}, fixtures[id][bonus == 12846 and 2 or 1]
        if not values then return end
        for i, token in ipairs(tokens) do stats[token] = values[i] end
        return stats
    end,
    GetItemSpecInfo = function(value)
        local id = decode(value)
        if id == 165 then return {62} end
        return {64}
    end,
    GetItemUniqueness = function(value)
        local id = decode(value)
        if id == 110 or id == 122 then return 27, 1 end
        if id == 121 or id == 130 then return 0, 1 end
    end,
}
Enum = {TooltipDataType = {Item = 0}, TooltipDataLineType = {
    ItemSpellTriggerOnUse = 44, ItemSpellTriggerOnEquip = 45, ItemSpellTriggerOnProc = 46, ErrorLine = 42,
}}
local tooltipScans = 0
C_TooltipInfo = {GetHyperlink = function(value)
    tooltipScans = tooltipScans + 1
    local id = decode(value)
    return {lines = {{type = id == 103 and 45 or 0}}}
end}

load("Stats")
load("Gear")
load("UpgradeData")
assert(loadfile("GearItemCache.lua"))("QFXGearBrief",ns)
load("UpgradeItems")
load("UpgradeScoring")
load("Upgrades")
local goodWrist = link(101, 12841)
do
    local stats, tooltip, level = C_Item.GetItemStats, C_TooltipInfo.GetHyperlink, C_Item.GetDetailedItemLevelInfo
    local hidden, oldSecret = {}, issecretvalue
    function issecretvalue(v) return rawequal(v, hidden) end
    for _, failure in ipairs({"stats", "field", "tooltip", "projection"}) do
        R:InvalidateGearUpgrades(true)
        if failure == "stats" then C_Item.GetItemStats = function() return nil end
        elseif failure == "field" then C_Item.GetItemStats = function() return {[tokens[1]]=hidden} end
        elseif failure == "tooltip" then C_TooltipInfo.GetHyperlink = function() return {lines={}} end
        else
            C_Item.GetDetailedItemLevelInfo = function(value)
                local id, bonus = decode(value)
                if id == 101 and bonus == 12846 then return nil end
                return level(value)
            end
        end
        assert(not R:IsGearUpgrade(goodWrist), failure .. " unavailable")
        C_Item.GetItemStats, C_TooltipInfo.GetHyperlink, C_Item.GetDetailedItemLevelInfo = stats, tooltip, level
        assert(R:IsGearUpgrade(goodWrist), failure .. " must recover on the next check of the same link")
    end
    issecretvalue = oldSecret
    local effect = link(103, 12841)
    assert(not R:IsGearUpgrade(effect))
    local scans = tooltipScans
    R:InvalidateGearUpgrades()
    assert(not R:IsGearUpgrade(effect) and tooltipScans == scans, "confirmed effect exclusions stay cached")
end
assert(R:IsGearUpgrade(goodWrist), "max-rank projection can mark the lower-rank candidate")
assert(not R:IsGearUpgrade(link(102, 12841)), "a smaller median-weighted total is not an upgrade")
assert(not R:IsGearUpgrade(link(101, 12801)), "an untracked 315 item loses to equipped 321 based on current ilvl")
local originalWrist = wear[9]
local craftedHero, craftedMyth = link(104, 12802), link(105, 12802)
wear[9] = link(101, 12846)
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(craftedHero), "a 318 crafted item can outscore an unlisted 321 Hero item")
wear[9] = craftedHero
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(101, 12846)), "a 321 Hero item with worse stats cannot replace 318 crafted gear")
assert(R:IsGearUpgrade(link(102, 12849)), "Myth has a higher track than 318 crafted gear at the same ilvl")
wear[9] = craftedMyth
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(102, 12854)), "a 334 Myth item with worse stats cannot replace 331 crafted gear")
assert(R:IsGearUpgrade(link(100, 12854)), "a 334 Myth item with better stats can replace 331 crafted gear")
wear[9] = link(106, 12802)
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(102, 12854)), "a 331 untracked drop still compares by current ilvl")
wear[9] = originalWrist
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(103, 12841)), "special-effect armor is skipped")
assert(not R:IsGearUpgrade(link(101, 12833)), "lower-cap armor does not get an arrow")
local beforeCloakScans = tooltipScans
assert(R:IsGearUpgrade(newCloak),
    "a 334 Myth cloak exceeds the equipped Champion cloak's verified ceiling even when the client reports zero")
assert(tooltipScans == beforeCloakScans, "track comparisons do not scan equipment attributes")
assert(not R:IsGearUpgrade(link(108, 12854)), "a higher-track leather piece cannot replace a mail piece")
local getUpgradeInfo = C_Item.GetItemUpgradeInfo
C_Item.GetItemUpgradeInfo = function(value)
    local info = getUpgradeInfo(value)
    if decode(value) == 268253 then info.maxItemLevel = 340 end
    return info
end
R:InvalidateGearUpgrades(true)
assert(not R:IsGearUpgrade(newCloak), "a contradictory nonzero cap still rejects the projection")
C_Item.GetItemUpgradeInfo = getUpgradeInfo
R:InvalidateGearUpgrades(true)
local getData = R.GetData
R.GetData = function() end
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(newCloak), "the clear higher-cap armor upgrade works without sampled targets")
R.GetData = getData
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(101, 12841, 99999)), "unknown enchant is skipped")
assert(R:IsGearUpgrade(link(121, 12841)), "the other ring is evaluated even if the first replacement loses")
assert(not R:IsGearUpgrade(link(122, 12841)), "the shared uniqueness category blocks replacing the other ring")
local oldWrist, oldFirstRing, oldSecondRing = wear[9], wear[11], wear[12]
wear[9], wear[11], wear[12] = link(100, 12838), link(110, 12838), nil
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(102, 12841)), "a lower-current-level armor item can win on its verified higher ceiling")
assert(not R:IsGearUpgrade(link(122, 12854)), "an unlisted Myth ring with a lower weighted score loses")
wear[11] = link(121, 12854)
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(123, 12838)), "an unlisted Champion ring can outscore an unlisted Myth ring")
assert(R:IsGearUpgrade("item:123"), "an untracked ring uses its current ratings even at a much lower item level")
wear[9], wear[11], wear[12] = oldWrist, oldFirstRing, oldSecondRing
R:InvalidateGearUpgrades()

local smallUpgrade = link(107, 12846)
assert(R:GetUpgradeTolerance() == 1 and not R:IsGearUpgrade(smallUpgrade), "default 1% treats a small rating gain as equal")
assert(R:SetUpgradeTolerance(0) and R:IsGearUpgrade(smallUpgrade), "changing tolerance invalidates upgrade decisions")
assert(not R:SetUpgradeTolerance(-1) and R:GetUpgradeTolerance() == 0, "out-of-range tolerance leaves the setting alone")
assert(R:SetUpgradeTolerance(1))

R:SetStatTarget(64, "mythic_plus", "haste", "750")
assert(R:IsGearUpgrade(goodWrist), "personal targets do not change median-weighted equipment scores")
R:SetStatTarget(64, "mythic_plus", "haste", "")
local hasteRange = data.statRanges.haste
data.statRanges.haste = {median = 300}
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(goodWrist), "changing the sampled median changes the proportional weight")
data.statRanges.haste = hasteRange
R:InvalidateGearUpgrades()
UnitLevel = function() return 40 end
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(goodWrist), "weighted comparison works below cap on equippable gear")
requiredLevels[101] = 50
R:InvalidateGearUpgrades(true)
assert(not R:IsGearUpgrade(goodWrist), "a level restriction prevents an upgrade marker")
requiredLevels[101] = nil
UnitLevel = function() return 90 end
blockedItems[101] = true
R:InvalidateGearUpgrades(true)
assert(not R:IsGearUpgrade(goodWrist), "the client rejects a weapon or armor type the character cannot use")
blockedItems[101] = nil
R:InvalidateGearUpgrades()

local function entry(id, bis)
    return {itemID = id, bis = bis}
end

data.gearSlots = {
    [9] = {top3 = {entry(101), entry(100), entry(102)}, bisItems = {[103] = true}},
    [13] = {top3 = {entry(130), entry(131), entry(132)}},
    [14] = {top3 = {entry(131), entry(132)}},
    [16] = {top3 = {entry(161), entry(160), entry(162)}},
}
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(goodWrist), "a same-track TOP1 outranks TOP2 even at a lower current rank")
assert(R:IsGearUpgrade(link(102, 12854)), "ordinary Myth TOP3 outranks Hero TOP2")
assert(R:UpgradeRank(data.gearSlots, 9, 103) == 13, "off-list BIS follows the highest published rank")
data.gearSlots[9].top3 = {entry(101), entry(102), entry(100, true)}
R:InvalidateGearUpgrades()
assert(R:UpgradeRank(data.gearSlots, 9, 100) == 3, "a BIS marked TOP3 is still third")
assert(R:IsGearUpgrade(goodWrist), "TOP1 outranks a BIS that is listed as TOP3")
assert(R:UpgradeRank(data.gearSlots, 14, 131) == 2 and R:UpgradeRank(data.gearSlots, 14, 132) == 3,
    "the paired suffix cannot promote TOP2 or TOP3")
data.gearSlots[9].top3 = {entry(101), entry(102)}
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(goodWrist), "a ranked item with the same track outranks N/R")
wear[9] = link(101, 12841)
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(100, 12846)), "N/R loses to a ranked item of the same track at any current ilvl")
assert(not R:IsGearUpgrade(craftedHero), "a higher-ilvl unlisted craft loses to a ranked Hero item")
assert(R:IsGearUpgrade(link(101, 12846)), "the same ranked item can be an upgrade at a higher current ilvl")
wear[9] = craftedHero
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(goodWrist), "ranked Hero gear can beat an unlisted 318 craft at a lower current ilvl")
local ranks = {501, 502, 503, 504, 505, 506, 507, 508, 101, 510, 511, 102}
data.gearSlots[9] = {top3 = {entry(501), entry(502), entry(503)}, rankedItems = ranks,
    bisItems = {[101] = true, [103] = true}}
assert(R:UpgradeRank(data.gearSlots, 9, 101) == 9, "a ranked BIS retains its TOP9 position")
assert(R:UpgradeRank(data.gearSlots, 9, 102) == 12, "the full list recognizes TOP12")
data.gearSlots[13].rankedItems = {130, 131, 501, 502, 503, 504, 505, 506, 132}
assert(R:UpgradeRank(data.gearSlots, 14, 132) == 9, "the shared list takes precedence over an older partner list")
data.gearSlots[13].rankedItems = nil
wear[9] = link(102, 12846)
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(goodWrist), "TOP9 outranks TOP12 on the same upgrade track")
assert(not R:IsGearUpgrade(link(103, 12846)), "off-list BIS follows TOP12")
wear[9] = link(100, 12846)
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(102, 12841)), "TOP12 outranks a same-track N/R item")

wear[2] = link(140, 12854)
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(141, 12838)), "the stronger weighted N/R necklace can beat a higher track")
assert(R:IsGearUpgrade(link(141, 12801)), "an untracked necklace can win on better actual secondary stats")
wear[2] = link(141, 12838)
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(140, 12854)), "a higher track does not rescue a weaker N/R necklace")
assert(not R:IsGearUpgrade(link(140, 12801)), "an untracked N/R necklace is also judged by its stats")
wear[2] = link(141, 12854)
data.gearSlots[2] = {top3 = {entry(140), entry(142)}}
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(140, 12838)), "a listed necklace beats a higher-track N/R necklace")
wear[2] = link(140, 12838)
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(142, 12854)), "the higher-ranked necklace wins across tracks")
wear[2], data.gearSlots[2] = nil, nil
R:InvalidateGearUpgrades()

local previousRing, previousOtherRing = wear[11], wear[12]
data.gearSlots[11] = {top3 = {entry(121), entry(122)}, bisItems = {[123] = true}}
data.gearSlots[12] = {top3 = {entry(122)}}
wear[11], wear[12] = link(120, 12854), nil
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(121, 12838)), "a listed lower-track ring beats an unlisted Myth ring")
assert(R:IsGearUpgrade(link(123, 12838)), "an off-list BIS ring beats an unlisted Myth ring")
wear[11] = link(121, 12848)
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(120, 12854)), "an unlisted Myth ring cannot displace TOP1")
assert(not R:IsGearUpgrade(link(122, 12854)), "TOP2 Myth loses to TOP1 Hero")
assert(R:IsGearUpgrade(link(121, 12849)), "same unique ring improves on a higher track even at lower ilvl")
wear[11], wear[12] = link(121, 12841), link(120, 12854)
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(121, 12846)), "same unique ring at a higher rank cannot use either slot")
assert(R:IsGearUpgrade(link(121, 12849)), "same unique ring can replace its worn copy on a higher track")
wear[11], wear[12] = previousRing, previousOtherRing
R:InvalidateGearUpgrades()

wear[13], wear[14] = link(130, 12848), nil
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(131, 12856)), "TOP2 Myth trinket loses to TOP1 Hero")
assert(R:IsGearUpgrade(link(130, 12849)), "on equal trinket rank, Myth beats Venomforged Hero")
wear[13], wear[14] = link(130, 12855), link(132, 12841)
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(130, 12856)) and not R:IsGearUpgrade(link(130, 12854)),
    "a same-track copy of a unique trinket cannot replace either equipped trinket")
data.gearSlots[13].top3, data.gearSlots[14].top3 = {entry(132)}, {}
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(131, 12856)), "different unlisted trinkets are not compared when ranking exists")
wear[13], wear[14] = link(130, 12848), nil
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(130, 12849)), "same unlisted unique trinket improves on a higher track")
data.gearSlots[13], data.gearSlots[14] = nil, nil
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(131, 12856)), "missing trinket ranking uses verified tracks and ilvl")
data.gearSlots[13] = {top3 = {entry(131)}}
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(131, 12841)), "a ranked trinket outranks N/R from a higher track")

wear[16] = link(160, 12846)
itemSets[130], itemSets[160] = 2070, 2070
R:InvalidateGearUpgrades(true)
assert(not R:IsGearUpgrade(link(131, 12856)), "a trinket change cannot break an active weapon-trinket set")
itemSets[130], itemSets[160] = nil, nil
R:InvalidateGearUpgrades(true)
assert(R:IsGearUpgrade(link(161, 12841)), "ranked weapons can replace an item of the same hand type")
data.gearSlots[16].top3 = {entry(162), entry(160)}
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(link(162, 12854)), "the old one-handed layout must be complete")
wear[17] = link(163, 12846)
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(162, 12854)), "a Myth two-hander beats the completed Hero main-hand and off-hand")
assert(not R:IsGearUpgrade(link(162, 12838)), "a Champion two-hander cannot displace a Hero pair just by ranking")
itemSets[163], itemSets[130] = 2070, 2070
R:InvalidateGearUpgrades(true)
assert(not R:IsGearUpgrade(link(162, 12854)), "weapon switch cannot break an active set by removing the off-hand")
itemSets[163], itemSets[130] = nil, nil
wear[16], wear[17] = link(162, 12846), nil
local bagGear = {link(164, 12854)}
C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and #bagGear or 0 end,
    GetContainerItemLink = function(bag, slot) if bag == 0 then return bagGear[slot] end end,
}
R:InvalidateGearUpgrades(true)
assert(not R:IsGearUpgrade(link(164, 12854)), "standalone one-hander does not displace a complete weapon layout")
bagGear[2] = link(163, 12854)
R:InvalidateUpgradeBags()
assert(R:IsGearUpgrade(link(164, 12854)) and R:IsGearUpgrade(link(163, 12854)),
    "a complete, available pair can beat an equipped two-hander")
bagGear[2] = nil
R:InvalidateUpgradeBags()
assert(not R:IsGearUpgrade(link(164, 12854)), "removing a weapon partner invalidates the previous pair")
bagGear[2] = link(163,12854)
R:InvalidateUpgradeBags()
assert(not R:IsGearUpgrade(link(165, 12854)), "weapon for another specialization cannot trigger a layout switch")
local savedWrist = wear[9]
wear[9], bagGear[1], bagGear[2], bagGear[3] = nil, link(101, 12846), link(104, 12802), link(108, 12854)
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(bagGear[1]) and not R:IsGearUpgrade(bagGear[2]),
    "empty slot only highlights the highest-priority legal bag candidate")
assert(not R:IsGearUpgrade(bagGear[3]), "a hunter's empty wrist ignores higher-track leather gear")
local bestWrist = table.remove(bagGear, 1)
R:InvalidateUpgradeBags()
assert(R:IsGearUpgrade(bagGear[1]), "an empty slot selects a new best item on bag changes")
table.insert(bagGear,1,bestWrist)
R:InvalidateUpgradeBags()
assert(R:IsGearUpgrade(bestWrist) and not R:IsGearUpgrade(bagGear[2]))
local actualLevel = UnitLevel
UnitLevel = function() return 40 end
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(bagGear[1]) and not R:IsGearUpgrade(bagGear[3]), "armor rules also apply when leveling")
UnitLevel = actualLevel
wear[9] = savedWrist
wear[13], wear[16], data.gearSlots = nil, nil, nil
R:InvalidateGearUpgrades(true)

local charge, canConvert = 0, true
local catalystItem = link(306, 12854):gsub(":2:6652:", ":3:6652:13662:", 1)
C_CurrencyInfo = {GetCurrencyInfo = function(id)
    assert(id == 3465)
    return {quantity = charge}
end}
C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end,
    GetContainerItemLink = function(bag, slot) if bag == 0 and slot == 1 then return catalystItem end end,
}
ItemLocation = {CreateFromBagAndSlot = function(_, bag, slot) return {bag, slot} end}
C_Item.IsItemConvertibleAndValidForPlayer = function(location)
    assert(location[1] == 0 and location[2] == 1)
    return canConvert
end
for id = 301, 305 do itemSets[id] = 2064 end
wear[7], wear[1] = link(301, 12846), link(302, 12846)
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(catalystItem), "with 2 pieces and no charge, the replacement would break the bonus")
charge = 1
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(catalystItem), "one charge preserves the 2-piece threshold")
wear[3] = link(303, 12846)
charge = 0
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(catalystItem), "from 3 pieces a direct replacement leaves 2")
wear[5] = link(304, 12846)
R:InvalidateGearUpgrades()
assert(not R:IsGearUpgrade(catalystItem), "with 4 pieces and no charge, the replacement would break the bonus")
charge = 1
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(catalystItem), "one charge preserves the 4-piece threshold")
canConvert = false
R:InvalidateUpgradeBags()
assert(not R:IsGearUpgrade(catalystItem), "charges do not make an ineligible bag item convertible")
charge, canConvert = 0, true
wear[10] = link(305, 12846)
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(catalystItem), "from 5 pieces a direct replacement leaves 4")

wear[7], wear[1] = link(307, 12854), link(302, 12846)
wear[3], wear[5], wear[10] = nil, nil, nil
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(301, 12838)), "one lower-track piece can activate the two-piece set bonus")
wear[3], wear[5] = link(303, 12846), link(304, 12846)
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(link(301, 12838)), "one lower-track piece can activate the four-piece set bonus")
assert(not R:IsGearUpgrade(catalystItem), "an equal item without a charge cannot activate the fourth piece")
charge = 1
R:InvalidateGearUpgrades()
assert(R:IsGearUpgrade(catalystItem), "an eligible equal item can activate the fourth piece with a charge")
wear[1], wear[3], wear[5], wear[7], wear[10] = nil, nil, nil, nil, nil
R:InvalidateGearUpgrades(true)

local queued, tooltipCallback
C_Timer = {NewTimer = function(_, callback) queued = callback; return {} end}
TooltipDataProcessor = {AddTooltipPostCall = function(_, fn) tooltipCallback = fn end}
local primary, text = {}, {}
GameTooltip = {
    IsForbidden = function() return false end,
    GetPrimaryTooltipData = function() return primary end,
    GetOwner = function() return nil end,
    GetItem = function() return "Candidate", newCloak end,
    AddLine = function(_, ...) text[#text + 1] = {...} end,
}
local button = {
    GetBagID = function() return 0 end, GetID = function() return 1 end,
    IsForbidden = function() return false end,
    CreateTexture = function(self, _, _, _, sublevel)
        local arrow = {
            SetAtlas = function(tex, atlas) tex.atlas = atlas end,
            SetVertexColor = function(tex, r, g, b, a) tex.vertexColor = {r, g, b, a} end,
            SetSize = function(tex, width, height) tex.width, tex.height = width, height end,
            SetBlendMode = function(tex, mode) tex.blendMode = mode end,
            ClearAllPoints = function(tex) tex.anchor, tex.fillParent, tex.relative = nil, nil, nil end,
            SetPoint = function(tex, anchor, relative, _, x, y)
                tex.anchor, tex.relative, tex.x, tex.y = anchor, relative, x, y
            end,
            SetShown = function(tex, shown) tex.shown = shown end,
            Hide = function(tex) tex.shown = false end,
        }
        arrow.SetAllPoints = function(tex) tex.fillParent = true end
        if sublevel == 7 then self.texture = arrow end
        return arrow
    end,
}
local function frameLevel(frame) return frame.frameLevel or 10 end
button.GetFrameLevel = frameLevel
local function checkArrowLayer(parent, layer)
    assert(layer ~= parent and layer:GetParent() == parent and layer.texture.shown
        and layer.texture.shadow.shown and layer:GetFrameLevel() > parent:GetFrameLevel(),
        "the visible arrow and shadow must use a dedicated layer above the current text parent")
end
local createFrame = CreateFrame
function CreateFrame(kind, name, parent)
    if not parent then return createFrame(kind, name, parent) end
    assert(kind == "Frame" and not parent.arrowLayer)
    local layer = {CreateTexture = button.CreateTexture, GetParent = function() return parent end,
        GetFrameLevel = frameLevel,
        SetFrameLevel = function(self, value) self.frameLevel = value end,
        SetParent = function(_, target) parent = target end,
        ClearAllPoints = function(self) self.anchor = nil end,
        SetAllPoints = function(self, target) assert(target == parent); self.anchor = target end}
    parent.arrowLayer = layer
    return layer
end
local bagItem = newCloak
C_Container = {GetContainerItemLink = function() return bagItem end}
local nativeUpdate, overlay, bagnonUpdate
ContainerFrameCombinedBags = {
    IsShown = function() return true end,
    UpdateItems = function() end,
    EnumerateValidItems = function() return ipairs({button}) end,
}
function hooksecurefunc(target, method, fn)
    if type(target) == "table" and method == "Update" then
        bagnonUpdate = fn
        return
    end
    assert(method == "UpdateItems")
    nativeUpdate = fn
end
EUI_Bags = {
    RegisterItemOverlayIcon = function(_, fn) overlay = fn end,
    IsVisible = function() return false end,
}

local gearBriefEvents = {}
LibStub = {GetLibrary = function(_, name)
    assert(name == "LibEvent.7000")
    local function register(_, event, callback) gearBriefEvents[event] = callback end
    return {attachTrigger=register, attachEvent=register}
end}
assert(loadfile("BagSlotAdapters.lua"))("QFXGearBrief", ns)
load("UpgradeDisplay")
R:GearUpgradeOnEvent("PLAYER_LOGIN")
queued()
checkArrowLayer(button, button.arrowLayer)
button.frameLevel = 35
nativeUpdate(ContainerFrameCombinedBags)
checkArrowLayer(button, button.arrowLayer)
assert(button.arrowLayer.texture.shown and nativeUpdate and overlay, "visible native bags and the EllesmereUI provider are wired")
assert(button.arrowLayer.texture.width == 20 and button.arrowLayer.texture.height == 22 and button.arrowLayer.texture.blendMode == "BLEND"
    and button.arrowLayer.texture.atlas == "bags-greenarrow", "the bag arrow uses the native green atlas")
assert(button.arrowLayer.texture.shadow.shown and button.arrowLayer.texture.shadow.atlas == "bags-greenarrow"
    and button.arrowLayer.texture.shadow.vertexColor[1] == 0 and button.arrowLayer.texture.shadow.vertexColor[4] == 0.9,
    "a dark silhouette follows the native arrow")
tooltipCallback(GameTooltip, primary)
tooltipCallback(GameTooltip, {})
assert(#text == 2 and text[1][1] == " ", "only the primary tooltip adds the separated upgrade line")
assert(text[2][1] == "|A:bags-greenarrow:18:18|a " .. R.L.gearUpgrade
    and text[2][2] == 1 and text[2][3] == 1 and text[2][4] == 1,
    "tooltip uses the native arrow and white gear upgrade text")
local tooltipGetItem = GameTooltip.GetItem
GameTooltip.GetItem = function() return "Equipped", oldCloak end
tooltipCallback(GameTooltip, primary)
assert(#text == 2, "a non-upgrade tooltip adds no blank line or badge")
GameTooltip.GetItem = tooltipGetItem
bagItem = nil
nativeUpdate(ContainerFrameCombinedBags)
assert(not button.arrowLayer.texture.shown and not button.arrowLayer.texture.shadow.shown,
    "a reused empty bag button loses both layers of its arrow")
local ellesmereButton = {IsForbidden = button.IsForbidden, _textOverlay = {CreateTexture = button.CreateTexture, GetFrameLevel = frameLevel}}
overlay(ellesmereButton, {bag = 0, slot = 1, itemLink = newCloak})
local ellesmereArrow = ellesmereButton._textOverlay.arrowLayer.texture
assert(ellesmereArrow.shown and ellesmereArrow.anchor == "BOTTOMRIGHT",
    "EllesmereUI shows the same decision away from the item level in the top-left corner")

do
    local layer = ellesmereButton._textOverlay.arrowLayer
    checkArrowLayer(ellesmereButton._textOverlay, layer)
    ellesmereButton._textOverlay.frameLevel = 50
    overlay(ellesmereButton, {bag = 0, slot = 1, itemLink = newCloak})
    checkArrowLayer(ellesmereButton._textOverlay, layer)
    ellesmereButton._textOverlay = {GetFrameLevel = frameLevel, frameLevel = 88}
    overlay(ellesmereButton, {bag = 0, slot = 1, itemLink = newCloak})
    checkArrowLayer(ellesmereButton._textOverlay, layer)
    assert(layer.anchor == ellesmereButton._textOverlay)
end
local getLink=C_Container.GetContainerItemLink
button.containerFrame=ContainerFrameCombinedBags
local reads=0
C_Container.GetContainerItemLink=function() reads=reads+1 end
ns.RecordBagLink(button,newCloak)
nativeUpdate(ContainerFrameCombinedBags)
assert(reads==0 and button.arrowLayer.texture.shown,"reuse the link supplied to UpdateItems")
ns.RecordBagLink(button,nil)
nativeUpdate(ContainerFrameCombinedBags)
assert(reads==0 and not button.arrowLayer.texture.shown,"empty slot snapshots clear arrows without a lookup")
nativeUpdate(ContainerFrameCombinedBags)
assert(reads==1,"a snapshot can never outlive its update")
C_Container.GetContainerItemLink=function() error("stale bag index") end
nativeUpdate(ContainerFrameCombinedBags)
assert(not button.arrowLayer.texture.shown)
C_Container.GetContainerItemLink=getLink
overlay(ellesmereButton,nil)
assert(not ellesmereArrow.shown,"recycled provider slots clear their arrows")
local widgetUpdate, widgetInit, baganatorFilter, lastBaganatorRefresh
local widgetCount, filterCount = 0, 0
local filterActive, widgetActive = false, true
local providerID = "QFXGearBrief"
Baganator = {
    Constants = {RefreshReason = {ItemWidgets = "widgets", Searches = "searches"}},
    API = {
        RegisterUpgradePlugin = function(_, id, filter)
            assert(id == providerID)
            baganatorFilter = filter
            filterCount = filterCount + 1
        end,
        RegisterCornerWidget = function(_, id, update, init, position)
            assert(id == providerID and position.corner == "bottom_right" and position.priority == 2)
            widgetUpdate, widgetInit = update, init
            widgetCount = widgetCount + 1
        end,
        IsUpgradePluginActive = function(id) return id == providerID and filterActive end,
        IsCornerWidgetActive = function(id) return id == providerID and widgetActive end,
        RequestItemButtonsRefresh = function(reasons) lastBaganatorRefresh = table.concat(reasons, ",") end,
    },
}
CreateFrame = function(kind, _, parent)
    assert(kind == "Frame" and parent)
    local frame = {
        CreateTexture = parent.CreateTexture or button.CreateTexture,
        CreateFontString = parent.CreateFontString,
        SetSize = function(frame, width, height) frame.width, frame.height = width, height end,
        GetParent = function() return parent end,
        SetAllPoints = function(frame, target) frame.fillParent = target end,
        GetFrameLevel = function(frame) return frame.frameLevel or 10 end,
        SetFrameLevel = function(frame, level) frame.frameLevel = level end,
        Show = function(frame) frame.shown = true end,
        Hide = function(frame) frame.shown = false end,
    }
    frame.parent = parent
    if not parent.arrowLayer then parent.arrowLayer = frame end
    return frame
end
R:GearUpgradeOnEvent("ADDON_LOADED", "Baganator")
queued()
assert(widgetCount == 1 and filterCount == 1 and lastBaganatorRefresh == "widgets",
    "Baganator registers the corner and refreshes it independently of its selected upgrade filter")
local corner = widgetInit(button)
local baganatorItem = {itemLink = newCloak, itemLocation = {bagID = 0, slotIndex = 1}}
assert(corner.arrowLayer.texture.atlas == "bags-greenarrow" and corner.upgradeArrow == corner.arrowLayer.texture
    and corner.arrowLayer.texture.fillParent and corner.arrowLayer.texture.shadow
    and corner.arrowLayer.fillParent == corner and corner.overlay.fillParent == button
    and corner.arrowLayer:GetParent() == corner.overlay
    and corner.arrowLayer:GetFrameLevel() > corner.overlay:GetFrameLevel(),
    "mandatory layering rule: the upgrade arrow stays above all QFX icon text in a higher frame layer")
assert(widgetUpdate(corner, baganatorItem) and baganatorFilter(newCloak),
    "the Baganator icon and filter use the same upgrade rule")
corner.overlay:SetFrameLevel(70)
assert(widgetUpdate(corner, baganatorItem))
checkArrowLayer(corner.overlay, corner.arrowLayer)
assert(not widgetUpdate(corner, {itemLink = newCloak})
    and not widgetUpdate(corner, {itemLink = newCloak, itemLocation = {bagID = 12, slotIndex = 1}})
    and not widgetUpdate(corner, {itemLink = oldCloak, itemLocation = {bagID = 0, slotIndex = 1}}),
    "cached, bank and non-upgrade items have no corner arrow")
filterActive = true
R:GearUpgradeOnEvent("PLAYER_EQUIPMENT_CHANGED")
queued()
assert(lastBaganatorRefresh == "widgets,searches" and widgetCount == 1 and filterCount == 1,
    "gear changes refresh both Baganator surfaces without duplicate registration")
lastBaganatorRefresh = nil
gearBriefEvents.ITEMLEVEL_DISPLAY_CHANGED(nil, "SlotTextFontSizeBank")
assert(not lastBaganatorRefresh, "bank styles do not touch bag widgets or searches")
gearBriefEvents.ITEMLEVEL_DISPLAY_CHANGED(nil, "SlotTextFontSizeBag")
assert(lastBaganatorRefresh == "widgets",
    "bag text settings refresh only the Baganator item widgets")
corner:Show()
combat = true
R:GearUpgradeOnEvent("PLAYER_REGEN_DISABLED")
assert(not ellesmereArrow.shown and not ellesmereArrow.shadow.shown and not R:IsGearUpgrade(goodWrist), "combat hides stale marks and pauses decisions")
assert(not corner.shown and not widgetUpdate(corner, baganatorItem),
    "Baganator hides stale widgets and pauses their evaluation in combat")
QFXGearBriefDB = {UpgradeArrowSize = 27}
gearBriefEvents.UPGRADE_ARROW_STYLE_CHANGED()
assert(ellesmereArrow.height == 22)
combat = false
widgetActive = false
R:GearUpgradeOnEvent("PLAYER_REGEN_ENABLED")
assert(ellesmereArrow.height == 27)
QFXGearBriefDB = nil
gearBriefEvents.UPGRADE_ARROW_STYLE_CHANGED()
queued()
assert(lastBaganatorRefresh == "searches", "the Baganator filter still refreshes with the corner disabled")

R:InvalidateGearUpgrades(true)
queued()
assert(R:IsGearUpgrade(goodWrist), "same-track gear loads its weighted ratings on demand")
requiredLevels[101] = 1000
gearBriefEvents.ITEM_CHANGED(nil, goodWrist, goodWrist)
queued()
assert(not R:IsGearUpgrade(goodWrist), "changed metadata must invalidate even an identical link")
requiredLevels[101] = nil
gearBriefEvents.ITEM_CHANGED(nil, goodWrist, goodWrist)
queued()
assert(R:IsGearUpgrade(goodWrist), "a changed item can be read again with the same link")
local beforeBagScans = tooltipScans
R:GearUpgradeOnEvent("BAG_UPDATE_DELAYED")
queued()
assert(R:IsGearUpgrade(goodWrist) and tooltipScans == beforeBagScans,
    "a bag update refreshes the verdict but reuses the same link's ratings")

assert(loadfile("tests/bag_benchmark.lua"))(R,link,ns)
queued()
local readItemInfo = C_Item.GetItemInfo
local loaded, requests = false, 0
C_Item.GetItemInfo = function(value)
    if decode(value) == 101 and not loaded then return end
    return readItemInfo(value)
end
C_Item.RequestLoadItemDataByID = function(id)
    assert(id == 101)
    requests = requests + 1
end
R:InvalidateGearUpgrades(true)
queued()
assert(not R:IsGearUpgrade(goodWrist) and not R:IsGearUpgrade(goodWrist) and requests == 1,
    "pending metadata is requested only once")
loaded = true
onEvent(nil, "ITEM_DATA_LOAD_RESULT", 101, true)
queued()
assert(R:IsGearUpgrade(goodWrist), "loaded metadata triggers a fresh calculation")

-- Load the real icon cache and verify sharing in both directions.
local noop=function() end
local gearLevelEvents = {}
LibStub={GetLibrary=function() return {attachEvent=noop,attachTrigger=function(_, event, callback)
    gearLevelEvents[event] = gearLevelEvents[event] or {}
    gearLevelEvents[event][#gearLevelEvents[event] + 1] = callback
end} end}
ns.Readable=function(v) return v end
PaperDollFrame={HookScript=noop}
QFXGearBriefDB={EnableItemLevel=true,EnableItemLevelBag=true,EnableSlotText=true,EnableSlotTextBag=true}
local label={SetPoint=noop,ClearAllPoints=noop,SetText=noop,SetTextColor=noop,SetFont=noop,Show=noop,Hide=noop}
local icon={IsShown=function() return true end,CreateFontString=function() return label end}
assert(loadfile("GearIcons.lua"))("QFXGearBrief",ns)
assert(loadfile("GearIconLayout.lua"))("QFXGearBrief",ns)
assert(loadfile("GearLevels.lua"))("QFXGearBrief",ns)
local instant, detailed=C_Item.GetItemInfoInstant,C_Item.GetDetailedItemLevelInfo
local counts={}
local function counted(fn)
    return function(value)
        counts[value]=(counts[value] or 0)+1
        return fn(value)
    end
end
C_Item.GetItemInfoInstant=counted(instant)
C_Item.GetDetailedItemLevelInfo=counted(detailed)
R:InvalidateGearUpgrades(true)
ns.PaintGearLevel(icon,"Bag",goodWrist)
assert(R:IsGearUpgrade(goodWrist) and counts[goodWrist]==2,"upgrade verdict reuses icon facts")
local reverse=link(102,12841)
assert(not R:IsGearUpgrade(reverse))
local before=counts[reverse]
ns.PaintGearLevel(icon,"Bag",reverse)
assert(counts[reverse]==before,"icon reuses upgrade facts")

-- Real GearLevels painting through the Baganator corner widget frame.
INVTYPE_CLOAK = "Cloak"
local function newFontString()
    local fs = {shown = false, text = ""}
    function fs:SetPoint(...) self.point = {...} end
    function fs:ClearAllPoints() self.point = nil end
    function fs:SetFont(...) self.font = {...} end
    function fs:SetWordWrap(value) self.wordWrap = value end
    function fs:SetJustifyH(value) self.justifyH = value end
    function fs:SetWidth(width) self.width = width end
    function fs:SetText(value) self.text = value end
    function fs:SetTextColor(...) self.color = {...} end
    function fs:Show() self.shown = true end
    function fs:Hide() self.shown = false end
    function fs:IsShown() return self.shown end
    return fs
end
local baganatorButton = {
    IsForbidden = function() return false end,
    IsShown = function() return true end,
    CreateTexture = button.CreateTexture,
    CreateFontString = function(self)
        self.fontStrings = self.fontStrings or {}
        local fs = newFontString()
        self.fontStrings[#self.fontStrings + 1] = fs
        return fs
    end,
}
local textCorner = widgetInit(baganatorButton)
local oldBagItem = {itemLink = oldCloak, itemLocation = {bagID = 0, slotIndex = 1}}
assert(widgetUpdate(textCorner, oldBagItem),
    "a non-upgrade Baganator backpack item shows QFX text instead of returning false")
local function visibleTexts()
    local result = {}
    for _, fs in ipairs(textCorner.overlay.fontStrings or {}) do
        if fs.shown then result[#result + 1] = tostring(fs.text) end
    end
    return table.concat(result, "|")
end
local oldText = visibleTexts()
assert(oldText:find("298", 1, true) and oldText:find("Cloak", 1, true),
    "the Baganator widget paints the item level and equipment slot text into the shared overlay")
assert(textCorner.upgradeArrow.shown == false and textCorner.upgradeArrow.shadow.shown == false,
    "text visibility never leaves the upgrade arrow visible on a non-upgrade item")
local upgradeBagItem = {itemLink = newCloak, itemLocation = {bagID = 0, slotIndex = 1}}
assert(widgetUpdate(textCorner, upgradeBagItem) and visibleTexts():find("334", 1, true)
    and textCorner.upgradeArrow.shown == true,
    "a Baganator upgrade item shows both its painted text and green arrow")
assert(not widgetUpdate(textCorner, {itemLink = oldCloak, itemLocation = {bagID = 12, slotIndex = 1}})
    and not textCorner.upgradeArrow.shown,
    "non-player containers clear both text and arrow from the recycled corner widget")
assert(widgetUpdate(textCorner, oldBagItem),
    "reusing the same button restores the QFX text when it returns to a player bag")
QFXGearBriefDB.EnableItemLevelBag = false
QFXGearBriefDB.EnableSlotTextBag = false
for _, callback in ipairs(gearLevelEvents.ITEMLEVEL_DISPLAY_CHANGED) do callback(nil, "EnableItemLevelBag") end
assert(not widgetUpdate(textCorner, oldBagItem) and textCorner.upgradeArrow.shown == false,
    "the Baganator widget respects the bag item-level and slot-text switches")
QFXGearBriefDB.EnableItemLevelBag = true
QFXGearBriefDB.EnableSlotTextBag = true
for _, callback in ipairs(gearLevelEvents.ITEMLEVEL_DISPLAY_CHANGED) do callback(nil, "EnableItemLevelBag") end
assert(widgetUpdate(textCorner, oldBagItem) and visibleTexts():find("298", 1, true),
    "the corner widget refreshes after the bag text switches are enabled again")

-- Bagnon: native SetItemButtonQuality reaches custom BagBrother buttons, so
-- route player bags into GearLevels and hook its ContainerItem.Update for arrows.
local bagnonBag = 0
local bagnonClass = {Update = function() end}
Bagnon = {ContainerItem = bagnonClass}
local bagnonButton = setmetatable({
    GetFrameLevel = frameLevel,
    IsForbidden = function() return false end,
    IsShown = function() return true end,
    GetBag = function() return bagnonBag end,
    GetID = function() return 1 end,
    CreateTexture = button.CreateTexture,
    CreateFontString = function(self)
        self.fontStrings = self.fontStrings or {}
        local fs = newFontString()
        self.fontStrings[#self.fontStrings + 1] = fs
        return fs
    end,
    info = {hyperlink = oldCloak},
}, bagnonClass)
queued()
assert(bagnonUpdate, "the Bagnon ContainerItem.Update post-hook is installed once loaded")
QFXGearBriefDB.EnableItemLevelOther = false
QFXGearBriefDB.EnableSlotTextOther = false
assert(ns.RouteGearButton(bagnonButton, oldCloak, 4),
    "Bagnon player bag buttons route to the dedicated Bag category before the legacy Other path")
local function visibleBagnonTexts()
    local result = {}
    for _, fs in ipairs(bagnonButton.fontStrings or {}) do
        if fs.shown then result[#result + 1] = tostring(fs.text) end
    end
    return table.concat(result, "|")
end
local bagnonText = visibleBagnonTexts()
assert(bagnonText:find("298", 1, true) and bagnonText:find("Cloak", 1, true),
    "Bagnon backpack text is painted from the Bag settings even with Other disabled")
bagnonBag = 12
assert(not ns.RouteGearButton(bagnonButton, oldCloak, 4),
    "Bagnon non-player containers keep their existing fallback instead of being mislabelled as a backpack")
bagnonBag = 0
bagnonButton.info.hyperlink = newCloak
bagnonUpdate(bagnonButton)
checkArrowLayer(bagnonButton, bagnonButton.arrowLayer)
bagnonButton.frameLevel = 95
bagnonUpdate(bagnonButton)
checkArrowLayer(bagnonButton, bagnonButton.arrowLayer)
assert(bagnonButton.arrowLayer and bagnonButton.arrowLayer.texture.atlas == "bags-greenarrow"
    and bagnonButton.arrowLayer.texture.shown,
    "an upgrade Bagnon item shows the green QFX arrow using the shared native atlas")
bagnonButton.info.hyperlink = oldCloak
bagnonUpdate(bagnonButton)
assert(bagnonButton.arrowLayer.texture.shown == false,
    "a non-upgrade Bagnon item hides the QFX arrow")
bagnonButton.info.hyperlink = oldCloak
R:InvalidateGearUpgrades()
queued()
assert(not bagnonButton.arrowLayer.texture.shown,
    "equipment context refresh hides a stale Bagnon arrow without another Bagnon update")
bagnonButton.info.hyperlink = newCloak
R:InvalidateGearUpgrades()
queued()
assert(bagnonButton.arrowLayer.texture.shown,
    "equipment context refresh shows the Bagnon arrow on an existing button")
combat = true
R:GearUpgradeOnEvent("PLAYER_REGEN_DISABLED")
assert(not bagnonButton.arrowLayer.texture.shown,
    "combat hides the Bagnon arrow together with the shared arrow pool")
combat = false
R:InvalidateGearUpgrades()
queued()
assert(bagnonButton.arrowLayer.texture.shown,
    "leaving combat restores the Bagnon arrow through the deferred display refresh")
-- Local NDui cargBags and ElvUI Bags contracts, including already-populated slots.
do
    local originalHook = hooksecurefunc
    local callbacks = {}
    local class = {OnUpdateButton = noop}
    local function slotButton()
        return {GetFrameLevel=frameLevel, IsForbidden=button.IsForbidden, IsShown=bagnonButton.IsShown,
            CreateTexture=button.CreateTexture, CreateFontString=bagnonButton.CreateFontString}
    end
    local nd, elv = slotButton(), slotButton()
    nd.bagId, nd.slotId = 0, 2
    NDui_Backpack = {buttons={nd}, GetClass=function(_, name)
        assert(name=="ItemButton")
        return class
    end}
    ElvUI_ContainerFrame = {Bags={[0]={elv, numSlots=1}}}
    elv.bagFrame, elv.BagID, elv.SlotID, elv.itemLink = ElvUI_ContainerFrame, 0, 1, newCloak
    local module = {BagFrame=ElvUI_ContainerFrame, UpdateSlot=noop}
    ElvUI = {{GetModule=function(_, name, silent) assert(name=="Bags" and silent); return module end}}
    hooksecurefunc = function(owner, name, fn)
        if owner ~= class and owner ~= module then return originalHook(owner, name, fn) end
        assert(not callbacks[name], "duplicate host hook")
        callbacks[name] = fn
    end
    local originalRead = C_Container.GetContainerItemLink
    local ndLink = newCloak
    C_Container.GetContainerItemLink = function(bag, slot)
        if bag==0 and slot==2 then return ndLink end
        return originalRead(bag, slot)
    end
    R:GearUpgradeOnEvent("ADDON_LOADED", "NDui")
    R:GearUpgradeOnEvent("ADDON_LOADED", "ElvUI")
    queued()
    assert(callbacks.OnUpdateButton and callbacks.UpdateSlot)
    assert(ns.RouteGearButton(elv,newCloak,4), "claim ElvUI before the generic Other path")
    local function verify(b)
        checkArrowLayer(b, b.arrowLayer)
        local texts={}
        for _, fs in ipairs(b.fontStrings or {}) do
            if fs.shown then texts[tostring(fs.text)] = true end
        end
        assert(texts["334"] and texts.Cloak, "both QFX labels must use the Bag category")
    end
    verify(nd)
    verify(elv)
    do
        local db = QFXGearBriefDB
        local refresh = gearBriefEvents.UPGRADE_ARROW_STYLE_CHANGED
        db.UpgradeArrowPoint, db.UpgradeArrowSize, db.UpgradeArrowLevel = "TOPRIGHT", 32, 5
        refresh()
        for _, layer in ipairs({nd.arrowLayer, elv.arrowLayer, corner.arrowLayer, button.arrowLayer}) do
            local icon = layer.texture
            assert(icon.anchor == "TOPRIGHT" and icon.x == -1 and icon.y == -1)
            assert(icon.width == 29 and icon.height == 32 and icon.shadow.height == 34)
            assert(layer:GetFrameLevel() == layer:GetParent():GetFrameLevel() + 5)
        end
        assert(corner.upgradeArrow.relative == corner.overlay and not corner.upgradeArrow.fillParent)
        assert(ellesmereArrow.anchor == "TOPRIGHT")
        verify(nd)
        verify(elv)
        db.UpgradeArrowPoint, db.UpgradeArrowSize, db.UpgradeArrowLevel = "invalid", -3, 0
        refresh()
        assert(nd.arrowLayer.texture.height == 12 and nd.arrowLayer.texture.anchor == "TOPLEFT")
        assert(ellesmereArrow.anchor == "BOTTOMRIGHT" and corner.upgradeArrow.fillParent)
        assert(corner.arrowLayer:GetFrameLevel() == corner.overlay:GetFrameLevel() + 1)
        db.UpgradeArrowPoint, db.UpgradeArrowSize, db.UpgradeArrowLevel = nil, nil, nil
        refresh()
        assert(corner.width == 20 and corner.height == 22)
        assert(corner.arrowLayer:GetFrameLevel() > corner.overlay:GetFrameLevel())
    end
    NDui_Backpack.buttonClass = class
    local function repaint(b, link)
        if b == nd then
            ndLink = link
            callbacks.OnUpdateButton(nd, {link=link})
        else
            elv.itemLink = link
            callbacks.UpdateSlot(module, elv.bagFrame, 0, 1)
        end
    end
    QFXGearBriefDB.UpgradeArrowLevel = 4
    gearBriefEvents.UPGRADE_ARROW_STYLE_CHANGED()
    for _, b in ipairs({nd, elv}) do
        local layer = b.arrowLayer
        b.frameLevel=142
        repaint(b, newCloak)
        verify(b)
        repaint(b, oldCloak)
        assert(not layer.texture.shown and not layer.texture.shadow.shown and ns.HasGearLevelText(b))
        repaint(b, nil)
        assert(not layer.texture.shown and not ns.HasGearLevelText(b))
        repaint(b, newCloak)
        assert(layer==b.arrowLayer and layer:GetFrameLevel()==146)
        verify(b)
    end
    QFXGearBriefDB.UpgradeArrowLevel = nil
    gearBriefEvents.UPGRADE_ARROW_STYLE_CHANGED()
    for _, enabled in ipairs({false,true}) do
        QFXGearBriefDB.EnableItemLevelBag = enabled
        QFXGearBriefDB.EnableSlotTextBag = enabled
        for _, callback in ipairs(gearLevelEvents.ITEMLEVEL_DISPLAY_CHANGED) do callback(nil, "EnableItemLevelBag") end
        for _, b in ipairs({nd,elv}) do
            assert(ns.HasGearLevelText(b)==enabled, "both adapters follow Bag settings without a host update")
            checkArrowLayer(b, b.arrowLayer)
        end
    end
    nd.bagId=12
    repaint(nd, newCloak)
    assert(not nd.arrowLayer.texture.shown and not ns.HasGearLevelText(nd))
    nd.bagId=0
    local bank = slotButton()
    bank.itemLink=newCloak
    callbacks.UpdateSlot(module,{Bags={[0]={bank}}},0,1)
    assert(not bank.arrowLayer and not bank.fontStrings, "bank is not a player backpack")
    combat=true
    R:GearUpgradeOnEvent("PLAYER_REGEN_DISABLED")
    repaint(nd,newCloak)
    repaint(elv,newCloak)
    assert(not nd.arrowLayer.texture.shown and not elv.arrowLayer.texture.shown)
    combat=false
    R:GearUpgradeOnEvent("PLAYER_REGEN_ENABLED")
    queued()
    verify(nd)
    verify(elv)
    hooksecurefunc, C_Container.GetContainerItemLink = originalHook, originalRead
end
print("PASS NDui and ElvUI: startup, hooks, bag text, arrow layer, recycling and combat")
print("PASS upgrade display: item links, two-ring replacement, track, ranking, median weights, Catalyst and bag/tooltip integration")
