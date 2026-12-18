local _, ns = ...
local R = ns.Recommendations
local C = R.C

local arrows = setmetatable({}, {__mode = "k"})
local bagLinks = setmetatable({}, {__mode = "k"})
local hookedBags = setmetatable({}, {__mode = "k"})
local baganatorCorners = setmetatable({}, {__mode = "k"})
local baganatorButtons = setmetatable({}, {__mode = "k"})
local ellesmereBags, baganatorFilterAPI, baganatorWidgetAPI, refreshTimer
local pluginID = "QFXGearBrief"
local pluginLabel = "QFX GearBrief"
local upgradeArrowAtlas = "bags-greenarrow"
local styles = ns.DisplayStyles
local arrowPoint, arrowWidth, arrowHeight, arrowLevel, stylePending

local Slots = ns.BagSlots
local IsPlayerBag = Slots.IsPlayerBag

local function CreateUpgradeArrow(parent)
    local arrow = parent:CreateTexture(nil, "OVERLAY", nil, 7)
    arrow:SetAtlas(upgradeArrowAtlas)
    arrow:SetBlendMode("BLEND")

    local shadow = parent:CreateTexture(nil, "OVERLAY", nil, 6)
    shadow:SetAtlas(upgradeArrowAtlas)
    shadow:SetPoint("CENTER", arrow, "CENTER", 0, -0.5)
    shadow:SetVertexColor(0, 0, 0, 0.9)
    arrow.shadow = shadow
    return arrow
end

-- Providers may recycle buttons or change their text overlay level in place.
local function SyncArrowLevel(layer, textParent)
    local target = textParent:GetFrameLevel() + arrowLevel
    if layer:GetFrameLevel() ~= target then layer:SetFrameLevel(target) end
end

-- Only resolve geometry on creation or an explicit style change.
local function ReadArrowStyle()
    arrowPoint = styles.ArrowValue("UpgradeArrowPoint")
    arrowHeight = styles.ArrowValue("UpgradeArrowSize")
    arrowWidth = math.floor(arrowHeight * 19 / 21 + 0.5)
    arrowLevel = styles.ArrowValue("UpgradeArrowLevel")
end

local function ApplyArrowStyle(arrow, layer, textParent, corner)
    if not arrowPoint then ReadArrowStyle() end
    local point, width, height = arrowPoint, arrowWidth, arrowHeight
    SyncArrowLevel(layer, textParent)
    arrow:ClearAllPoints()
    arrow.shadow:SetSize(width + 2, height + 2)
    if corner and point == "AUTO" then
        corner:SetSize(width, height)
        arrow:SetAllPoints()
        return
    end
    if corner then corner:SetSize(19, 21) end
    if point == "AUTO" then point = arrow.defaultPoint end
    local x = point:find("LEFT") and 1 or point:find("RIGHT") and -1 or 0
    local y = point:find("TOP") and -1 or point:find("BOTTOM") and 1 or 0
    arrow:SetSize(width, height)
    -- Baganator's corner can move independently of the full-icon overlay.
    arrow:SetPoint(point, corner and textParent or layer, point, x, y)
end

local function RefreshArrowStyle()
    stylePending = InCombatLockdown()
    if stylePending then return end
    ReadArrowStyle()
    for _, arrow in pairs(arrows) do
        ApplyArrowStyle(arrow, arrow.layer, arrow.layer:GetParent())
    end
    for corner in pairs(baganatorCorners) do
        ApplyArrowStyle(corner.upgradeArrow, corner.arrowLayer, corner.overlay, corner)
    end
end

-- A layer may move even if visibility did not change. Always sync the level,
-- but change both textures only on a visibility transition.
local function ShowArrow(arrow, layer, parent, shown)
    if shown then SyncArrowLevel(layer, parent) end
    if arrow.lastShown == shown then return end
    arrow.lastShown = shown
    arrow:SetShown(shown)
    arrow.shadow:SetShown(shown)
end

local function PaintArrow(button, parent, itemLink, bottomRight)
    local arrow = arrows[button]
    local shouldShow = itemLink and R:IsGearUpgrade(itemLink) or false
    if shouldShow and not arrow then
        -- Text renders above textures on the same frame, even at OVERLAY 7.
        local layer = CreateFrame("Frame", nil, parent)
        layer:SetAllPoints(parent)
        arrow = CreateUpgradeArrow(layer)
        arrow.layer = layer
        arrow.defaultPoint = bottomRight and "BOTTOMRIGHT" or "TOPLEFT"
        ApplyArrowStyle(arrow, layer, parent)
        arrows[button] = arrow
    elseif shouldShow and arrow.layer:GetParent() ~= parent then
        arrow.layer:SetParent(parent)
        arrow.layer:ClearAllPoints()
        arrow.layer:SetAllPoints(parent)
    end
    if arrow then ShowArrow(arrow, arrow.layer, parent, shouldShow) end
end

-- The native UpdateItems pass has already fetched the complete link. Consume
-- it once, and re-read the slot on independent refreshes or missed hooks.
function ns.RecordBagLink(button, link)
    if hookedBags[button.containerFrame] then
        -- false denotes an empty slot, nil means no snapshot was recorded.
        if link == nil then bagLinks[button] = false
        elseif type(link) == "string" then bagLinks[button] = link
        else bagLinks[button] = nil end
    end
end

local function PaintNativeBag(frame, independent)
    if (frame.IsForbidden and frame:IsForbidden()) or InCombatLockdown() then return end
    if not (C_Container and C_Container.GetContainerItemLink and frame.EnumerateValidItems) then return end
    for _, button in frame:EnumerateValidItems() do
        if button and not (button.IsForbidden and button:IsForbidden()) then
            local bag, slot = button:GetBagID(), C.Number(button:GetID())
            local link
            if IsPlayerBag(bag) and slot and slot > 0 then
                if not independent then link = bagLinks[button] end
                if link == nil then
                    local ok, value = pcall(C_Container.GetContainerItemLink, bag, slot)
                    if ok and C.Safe(value) then link = value end
                end
            end
            bagLinks[button] = nil
            if ns.PaintGearLevel then ns.PaintGearLevel(button, "Bag", link) end
            PaintArrow(button, button, link)
        end
    end
end

local function UpdateNativeBag(bag)
    if not bag or (bag.IsForbidden and bag:IsForbidden()) or type(bag.UpdateItems) ~= "function"
        or type(bag.EnumerateValidItems) ~= "function" then return end
    if not hookedBags[bag] then
        hooksecurefunc(bag, "UpdateItems", PaintNativeBag)
        hookedBags[bag] = true
    end
    if bag:IsShown() and (not bag.IsVisible or bag:IsVisible()) then PaintNativeBag(bag, true) end
end

local function PaintEllesmereItem(button, data)
    if not button or button:IsForbidden() then return end
    local valid = C.Safe(data) and type(data) == "table"
    local bag, slot = valid and C.Number(data.bag), valid and C.Number(data.slot)
    local link = bag and slot and slot > 0 and C.Safe(data.itemLink) and data.itemLink
    local playerBag = IsPlayerBag(bag)
    local parent = button._textOverlay or button
    if ns.PaintGearLevel then ns.PaintGearLevel(button, playerBag and "Bag" or "Bank", link, parent) end
    if not InCombatLockdown() then PaintArrow(button, parent, playerBag and link, true) end
end

local function BaganatorBagLink(details)
    if not C.Safe(details) or type(details) ~= "table" then return end
    local location = details.itemLocation
    if not C.Safe(location) or type(location) ~= "table" then return end
    local slot = C.Number(location.slotIndex)
    if not IsPlayerBag(location.bagID) or not slot or slot <= 0 then return end
    local link = details.itemLink
    if not C.Safe(link) or type(link) ~= "string" or link == "" then return end
    return link
end

local function UpdateBaganatorCorner(corner, details)
    local button = baganatorButtons[corner]
    if not button then return false end
    local link = BaganatorBagLink(details)
    local overlay = corner.overlay
    if ns.PaintGearLevel and overlay then ns.PaintGearLevel(button, "Bag", link, overlay) end
    local textShown = ns.HasGearLevelText and ns.HasGearLevelText(button) or false
    local arrowShown = (link and R:IsGearUpgrade(link) and true) or false
    ShowArrow(corner.upgradeArrow, corner.arrowLayer, overlay, arrowShown)
    return textShown or arrowShown
end

local function CreateBaganatorCorner(button)
    local corner = CreateFrame("Frame", nil, button)
    -- Keep Baganator's corner widget separate from the full-icon text overlay.
    -- Hiding or repositioning the corner frame then cannot clip or move QFX text.
    local overlay = CreateFrame("Frame", nil, corner)
    overlay:SetAllPoints(button)
    -- Text on the overlay is a child frame above the corner widget. Keep the
    -- upgrade arrow in its own frame level above all QFX slot and level text.
    local arrowLayer = CreateFrame("Frame", nil, overlay)
    arrowLayer:SetAllPoints(corner)
    local arrow = CreateUpgradeArrow(arrowLayer)
    ApplyArrowStyle(arrow, arrowLayer, overlay, corner)
    corner.overlay = overlay
    corner.arrowLayer = arrowLayer
    corner.upgradeArrow = arrow
    baganatorCorners[corner] = true
    baganatorButtons[corner] = button
    return corner
end

local function RegisterBagProviders()
    local bags = _G.EUI_Bags
    if bags and bags ~= ellesmereBags and type(bags.RegisterItemOverlayIcon) == "function" then
        bags.RegisterItemOverlayIcon(pluginID, PaintEllesmereItem)
        ellesmereBags = bags
    end
    Slots.Register(PaintArrow)
    local api = _G.Baganator and _G.Baganator.API
    if api and api ~= baganatorFilterAPI and type(api.RegisterUpgradePlugin) == "function" then
        api.RegisterUpgradePlugin(pluginLabel, pluginID, function(link)
            return R:IsGearUpgrade(link)
        end)
        baganatorFilterAPI = api
    end
    if api and api ~= baganatorWidgetAPI and type(api.RegisterCornerWidget) == "function" then
        api.RegisterCornerWidget(pluginLabel, pluginID, UpdateBaganatorCorner, CreateBaganatorCorner,
            {corner = "bottom_right", priority = 2})
        baganatorWidgetAPI = api
    end
    return api
end

local function RefreshBaganator(api, widgetsOnly)
    if not (api and api.RequestItemButtonsRefresh) then return end
    local widgetActive = api == baganatorWidgetAPI and api.IsCornerWidgetActive and api.IsCornerWidgetActive(pluginID)
    local filterActive = not widgetsOnly and api == baganatorFilterAPI and api.IsUpgradePluginActive and api.IsUpgradePluginActive(pluginID)
    if not (widgetActive or filterActive) then return end

    local constants = _G.Baganator.Constants
    local reasons = constants and constants.RefreshReason
    if not reasons then
        api.RequestItemButtonsRefresh()
        return
    end
    local refresh = {}
    if widgetActive then refresh[#refresh + 1] = reasons.ItemWidgets end
    if filterActive then refresh[#refresh + 1] = reasons.Searches end
    api.RequestItemButtonsRefresh(refresh)
end

local libEvent = LibStub and LibStub.GetLibrary and LibStub:GetLibrary("LibEvent.7000")
if libEvent and libEvent.attachEvent then
    libEvent:attachEvent("ITEM_CHANGED", function(_, previous, current)
        local key = ns.UpgradeItems.Key(current)
        if ns.UpgradeItems.Forget(key) then R:InvalidateGearUpgrades() end
    end)
end
if libEvent and libEvent.attachTrigger then
    libEvent:attachTrigger("UPGRADE_ARROW_STYLE_CHANGED", RefreshArrowStyle)
    libEvent:attachTrigger("ITEMLEVEL_DISPLAY_CHANGED", function(_, changed)
        if InCombatLockdown() or refreshTimer then return end
        local scope = ns.DisplayStyles.Scope(changed)
        if scope and scope ~= "Bag" then return end
        -- Changing text cannot affect the upgrade search filter.
        RefreshBaganator(RegisterBagProviders(), true)
    end)
end

function R:RequestGearUpgradeDisplay()
    if refreshTimer or InCombatLockdown() then return end
    refreshTimer = C_Timer.NewTimer(0.2, function()
        refreshTimer = nil
        if InCombatLockdown() then return end
        local baganatorAPI = RegisterBagProviders()
        if hooksecurefunc then
            UpdateNativeBag(ContainerFrameCombinedBags)
            for index = 1, (NUM_TOTAL_BAG_FRAMES or NUM_CONTAINER_FRAMES or 0) do
                UpdateNativeBag(_G["ContainerFrame" .. index])
            end
        end
        if ellesmereBags and ellesmereBags:IsVisible() and ellesmereBags.RefreshInventory then
            ellesmereBags:RefreshInventory()
        end
        Slots.Refresh()
        RefreshBaganator(baganatorAPI)
    end)
end

local function AddUpgradeLine(tooltip, data)
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    if InCombatLockdown() or tooltip:IsForbidden() then return end
    if tooltip.GetPrimaryTooltipData then
        local primary = tooltip:GetPrimaryTooltipData()
        if not C.Safe(primary) or not C.Safe(data) or primary ~= data then return end
    end
    local owner = tooltip:GetOwner()
    local name = owner and owner.GetName and owner:GetName()
    if C.Safe(name) and type(name) == "string" and name:match("^Character%u") then return end
    local _, link = tooltip:GetItem()
    if R:IsGearUpgrade(link) then
        tooltip:AddLine(" ")
        tooltip:AddLine("|A:" .. upgradeArrowAtlas .. ":18:18|a " .. R.L.gearUpgrade, 1, 1, 1)
    end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, AddUpgradeLine)
end

function R:GearUpgradeOnEvent(event, arg)
    if event == "PLAYER_REGEN_ENABLED" and stylePending then RefreshArrowStyle() end
    if event == "BAG_UPDATE_DELAYED" then
        self:InvalidateUpgradeBags()
    elseif event == "PLAYER_LOGIN" then
        self:RequestGearUpgradeDisplay()
    elseif event == "PLAYER_REGEN_DISABLED" then
        for _, arrow in pairs(arrows) do
            if arrow.lastShown then
                arrow.lastShown = false
                arrow:Hide()
                arrow.shadow:Hide()
            end
        end
        for corner in pairs(baganatorCorners) do corner:Hide() end
    elseif event == "ADDON_LOADED" then
        if C.Safe(arg) and (arg == "Baganator" or arg == "Bagnon" or arg == "NDui"
            or arg == "ElvUI" or arg == "EllesmereUIBags" or arg == "Blizzard_UIPanels_Game") then
            self:RequestGearUpgradeDisplay()
        elseif C.Safe(arg) and type(arg) == "string" and arg:match("^QFXGearData") then
            self:InvalidateGearUpgrades()
        end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LEVEL_UP" then
        self:InvalidateGearUpgrades(true)
    elseif event == "CURRENCY_DISPLAY_UPDATE" then
        if C.Safe(arg) and (arg == nil or arg == ns.upgradeCatalyst.currencyID) then self:InvalidateGearUpgrades() end
        return true
    elseif event == "ITEM_CONVERSION_DATA_READY" then
        self:InvalidateGearUpgrades()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_REGEN_ENABLED"
        or event == "TRAIT_CONFIG_UPDATED" or event == "PLAYER_TALENT_UPDATE"
        or (event == "PLAYER_SPECIALIZATION_CHANGED" and C.Safe(arg) and arg == "player") then
        if not InCombatLockdown() then self:InvalidateGearUpgrades() end
    end
end
