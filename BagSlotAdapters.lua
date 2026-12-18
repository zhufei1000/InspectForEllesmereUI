-- Hosts that expose individual item buttons. Keep their field names and
-- lifecycle hooks here; scoring, typography and arrow layers are shared.
local _, ns = ...
local C = ns.RecommendationCompat
local Slots = {}
ns.BagSlots = Slots
local bagnonButtons = setmetatable({}, {__mode = "k"})
local bagnonNamespace, ndClass, elvBags, paintArrow

local function IsPlayerBag(bag)
    bag = C.Number(bag)
    return bag and bag >= 0 and bag <= (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5)
end

Slots.IsPlayerBag = IsPlayerBag

local function Link(value)
    if C.Safe(value) and type(value) == "string" and value ~= "" then return value end
end

-- Claim the generic quality hook before Other creates a second level-110 label.
-- ElvUI also caches the Blizzard function locally, so its UpdateSlot hook below
-- is authoritative even if it never passes through our global quality hook.
function Slots.Route(button, link)
    if _G.ElvUI_ContainerFrame and button.bagFrame == _G.ElvUI_ContainerFrame
        and IsPlayerBag(button.BagID) and C.Number(button.SlotID) then
        ns.PaintGearLevel(button, "Bag", Link(link))
        return true
    end
    local bagnon = _G.Bagnon
    if bagnon and type(bagnon.ContainerItem) == "table" and getmetatable(button) == bagnon.ContainerItem
        and IsPlayerBag(button.GetBag and button:GetBag()) then
        ns.PaintGearLevel(button, "Bag", Link(link))
        return true
    end
end

local function UpdateBagnonItem(button)
    if InCombatLockdown() or not button or (button.IsForbidden and button:IsForbidden()) then return end
    local bag = button.GetBag and button:GetBag()
    local playerBag = IsPlayerBag(bag)
    local link
    if playerBag then
        local info = button.info
        if C.Safe(info) and type(info) == "table" then
            link = Link(info.hyperlink)
        end
    end
    if playerBag and link then
        bagnonButtons[button] = true
    else
        bagnonButtons[button] = nil
    end
    paintArrow(button, button, link)
end

local function RefreshBagnonArrows()
    for button in pairs(bagnonButtons) do
        UpdateBagnonItem(button)
    end
end

local function RegisterBagnonProvider()
    local namespace = _G.Bagnon
    if namespace and namespace ~= bagnonNamespace and type(namespace.ContainerItem) == "table"
        and type(namespace.ContainerItem.Update) == "function" and hooksecurefunc then
        bagnonNamespace = namespace
        hooksecurefunc(namespace.ContainerItem, "Update", UpdateBagnonItem)
    end
end

local function PaintSlot(button, bag, slot, value)
    if not button or (button.IsForbidden and button:IsForbidden()) then return end
    local id = C.Number(slot)
    local link
    if IsPlayerBag(bag) and id and id > 0 then link = Link(value) end
    ns.PaintGearLevel(button, "Bag", link)
    if not InCombatLockdown() then paintArrow(button, button, link) end
end

-- NDui recycles buttons and reuses a single item table. Never retain that table.
local function UpdateNDui(button, item)
    local link
    if C.Safe(item) and type(item) == "table" and (not canaccesstable or canaccesstable(item)) then link = item.link end
    PaintSlot(button, button.bagId, button.slotId, link)
end

local function UpdateElvUI(module, frame, bagID, slotID)
    if not frame or frame ~= module.BagFrame or not IsPlayerBag(bagID) or not C.Number(slotID) then return end
    local bag = frame.Bags and frame.Bags[bagID]
    local button = bag and bag[slotID]
    if button then PaintSlot(button, bagID, slotID, button.itemLink) end
end

function Slots.Register(drawArrow)
    if not hooksecurefunc then return end
    paintArrow = drawArrow
    RegisterBagnonProvider()
    local pack = _G.NDui_Backpack
    -- buttonClass is assigned only on first open. Look up the existing prototype
    -- without asking cargBags to create or initialize anything.
    local class = pack and (pack.buttonClass or (pack.GetClass and pack:GetClass("ItemButton")))
    if class and class ~= ndClass and type(class.OnUpdateButton) == "function" then
        hooksecurefunc(class, "OnUpdateButton", UpdateNDui)
        ndClass = class
    end
    local engine = _G.ElvUI and _G.ElvUI[1]
    local module = engine and engine.GetModule and engine:GetModule("Bags", true)
    if module and module ~= elvBags and type(module.UpdateSlot) == "function" then
        hooksecurefunc(module, "UpdateSlot", UpdateElvUI)
        elvBags = module
    end
end

-- Reuse the existing coalesced equipment/load/combat refresh. Also covers
-- populated slots that predate our hooks, with no timers owned by adapters.
function Slots.Refresh()
    RefreshBagnonArrows()
    local pack = _G.NDui_Backpack
    if ndClass and pack and pack.buttons and (not pack.IsShown or pack:IsShown())
        and C_Container and C_Container.GetContainerItemLink then
        for _, button in pairs(pack.buttons) do
            local bag, slot = C.Number(button.bagId), C.Number(button.slotId)
            if IsPlayerBag(bag) and slot and slot > 0 then
                local ok, link = pcall(C_Container.GetContainerItemLink, bag, slot)
                if not ok then link = nil end
                PaintSlot(button, bag, slot, link)
            end
        end
    end
    local frame = elvBags and elvBags.BagFrame
    if frame and frame.Bags then
        for id = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5) do
            local bag = frame.Bags[id]
            if bag then
                for slot = 1, (bag.numSlots or #bag) do
                    UpdateElvUI(elvBags, frame, id, slot)
                end
            end
        end
    end
end
