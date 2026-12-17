-- Item-level overlays and chat links, based on TinyInspect-Remake (MIT, see LICENSE).
local _, ns = ...
local events = LibStub:GetLibrary("LibEvent.7000")
local read = ns.Readable
local displays = setmetatable({}, {__mode = "k"})
local styles = setmetatable({}, {__mode = "k"})
local dirty = setmetatable({}, {__mode = "k"})
local containers = setmetatable({}, {__mode = "k"})
local points = {TOPLEFT=true, TOP=true, TOPRIGHT=true, LEFT=true, CENTER=true,
    RIGHT=true, BOTTOMLEFT=true, BOTTOM=true, BOTTOMRIGHT=true}

local function enabled(kind)
    local db = QFXGearBriefDB
    return db and db.EnableItemLevel and db["EnableItemLevel" .. kind]
end

-- Level text and the three details share a layout, but each has its own visibility.
local function characterEnabled()
    local db = QFXGearBriefDB
    return db and (enabled("PaperDoll") or (db.EnableUpgradeProgress and db.PaperDollOutsideTrack)
        or (db.EnableEnchants and db.PaperDollEnchant) or (db.EnableGems and db.PaperDollSockets))
end

local function extendsRight(slot)
    return slot <= 5 or slot == 9 or slot == 15 or slot == 17
end

local function beside(text, parent, slot, y, outside, reservedWidth)
    local right = extendsRight(slot)
    local gap = outside and 8 or (slot >= 16 and 5 or 7)
    if outside and slot >= 16 then y = y - 8 end
    if reservedWidth and not right then gap = gap + reservedWidth end
    text:SetJustifyH(right and "LEFT" or "RIGHT")
    text:SetPoint(right and "LEFT" or "RIGHT", parent, right and "RIGHT" or "LEFT", right and gap or -gap, y)
end

function ns.StyleLevel(text, parent, characterSlot, hasEnchant, hasRank)
    local db = QFXGearBriefDB or {}
    local point = points[db.ItemLevelAnchorPoint] and db.ItemLevelAnchorPoint or "TOP"
    if characterSlot and points[db.PaperDollLevelPoint] then point = db.PaperDollLevelPoint end
    local size = math.max(8, math.min(20, tonumber(db.ItemLevelFontSize) or 12))
    local outside = characterSlot and enabled("PaperDoll") and db.PaperDollItemLevelOutsideString and characterSlot or nil
    local style = styles[text]
    if not style then style = {}; styles[text] = style end
    if style.size ~= size or style.font ~= STANDARD_TEXT_FONT then
        text:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
        style.size, style.font = size, STANDARD_TEXT_FONT
    end
    -- Center a single row, or balance the two rows around the slot midpoint.
    local rise = outside and hasEnchant and (size / 2 + 1) or 0
    local rankFirst = outside and hasRank and true or false
    if style.point == point and style.outside == outside and style.parent == parent
        and style.rise == rise and style.rankFirst == rankFirst then return end
    style.rankFirst = rankFirst
    style.point, style.outside, style.parent, style.rise = point, outside, parent, rise
    text:ClearAllPoints()
    if characterSlot then
        text:SetWordWrap(false)
        text:SetWidth(0)
    end
    if outside then
        if not rankFirst then beside(text, parent, outside, rise, true) end
        return
    end
    text:SetPoint(point, parent, point, point:find("LEFT") and 2 or point:find("RIGHT") and -2 or 0,
        point:find("TOP") and -2 or point:find("BOTTOM") and 2 or 0)
end

-- Keep the entire item payload (including bonuses and scaling), never the display name.
local facts, order, cursor, epoch = {}, {}, 1, 0
local function itemKey(link)
    if type(link) ~= "string" then return end
    if link:sub(1,5) == "item:" then return link end
    return link:match("|H(item:[^|]+)|h")
end

function ns.CachedGearFacts(key)
    return facts[key]
end

function ns.RememberGearFacts(key, id, slot, classID, subclass, level)
    if facts[key] == nil then
        local old = order[cursor]
        if old then facts[old] = nil end
        order[cursor], cursor = key, cursor % 512 + 1
    end
    facts[key] = {id=id, slot=slot, classID=classID, subclass=subclass, level=level}
end

local function resetFacts()
    facts, order, cursor, epoch = {}, {}, 1, epoch + 1
end
events:attachEvent("PLAYER_ENTERING_WORLD", resetFacts)
events:attachEvent("ITEM_CHANGED", function(_, previous, current)
    -- An upgraded item normally has a new payload. Also handle a reissued
    -- payload without leaving duplicate entries in the FIFO.
    local key = itemKey(read(current))
    if key and facts[key] then
        facts[key] = false
        epoch = epoch + 1
    end
end)

local function gearLevel(link)
    local key = itemKey(link)
    if not key then return end
    local cached = facts[key]
    if cached then return cached.level end
    local id = tonumber(key:match("^item:(%d+):"))
    if not id or id <= 0 or id > 2147483647 then return end
    local ok, itemID, _, _, slot, _, classID, subclass = pcall(C_Item.GetItemInfoInstant, link)
    if not ok or (issecretvalue and (issecretvalue(itemID) or issecretvalue(slot))) then return end
    if not itemID or not slot then return nil, true end
    classID, subclass = read(classID), read(subclass)
    if slot == "" or slot == "INVTYPE_NON_EQUIP_IGNORE" or slot == "INVTYPE_BAG"
        or slot == "INVTYPE_BODY" or slot == "INVTYPE_TABARD" then
        ns.RememberGearFacts(key, itemID, slot, classID, subclass, false)
        return false
    end
    local valid, level = pcall(C_Item.GetDetailedItemLevelInfo, link)
    if not valid or (issecretvalue and issecretvalue(level)) then return end
    if type(level) == "number" and level > 0 then
        ns.RememberGearFacts(key, itemID, slot, classID, subclass, level)
        return level
    end
    return nil, true
end

-- The item mixin throws for links that have disappeared or cannot resolve an ID.
local function waitForItem(link, callback)
    local item = Item:CreateFromItemLink(link)
    if not item or (item.IsItemEmpty and item:IsItemEmpty()) then return end
    item:ContinueOnItemLoad(callback)
    return true
end

local function bankLink(button)
    if InCombatLockdown() or button.isInitialized == false or
        not (C_Container and C_Container.GetContainerItemLink) then return end
    local tab, slot = read(button:GetBankTabID()), read(button:GetContainerSlotID())
    if type(tab) ~= "number" or tab <= 0 or type(slot) ~= "number" or slot <= 0 then return end
    local ok, link = pcall(C_Container.GetContainerItemLink, tab, slot)
    if ok then return read(link) end
end

-- The numeric track ID is stable across locales. Resolve older name-only results once per label.
local tierByID = { [970]=0, [971]=1, [972]=2, [973]=3, [974]=4, [978]=5 }
local tierByLabel = {}
local function indexTier(tier, labels)
    for label in labels:gmatch("[^|]+") do tierByLabel[label] = tier end
end
indexTier(0, "探索者|探險者|Explorer|Delve|Forscher|Explorateur|Explorador|Expedicionario|Esploratore|Исследователь|탐험가")
indexTier(1, "冒险者|冒險者|Adventurer|Aventurier|Abenteurer|Aventurero|Avventuriero|Искатель приключений|모험가")
indexTier(2, "老兵|精兵|Veteran|Veterano|Vétéran|Ветеран|노련가")
indexTier(3, "勇士|勇者|Champion|Campeón|Campeão|Campione|Защитник|챔피언")
indexTier(4, "英雄|Hero|Héroe|Héros|Held|Eroe|Herói|Герой|영웅")
indexTier(5, "神话|神話|Myth|Mythos|Mythe|Mito|Легенда|신화")

function ns.UpgradeTier(info)
    local id = read(info.trackStringID)
    return tierByID[id] or tierByLabel[read(info.trackString)]
end

-- Use a high-contrast variant for small outlined icon text.
local white, hero, myth = {1,1,1}, {1,.30,1}, {1,.50,0}
local iconHues = {[0]={.62,.62,.62}, white, {.12,1,0}, {0,.44,.87}, hero, myth}

local function crestHue(key)
    if not key:find(":1383[56]") then return end
    -- Field 13 after the item: prefix counts bonus IDs. Ignore gems and modifiers.
    local index, last = 0, 13
    for field in (key:sub(6) .. ":"):gmatch("([^:]*):") do
        index = index + 1
        if index == 13 then last = index + (tonumber(field) or 0)
        elseif index > last then break
        elseif index > 13 then
            if field == "13835" then return hero end
            if field == "13836" then return myth end
        end
    end
end


function ns.LevelTrack(link)
    local key = itemKey(link)
    if not key then return white end
    local cached = facts[key]
    if cached and cached.hue then return cached.hue, cached.track end
    if not C_Item.GetItemUpgradeInfo then return crestHue(key) or white end
    local ok, info = pcall(C_Item.GetItemUpgradeInfo, link)
    if not ok or type(read(info)) ~= "table" or (issecrettable and issecrettable(info)) then
        return crestHue(key) or white
    end
    local current, maximum = read(info.currentLevel), read(info.maxLevel)
    local label
    if type(current) == "number" and type(maximum) == "number" and maximum > 0 then
        label = string.format("[%d/%d]", current, maximum)
    end
    local hue = iconHues[ns.UpgradeTier(info)] or crestHue(key) or white
    if cached and label then cached.hue, cached.track = hue, label end
    return hue, label
end

local function anchorOutward(region, slot, anchor, gap, y)
    local right = extendsRight(slot)
    region:SetPoint(right and "LEFT" or "RIGHT", anchor, right and "RIGHT" or "LEFT", right and gap or -gap, y or 0)
end

local function detail(state, key, value, y, size, outside, badgeWidth)
    local line = state[key]
    if not value then
        if line then line:Hide() end
        return
    end
    if not line then
        line = state.parent:CreateFontString(nil, "OVERLAY", nil, 7)
        line:SetWordWrap(false)
        state[key] = line
    end
    line:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    line:ClearAllPoints()
    line:SetText(value)
    line:SetWidth(outside and 0 or 126)
    if outside and key == "trackLine" then
        -- Mirror the row from the equipment icon outward: rank, level, sockets.
        local slot = state.characterSlot
        beside(line, state.parent, slot, styles[state.text].rise, true)
        state.text:ClearAllPoints()
        state.text:SetJustifyH(extendsRight(slot) and "LEFT" or "RIGHT")
        anchorOutward(state.text, slot, line, 0)
    else
        if outside and line:GetStringWidth() > 80 then line:SetWidth(80) end
        beside(line, state.parent, state.characterSlot, y, outside, badgeWidth)
    end
    line:Show()
    return line
end

local waitingTooltips = {}
local function clearTooltip(state)
    if state.tooltipID then
        waitingTooltips[state] = nil
        state.tooltipID = nil
    end
end

-- Match the outside layout's enchant eligibility by equipment type and level.
local enchantSlots = {
    INVTYPE_SHOULDER=true, INVTYPE_CHEST=true, INVTYPE_ROBE=true, INVTYPE_LEGS=true,
    INVTYPE_FEET=true, INVTYPE_FINGER=true, INVTYPE_WEAPON=true, INVTYPE_2HWEAPON=true,
    INVTYPE_RANGED=true, INVTYPE_RANGEDRIGHT=true, INVTYPE_WEAPONMAINHAND=true,
    INVTYPE_WEAPONOFFHAND=true, INVTYPE_NECK=120, INVTYPE_HAND=120, INVTYPE_SHIELD=120,
    INVTYPE_HOLDABLE=120, INVTYPE_CLOAK=170, INVTYPE_WRIST=170,
}
local function canEnchant(link, level)
    local fact = facts[itemKey(link)]
    local slot = fact and fact.slot
    if slot == "INVTYPE_HEAD" then return level >= 120 and level <= 999 end
    local rule = enchantSlots[slot]
    return rule == true or (rule and level <= rule)
end

local function enchantCaption(description)
    -- Keep a trailing quality badge separate so text clipping cannot cut it in half.
    local start, atlas = description:match("()|A:([^:|]+)[^|]*|a%s*$")
    local caption = start and description:sub(1, start - 1) or description
    local suffix = caption:match(".*%s+%-%s+(.+)$")
    return (suffix or caption):gsub("[%s+]", ""), false, atlas
end

local function characterEnchant(state, level)
    clearTooltip(state)
    local db = QFXGearBriefDB
    if not (db.EnableEnchants and db.PaperDollEnchant and ns.GetInspectEnchantText) then return end

    state.index = state.characterSlot
    local ok, value, pending, tooltip = pcall(ns.GetInspectEnchantText, state, "player")
    if not ok then return end
    local name = read(value)
    if pending then
        state.epoch = nil
        state.tooltipID = read(tooltip)
        waitingTooltips[state] = state.tooltipID
        return name
    end
    if type(name) == "string" and name ~= "" then return enchantCaption(name) end
    local enchantID = state.link:match("item:%d+:([^:|]*)")
    if enchantID and not enchantID:find("[^0]") and canEnchant(state.link, level) then
        return ns.L.PaperDollNoEnchant, true
    end
end

-- Exact effect/item pairs from the bundled gear records. Effect IDs are not spell IDs.
-- Keep this small lookup independent of the recommendation cache and selected spec.
local enchantItems = {
    [7935]=240133, [7937]=240155, [7961]=243951, [7963]=243953, [7967]=243957,
    [7969]=243959, [7973]=243963, [7987]=243977, [7991]=243981, [7993]=243983,
    [8001]=243991, [8013]=244003, [8017]=244007, [8019]=244009, [8025]=244015,
    [8031]=244021, [8039]=244029, [8041]=244031, [8159]=244641, [8163]=244643,
    [8689]=273072,
}

local function showDetail(target)
    if GameTooltip:IsForbidden() or InCombatLockdown() then return end
    GameTooltip:SetOwner(target, "ANCHOR_CURSOR")
    if target.link then
        GameTooltip:SetHyperlink(target.link)
        if target.caption then GameTooltip:AddLine(target.caption, 0, 1, 0, true) end
    else
        GameTooltip:SetText(target.caption)
    end
    GameTooltip:Show()
end

local function leaveDetail(target)
    if not GameTooltip:IsForbidden() and GameTooltip:IsOwned(target) then GameTooltip:Hide() end
end

local function linkDetail(target)
    if not target.link or InCombatLockdown() or not IsModifiedClick("CHATLINK") then return end
    local _, link = C_Item.GetItemInfo(target.link)
    if read(link) then HandleModifiedItemClick(link) end
end

local function hideDetail(region)
    if region and region.detailTarget then region.detailTarget:Hide() end
end

local function bindDetail(parent, region, link, caption)
    local target = region.detailTarget
    if not target then
        target = CreateFrame("Button", nil, parent)
        region.detailTarget = target
        target:SetAllPoints(region)
        target:SetScript("OnEnter", showDetail)
        target:SetScript("OnLeave", leaveDetail)
        target:SetScript("OnHide", leaveDetail)
        target:SetScript("OnClick", linkDetail)
    end
    target.link, target.caption = link, caption
    target:Show()
    if not GameTooltip:IsForbidden() and GameTooltip:IsOwned(target) then showDetail(target) end
end

local waitingSockets = {}
local function hideSockets(state, first)
    local icons = state.sockets
    if icons then
        for i = first or 1, #icons do hideDetail(icons[i]); icons[i]:Hide() end
    end
end

local function socketInfo(state)
    waitingSockets[state] = nil
    if not QFXGearBriefDB.EnableGems or not QFXGearBriefDB.PaperDollSockets or not ns.PaperDollSocketInfo then return end
    local ok, gems, pending = pcall(ns.PaperDollSocketInfo, state.link)
    if not ok or not gems then return end
    if pending then
        state.epoch = nil
        waitingSockets[state] = pending
    end
    local count = math.min(3, #gems)
    if count > 0 then return gems, count end
end

local function drawSockets(state, gems, count, rowAnchor, firstGap, rowY)
    if not count then hideSockets(state); return end
    local anchor, gap, y = rowAnchor or state.parent, firstGap or 8, rowY or 0
    for i = 1, count do
        state.sockets = state.sockets or {}
        local icon = state.sockets[i]
        if not icon then
            icon = state.parent:CreateTexture(nil, "OVERLAY", nil, 6)
            icon:SetSize(14, 14)
            state.sockets[i] = icon
        end
        icon:ClearAllPoints()
        anchorOutward(icon, state.characterSlot, anchor, i == 1 and gap or 0, y)
        if gems[i].art then
            icon:SetTexture(gems[i].art)
        else
            icon:SetAtlas(gems[i].atlas)
        end
        icon:Show()
        local gem = gems[i]
        local link = gem.link or (gem.itemID and "item:" .. gem.itemID)
        bindDetail(state.parent, icon, link, not link and (gem.name or _G[gem.socket] or EMPTY_SOCKET_PRISMATIC or EMPTY) or nil)
        anchor, y = icon, 0
    end
    hideSockets(state, count + 1)
end

local function enchantTextLine(state, value, size, y)
    local line = state.enchantLine
    if not value then
        if line then line:Hide() end
        return
    end
    if not line then
        line = state.parent:CreateFontString(nil, "OVERLAY", nil, 7)
        state.enchantLine = line
    end
    line:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    line:ClearAllPoints()
    line:SetText(value)
    line:SetWordWrap(false)
    line:SetWidth(0)
    local right = extendsRight(state.characterSlot)
    line:SetJustifyH(right and "LEFT" or "RIGHT")
    line:SetPoint(right and "LEFT" or "RIGHT", state.parent, right and "RIGHT" or "LEFT", right and 8 or -8, y)
    local measureWidth = line.GetUnboundedStringWidth or line.GetStringWidth
    if measureWidth(line) > 80 then line:SetWidth(80) end
    line:Show()
    return line
end

local function placeEnchantQuality(state, label, atlas)
    local badge = state.enchantBadge
    if badge then badge:Hide() end
    if not label or not atlas then return end
    if not badge then
        badge = state.parent:CreateTexture(nil, "OVERLAY", nil, 7)
        badge:SetSize(20, 20)
        state.enchantBadge = badge
    end
    if not pcall(badge.SetAtlas, badge, atlas) then return end
    badge:ClearAllPoints()
    anchorOutward(badge, state.characterSlot, label, -4, 2)
    badge:Show()
end

local function characterDetails(state, track, hue, enchant, missing, atlas)
    local style = styles[state.text]
    local size = math.min(13, style.size)
    local outside = style.outside
    local rankSize = outside and style.size or size
    local gems, socketCount = socketInfo(state)
    -- Inside mode has no external item-level row. Gems therefore form or join the top row,
    -- center when shown alone, and move above the enchant row when both are visible.
    local hasTop = outside ~= nil or track ~= nil or socketCount ~= nil
    -- Outside mode always has an item-level row, so enchant drives the split.
    local rise = outside and style.rise or ((hasTop and enchant) and (rankSize / 2 + 1) or 0)
    local rank = detail(state, "trackLine", track, rise, rankSize, outside)
    if rank then rank:SetTextColor(hue[1], hue[2], hue[3]) end
    local socketAnchor, socketGap, socketY = nil, 8, rise
    if outside then
        socketAnchor, socketGap, socketY = state.text, 3, 0
    elseif track then
        socketAnchor, socketGap, socketY = state.trackLine, 3, 0
    end
    drawSockets(state, gems, socketCount, socketAnchor, socketGap, socketY)

    local weaponOffset = outside and state.characterSlot >= 16 and 8 or 0
    local line = enchantTextLine(state, enchant, math.min(12, size), -rise - weaponOffset)
    placeEnchantQuality(state, line, atlas)
    if line and not missing then
        local id = tonumber(state.link:match("item:%d+:(%d+)"))
        local item = enchantItems[id]
        local link = item and ("item:" .. item) or state.link
        local caption
        if not item then caption = state.enchantLink == state.link and state.enchantName or enchant end
        bindDetail(state.parent, line, link, caption)
        if state.enchantBadge and state.enchantBadge:IsShown() then
            bindDetail(state.parent, state.enchantBadge, link, caption)
        else
            hideDetail(state.enchantBadge)
        end
    else
        hideDetail(state.enchantLine)
        hideDetail(state.enchantBadge)
    end
    if line then
        if missing then line:SetTextColor(1, 0, 0)
        else line:SetTextColor(0, 1, 0) end
    end
end

-- Reuse the cached inventory type. Character and inspect slots already have fixed positions.
local function updateSlotName(state)
    local line = state.slotLine
    local info = QFXGearBriefDB.ShowItemSlotString and not state.characterSlot
        and state.kind ~= "Inspect" and facts[itemKey(state.link)]
    local label = info and info.slot and _G[info.slot]
    if type(label) ~= "string" or label == "" then
        if line then line:Hide() end
        return
    end
    if not line then
        line = state.parent:CreateFontString(nil, "OVERLAY", nil, 7)
        state.slotLine = line
        line:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
        line:SetWordWrap(false)
    end
    local top = styles[state.text].point:find("BOTTOM") ~= nil
    if state.slotTop ~= top then
        state.slotTop = top
        line:ClearAllPoints()
        local point, y = top and "TOP" or "BOTTOM", top and -2 or 2
        line:SetPoint(point.."LEFT", state.parent, point.."LEFT", 1, y)
        line:SetPoint(point.."RIGHT", state.parent, point.."RIGHT", -1, y)
    end
    line:SetText(label)
    line:Show()
end

local function hide(button, state)
    if state.slotLine then state.slotLine:Hide() end
    waitingSockets[state] = nil
    hideSockets(state)
    clearTooltip(state)
    if state.trackLine then state.trackLine:Hide() end
    hideDetail(state.enchantLine)
    hideDetail(state.enchantBadge)
    if state.enchantLine then state.enchantLine:Hide() end
    if state.enchantBadge then state.enchantBadge:Hide() end
    if state.shown then state.text:Hide(); state.shown = nil end
    containers[button] = nil
end

local function render(button, state, fromLoad)
    if button.IsForbidden and button:IsForbidden() then return end
    if state.parent ~= button and state.parent.IsForbidden and state.parent:IsForbidden() then return end
    local text = state.text
    state.epoch = nil
    if InCombatLockdown() then
        dirty[button] = true
        hide(button, state)
        return
    end
    dirty[button] = nil
    local showLevel = enabled(state.kind)
    if not state.link or not (showLevel or (state.characterSlot and characterEnabled())) then
        state.waiting = nil
        hide(button, state)
        return
    end
    local level, pending = gearLevel(state.link)
    if level == false then state.epoch = epoch end
    if not level then hide(button, state) end
    if level and state.auctionLevel then level = state.auctionLevel end
    if pending and not fromLoad and not state.waiting and Item and Item.CreateFromItemLink then
        local link = state.link
        local function loaded()
            if state.waiting ~= loaded or state.link ~= link then return end
            state.waiting = nil
            if button.IsForbidden and button:IsForbidden() then return end
            -- A pooled bank button may have changed tabs before data arrived.
            if state.kind == "Bank" and button.GetBankTabID and bankLink(button) ~= link then return end
            render(button, state, true)
        end
        -- ContinueOnItemLoad may run synchronously. Mark first to avoid recursion.
        state.waiting = loaded
        local ok, queued = pcall(waitForItem, link, loaded)
        if not ok or not queued then state.waiting = nil end
    end
    if not level then return end
    state.waiting = nil
    if not text then
        text = state.parent:CreateFontString(nil, "OVERLAY", nil, 7)
        state.text = text
        text:Hide()
    end
    state.epoch = epoch
    local enchant, missing, atlas
    if state.characterSlot then enchant, missing, atlas = characterEnchant(state, level) end
    local qualityMode = QFXGearBriefDB.ShowColoredItemLevelString
    -- The rank always sits beside the icon, independent of the level's anchor.
    local showTrack = state.characterSlot and QFXGearBriefDB.EnableUpgradeProgress and QFXGearBriefDB.PaperDollOutsideTrack
    local color, track
    if not qualityMode or showTrack then color, track = ns.LevelTrack(state.link) end
    ns.StyleLevel(text, state.parent, state.characterSlot, enchant, showTrack and track)
    updateSlotName(state)
    if state.level ~= level then text:SetText(level); state.level = level end
    if state.characterSlot then
        characterDetails(state, showTrack and track, color, enchant, missing, atlas)
    end
    if not showLevel then
        if state.shown then text:Hide(); state.shown = nil end
        return
    end
    if qualityMode then
        color = false
        local ok, _, _, quality = pcall(C_Item.GetItemInfo, state.link)
        if ok and type(read(quality)) == "number" then color = quality else state.epoch = nil end
    end
    if state.color ~= color then
        local valid, r, g, b
        if type(color) == "table" then
            valid, r, g, b = true, color[1], color[2], color[3]
        elseif color then
            valid, r, g, b = pcall(C_Item.GetItemQualityColor, color)
        end
        if valid and read(r) and read(g) and read(b) then
            text:SetTextColor(r, g, b)
        else
            text:SetTextColor(1, 0.82, 0)
            if color then color, state.epoch = false, nil end
        end
        state.color = color
    end
    if not state.shown then text:Show(); state.shown = true end
    if state.kind == "Bag" or state.kind == "Bank" then containers[button] = true end
end

function ns.PaintGearLevel(button, kind, link, parent, auctionLevel, characterSlot)
    if not button or (button.IsForbidden and button:IsForbidden()) then return end
    link = read(link)
    local state = displays[button]
    if not state then
        -- Occupied bank buttons need tracking even if first seen in combat or while disabled.
        if type(link) ~= "string" and not (kind == "Bank" and button.GetBankTabID) then return end
        state = {parent = parent or button}
        displays[button] = state
    end
    state.deferred = nil
    if state.parent ~= (parent or button) then
        hide(button, state)
        state.trackLine, state.enchantLine, state.sockets, state.enchantBadge = nil, nil, nil, nil
        state.slotLine, state.slotTop = nil, nil
        state.parent, state.text = parent or button, nil
        state.level, state.color, state.epoch = nil, nil, nil
    end
    if state.link == link and state.kind == kind and state.auctionLevel == auctionLevel
        and state.characterSlot == characterSlot and not InCombatLockdown()
        and state.epoch == epoch then return end
    if state.link ~= link or state.kind ~= kind then
        state.waiting = nil
        containers[button] = nil
    end
    state.kind, state.link, state.auctionLevel = kind, link, auctionLevel
    state.characterSlot = characterSlot
    render(button, state)
end

-- Route these before the legacy generic hook, including empty/recycled buttons.
function ns.RouteGearButton(button, link, quality)
    local kind, auctionLevel
    if button.GetBankTabID and button.GetContainerSlotID then
        kind = "Bank"
        -- Blizzard passes an ID here, or nil for an empty slot. Never use the
        -- generic ID link: two copies of an item can have different upgrades.
        if not link and not displays[button] then return true end
        if link and enabled(kind) and not InCombatLockdown() and button.isInitialized ~= false then
            -- The native Refresh has just populated itemInfo for this tab and slot.
            local info = read(button.itemInfo)
            local fresh = type(info) == "table" and (not canaccesstable or canaccesstable(info))
                and read(info.itemID) == link and read(info.hyperlink)
            link = fresh or bankLink(button)
        else
            link = nil
        end
    elseif button.containerFrame and button.GetBagID then
        -- GetBagID alone is inherited by *all* ItemButtons, including trades.
        -- Only actual container slots are painted by ContainerFrame.UpdateItems.
        if InCombatLockdown() then
            -- A hidden bag can reopen with recycled buttons during combat.
            local state = displays[button]
            if state then
                hide(button, state)
                state.link, state.waiting, state.epoch = nil, nil, nil
            end
        elseif ns.RecordBagLink then
            ns.RecordBagLink(button, link)
        end
        return true
    else
        local name = button.GetName and read(button:GetName()) or ""
        local parent = button.GetParent and button:GetParent()
        if parent and parent.IsForbidden and parent:IsForbidden() then return true end
        if name:match("^TradePlayerItem") or name:match("^TradeRecipientItem") then
            kind = "Trade"
        elseif name:match("^Merchant") then
            kind = "Merchant"
        elseif parent and parent.Item == button and parent.GetSlotIndex then
            kind = "Loot"
        elseif parent and parent.ItemButton == button and parent.GetItemSource then
            kind = "Auction"
            local key = read(parent.itemKey)
            if key and (link or read(quality)) then
                link = link or read(parent.itemLink)
                local level = read(key.itemLevel)
                if type(level) == "number" and level > 0 then auctionLevel = level end
            end
        elseif GuildBankFrame and parent and (parent == GuildBankFrame or
            (parent.GetParent and parent:GetParent() == GuildBankFrame)) then
            kind = "GuildBank"
        elseif (name:match("^Character%a+%d*Slot$") or name:match("^Inspect%a+%d*Slot$")) then
            return true
        end
    end
    if not kind then return false end
    ns.PaintGearLevel(button, kind, link, nil, auctionLevel)
    return true
end

if MerchantFrameItem_UpdateQuality then
    hooksecurefunc("MerchantFrameItem_UpdateQuality", function(row, link)
        ns.PaintGearLevel(row.ItemButton, "Merchant", link)
    end)
end

local slots = {"Head","Neck","Shoulder","Shirt","Chest","Waist","Legs","Feet","Wrist",
    "Hands","Finger0","Finger1","Trinket0","Trinket1","Back","MainHand","SecondaryHand"}
local equipmentDirty
local function equipment(prefix, unit, kind)
    if InCombatLockdown() then equipmentDirty = true end
    local active = unit and (enabled(kind) or (kind == "PaperDoll" and characterEnabled())) and not InCombatLockdown()
    for id, slot in ipairs(slots) do
        local button = _G[prefix .. slot .. "Slot"]
        if id ~= 4 and button and (active or displays[button]) then
            local link = active and GetInventoryItemLink(unit, id)
            ns.PaintGearLevel(button, kind, link, nil, nil, kind == "PaperDoll" and id)
        end
    end
end

local function player()
    if PaperDollFrame:IsShown() and (not PaperDollFrame.IsVisible or PaperDollFrame:IsVisible()) then
        equipment("Character", "player", "PaperDoll")
    end
end
events:attachEvent("ITEM_DATA_LOAD_RESULT, GET_ITEM_INFO_RECEIVED", function(_, id, success)
    if not next(waitingSockets) or not read(id) or read(success) == false then return end
    for _, ids in pairs(waitingSockets) do
        if ids[id] then player(); return end
    end
end)
events:attachEvent("TOOLTIP_DATA_UPDATE", function(_, id)
    if not next(waitingTooltips) or not read(id) then return end
    for _, pending in pairs(waitingTooltips) do
        if id == pending then player(); return end
    end
end)
local readyGUID
local function inspect()
    if not InspectFrame or not InspectFrame:IsShown() then return end
    local unit = read(InspectFrame.unit)
    equipment("Inspect", readyGUID and unit and read(UnitGUID(unit)) == readyGUID and unit, "Inspect")
end
local hookedInspect
local function watchInspect()
    if not InspectFrame or hookedInspect then return end
    hookedInspect = true
    InspectFrame:HookScript("OnShow", inspect)
    InspectFrame:HookScript("OnHide", function() readyGUID = nil end)
end
watchInspect()
events:attachEvent("ADDON_LOADED", function(_, name)
    if read(name) == "Blizzard_InspectUI" then watchInspect() end
end)
PaperDollFrame:HookScript("OnShow", player)
events:attachEvent("PLAYER_EQUIPMENT_CHANGED", player)
events:attachEvent("UNIT_INVENTORY_CHANGED", function(_, unit)
    if read(unit) == "player" and characterEnabled() then player() end
end)
events:attachTrigger("UNIT_INSPECT_STARTED", function(_, data)
    local requested = data and read(data.guid)
    if requested and readyGUID and requested ~= readyGUID and InspectFrame and InspectFrame:IsShown()
        and read(InspectFrame.unit) and read(UnitGUID(InspectFrame.unit)) == readyGUID then return end
    readyGUID = nil
    inspect()
end)
local function inspectReady(guid)
    -- Blizzard may show InspectFrame later in the very same INSPECT_READY dispatch.
    local unit = InspectFrame and read(InspectFrame.unit)
    if unit and read(guid) and read(UnitGUID(unit)) == guid then
        readyGUID = guid
        inspect()
    end
end
events:attachEvent("INSPECT_READY", function(_, guid) inspectReady(guid) end)
events:attachTrigger("UNIT_INSPECT_READY, UNIT_REINSPECT_READY", function(_, data)
    if data then inspectReady(data.guid) end
end)

local function visible(button)
    return button:IsShown() and (not button.IsVisible or button:IsVisible())
end

local function refreshButton(button)
    local state = displays[button]
    if not state or (button.IsForbidden and button:IsForbidden()) then return end
    state.epoch = nil
    if not visible(button) then
        -- Some merchant/loot frames are only hidden and reused, without a new quality event.
        state.deferred = true
        if not state.watched and button.HookScript then
            button:HookScript("OnShow", function(self)
                local current = displays[self]
                if current and current.deferred then refreshButton(self) end
            end)
            state.watched = true
        end
        return
    end
    state.deferred = nil
    if state.kind == "Bank" and button.GetBankTabID then
        ns.PaintGearLevel(button, "Bank", enabled("Bank") and bankLink(button))
    else
        render(button, state)
    end
end

local pendingSettings
local function refresh(_, changed)
    local kind = changed and changed:match("^EnableItemLevel(.+)$")
    if changed and (changed:match("^PaperDoll") or changed == "EnableUpgradeProgress"
        or changed == "EnableGems" or changed == "EnableEnchants") then kind = "PaperDoll" end
    if kind == "Chat" or kind == "Other" or kind == "GuildNews" or kind == "AltEquipment" then return end
    if InCombatLockdown() then pendingSettings = true; return end
    if changed == "ShowItemSlotString" then
        for button, state in pairs(displays) do
            if state.kind ~= "PaperDoll" and state.kind ~= "Inspect" then refreshButton(button) end
        end
        return
    end
    for button, state in pairs(displays) do
        if not kind or state.kind == kind then
            state.epoch = nil
            if state.kind ~= "Inspect" and state.kind ~= "PaperDoll" then refreshButton(button) end
        end
    end
    if not kind or kind == "PaperDoll" then player() end
    if not kind or kind == "Inspect" then inspect() end
end
events:attachTrigger("ITEMLEVEL_DISPLAY_CHANGED", refresh)
events:attachEvent("PLAYER_LEVEL_UP", function()
    resetFacts()
    refresh()
end)
events:attachEvent("PLAYER_REGEN_ENABLED", function()
    if pendingSettings then
        pendingSettings, equipmentDirty = nil, nil
        refresh()
    elseif equipmentDirty then
        equipmentDirty = nil
        player()
        inspect()
    end
    for button in pairs(dirty) do
        dirty[button] = nil
        local state = displays[button]
        if state and state.kind ~= "Inspect" and state.kind ~= "PaperDoll" then refreshButton(button) end
    end
end)
events:attachEvent("PLAYER_REGEN_DISABLED", function()
    -- Visit only containers with a live label, never every button seen this session.
    for button in pairs(containers) do
        local state = displays[button]
        if state and not (button.IsForbidden and button:IsForbidden()) and visible(button) then
            hide(button, state)
            state.epoch, state.waiting = nil, nil
            if state.kind == "Bag" then
                -- The existing coalesced bag provider pass reads the current slots after combat.
                state.link = nil
            else
                dirty[button] = true
            end
        end
    end
end)

local addFilter = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
local function decorate(link, name)
    if name:match("^%d+:%s") or link:find("[%s%c]") then return end
    local level = gearLevel(link)
    if level then return "|H" .. link .. "|h[" .. level .. ": " .. name .. "]|h" end
end
local function filter(_, _, message, ...)
    if not enabled("Chat") or not read(message) or type(message) ~= "string" then return false end
    if not message:find("|Hitem:", 1, true) then return false end
    -- Do not rewrite escaped examples, link payloads, names or sender metadata.
    local result = message:gsub("()|H(item:%d+:[^|]*)|h%[([^|]-)%]|h", function(pos, link, name)
        if pos > 1 and message:sub(pos - 1, pos - 1) == "|" then return end
        return decorate(link, name)
    end)
    if result == message then return false end
    return false, result, ...
end
local removeFilter = ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter or ChatFrame_RemoveMessageEventFilter
local registered = false
local function updateChat(_, key)
    if key and key ~= "EnableItemLevel" and key ~= "EnableItemLevelChat" then return end
    local wanted = not not enabled("Chat")
    if wanted == registered then return end
    if wanted and not addFilter then return end
    local change = wanted and addFilter or removeFilter
    if not change then return end
    for event in ("CHANNEL SAY YELL WHISPER WHISPER_INFORM BN_WHISPER BN_WHISPER_INFORM RAID RAID_LEADER PARTY PARTY_LEADER INSTANCE_CHAT INSTANCE_CHAT_LEADER GUILD OFFICER LOOT"):gmatch("%S+") do
        change("CHAT_MSG_" .. event, filter)
    end
    registered = wanted
end
events:attachEvent("VARIABLES_LOADED", function() updateChat() end)
events:attachTrigger("ITEMLEVEL_DISPLAY_CHANGED", updateChat)
