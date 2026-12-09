local _, ns = ...

-- Midnight Season 2, extracted from Raidbots' pinned 12.1.7.71263 bonuses.json
-- and enchantments.json. Track entries are ordered from first to last rank.
ns.upgradeTracks = {
    {ids = {12817, 12818, 12819, 12820, 12821, 12822}, levels = {266, 269, 272, 276, 279, 282}}, -- Adventurer
    {ids = {12825, 12826, 12827, 12828, 12829, 12830}, levels = {279, 282, 285, 289, 292, 295}}, -- Veteran
    {ids = {12833, 12834, 12835, 12836, 12837, 12838}, levels = {292, 295, 298, 302, 305, 308}}, -- Champion
    {ids = {12841, 12842, 12843, 12844, 12845, 12846, 12847, 12848},
        levels = {305, 308, 311, 315, 318, 321, 324, 328}, baseRanks = 6}, -- Hero
    {ids = {12849, 12850, 12851, 12852, 12853, 12854, 12855, 12856},
        levels = {318, 321, 324, 328, 331, 334, 337, 341}, baseRanks = 6}, -- Myth
}

-- Fixed equipped effects supported by the four-rating comparison.
ns.upgradeEnchants = {
    [7934] = {},
    [7935] = {},
    [7938] = {},
    [7939] = {},
    [7956] = {},
    [7957] = {},
    [7958] = {},
    [7959] = {},
    [7962] = {},
    [7963] = {},
    [7964] = {mastery = 22},
    [7965] = {mastery = 24},
    [7968] = {mastery = 27},
    [7969] = {mastery = 29},
    [7970] = {},
    [7971] = {},
    [7972] = {},
    [7973] = {},
    [7984] = {},
    [7985] = {},
    [7986] = {},
    [7987] = {},
    [7988] = {},
    [7989] = {},
    [7992] = {},
    [7993] = {},
    [7994] = {crit = 22},
    [7995] = {crit = 24},
    [7996] = {crit = 27},
    [7997] = {crit = 29},
    [7998] = {},
    [7999] = {},
    [8000] = {},
    [8001] = {},
    [8014] = {},
    [8015] = {},
    [8018] = {},
    [8019] = {},
    [8020] = {haste = 22},
    [8021] = {haste = 24},
    [8022] = {versatility = 22},
    [8023] = {versatility = 24},
    [8024] = {haste = 27},
    [8025] = {haste = 29},
    [8026] = {versatility = 27},
    [8027] = {versatility = 29},
    [8028] = {},
    [8029] = {},
    [8030] = {},
    [8031] = {},
    [8158] = {},
    [8159] = {},
    [8160] = {},
    [8161] = {},
    [8162] = {},
    [8163] = {},
}

ns.upgradeGems = {
    [240855] = {haste = 12},
    [240856] = {haste = 13},
    [240857] = {crit = 4, haste = 11},
    [240858] = {crit = 5, haste = 12},
    [240859] = {haste = 11, mastery = 4},
    [240860] = {haste = 12, mastery = 5},
    [240861] = {haste = 11, versatility = 4},
    [240862] = {haste = 12, versatility = 5},
    [240863] = {mastery = 12},
    [240864] = {mastery = 13},
    [240865] = {crit = 4, mastery = 11},
    [240866] = {crit = 5, mastery = 12},
    [240867] = {haste = 4, mastery = 11},
    [240868] = {haste = 5, mastery = 12},
    [240869] = {mastery = 11, versatility = 4},
    [240870] = {mastery = 12, versatility = 5},
    [240871] = {crit = 12},
    [240872] = {crit = 13},
    [240873] = {crit = 11, haste = 4},
    [240874] = {crit = 12, haste = 5},
    [240875] = {crit = 11, mastery = 4},
    [240876] = {crit = 12, mastery = 5},
    [240877] = {crit = 11, versatility = 4},
    [240878] = {crit = 12, versatility = 5},
    [240879] = {versatility = 12},
    [240880] = {versatility = 13},
    [240881] = {crit = 4, versatility = 11},
    [240882] = {crit = 5, versatility = 12},
    [240883] = {haste = 4, versatility = 11},
    [240884] = {haste = 5, versatility = 12},
    [240885] = {mastery = 4, versatility = 11},
    [240886] = {mastery = 5, versatility = 12},
    [240887] = {haste = 15},
    [240888] = {haste = 17},
    [240889] = {crit = 6, haste = 14},
    [240890] = {crit = 7, haste = 16},
    [240891] = {haste = 14, mastery = 6},
    [240892] = {haste = 16, mastery = 7},
    [240893] = {haste = 14, versatility = 6},
    [240894] = {haste = 16, versatility = 7},
    [240895] = {mastery = 15},
    [240896] = {mastery = 17},
    [240897] = {crit = 6, mastery = 14},
    [240898] = {crit = 7, mastery = 16},
    [240899] = {haste = 6, mastery = 14},
    [240900] = {haste = 7, mastery = 16},
    [240901] = {mastery = 14, versatility = 6},
    [240902] = {mastery = 16, versatility = 7},
    [240903] = {crit = 15},
    [240904] = {crit = 17},
    [240905] = {crit = 14, haste = 6},
    [240906] = {crit = 16, haste = 7},
    [240907] = {crit = 14, mastery = 6},
    [240908] = {crit = 16, mastery = 7},
    [240909] = {crit = 14, versatility = 6},
    [240910] = {crit = 16, versatility = 7},
    [240911] = {versatility = 15},
    [240912] = {versatility = 17},
    [240913] = {crit = 6, versatility = 14},
    [240914] = {crit = 7, versatility = 16},
    [240915] = {haste = 6, versatility = 14},
    [240916] = {haste = 7, versatility = 16},
    [240917] = {mastery = 6, versatility = 14},
    [240918] = {mastery = 7, versatility = 16},
}

-- Set bonus thresholds from the matching 12.1.7.71319 item-sets.json.
ns.upgradeSetThresholds = {}
for _, setID in ipairs({1458, 1957, 1958, 1966, 1967, 1970, 1971, 2070}) do
    ns.upgradeSetThresholds[setID] = {2}
end
for _, setID in ipairs({1974, 1975, 1976, 1977, 1978, 1979, 1980, 1981, 1982, 1983, 1984, 1985, 1986, 1987, 1988, 1989, 1990, 2050, 2051, 2052, 2053, 2055, 2056, 2057, 2058, 2059, 2060, 2061, 2062, 2063, 2064, 2065, 2066, 2067}) do
    ns.upgradeSetThresholds[setID] = {2, 4}
end

-- Season 2 Catalyst input bonus and its class-set outputs, verified against
-- the 12.1.7.71319 item-conversions.json catalogue.
ns.upgradeCatalyst = {
    bonusID = 13662, currencyID = 3465,
    slots = {[1] = true, [3] = true, [5] = true, [7] = true, [10] = true},
    sets = {
        [2055] = true, [2056] = true, [2057] = true, [2058] = true, [2059] = true,
        [2060] = true, [2061] = true, [2062] = true, [2063] = true, [2064] = true,
        [2065] = true, [2066] = true, [2067] = true,
    },
}
