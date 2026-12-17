
-------------------------------------
-- 查看装备等级
-------------------------------------

local addon, ns = ...

local LibEvent = LibStub:GetLibrary("LibEvent.7000")
local LibItemInfo = LibStub:GetLibrary("LibItemInfo.7000")
local GetItemUpgradeInfoAPI = C_Item.GetItemUpgradeInfo
local GetItemInfoAPI = C_Item.GetItemInfo
local GetItemSetInfoAPI = C_Item.GetItemSetInfo
local GetLootJournalItemSetItemsAPI = C_LootJournal.GetItemSetItems
local GetItemQualityColorAPI = C_Item and C_Item.GetItemQualityColor or GetItemQualityColor
local L = ns.L or {}
local Readable = ns.Readable

--bliz func
--裝備清單
local slots_retail = {
    { index = 1, name = HEADSLOT, },
    { index = 2, name = NECKSLOT, },
    { index = 3, name = SHOULDERSLOT, },
    { index = 15, name = BACKSLOT, },
    { index = 5, name = CHESTSLOT, },
    { index = 9, name = WRISTSLOT, },
    { index = 10, name = HANDSSLOT, },
    { index = 6, name = WAISTSLOT, },
    { index = 7, name = LEGSSLOT, },
    { index = 8, name = FEETSLOT, },
    { index = 11, name = FINGER0SLOT, },
    { index = 12, name = FINGER1SLOT, },
    { index = 13, name = TRINKET0SLOT, },
    { index = 14, name = TRINKET1SLOT, },
    { index = 16, name = MAINHANDSLOT, },
    { index = 17, name = SECONDARYHANDSLOT, },

}

local slots_classic = {unpack(slots_retail)}
slots_classic[#slots_classic + 1] = {index = 18, name = RANGEDSLOT}

local slots_wotlk = {unpack(slots_classic)}
slots_wotlk[#slots_wotlk + 1] = {index = 4, name = SHIRTSLOT}
slots_wotlk[#slots_wotlk + 1] = {index = 19, name = TABARDSLOT}

local slots = slots_retail
if WOW_PROJECT_ID == WOW_PROJECT_WRATH_CLASSIC then
    slots = slots_wotlk
elseif WOW_PROJECT_ID == WOW_PROJECT_CLASSIC then
    slots = slots_classic
end

local UPGRADE_TEXT_COLOR = "|cffffd200"
local VENOMFORGED_TEXT_COLOR = "|cffff3b3b"
local VENOMFORGED_BONUS_IDS = {
    ["12848"] = true, -- Hero track
    ["12856"] = true, -- Myth track
    ["13852"] = true, -- Tidal crafted
}
-- Twelve item-link fields precede the bonus count. Item modifiers follow the bonus IDs.
local ITEM_BONUS_PATTERN = "|Hitem:" .. string.rep("[^:|]*:", 12) .. "(%d+)(:[^|]*)|h"

local function HexColorCode(r, g, b)
    return format("|cff%02x%02x%02x", floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))
end

-- List text and its level column use one color, derived from the same RGB value.
local listColors = {}
for tier, rgb in ipairs({"ffffff", "1eff00", "0070dd", "a335ee", "ff7d00"}) do
    local r, g, b = rgb:match("^(..)(..)(..)$")
    listColors[tier] = {code = "|cff" .. rgb, r = tonumber(r, 16) / 255,
        g = tonumber(g, 16) / 255, b = tonumber(b, 16) / 255}
end
listColors[0] = listColors[1]

local function QualityStyle(quality)
    quality = Readable(quality)
    if (type(quality) == "number" and GetItemQualityColorAPI) then
        local ok, r, g, b = pcall(GetItemQualityColorAPI, quality)
        r, g, b = Readable(r), Readable(g), Readable(b)
        if (ok and type(r) == "number" and type(g) == "number" and type(b) == "number") then
            return {r = r, g = g, b = b, code = HexColorCode(r, g, b)}
        end
    end
    return {r = 1, g = 1, b = 1, code = "|cffffffff"}
end

local function IsVenomforged(link)
    local count, fields = link:match(ITEM_BONUS_PATTERN)
    local bonusesLeft = tonumber(count) or 0
    if (bonusesLeft == 0) then return false end

    for bonusID in fields:gmatch(":([^:]*)") do
        if (VENOMFORGED_BONUS_IDS[bonusID]) then return true end
        bonusesLeft = bonusesLeft - 1
        if (bonusesLeft == 0) then break end
    end
    return false
end

local function FormatUpgradePrefix(text, link, color)
    return format("%s[%s]|r %s", color, text, link)
end

local function BuildInspectItemText(link, name, quality)
    local qualityStyle = QualityStyle(quality)
    if (issecretvalue and issecretvalue(link)) then return name or "", false, qualityStyle end
    if (not link) then return name or "", false, qualityStyle end

    local isVenomforged = IsVenomforged(link)
    local crafting = C_TradeSkillUI
    local crafted = crafting and crafting.GetItemCraftedQualityInfo and crafting.GetItemCraftedQualityInfo(link)
    crafted = Readable(crafted)
    if type(crafted) ~= "table" or (issecrettable and issecrettable(crafted)) then crafted = nil end
    local craftedQuality = crafted and Readable(crafted.quality)
    if (not craftedQuality and crafting and crafting.GetItemCraftedQualityByItemInfo) then
        craftedQuality = crafting.GetItemCraftedQualityByItemInfo(link)
    end
    if (issecretvalue and issecretvalue(craftedQuality)) then craftedQuality = nil end
    if (type(craftedQuality) == "number" and craftedQuality > 0 and craftedQuality <= 5) then
        local atlas = crafted and (Readable(crafted.iconChat) or Readable(crafted.iconSmall) or Readable(crafted.icon))
            or ("Professions-ChatIcon-Quality-Tier" .. craftedQuality)
        local qualityIcon = format("|A:%s:14:14|a", atlas)
        local displayLink = link:gsub("|A:Professions%-ChatIcon%-Quality%-Tier%d+:[^|]*|a", "")
        local color = isVenomforged and VENOMFORGED_TEXT_COLOR or UPGRADE_TEXT_COLOR
        local label = format("%s %s", L.CraftedEquipment or "Crafted", qualityIcon)
        return FormatUpgradePrefix(label, displayLink, color), true, qualityStyle
    end

    local info = GetItemUpgradeInfoAPI and GetItemUpgradeInfoAPI(link)
    info = Readable(info)
    if type(info) ~= "table" or (issecrettable and issecrettable(info)) then info = nil end
    local track = info and Readable(info.trackString)
    if (not track or track == "") then
        local label = isVenomforged and (L.VenomforgedEquipment or "Ascendant Venomforged")
            or (L.NoUpgradeTrack or "No upgrade track")
        local color = isVenomforged and VENOMFORGED_TEXT_COLOR or UPGRADE_TEXT_COLOR
        return FormatUpgradePrefix(label, link, color), info ~= nil and track == "", qualityStyle
    end
    local current, maximum = Readable(info.currentLevel), Readable(info.maxLevel)
    local label = track
    if (current ~= nil and maximum ~= nil) then
        label = format("%s %d/%d", track, current, maximum)
    end
    local tier = maximum ~= 0 and ns.UpgradeTier(info)
    local style = listColors[tier] or qualityStyle
    local prefixColor = isVenomforged and VENOMFORGED_TEXT_COLOR or style.code
    return FormatUpgradePrefix(label, link, prefixColor), true, style
end

local function SafeGetItemSetID(entry)
    if entry.setID ~= nil then return entry.setID end
    local ok, name, _, _, _, _, _, _, _, _, _, _, _, _, _, _, setID = pcall(GetItemInfoAPI, entry.link)
    setID = Readable(setID)
    if ok and Readable(name) then
        entry.setID = type(setID) == "number" and setID > 0 and setID or false
        return entry.setID
    end
end

local function SafeGetItemSetName(setID)
    if (not setID) then return end
    local ok, name = pcall(GetItemSetInfoAPI, setID)
    if (ok and type(name) == "string" and name ~= "") then
        return name
    end
end

local setPieceCounts = {}
local function GetItemSetMaxPieces(setID, equippedCount)
    local maxPieces = equippedCount or 0
    if (not setID) then
        return maxPieces
    end

    local count = setPieceCounts[setID]
    if count then return max(maxPieces, count) end
    local ok, items = pcall(GetLootJournalItemSetItemsAPI, setID)
    if (not ok or type(items) ~= "table") then
        return maxPieces
    end

    local invTypes, invTypeCount = {}, 0
    for _, item in ipairs(items) do
        local invType = item and item.invType
        if (invType and not invTypes[invType]) then
            invTypes[invType] = true
            invTypeCount = invTypeCount + 1
        end
    end

    if invTypeCount > 0 then setPieceCounts[setID] = invTypeCount end
    return max(maxPieces, invTypeCount)
end

local function GetUnitItemSetSummary(slotCache)
    local sets = {}
    for _, slot in ipairs(slots) do
        local info = slotCache and slotCache[slot.index]
        local level, link = info and info.level, info and info.link
        if (link and level and level > 0) then
            local setID = SafeGetItemSetID(info)
            if (setID) then
                local setInfo = sets[setID]
                if (not setInfo) then
                    setInfo = { id = setID, count = 0 }
                    sets[setID] = setInfo
                end
                setInfo.count = setInfo.count + 1
            end
        end
    end

    local best
    for _, setInfo in pairs(sets) do
        if (not best or setInfo.count > best.count) then
            best = setInfo
        end
    end
    if (not best) then return end

    local name = SafeGetItemSetName(best.id)
    if (not name) then return end

    return name, best.count, GetItemSetMaxPieces(best.id, best.count)
end

-- The label and secondary-stat cells share the same flat border.
local function borderSpec(square)
    local padding = square and 1 or 4
    return {
        insets = {top = padding, bottom = padding, left = padding, right = padding},
        edgeSize = square and 1 or 16,
        edgeFile = square and [[Interface\Buttons\WHITE8X8]] or [[Interface\Tooltips\UI-Tooltip-Border]],
        bgFile = [[Interface\Tooltips\UI-Tooltip-Background]],
        tileSize = 8, tile = true,
    }
end
local flatBorder, tooltipBorder = borderSpec(true), borderSpec(false)

--創建面板
local function GetInspectItemListFrame(parent)
    if (not parent.inspectFrame) then
        local itemfont = "ChatFontNormal"
        local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        local height = parent:GetHeight()
        if (height < 424) then
            height = 424
        end
        frame.backdrop = tooltipBorder
        frame:SetSize(160, height)
        frame:SetFrameLevel(0)
        frame:SetPoint("TOPLEFT", parent, "TOPRIGHT", 0, 0)
        if (not ns.Skin.Shell(frame)) then
            frame:SetBackdrop(frame.backdrop)
            frame:SetBackdropColor(0, 0, 0, 0.8)
            frame:SetBackdropBorderColor(0.6, 0.6, 0.6)
        end
        frame.portrait = CreateFrame("Frame", nil, frame, "GarrisonFollowerPortraitTemplate")
        frame.portrait:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -16)
        frame.portrait:SetScale(0.8)
        frame.title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLargeOutline")
        frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 66, -18)
        frame.setSummary = frame:CreateFontString(nil, "ARTWORK", itemfont)
        frame.setSummary:SetPoint("TOPLEFT", frame, "TOPLEFT", 66, -42)
        frame.setSummary:SetFont(frame.setSummary:GetFont(), 14, "THINOUTLINE")
        frame.setSummary:SetTextColor(1, 0.82, 0)
        ns.Skin.Font(frame.title, "sidebarTitle")
        ns.Skin.Font(frame.setSummary, "sidebarBody")

        local itemframe
        local fontsize = GetLocale():sub(1,2) == "zh" and 12 or 9
        --偶數個實體像素的行距，避免相鄰行的中心交替落在半像素上。
        local rowHeight = ns.Skin.Pixel(min((height-82)/#slots,28) / 2, frame, "floor") * 2
        for i, v in ipairs(slots) do
            itemframe = CreateFrame("Button", nil, frame, "BackdropTemplate")
            itemframe:SetSize(120, rowHeight)
            itemframe.index = v.index
            itemframe.backdrop = flatBorder
            if (i == 1) then
                itemframe:SetPoint("TOPLEFT", frame, "TOPLEFT", ns.Skin.Pixel(15, frame), -ns.Skin.Pixel(70, frame))
            else
                itemframe:SetPoint("TOPLEFT", frame["item"..(i-1)], "BOTTOMLEFT")
            end
            itemframe.label = CreateFrame("Frame", nil, itemframe, "BackdropTemplate")
            itemframe.label:SetSize(38, 16)
            itemframe.label:SetPoint("LEFT")
            itemframe.label:SetBackdrop(flatBorder)
            itemframe.label:SetBackdropBorderColor(0, 0.9, 0.9, 0.2)
            itemframe.label:SetBackdropColor(0, 0.9, 0.9, 0.2)
            itemframe.label.text = itemframe.label:CreateFontString(nil, "ARTWORK")
            itemframe.label.text:SetFont(UNIT_NAME_FONT, fontsize, "THINOUTLINE")
            itemframe.label.text:SetSize(34, 16)
            itemframe.label.text:SetPoint("CENTER", 0, 0)
            itemframe.label.text:SetJustifyV("MIDDLE")
            itemframe.label.text:SetWordWrap(false)
            itemframe.slotName = v.name
            itemframe.label.text:SetText(v.name)
            itemframe.label.text:SetTextColor(0, 0.9, 0.9)
            itemframe.levelString = itemframe:CreateFontString(nil, "ARTWORK", itemfont)
            itemframe.levelString:SetPoint("LEFT", itemframe.label, "RIGHT", 4, 0)
            itemframe.levelString:SetJustifyH("LEFT")
            itemframe.levelString:SetHeight(16)
            itemframe.levelString:SetJustifyV("MIDDLE")
            itemframe.levelString:SetWordWrap(false)
            itemframe.badgeString = itemframe:CreateFontString(nil, "ARTWORK", itemfont)
            itemframe.badgeString:SetHeight(16)
            itemframe.badgeString:SetJustifyH("LEFT")
            itemframe.badgeString:SetJustifyV("MIDDLE")
            itemframe.badgeString:SetWordWrap(false)
            itemframe.itemString = itemframe:CreateFontString(nil, "ARTWORK", itemfont)
            itemframe.itemString:SetHeight(16)
            itemframe.itemString:SetWordWrap(false)
            itemframe.itemString:SetJustifyH("LEFT")
            itemframe.itemString:SetJustifyV("MIDDLE")
            itemframe.itemString:SetPoint("LEFT", itemframe.levelString, "RIGHT", 2, 0)
            ns.Skin.Font(itemframe.label.text, "sidebarBody")
            ns.Skin.Font(itemframe.levelString, "sidebarBody")
            ns.Skin.Font(itemframe.badgeString, "sidebarBody")
            ns.Skin.Font(itemframe.itemString, "sidebarBody")
            itemframe:SetScript("OnEnter", function(self)
                local r, g, b, a = self.label:GetBackdropColor()
                if (a) then self.label:SetBackdropColor(r, g, b, a+0.5) end
                if (self.link or (self.level and self.level > 0)) then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetInventoryItem(self:GetParent().unit, self.index)
                    GameTooltip:Show()
                end
            end)
            itemframe:SetScript("OnLeave", function(self)
                local r, g, b, a = self.label:GetBackdropColor()
                if (a) then self.label:SetBackdropColor(r, g, b, abs(a-0.5)) end
                GameTooltip:Hide()
            end)
            itemframe:SetScript("OnDoubleClick", function(self)
                if (self.link) then
                    ChatEdit_ActivateChat(ChatEdit_ChooseBoxForSend())
                    ChatEdit_InsertLink(self.link)
                end
            end)
            frame["item"..i] = itemframe
            LibEvent:trigger("INSPECT_ITEMFRAME_CREATED", itemframe)
        end
        
        frame.closeButton = CreateFrame("Button", nil, frame)
        frame.closeButton:SetSize(12, 12)
        frame.closeButton:SetScale(0.85)
        --EUI 風格：關閉鍵固定在右上角（層級高於 EUI 外框貼圖）
        frame.closeButton:SetFrameLevel(frame:GetFrameLevel() + 8)
        frame.closeButton:SetPoint("TOPRIGHT", -6, -6)
        frame.closeButton:SetNormalTexture("Interface\\Cursor\\Item")
        frame.closeButton:GetNormalTexture():SetTexCoord(0, 12/32, 12/32, 0)
        frame.closeButton:SetScript("OnClick", function(self)
            self:GetParent():Hide()
        end)
        ns.Skin.CloseButton(frame.closeButton)

        parent:HookScript("OnHide", function(self) frame:Hide() end)
        parent.inspectFrame = frame
        ns.RegisterInspectFonts(frame)
        LibEvent:trigger("INSPECT_FRAME_CREATED", frame, parent)
    end

    return parent.inspectFrame
end

--顯示面板
function ShowInspectItemListFrame(unit, parent, ilevel, maxLevel)
    if not parent:IsShown() or (parent.IsVisible and not parent:IsVisible()) then return end
    local frame = GetInspectItemListFrame(parent)
    --同目标重复构建时宽度只增不减：徽章/名称/宝石分批到达，重算会忽宽忽窄
    local guid = UnitGUID and Readable(UnitGUID(unit))
    local green = GetLocale():sub(1, 2) == "zh" and QFXGearBriefDB and QFXGearBriefDB.ShowPluginGreenState
    local db = QFXGearBriefDB or {}
    local levelKey = unit == "player" and "CharacterListLevel" or "InspectListLevel"
    local trackKey = unit == "player" and "ShowUpgradeInfo" or "InspectListTrack"
    local showLevel = db.EnableItemLevel ~= false and db[levelKey] ~= false
    local showTrack = db.EnableUpgradeProgress ~= false and db[trackKey] ~= false
    local sameView = frame.showLevel == showLevel and frame:IsShown() and guid ~= nil and frame.guid == guid and frame.green == green
    frame.guid, frame.green, frame.showLevel = guid, green, showLevel
    local class = select(2, UnitClass(unit))
    if issecretvalue and issecretvalue(class) then class = nil end
    local color = RAID_CLASS_COLORS[class] or NORMAL_FONT_COLOR
    frame.unit = unit
    local recommendations = ns.Recommendations
    frame.recommendationData = recommendations and recommendations:SidebarData(unit) or nil
    frame.portrait:SetLevel(Readable(UnitLevel(unit)) or 0)
    frame.portrait.PortraitRingQuality:SetVertexColor(color.r, color.g, color.b)
    frame.portrait.LevelBorder:SetVertexColor(color.r, color.g, color.b)
    SetPortraitTexture(frame.portrait.Portrait, unit)
    frame.title:SetText(Readable(UnitName(unit)) or "")
    frame.title:SetTextColor(color.r, color.g, color.b)
    frame.setSummary:SetText("")
    frame.setSummary:Hide()
    local _, name, level, link, quality
    local itemframe, mframe, oframe
    local width = max(160, floor(frame.title:GetStringWidth()) + 70)
    --槽位数据缓存（面板复用、观察新人时覆盖，天然有界）
    frame.slotCache = frame.slotCache or {}
    frame.itemStats = frame.itemStats or {}
    for key in pairs(frame.itemStats) do frame.itemStats[key] = nil end
    frame.itemLevel = Readable(ilevel)
    for i, v in ipairs(slots) do
        local entry = frame.slotCache[v.index] or {}
        _, level, name, link, quality = LibItemInfo:GetUnitItemInfo(unit, v.index, frame.itemStats, entry)
        level, name, link, quality = Readable(level), Readable(name), Readable(link), Readable(quality)
        level = type(level) == "number" and level or 0
        --完整裝備連結保留寶石和製作品質。舊版物品庫沒有 slot 輸出。
        if entry.inventoryLink == nil then entry.inventoryLink = Readable(GetInventoryItemLink(unit, v.index)) or false end
        link = entry.inventoryLink or link
        entry.inventoryLink = nil
        if entry.link ~= link then entry.setID, entry.upgradeText, entry.upgradeLevelColor = nil, nil, nil end
        entry.level, entry.name, entry.link, entry.quality = level, name, link, quality
        frame.slotCache[v.index] = entry
        itemframe = frame["item"..i]
        entry.row = itemframe
        itemframe.name = name
        itemframe.link = link
        itemframe.level = level
        itemframe.quality = quality
        itemframe.badgeString:SetText("")
        itemframe.badgeRanked = nil
        local levelColor = QualityStyle(quality)
        if (level > 0) then
            itemframe.levelString:SetText(format("%d", floor(level)))
            local text
            if link then
                --配色始终解析升级轨道；设置只决定是否把轨道文字拼到装备名前。
                text = entry.upgradeText
                levelColor = entry.upgradeLevelColor
                if not text then
                    local resolved
                    text, resolved, levelColor = BuildInspectItemText(link, name, quality)
                    if resolved then
                        entry.upgradeText, entry.upgradeLevelColor = text, levelColor
                    end
                end
                if not showTrack then
                    text = link or name or ""
                end
            else
                text = name or ""
            end
            levelColor = levelColor or QualityStyle(quality)
            local gearSlots = frame.recommendationData and frame.recommendationData.gearSlots
            if (recommendations) then
                local badge, ranked = recommendations:GearBadge(gearSlots, v.index, link)
                if (badge) then
                    itemframe.badgeString:SetText("[" .. badge .. "]")
                    itemframe.badgeRanked = ranked
                    if (ranked) then
                        itemframe.badgeString:SetTextColor(0.25, 1, 0.35)
                    else
                        itemframe.badgeString:SetTextColor(0.55, 0.55, 0.55)
                    end
                end
            end
            itemframe.itemString:SetText(ns.Skin.InlineQualityIcons(text, 11))
        else
            itemframe.levelString:SetText("")
            itemframe.itemString:SetText("")
        end
        itemframe.levelColor = levelColor
        itemframe.levelString:SetTextColor(levelColor.r, levelColor.g, levelColor.b)
        if (v.index == 16) then
            mframe = itemframe
            mframe:SetAlpha(1)
        elseif (v.index == 17) then
            oframe = itemframe
            oframe:SetAlpha(1)
        end
        LibEvent:trigger("INSPECT_ITEMFRAME_UPDATED", itemframe)
    end
    if (QFXGearBriefDB and QFXGearBriefDB.ShowInspectItemSetSummary) then
        local setName, equippedCount, maxPieces = GetUnitItemSetSummary(frame.slotCache)
        if (setName and equippedCount and maxPieces and maxPieces > 0) then
            frame.setSummary:SetText(format("%s (%d/%d)", setName, equippedCount, maxPieces))
            frame.setSummary:Show()
            width = max(width, floor(frame.setSummary:GetStringWidth()) + 70)
        end
    end
    if (mframe and oframe and (mframe.quality == 6 or oframe.quality == 6)) then
        level = max(mframe.level, oframe.level)
        if mframe.link then
            mframe.levelString:SetText(format("%d", floor(level)))
        end
        if oframe.link then
            oframe.levelString:SetText(format("%d", floor(level)))
        end
    end
    if (mframe and mframe.level <= 0) then
        mframe:SetAlpha(0.4)
    end
    if (oframe and oframe.level <= 0) then
        oframe.link = nil
        oframe:SetAlpha(0.4)
    end
    --装等保持单个字符串和原生字距，不再拆成独立数字格；其余列顺序与间距保持原样。
    local pixel = ns.Skin.Pixel
    local scale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
    local labelWidth, badgeWidth, levelWidthRaw = 0, 0, 0
    local function RegionWidth(region)
        local measureWidth = region.GetUnboundedStringWidth or region.GetStringWidth
        return measureWidth(region)
    end
    for i in ipairs(slots) do
        local row = frame["item"..i]
        labelWidth = max(labelWidth, row.prefixWidth or (row.label.text:GetStringWidth() + 4))
        badgeWidth = max(badgeWidth, RegionWidth(row.badgeString))
        levelWidthRaw = max(levelWidthRaw, RegionWidth(row.levelString))
    end
    -- 预留三位数字的宽度，避免装备数据陆续加载时名称列左右跳动。
    local measure = frame.item1.levelString
    local measureText = measure:GetText()
    measure:SetText("999")
    levelWidthRaw = max(levelWidthRaw, RegionWidth(measure))
    measure:SetText(measureText or "")
    local levelWidth = showLevel and pixel(levelWidthRaw, frame, "ceil", scale) or 0
    badgeWidth = pixel(badgeWidth, frame, "ceil", scale)
    local levelX = pixel(labelWidth + 4, frame, nil, scale)
    local badgeX = pixel(levelX + levelWidth + (showLevel and 3 or 0), frame, nil, scale)
    local nameX = pixel(badgeX + badgeWidth + (badgeWidth > 0 and 4 or 0), frame, nil, scale)
    local layout = frame.rowLayout
    local reposition = not layout or layout.labelWidth ~= labelWidth or layout.badgeX ~= badgeX
        or layout.badgeWidth ~= badgeWidth or layout.levelWidth ~= levelWidth or layout.nameX ~= nameX
    if reposition then
        frame.rowLayout = {labelWidth = labelWidth, badgeX = badgeX, badgeWidth = badgeWidth,
            levelWidth = levelWidth, nameX = nameX}
    end
    for i in ipairs(slots) do
        local row = frame["item"..i]
        local itemString = row.itemString
        local measureWidth = itemString.GetUnboundedStringWidth or itemString.GetStringWidth
        local nameWidth = pixel(min(260, measureWidth(itemString)), frame, "ceil", scale)
        if reposition then
            row.label:SetWidth(labelWidth)
            row.label.text:SetWidth(labelWidth - 4)
            if showLevel then row.levelString:Show() else row.levelString:Hide() end
            row.levelString:SetWidth(levelWidth)
            row.levelString:ClearAllPoints()
            row.levelString:SetPoint("LEFT", row, "LEFT", levelX, 0)
            row.badgeString:SetWidth(badgeWidth)
            row.badgeString:ClearAllPoints()
            row.badgeString:SetPoint("LEFT", row, "LEFT", badgeX, 0)
            itemString:ClearAllPoints()
            itemString:SetPoint("LEFT", row, "LEFT", nameX, 0)
        end
        if row.nameWidth ~= nameWidth then
            row.nameWidth = nameWidth
            itemString:SetWidth(nameWidth)
        end
        local rowWidth = nameX + nameWidth
        if row.width ~= rowWidth then
            row.width = rowWidth
            row:SetWidth(rowWidth)
        end
        width = max(width, rowWidth)
    end
    local newWidth = width + 36
    if (sameView) then
        newWidth = max(newWidth, frame.gemBaseWidth or 0)
    end
    frame.gemBaseWidth = newWidth
    frame:SetWidth(newWidth)
    frame:Show()

    LibEvent:trigger("INSPECT_FRAME_SHOWN", frame, parent, ilevel)
    if (not ns.Skin.IsEnabled()) then
        frame:SetBackdrop(frame.backdrop)
        frame:SetBackdropColor(0, 0, 0, 0.9)
        frame:SetBackdropBorderColor(color.r, color.g, color.b)
    end

    return frame
end


--裝備變更時
LibEvent:attachEvent("UNIT_INVENTORY_CHANGED", function(self, unit)
    if (InspectFrame and InspectFrame.unit and InspectFrame.unit == unit) then
        ReInspect(unit)
    end
end)

--@see InspectCore.lua 
LibEvent:attachTrigger("UNIT_INSPECT_READY, UNIT_REINSPECT_READY", function(self, data)
    if QFXGearBriefDB and (not QFXGearBriefDB.EnableGearLists or not QFXGearBriefDB.ShowInspectItemSheet) then return end
    local guid = InspectFrame and InspectFrame.unit and Readable(UnitGUID(InspectFrame.unit))
    if guid and guid == data.guid then
        local frame = ShowInspectItemListFrame(InspectFrame.unit, InspectFrame, data.ilevel, data.maxLevel)
        LibEvent:trigger("INSPECT_FRAME_COMPARE", frame)
    end
end)

--設置邊框
LibEvent:attachTrigger("INSPECT_FRAME_SHOWN", function(self, frame, parent, ilevel)
    if (ns.Skin.IsEnabled()) then
        frame:SetPoint("TOPLEFT", parent, "TOPRIGHT", 0, 0)
        return
    end
    local square = QFXGearBriefDB and QFXGearBriefDB.ShowInspectAngularBorder
    frame.backdrop = square and flatBorder or tooltipBorder
    frame:SetPoint("TOPLEFT", parent, "TOPRIGHT", square and 2 or 0, 0)
end)

--高亮橙裝和武器
LibEvent:attachTrigger("INSPECT_ITEMFRAME_UPDATED", function(self, itemframe)
    local r, g, b = 0, 0.9, 0.9
    if (QFXGearBriefDB and QFXGearBriefDB.ShowInspectColoredLabel) then
        if (itemframe.quality and itemframe.quality > 4) then
            r, g, b = GetItemQualityColorAPI(itemframe.quality)
        elseif (itemframe.name and not itemframe.link) then
            r, g, b = 0.9, 0.8, 0.4
        elseif (not itemframe.link) then
            r, g, b = 0.5, 0.5, 0.5
        end
    end
    itemframe.label:SetBackdropBorderColor(r, g, b, 0.2)
    itemframe.label:SetBackdropColor(r, g, b, 0.2)
    itemframe.label.text:SetTextColor(r, g, b)
end)

--自己裝備列表
LibEvent:attachTrigger("INSPECT_FRAME_COMPARE", function(self, frame)
    if (not frame) then return end
    if (QFXGearBriefDB and QFXGearBriefDB.ShowOwnFrameWhenInspecting) then
        local _, ilevel, _, _, _, maxLevel = LibItemInfo:GetUnitItemLevel("player")
        local playerFrame = ShowInspectItemListFrame("player", frame, ilevel, maxLevel)
        if (frame.statsFrame) then
            frame.statsFrame:SetParent(playerFrame)
        end
    else
        if frame.inspectFrame then frame.inspectFrame:Hide() end
        if frame.statsFrame then frame.statsFrame:SetParent(frame) end
    end
    if (frame.statsFrame) then
        frame.statsFrame:ClearAllPoints()
        frame.statsFrame:SetPoint("TOPLEFT", frame.statsFrame:GetParent(), "TOPRIGHT", 1, -1)
    end
end)


----------------
--   Player   --
----------------

local function UpdateCharacterSheet()
    local frame = PaperDollFrame.inspectFrame
    if QFXGearBriefDB and (not QFXGearBriefDB.EnableGearLists or not QFXGearBriefDB.ShowCharacterItemSheet) then
        if frame then frame:Hide() end
        return
    end
    if not PaperDollFrame:IsShown() or (PaperDollFrame.IsVisible and not PaperDollFrame:IsVisible()) then return end
    local _, ilevel, _, _, _, maxLevel = LibItemInfo:GetUnitItemLevel("player")
    ShowInspectItemListFrame("player", PaperDollFrame, ilevel, maxLevel)
end

PaperDollFrame:HookScript("OnShow", UpdateCharacterSheet)
LibEvent:attachEvent("PLAYER_EQUIPMENT_CHANGED", UpdateCharacterSheet)

-- Repaint only open views. A manually closed list stays closed until its own switch is enabled.
local pending
local function RefreshLists(_, key)
    if InCombatLockdown() then
        pending = pending or {}
        pending[key] = true
        return
    end
    local own = PaperDollFrame.inspectFrame
    local shared = key:match("^CharacterList") or key == "ShowUpgradeInfo" or key == "EnableItemLevel"
        or key == "EnableGems" or key == "EnableEnchants" or key == "EnableUpgradeProgress"
        or key == "ShowInspectItemSetSummary" or key == "ShowInspectAngularBorder" or key == "ShowInspectColoredLabel"
    if key == "EnableGearLists" or key == "ShowCharacterItemSheet" or (shared and own and own:IsShown()) then
        if own then own.gemBaseWidth = nil end
        UpdateCharacterSheet()
    end
    if key == "ShowCharacterItemSheet" or not InspectFrame then return end
    local frame = InspectFrame.inspectFrame
    if not QFXGearBriefDB.EnableGearLists or not QFXGearBriefDB.ShowInspectItemSheet then
        if frame then frame:Hide() end
        return
    end
    if not InspectFrame:IsShown() or (InspectFrame.IsVisible and not InspectFrame:IsVisible()) then return end
    if key ~= "ShowInspectItemSheet" and key ~= "EnableGearLists" and not (frame and frame:IsShown()) then return end
    local unit = Readable(InspectFrame.unit)
    local guid = unit and Readable(UnitGUID(unit))
    if not guid then return end
    local data = ns.CachedInspection and ns.CachedInspection(guid)
    local level = data and data.ilevel or (frame and frame.guid == guid and frame.itemLevel)
    if not level then
        -- The list may have been disabled for the entire inspection.
        local missing, current = LibItemInfo:GetUnitItemLevel(unit)
        if missing ~= 0 or not current or current <= 0 then return end
        level = current
    end
    if frame then frame.gemBaseWidth = nil end
    frame = ShowInspectItemListFrame(unit, InspectFrame, level, data and data.maxLevel)
    LibEvent:trigger("INSPECT_FRAME_COMPARE", frame)
end
LibEvent:attachTrigger("SIDEBAR_DISPLAY_CHANGED", RefreshLists)
LibEvent:attachTrigger("ITEMLEVEL_DISPLAY_CHANGED", function(_, key)
    if key == "EnableItemLevel" then RefreshLists(nil, key) end
end)
LibEvent:attachEvent("PLAYER_REGEN_ENABLED", function()
    if not pending then return end
    local changes = pending
    pending = nil
    for key in pairs(changes) do RefreshLists(nil, key) end
end)
