local _, ns = ...
local R = ns.Recommendations
local C = R.C

local arrows = setmetatable({}, {__mode = "k"})
local bagLinks = setmetatable({}, {__mode = "k"})
local hookedBags = setmetatable({}, {__mode = "k"})
local baganatorCorners = setmetatable({}, {__mode = "k"})
local ellesmereBags, baganatorFilterAPI, baganatorWidgetAPI, refreshTimer
local pluginID = "QFXGearBrief"
local pluginLabel = "QFX GearBrief"
local upgradeArrowAtlas = "bags-greenarrow"
local arrowWidth, arrowHeight = 19, 21

local function IsPlayerBag(bag)
    bag = C.Number(bag)
    return bag and bag >= 0 and bag <= (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5)
end

local function CreateUpgradeArrow(parent)
    local arrow = parent:CreateTexture(nil, "OVERLAY", nil, 7)
    arrow:SetAtlas(upgradeArrowAtlas)
    arrow:SetSize(arrowWidth, arrowHeight)
    arrow:SetBlendMode("BLEND")

    local shadow = parent:CreateTexture(nil, "OVERLAY", nil, 6)
    shadow:SetAtlas(upgradeArrowAtlas)
    shadow:SetSize(arrowWidth + 2, arrowHeight + 2)
    shadow:SetPoint("CENTER", arrow, "CENTER", 0, -0.5)
    shadow:SetVertexColor(0, 0, 0, 0.9)
    arrow.shadow = shadow
    return arrow
end

local function PaintArrow(button, parent, itemLink, bottomRight)
    local arrow = arrows[button]
    local shouldShow = itemLink and R:IsGearUpgrade(itemLink) or false
    if shouldShow and not arrow then
        arrow = CreateUpgradeArrow(parent)
        if bottomRight then
            arrow:SetPoint("BOTTOMRIGHT", -1, 1)
        else
            arrow:SetPoint("TOPLEFT", 1, -1)
        end
        arrows[button] = arrow
    end
    if arrow and arrow.lastShown ~= shouldShow then
        arrow.lastShown = shouldShow
        arrow:SetShown(shouldShow)
        arrow.shadow:SetShown(shouldShow)
    end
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

local function UpdateBaganatorCorner(_, details)
    local location = details.itemLocation
    if not C.Safe(location) or type(location) ~= "table" then return false end
    local slot = C.Number(location.slotIndex)
    if not IsPlayerBag(location.bagID) or not slot or slot <= 0 then return false end
    return R:IsGearUpgrade(details.itemLink)
end

local function CreateBaganatorCorner(button)
    local corner = CreateFrame("Frame", nil, button)
    corner:SetSize(arrowWidth, arrowHeight)
    local arrow = CreateUpgradeArrow(corner)
    arrow:SetAllPoints()
    baganatorCorners[corner] = true
    return corner
end

local function RegisterBagProviders()
    local bags = _G.EUI_Bags
    if bags and bags ~= ellesmereBags and type(bags.RegisterItemOverlayIcon) == "function" then
        bags.RegisterItemOverlayIcon(pluginID, PaintEllesmereItem)
        ellesmereBags = bags
    end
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

local function RefreshBaganator(api)
    if not (api and api.RequestItemButtonsRefresh) then return end
    local widgetActive = api == baganatorWidgetAPI and api.IsCornerWidgetActive and api.IsCornerWidgetActive(pluginID)
    local filterActive = api == baganatorFilterAPI and api.IsUpgradePluginActive and api.IsUpgradePluginActive(pluginID)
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
    if event == "BAG_UPDATE_DELAYED" then
        self:InvalidateGearUpgrades()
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
        if C.Safe(arg) and (arg == "Baganator" or arg == "EllesmereUIBags" or arg == "Blizzard_UIPanels_Game") then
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
