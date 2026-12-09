
---------------------------
-- 显示装备绿字前缀
---------------------------

local LibEvent = LibStub:GetLibrary("LibEvent.7000")

local _, ns = ...
local GetItemStats = C_Item and C_Item.GetItemStats or GetItemStats

local locale = GetLocale():sub(1,2)

local shown = {
    ITEM_MOD_HASTE_RATING_SHORT     = { r=0.9, g=0.9, b=0   },
    ITEM_MOD_MASTERY_RATING_SHORT   = { r=0,   g=0.9, b=0.1 },
    ITEM_MOD_CRIT_RATING_SHORT      = { r=0.9, g=0.3, b=0.1 },
    ITEM_MOD_VERSATILITY            = { r=0,   g=0.9, b=0.8 },
}

local function strsubutf8(s, i, j)
    local bytes = strlen(s)
    local startByte = 1
    local endByte = bytes
    local len = 0
    local pos = 1
    local b
    while pos <= bytes do
        len = len + 1
        if (len == i) then startByte = pos end
        b = string.byte(s, pos)
        if (b >= 240) then
            pos = pos + 4
        elseif (b >= 224) then
            pos = pos + 3
        elseif (b >= 192) then
            pos = pos + 2
        else
            pos = pos + 1
        end
        if (len == j) then
            endByte = pos - 1
            break
        end
    end
    return strsub(s, startByte, endByte)
end

local function IsGreenStateEnabled()
    if (locale ~= "zh") then
        return false
    elseif (InspectForEllesmereUIDB) then
        return InspectForEllesmereUIDB.ShowPluginGreenState
    end
end

local backdrop = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = true, tileSize = 8, edgeSize = 1,
    insets = {left = 1, right = 1, top = 1, bottom = 1},
}

LibEvent:attachTrigger("INSPECT_ITEMFRAME_UPDATED", function(_, row)
    if not IsGreenStateEnabled() then
        if row.prefixWidth then
            row.prefixWidth = nil
            row.label.text:SetText(row.slotName)
            row.label:Show()
            for key in pairs(shown) do row[key]:Hide() end
        end
        return
    end

    if not row.prefixWidth then
        row.prefixWidth = 68
        row.label.text:SetText("")
        row.label:Hide()
        local index = 0
        for key, color in pairs(shown) do
            local stat = row[key]
            if not stat then
                stat = CreateFrame("Frame", nil, row, "BackdropTemplate")
                stat:SetSize(16, 14)
                stat:SetPoint("LEFT", index * 17, 0)
                stat:SetBackdrop(backdrop)
                stat:SetBackdropBorderColor(color.r, color.g, color.b, 0.25)
                stat:SetBackdropColor(0, 0, 0, 0.5)
                stat.text = stat:CreateFontString(nil, "ARTWORK")
                stat.text:SetFont(UNIT_NAME_FONT, 12)
                stat.text:SetPoint("CENTER")
                stat.text:SetText(strsubutf8(_G[key] or key, 1, 1))
                stat.text:SetTextColor(color.r, color.g, color.b)
                stat.text:SetShadowOffset(-1, -1)
                stat.text:SetShadowColor(0, 0, 0, 0.9)
                row[key] = stat
            end
            stat:Show()
            index = index + 1
        end
    end

    local stats
    if type(row.link) == "string" then
        stats = ns.Readable(GetItemStats(row.link))
        if type(stats) ~= "table" or (issecrettable and issecrettable(stats)) then stats = nil end
    end
    for key in pairs(shown) do
        row[key]:SetAlpha(stats and ns.Readable(stats[key]) and 1 or 0.05)
    end
end)

LibEvent:attachTrigger("INSPECT_GREEN_STATE_CHANGED", function()
    if ns.Recommendations then ns.Recommendations:RefreshSidebars() end
end)
