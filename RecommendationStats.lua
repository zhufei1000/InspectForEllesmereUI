local _, ns = ...
local R = ns.Recommendations

R.statKeys = {"crit", "haste", "mastery", "versatility"}
R.customStatTargetColor = {0.38, 0.87, 1}

local statKey = {}
for _, key in ipairs(R.statKeys) do statKey[key] = true end

local function GetCharacterDB(create)
    -- Migration runs on load and before the first table creation; avoid scanning
    -- both legacy saves again on every stat-target read or write.
    local db = QFXGearBriefCharacterDB
    if type(db) ~= "table" and ns.MigrateLegacyDatabases then
        ns.MigrateLegacyDatabases()
        db = QFXGearBriefCharacterDB
    end
    if type(db) == "table" then return db end
    if create then
        db = {}
        QFXGearBriefCharacterDB = db
        return db
    end
end

local function GetStatTargets(specID, mode, create)
    if type(specID) ~= "number" or (mode ~= "mythic_plus" and mode ~= "raid") then return end
    local db = GetCharacterDB(create)
    if not db then return end
    if type(db.statTargets) ~= "table" then
        if not create then return end
        db.statTargets = {}
    end
    local specTargets = db.statTargets[specID]
    if type(specTargets) ~= "table" then
        if not create then return end
        specTargets = {}
        db.statTargets[specID] = specTargets
    end
    if type(specTargets[mode]) ~= "table" then
        if not create then return end
        specTargets[mode] = {}
    end
    return specTargets[mode]
end

function R:GetStatTarget(specID, mode, key)
    local targets = GetStatTargets(specID, mode)
    local value = targets and targets[key]
    if type(value) == "number" and value > 0 and value <= 9999 and value % 1 == 0 then return value end
end

function R:SetStatTarget(specID, mode, key, text)
    if not statKey[key] or not self.C.Safe(text) or type(text) ~= "string" then return end
    if text ~= "" and (#text > 4 or not text:match("^%d+$")) then return end
    local value = tonumber(text)
    if value == 0 then value = nil end
    local targets = GetStatTargets(specID, mode, value ~= nil)
    if targets and targets[key] ~= value then
        targets[key] = value
    end
end

function R:GetRankedStats(data)
    local order, seen = {}, {}
    for _, key in ipairs(data and data.statOrder or {}) do
        if statKey[key] and not seen[key] then
            order[#order + 1] = key
            seen[key] = true
        end
    end
    return order
end

function R:StatPrioritiesTied(specID, mode, first, second)
    if not statKey[first] or not statKey[second] then return false end
    local targets = GetStatTargets(specID, mode)
    return targets and type(targets.ties) == "table" and targets.ties[first .. ":" .. second] == true
end

function R:ToggleStatPriorityTie(specID, mode, first, second)
    if not statKey[first] or not statKey[second] then return end
    local targets = GetStatTargets(specID, mode, true)
    if not targets then return end
    if type(targets.ties) ~= "table" then targets.ties = {} end
    local key = first .. ":" .. second
    targets.ties[key] = not targets.ties[key] or nil
end

function R:GetUpgradeTolerance()
    local db = GetCharacterDB()
    local value = db and self.C.Number(db.upgradeTolerance)
    if value and value >= 0 and value <= 100 then return value end
    return 1
end

function R:SetUpgradeTolerance(value)
    value = self.C.Number(value)
    if not value or value < 0 or value > 100 then return false end
    GetCharacterDB(true).upgradeTolerance = value
    if self.InvalidateGearUpgrades then self:InvalidateGearUpgrades() end
    return true
end

function R:SetRecommendationMode(mode)
    if mode ~= "mythic_plus" and mode ~= "raid" then return end
    self.mode = mode
    GetCharacterDB(true).recommendationMode = mode
    if self.InvalidateGearUpgrades then self:InvalidateGearUpgrades() end
end

function R:RestoreRecommendationMode()
    local db = GetCharacterDB()
    if db and (db.recommendationMode == "mythic_plus" or db.recommendationMode == "raid") then
        self.mode = db.recommendationMode
    end
end

function R:StatDisplay(key, data, current, customTarget)
    local label = self.L[key] or tostring(key)
    local range = data and data.statRanges and data.statRanges[key]
    local median = range and range.median
    local target = customTarget or median
    if not target then
        return label .. "  —", nil, current, nil
    end
    local text = label .. "  " .. string.format("%.0f", target)
    local diff
    if current then
        diff = current - target
        text = text .. string.format("  (%+d)", diff)
    end
    return text, median, current, diff, target
end

function R:StatTooltip(row)
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
    GameTooltip:AddLine(self.L[row.key] or tostring(row.key))
    if row.median then
        GameTooltip:AddDoubleLine(self.L.median, string.format("%.0f", row.median), 1,1,1, 1,1,1)
    end
    if row.customTarget then
        GameTooltip:AddDoubleLine(self.L.customStatTarget, tostring(row.customTarget), 1,1,1, unpack(self.customStatTargetColor))
    end
    if row.current and row.target then
        GameTooltip:AddDoubleLine(self.L.yourRating, string.format("%.0f", row.current), 1,1,1, 1,1,1)
        GameTooltip:AddDoubleLine(self.L.difference, string.format("%+d", row.current - row.target), 1,1,1, 1,1,1)
    elseif not row.target then
        GameTooltip:AddLine(self.L.unavailable, 0.7,0.7,0.7)
    end
    if row.completion then
        GameTooltip:AddDoubleLine(self.L.statCompletion, string.format("%.1f%%", row.completion * 100), 1,1,1, 1,1,1)
    end
    GameTooltip:Show()
end
