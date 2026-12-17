-- Player tooltips, adapted from TinyInspect-Remake InspectMouse (M, MIT).
local _, ns = ...
local events = LibStub:GetLibrary("LibEvent.7000")
local items = LibStub:GetLibrary("LibItemInfo.7000")
local read = ns.Readable
local nextRequest, scheduled, installed = 0, false, false
local prefix = STAT_AVERAGE_ITEM_LEVEL .. ": "

-- Comparisons can be unavailable even for a readable tooltip unit token.
local function unitResult(fn, unit, ...)
    local ok, value = pcall(fn, unit, ...)
    if ok then return read(value) end
    return nil
end

local function current()
    if not QFXGearBriefDB or not QFXGearBriefDB.EnableItemLevel or not QFXGearBriefDB.EnableMouseItemLevel or InCombatLockdown()
        or GameTooltip:IsForbidden() then return end
    local ok, _, unit = pcall(GameTooltip.GetUnit, GameTooltip)
    if not ok then return end
    unit = read(unit)
    if unit and unitResult(UnitIsPlayer, unit) then return unit, unitResult(UnitGUID, unit) end
end

local function append(data)
    local level = data and read(data.ilevel)
    local count = read(GameTooltip:NumLines())
    if type(level) ~= "number" or level <= 0 or type(count) ~= "number" then return end
    for i = 2, count do
        local line = _G["GameTooltipTextLeft" .. i]
        local text = line and read(line:GetText())
        if type(text) == "string" and text:sub(1, #prefix) == prefix then return end
    end
    local label = prefix .. math.floor(level)
    local weapon = read(data.weaponLevel)
    if QFXGearBriefDB.EnableMouseWeaponLevel and type(weapon) == "number" and weapon > 0 then
        label = label .. " (" .. math.floor(weapon) .. ")"
    end
    local spec = QFXGearBriefDB.EnableMouseSpecialization and read(data.spec)
    GameTooltip:AddDoubleLine(label, type(spec) == "string" and spec or "", 1, 0.82, 0, 1, 1, 1)
    return true
end

-- Share the inspection pipeline. Never clear another addon's inspection.
events:attachTrigger("UNIT_INSPECT_STARTED", function()
    nextRequest = GetTime() + 2.5
end)
events:attachTrigger("UNIT_INSPECT_READY, UNIT_REINSPECT_READY", function(_, data)
    if not installed or not QFXGearBriefDB.EnableMouseItemLevel or not data or GameTooltip:IsForbidden() or not GameTooltip:IsShown() then return end
    local _, guid = current()
    if guid and guid == read(data.guid) and append(data) then GameTooltip:Show() end
end)

local function inspecting()
    if PlayerSpellsFrame and PlayerSpellsFrame.IsInspecting and read(PlayerSpellsFrame:IsInspecting()) then
        return true
    end
    if InspectFrame then
        -- The frame records a pending manual target before the server replies.
        return InspectFrame:IsShown() or read(InspectFrame.unit) ~= nil
    end
end

local playerInfo
local function clearPlayer()
    playerInfo = nil
end
events:attachEvent("PLAYER_EQUIPMENT_CHANGED, PLAYER_LEVEL_UP, PLAYER_ENTERING_WORLD", clearPlayer)
events:attachEvent("PLAYER_SPECIALIZATION_CHANGED", function(_, unit)
    if read(unit) == "player" then clearPlayer() end
end)

local function requestMouseover()
    scheduled = false
    if GameTooltip:IsForbidden() or not GameTooltip:IsShown() or GetTime() < nextRequest then return end
    local target, id = current()
    if not id or inspecting() or ns.CachedInspection(id) or unitResult(UnitIsUnit, target, "player") ~= false
        or not unitResult(UnitIsVisible, target) or not unitResult(CanInspect, target) then return end
    pcall(NotifyInspect, target)
end

local function onUnit(tooltip)
    if tooltip ~= GameTooltip then return end
    local unit, guid = current()
    if not guid then return end
    local selfUnit = unitResult(UnitIsUnit, unit, "player")
    if selfUnit == nil then return end
    if selfUnit then
        local now = GetTime()
        if playerInfo and playerInfo.guid == guid and now < playerInfo.expires then
            append(playerInfo)
            return
        end
        local missing, level, _, weapon = items:GetUnitItemLevel("player")
        local _, spec = ns.RecommendationCompat.Spec("player")
        local data = {ilevel = level, weaponLevel = weapon, spec = spec, guid = guid, expires = now + 1}
        if missing == 0 and level and level > 0 then playerInfo = data end
        append(data)
        return
    end
    local cached = ns.CachedInspection(guid)
    if cached then append(cached); return end
    if scheduled or inspecting() then return end
    scheduled = true
    C_Timer.After(math.max(0.2, nextRequest - GetTime()), requestMouseover)
end

-- TooltipDataProcessor has no per-callback removal. Install only on first use.
local function updateMouse()
    clearPlayer()
    if not installed and QFXGearBriefDB and QFXGearBriefDB.EnableMouseItemLevel
        and TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, onUnit)
        installed = true
    end
end
events:attachEvent("VARIABLES_LOADED", updateMouse)
events:attachTrigger("MOUSE_INSPECT_CHANGED", updateMouse)
