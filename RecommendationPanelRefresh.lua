-- Update existing widgets. Only the panel builder allocates controls.
local _, ns = ...
local R = ns.Recommendations
local L = R.L
local progressLimit = 1.3

local function RefreshHeader(self, panel)
    self.personal=self.owner.unit == "player"
    local specID,name,icon=self.C.Spec(self.owner.unit)
    local classCoords=self.C.ClassIcon(self.owner.unit)
    if classCoords then
        panel.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        panel.icon:SetTexCoord(unpack(classCoords))
    else
        panel.icon:SetTexture(icon or 134400)
        panel.icon:SetTexCoord(0,1,0,1)
    end
    panel.title:SetText((name or "—") .. " · " .. L.title)
    self.data,self.reason=self:GetData(specID,self.mode)
    local data=self.data
    local updated=data and data.updatedAt
    if updated then
        local text=tostring(updated):gsub("T"," "):sub(1,16)
        panel.updated:SetText(L.updated..": "..text)
    else
        panel.updated:SetText("")
    end
    panel.status:SetText(self.reason or "")
    if self.reason then panel.status:Show() else panel.status:Hide() end
    for mode, button in pairs(panel.tabs) do
        if mode == self.mode then button:LockHighlight() else button:UnlockHighlight() end
    end
    return specID
end

local function RefreshStats(self, panel, data, specID)
    local ratings
    if data then
        if self.personal then
            ratings=self.C.Ratings()
        elseif self.owner then
            ratings=self.C.InspectRatings(self.owner.unit)
        end
    end
    local editorSpecID = self.personal and data and specID or nil
    local positions = panel:RefreshStatOrder(data, editorSpecID, self.mode)
    for _,row in ipairs(panel.stats) do
        local position = positions[row.key]
        if position ~= row.statPosition then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 150, -280 + panel.centerOffsetY - (position - 1) * 36)
            row.statPosition = position
        end
        row:SetShown(data ~= nil)
        local custom = self:GetStatTarget(editorSpecID, self.mode, row.key)
        local label,median,current,diff,target=self:StatDisplay(row.key,data,ratings and ratings[row.key],custom)
        row.median,row.current,row.target,row.customTarget=median,current,target,custom
        row.text:SetText(label)
        if diff and diff>=0 then row.text:SetTextColor(0.25,1,0.35)
        elseif diff then row.text:SetTextColor(1,0.85,0.2)
        else row.text:SetTextColor(1,1,1) end
        local c=row.color
        row.barFill:SetColorTexture(c[1],c[2],c[3],1)
        local hasTarget = target ~= nil and target > 0
        local completion = hasTarget and current and current / target or nil
        row.completion = completion
        local width = row.barBg:GetWidth()
        local showFill = completion ~= nil and completion > 0
        row.barFill:SetShown(showFill)
        if showFill then
            row.barFill:SetWidth(width * math.min(completion, progressLimit) / progressLimit)
        end
        row.barMarker:SetShown(hasTarget)
        row.barMarkerOutline:SetShown(hasTarget and custom ~= nil)
        if hasTarget then
            row.barMarker:ClearAllPoints()
            row.barMarker:SetPoint("CENTER",row.barBg,"LEFT",width/progressLimit,0)
            if custom then
                row.barMarker:SetColorTexture(unpack(self.customStatTargetColor))
            else
                row.barMarker:SetColorTexture(1,1,1,1)
            end
        end
    end
end

local function RefreshGems(self, panel, data)
    local gemList={}
    local gemTables=data and data.gemTables
    if gemTables then
        for _,key in ipairs({"primaryGems","secondaryGems"}) do
            local list=gemTables[key]
            if list then
                for i=1,2 do
                    if list[i] then gemList[#gemList+1]={entry=list[i],list=list} end
                end
            end
        end
    end
    if #gemList==0 then
        for _,entry in ipairs(data and data.gems or {}) do
            gemList[#gemList+1]={entry=entry}
        end
    end
    panel.gemTitle:SetText(#gemList>0 and L.gems or "")
    for i,gem in ipairs(panel.gems) do
        local g=gemList[i]
        if g then
            local entry=g.entry
            local name, link, icon=self:Item(entry.itemID)
            gem.itemID=entry.itemID
            gem.name=entry.name
            gem.link=link
            gem.list=g.list
            gem.icon:SetTexture(icon or 134400)
            gem:Show()
        else
            gem.itemID=nil
            gem.list=nil
            gem:Hide()
        end
    end
end

local function RefreshTraits(self, panel, data)
    local omnium=data and data.omnium
    local talents=omnium and omnium.talents
    local selectedRunes={}
    if talents then
        local byRow={}
        for _,t in ipairs(talents) do
            local rowKey=t.row or 0
            if t.selected and not byRow[rowKey] then byRow[rowKey]=t end
        end
        for rowKey=0,7 do
            if byRow[rowKey] then selectedRunes[#selectedRunes+1]=byRow[rowKey] end
        end
    end
    local traitSelection
    if self.personal and talents then
        local wanted={}
        for _,t in ipairs(talents) do
            if t.spellId then wanted[self.C.OmniumTraitID(t.spellId)]=true end
        end
        traitSelection=self.C.TraitSelection(wanted)
    end
    local shown=math.min(#selectedRunes,#panel.omniumIcons)
    local totalWidth=28*shown-6
    local startX=150+(260-totalWidth)/2
    for i,icon in ipairs(panel.omniumIcons) do
        local spell=selectedRunes[i]
        if spell then
            icon.spell=spell
            icon.icon:SetTexture(self.C.SpellTexture(spell.spellId,spell.icon) or 134400)
            icon:ClearAllPoints()
            icon:SetPoint("TOPLEFT",startX+(i-1)*28,-488+panel.centerOffsetY)
            local mark=""
            if self.personal then
                if traitSelection then
                    if traitSelection[self.C.OmniumTraitID(spell.spellId)] then
                        mark=L.spellOn
                        icon.mark:SetTextColor(0.25,1,0.35)
                    else
                        local anyInRow=false
                        for _,t in ipairs(talents or {}) do
                            if t.row==spell.row and traitSelection[self.C.OmniumTraitID(t.spellId)] then anyInRow=true break end
                        end
                        if anyInRow then
                            mark=L.spellOff
                            icon.mark:SetTextColor(1,0.3,0.3)
                        end
                    end
                elseif self.C.SpellSelected(spell.spellId) then
                    mark=L.spellOn
                    icon.mark:SetTextColor(0.25,1,0.35)
                end
            end
            icon.mark:SetText(mark)
            icon:Show()
        else
            icon.spell=nil
            icon.mark:SetText("")
            icon:Hide()
        end
    end
end

local function RefreshConsumables(self, panel, data, specID)
    local consumables=data and self:GetConsumables(specID,self.mode,data.seasonID)
    local details = {}
    local function ItemDetails(itemID)
        if not self.C.Number(itemID) or itemID <= 0 then return {} end
        local info = details[itemID]
        if not info then
            local name, link, icon, quality = self:Item(itemID)
            info = {name = name, link = link, icon = icon, quality = quality}
            if name then info.atlas = self.C.CraftedQualityAtlas(itemID, link) end
            details[itemID] = info
        end
        return info
    end
    local function ItemLabel(itemID, item)
        return item.name or string.format(L.itemLoading, itemID)
    end
    for _,col in ipairs(panel.consumableColumns) do
        local list
        if col.def.kind=="embellishment" then
            list=data and data.embellishments or {}
        else
            list=consumables and consumables.consumables and consumables.consumables[col.def.key] or {}
        end
        for i,row in ipairs(col.rows) do
            local entry=list[i]
            row.choices=list
            row.link=nil
            row.icon:SetTexture(134400)
            row.icon2:Hide()
            row.quality:Hide()
            row.name:SetTextColor(1,1,1)
            if not entry then
                row.name:SetText("—")
                row.rate:SetText("")
            elseif col.def.kind=="embellishment" then
                local item = ItemDetails(entry.itemID)
                row.link = item.link
                row.icon:SetTexture(item.icon or 134400)
                row.name:SetText((not entry.itemID2 and not entry.duplicate and item.name) or self:EmbellishmentName(entry))
                row.rate:SetText(string.format("%.1f%%", (entry.usage or 0)*100))
            else
                local item = ItemDetails(entry.itemID)
                row.link = item.link
                row.icon:SetTexture(item.icon or 134400)
                local label
                if entry.itemID2 then
                    local second = ItemDetails(entry.itemID2)
                    row.icon2:SetTexture(second.icon or 134400)
                    row.icon2:Show()
                    row.link = second.link or row.link
                    label = (entry.itemID and ItemLabel(entry.itemID, item) or self:EffectLabel(entry))
                        .. " + " .. ItemLabel(entry.itemID2, second)
                elseif self.C.Number(entry.itemID) and entry.itemID > 0 then
                    label = ItemLabel(entry.itemID, item)
                else
                    label = self:EffectLabel(entry)
                end
                row.name:SetText(label)
                row.rate:SetText(string.format("%.1f%%", (entry.usage or 0)*100))
            end
            if entry and entry.itemID then
                local item = ItemDetails(entry.itemID)
                local colors = ITEM_QUALITY_COLORS and item.quality and ITEM_QUALITY_COLORS[item.quality]
                if colors and colors.color then row.name:SetTextColor(colors.color.r, colors.color.g, colors.color.b) end
                if item.atlas then
                    row.quality:SetAtlas(item.atlas)
                    row.quality:Show()
                end
            end
        end
    end
    local weaponBuff=consumables and consumables.consumables and consumables.consumables.weaponOil
    local wbRow=panel.weaponBuff
    wbRow.choices=weaponBuff or {}
    wbRow.link=nil
    local wbTop=weaponBuff and weaponBuff[1]
    if wbTop and wbTop.itemID then
        local item = ItemDetails(wbTop.itemID)
        wbRow.link = item.link
        wbRow.icon:SetTexture(item.icon or 134400)
        wbRow:Show()
    else
        wbRow:Hide()
    end
end

local function RefreshGear(self, panel, data)
    local equipped={}
    if data then
        for _,slot in ipairs(self.slots) do
            local id=self.C.EquippedID(slot[1], self.owner and self.owner.slotCache)
            if id then equipped[slot[1]]=id end
        end
    end
    local owned = {}
    for _,row in ipairs(panel.gear) do self:RenderGear(row, equipped, owned) end
end

function R:Refresh(areas)
    local panel = self.panel
    if not panel or not panel:IsShown() or not self.owner then return end
    if InCombatLockdown() then self.dirty = true; return end

    local full = not areas or areas.full or self.dirty or panel.renderedOwner ~= self.owner
        or panel.renderedMode ~= self.mode or panel.renderedUnit ~= self.owner.unit
    self.dirty = nil
    if full then
        panel.renderedSpec = RefreshHeader(self, panel)
        panel.renderedOwner, panel.renderedMode, panel.renderedUnit = self.owner, self.mode, self.owner.unit
    end
    local data, specID = self.data, panel.renderedSpec
    if full or areas.stats then RefreshStats(self, panel, data, specID) end
    if full then RefreshGems(self, panel, data) end
    if full or areas.traits then RefreshTraits(self, panel, data) end
    if full then RefreshConsumables(self, panel, data, specID) end
    if full or areas.gear then RefreshGear(self, panel, data) end
    self:Layout()
end
