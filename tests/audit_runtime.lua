-- Cross-class statistics, restricted values and independent asynchronous item updates.
local locale = ...
function GetLocale() return locale end
local secret = {}
function issecretvalue(value) return rawequal(value,secret) end
function issecrettable() return false end
local clock, restricted, ready = 0, false, false
function GetTime() return clock end
function time() return 100 end
function InCombatLockdown() return false end
min,max,floor,abs = math.min,math.max,math.floor,math.abs
tinsert,tremove,format = table.insert,table.remove,string.format
strmatch=string.match
STANDARD_TEXT_FONT="stock.ttf"
for _,key in ipairs({"ITEM_MOD_INTELLECT_SHORT","ITEM_MOD_STRENGTH_SHORT","ITEM_MOD_AGILITY_SHORT",
    "ITEM_MOD_STAMINA_SHORT","STAT_HASTE","STAT_MASTERY","STAT_CRITICAL_STRIKE","STAT_VERSATILITY",
    "STAT_AVOIDANCE","STAT_SPEED","STAT_LIFESTEAL","LEVEL","STAT_AVERAGE_ITEM_LEVEL","HEALTH"}) do _G[key]=key end
local frames, methods, hooks = {}, {}, {}
function methods:SetText(value) assert(not issecretvalue(value),"secret passed to statistics text");self.text=value end
function methods:GetText() return self.text end
function methods:SetTextColor(...) self.color={...} end
function methods:SetScript(event,fn) self.scripts[event]=fn end
function methods:HookScript(event,fn) self.scripts[event]=fn end
function methods:SetSize(w,h) self.width,self.height=w,h end
function methods:GetSize() return self.width or 40,self.height or 40 end
function methods:GetParent() return self.parent end
function methods:IsShown() return self.shown end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:SetShown(value) self.shown=value end
function methods:SetNormalTexture() self.normal=CreateFrame("Texture") end
function methods:GetNormalTexture() return self.normal end
function methods:CreateFontString() return CreateFrame("FontString",nil,self) end
function methods:CreateTexture() return CreateFrame("Texture",nil,self) end
for _,method in ipairs({"SetWidth","SetHeight","SetPoint","SetTexture","SetTexCoord","SetFont","SetFontObject","SetAlpha",
    "GetFontObject","SetJustifyH","SetVertexColor","EnableMouse","RegisterEvent","SetScale","SetFrameLevel"}) do
    methods[method]=function() end
end
function methods.SetFont(self,path,size,flags) self.fontPath,self.fontSize,self.fontFlags=path,size,flags end
function CreateFrame(kind,name,parent,template)
    local frame=setmetatable({parent=parent,shown=true,scripts={}}, {__index=methods})
    frames[#frames+1]=frame
    if template=="CharacterStatFrameTemplate" then
        frame.Label,frame.Value,frame.Background=CreateFrame("FontString"),CreateFrame("FontString"),CreateFrame("Texture")
    end
    return frame
end
UIParent,PaperDollFrame,CharacterFrame=CreateFrame("Frame"),CreateFrame("Frame"),CreateFrame("Frame")
function hooksecurefunc(name,fn) hooks[name]=fn end
function UnitExists() return true end
function UnitGUID() return "test-guid" end
function UnitName() return "Tester" end
function GetRealmName() return "Realm" end
local targetClass,targetSpec="WARRIOR",71
function UnitClass(unit) return "Class",unit=="player" and "MAGE" or targetClass end
function UnitLevel() return restricted and secret or 90 end
function UnitHealthMax() return restricted and secret or 10000 end
function UnitStat(unit,index) return 0, restricted and secret or index*100 end
function AbbreviateLargeNumbers(value) assert(not issecretvalue(value));return tostring(value) end
local link="|Hitem:999:8017:0:0:0|h[Equipment]|h"
local secretLink,secretStats,secretInfo=false,false,false
local reads = 0
local worn = link
function GetInventoryItemLink(_, slot) if slot == 1 then return secretLink and secret or worn end end
function GetInventoryItemID(_, slot) if slot == 1 then return secretLink and secret or (worn and 999) end end
C_Item={GetItemInfo=function()
    reads = reads + 1
    return secretInfo and secret or "Equipment",link,4,321,80,"Armor","Plate",1,"INVTYPE_HEAD",123
end, GetItemStats=function()
    if secretStats then return {ITEM_MOD_CRIT_RATING_SHORT=secret} end
    return {ITEM_MOD_CRIT_RATING_SHORT=50}
end, GetDetailedItemLevelInfo=function() return ready and 321 or nil end,
    IsEquippableItem=function() return true end,
    GetItemQualityColor=function() return 0,1,0,"ff00ff00" end}
C_SpecializationInfo={GetSpecialization=function() return 1 end,
    GetSpecializationInfo=function() return 63,"Fire",nil,123,"DAMAGER",4 end,
    GetInspectSpecialization=function() return targetSpec end}
assert(loadfile("libs/LibStub.lua"))()
assert(loadfile("libs/LibEvent.lua"))()
assert(loadfile("libs/LibSchedule.lua"))()
assert(loadfile("libs/LibItemInfo.lua"))()
local info=LibStub:GetLibrary("LibItemInfo.7000")
secretStats=true
local stats={}
info:GetStatsViaAPI(link,stats)
assert(not next(stats),"restricted item ratings are not accumulated")
secretStats=false;secretLink=true
local unknown,level=info:GetUnitItemInfo("target",1)
assert(unknown==1 and level==0,"restricted inventory is unknown and cannot be cached as an empty slot")
secretLink=false;secretInfo=true;ready=true
local _,_,name=info:GetUnitItemInfo("target",1)
assert(name==nil,"restricted item names are filtered before returning metadata")
secretInfo = false
function GetAverageItemLevel() return 650, 612.5 end
C_PaperDollInfo = {GetInspectItemLevel = function(unit) assert(unit == "target"); return 606 end}
local before = reads
local _, equipped = info:GetUnitItemLevel("player")
local snapshot = {}
local _, reused = info:GetUnitItemLevel("player", snapshot)
assert(equipped == 612.5 and reused == equipped and reads == before + 1
    and snapshot[STAT_CRITICAL_STRIKE].value == 50, "Native equipped average and the readable scan cache agree")
local _, inspected = info:GetUnitItemLevel("target")
assert(inspected == 606, "Inspection uses the client's authoritative average when available")
worn = worn:gsub("8017", "8018")
info:GetUnitItemLevel("player")
assert(reads == before + 3, "An item-instance link change invalidates the scan immediately")
worn = link
ready = false
QFXGearBriefDB={EnableItemLevel=true,EnableItemLevelOther=true}
function GuildNewsButton_SetText() end
function C_Item.GetItemLink() return link end
local completeFlyout
Item = {CreateFromItemLocation=function()
    return {ContinueOnItemLoad=function(_,callback) completeFlyout=callback end,
        GetItemLink=function() return link:gsub("8017","8019") end}
end}
CharacterHeadSlot=CreateFrame("Button")
function CharacterHeadSlot:GetID() return 1 end
local durabilitySecret = false
function GetInventoryItemDurability() return durabilitySecret and secret or 45, durabilitySecret and secret or 90 end
function methods:ClearAllPoints() end
function methods:SetFormattedText(pattern,...) self.text=string.format(pattern,...) end
function methods:SetPoint(point) self.point=point end
do
    local icons = {}
    for _, name in ipairs({"DisplayStyles","GearIcons","ItemLevel","GearDurability"}) do
        assert(loadfile(name..".lua"))("QFXGearBrief",icons)
    end
end
local events=LibStub:GetLibrary("LibEvent.7000")
assert(hooks.EquipmentFlyout_DisplayButton == nil,
    "the ALT equipment hook waits when Blizzard_EquipmentManager has not loaded yet")
function EquipmentFlyout_DisplayButton() end
events:event("ADDON_LOADED", "Blizzard_EquipmentManager")
assert(type(hooks.EquipmentFlyout_DisplayButton) == "function",
    "the ALT equipment hook installs when Blizzard_EquipmentManager loads on demand")
events:event("ADDON_LOADED", "Blizzard_EquipmentManager")
local first,second=CreateFrame("Button"),CreateFrame("Button")
hooks.SetItemButtonQuality(first,4,link)
hooks.SetItemButtonQuality(second,4,link)
assert(first.ItemLevelFrame.levelString.text=="..." and second.ItemLevelFrame.levelString.text=="...")
ready=true;clock=1
for _,frame in ipairs(frames) do if frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame,1) end end
assert(first.ItemLevelFrame.levelString.text==321 and second.ItemLevelFrame.levelString.text==321,
    "two buttons with the same pending item both receive their item levels")
QFXGearBriefDB.ShowColoredItemLevelString = true
LibStub:GetLibrary("LibEvent.7000"):trigger("ITEMLEVEL_DISPLAY_CHANGED")
assert(first.ItemLevelFrame.levelString.text == "|cff00ff00321|r"
    and second.ItemLevelFrame.levelString.text == first.ItemLevelFrame.levelString.text,
    "Changing the item-level color redraws existing buttons")
local third=CreateFrame("Button")
QFXGearBriefDB.EnableItemLevelOther=false
hooks.SetItemButtonQuality(third,4,link)
assert(not third.ItemLevelFrame)
QFXGearBriefDB.EnableItemLevelOther=true
LibStub:GetLibrary("LibEvent.7000"):trigger("ITEMLEVEL_DISPLAY_CHANGED","EnableItemLevelOther")
assert(third.ItemLevelFrame:IsShown() and third.ItemLevelFrame.levelString.text==first.ItemLevelFrame.levelString.text)
local news = {text={SetFormattedText=function(self,_,_,value) self.message=value end}}
local message="|Hitem:100:0|h[Armor]|h"
hooks.GuildNewsButton_SetText(news,nil,"%s %s","Name",message)
assert(not news.text.message)
QFXGearBriefDB.EnableItemLevelGuildNews=true
hooks.GuildNewsButton_SetText(news,nil,"%s %s","Name",message)
assert(news.text.message and news.text.message:find("321:Armor",1,true))
local fly=CreateFrame("Button")
fly.itemLocation={}
QFXGearBriefDB.EnableItemLevelAltEquipment=false
hooks.EquipmentFlyout_DisplayButton(fly)
assert(not fly.ItemLevelFrame:IsShown())
QFXGearBriefDB.EnableItemLevelAltEquipment=true
events:trigger("ITEMLEVEL_DISPLAY_CHANGED","EnableItemLevelAltEquipment")
assert(fly.ItemLevelFrame:IsShown() and fly.ItemLevelFrame.levelString.text==first.ItemLevelFrame.levelString.text)
INVTYPE_HEAD="Head"
QFXGearBriefDB.EnableSlotText=true
QFXGearBriefDB.EnableSlotTextOther=true
QFXGearBriefDB.EnableSlotTextAltEquipment=true
QFXGearBriefDB.EnableItemLevel=false
events:trigger("ITEMLEVEL_DISPLAY_CHANGED","EnableItemLevel")
for _, b in ipairs({first,fly}) do
    assert(b.ItemLevelFrame:IsShown() and not b.ItemLevelFrame.levelString:IsShown())
    assert(b.ItemLevelFrame.slotString:IsShown() and b.ItemLevelFrame.slotString.text=="Head")
end
QFXGearBriefDB.EnableSlotTextOther=false
events:trigger("ITEMLEVEL_DISPLAY_CHANGED","EnableSlotTextOther")
assert(not first.ItemLevelFrame:IsShown() and fly.ItemLevelFrame:IsShown())
QFXGearBriefDB.EnableSlotText=false
QFXGearBriefDB.EnableItemLevel=true
events:trigger("ITEMLEVEL_DISPLAY_CHANGED","EnableItemLevel")
local getLink=C_Item.GetItemLink
C_Item.GetItemLink=function() return nil end
hooks.EquipmentFlyout_DisplayButton(fly)
assert(completeFlyout and fly.ItemLevelFrame.levelString.text=="")
C_Item.GetItemLink=getLink
hooks.EquipmentFlyout_DisplayButton(fly)
completeFlyout()
assert(fly.OrigItemLink==link,"A recycled flyout ignores an earlier load callback")
fly.itemLocation=nil
hooks.EquipmentFlyout_DisplayButton(fly)
assert(not fly.OrigItemLink and fly.ItemLevelFrame.levelString.text=="","Empty flyout clears old gear")
QFXGearBriefDB.ShowGearDurability=true
events:trigger("GEAR_DURABILITY_DISPLAY_CHANGED")
local durability=CharacterHeadSlot.QFXGearBriefDurabilityFrame.text
assert(durability.text=="50%")
QFXGearBriefDB.GearDurabilityAnchorPoint="TOPLEFT"
events:trigger("ANCHOR_POINT_CHANGED","GearDurabilityAnchorPoint")
assert(durability.point=="TOPLEFT")
QFXGearBriefDB.GearDurabilityFontSize=17
events:trigger("GEAR_DURABILITY_DISPLAY_CHANGED")
assert(durability.fontSize==17 and durability.fontPath==STANDARD_TEXT_FONT,
    "durability percentage text uses its configured font size")
QFXGearBriefDB.GearDurabilityFontSize=9
events:trigger("GEAR_DURABILITY_DISPLAY_CHANGED")
assert(durability.fontSize==9,"durability font size can be changed independently of position")
do
    local writes = 0
    local oldSetFont, oldSetFormattedText = durability.SetFont, durability.SetFormattedText
    durability.SetFont = function(...) writes = writes + 1; return oldSetFont(...) end
    durability.SetFormattedText = function(...) writes = writes + 1; return oldSetFormattedText(...) end
    events:trigger("GEAR_DURABILITY_DISPLAY_CHANGED")
    assert(writes == 0 and durability.text == "50%", "unchanged durability refreshes skip font and text writes")
    durabilitySecret = true
    events:trigger("GEAR_DURABILITY_DISPLAY_CHANGED")
    assert(durability.text == "", "restricted durability values clear the label without arithmetic")
    durabilitySecret = false
    durability.SetFont, durability.SetFormattedText = oldSetFont, oldSetFormattedText
    events:trigger("GEAR_DURABILITY_DISPLAY_CHANGED")
    assert(durability.text == "50%")
end
QFXGearBriefDB.ShowGearDurability=false
events:trigger("GEAR_DURABILITY_DISPLAY_CHANGED")
assert(durability.text=="")
local oldLink = first.OrigItemLink
local otherLink = link:gsub("8017","8019")
ready=false
hooks.SetItemButtonQuality(first,4,otherLink)
assert(first.PendingItemLevelLink==otherLink)
hooks.SetItemButtonQuality(first,4,oldLink)
assert(not first.PendingItemLevelLink and first.OrigItemLink==oldLink)
hooks.SetItemButtonQuality(second,4,otherLink)
hooks.SetItemButtonQuality(second,nil,nil)
assert(not second.PendingItemLevelLink and not second.OrigItemLink)
ready=true
LibStub:GetLibrary("LibEvent.7000"):trigger("ITEMLEVEL_DISPLAY_CHANGED")
assert(second.ItemLevelFrame.levelString.text=="","cleared buttons stay empty on display changes")
local ns={Skin={Font=function() end,Panel=function() end}}
assert(loadfile("InspectCore.lua"))("QFXGearBrief",ns)
hooks.NotifyInspect("target")
ReInspect("target")
LibStub:GetLibrary("LibEvent.7000"):event("INSPECT_READY","test-guid")
local scheduler=LibStub:GetLibrary("LibSchedule.7000")
assert(scheduler:SearchTask("ReInspect:test-guid") and scheduler:SearchTask("InspectReady:test-guid"),
    "initial inspect and reinspect tasks coexist for the same unit")
local removed = 0
scheduler:AddTask({identity = "replace-test", onRemove = function() removed = removed + 1 end})
scheduler:AddTask({identity = "replace-test"}, true)
assert(removed == 1, "Overriding a scheduled task calls its removal hook exactly once")
scheduler:RemoveTask("replace-test")
scheduler:AddTask({identity = "replace-test"})
assert(scheduler:SearchTask("replace-test"), "Removal releases the identity before the next frame")

local listeners = LibStub:GetLibrary("LibEvent.7000")
local sequence = {}
listeners:attachTriggerOnce("ONCE_TEST", function()
    sequence[#sequence + 1] = "once"
    listeners:trigger("ONCE_TEST")
end)
listeners:attachTrigger("ONCE_TEST", function() sequence[#sequence + 1] = "next" end)
listeners:trigger("ONCE_TEST")
listeners:attachTrigger("ONCE_TEST", function() sequence[#sequence + 1] = "added" end)
listeners:trigger("ONCE_TEST")
assert(table.concat(sequence, ",") == "once,next,next,next,added", "Removing a listener during dispatch leaves the remaining callback order intact")
local scans={}
function info:GetUnitItemLevel(unit,values)
    scans[unit]=(scans[unit] or 0)+1
    values[STAT_CRITICAL_STRIKE]={value=100}
    return 0,321
end
assert(loadfile("InspectUnitStats.lua"))("QFXGearBrief",ns)
local panel=CreateFrame("Frame")
panel.expandButton,panel.statsFrame=CreateFrame("Button"),CreateFrame("Frame")
panel.itemStats={[STAT_CRITICAL_STRIKE]={value=50}}
panel.itemLevel=321
local function findStat(key)
    for i=1,20 do
        local row=panel.statsFrame["stat"..i]
        if row and row.shown and row.Label.text==key then return row end
    end
end
ShowInspectItemStatsFrame(panel,"target")
assert(findStat(ITEM_MOD_INTELLECT_SHORT) and findStat(ITEM_MOD_STRENGTH_SHORT),
    "a mage inspecting a warrior sees both primary stats")
assert(not scans.target and scans.player==1,"target statistics reuse the sidebar snapshot")
for _,case in ipairs({{"PALADIN",65,ITEM_MOD_INTELLECT_SHORT},{"MONK",270,ITEM_MOD_INTELLECT_SHORT},
    {"SHAMAN",263,ITEM_MOD_AGILITY_SHORT},{"DEMONHUNTER",1480,ITEM_MOD_INTELLECT_SHORT}}) do
    targetClass,targetSpec=case[1],case[2]
    ShowInspectItemStatsFrame(panel,"target")
    assert(findStat(case[3]),"target specialization determines its primary stat")
    assert(not findStat(ITEM_MOD_STRENGTH_SHORT),"pooled rows clear old class stats")
end
restricted=true
panel.itemStats[STAT_CRITICAL_STRIKE].value=secret
ShowInspectItemStatsFrame(panel,"target")
assert(findStat(HEALTH).Value.text=="-" and findStat(LEVEL).Value.text=="-",
    "restricted levels and health use unknown placeholders")
assert(findStat(STAT_CRITICAL_STRIKE).Value.text=="-","restricted cached ratings never reach the UI")
local statsParent = CreateFrame("Frame")
statsParent.inspectFrame, panel.unit = panel, "target"
QFXGearBriefDB.ShowItemStats=false
hooks.ShowInspectItemListFrame("target",statsParent)
assert(not panel.statsFrame:IsShown() and not panel.expandButton:IsShown())
QFXGearBriefDB.ShowItemStats=true
hooks.ShowInspectItemListFrame("target",statsParent)
assert(panel.statsFrame:IsShown() and panel.expandButton:IsShown())
function GetSpecializationInfoByID() return targetSpec,secret,nil,secret end
assert(loadfile("InspectUnitSpecialization.lua"))("QFXGearBrief",ns)
local specializationPanel=CreateFrame("Frame")
specializationPanel.specicon,specializationPanel.spectext=CreateFrame("Texture"),CreateFrame("FontString")
specializationPanel.unit = "target"
local specializationParent = CreateFrame("Frame")
specializationParent.inspectFrame = specializationPanel
hooks.ShowInspectItemListFrame("target", specializationParent)
assert(not specializationPanel.specicon.shown and specializationPanel.spectext.text=="",
    "restricted target specialization text and icon clear safely")
if locale:sub(1,2)=="zh" then
    C_Item.GetItemStats=function() return nil end
    QFXGearBriefDB.ShowPluginGreenState=true
    assert(loadfile("PluginGreenState.lua"))("QFXGearBrief", ns)
    local row = CreateFrame("Frame")
    row.link, row.label = link, CreateFrame("Frame")
    row.prefixWidth = 68
    for _, key in ipairs({"ITEM_MOD_HASTE_RATING_SHORT", "ITEM_MOD_MASTERY_RATING_SHORT",
        "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_VERSATILITY"}) do
        row[key] = CreateFrame("Frame")
    end
    LibStub:GetLibrary("LibEvent.7000"):trigger("INSPECT_ITEMFRAME_UPDATED", row)
end
local optionState = {version = 99, ShowGearDurability = false, ShowGemAndEnchant=false, InspectListGems=true}
QFXGearBriefDB = optionState
SlashCmdList = {}
local beforeOptions = #frames
assert(loadfile("DisplayStyles.lua"))("QFXGearBrief", ns)
assert(loadfile("Options.lua"))("QFXGearBrief", ns)
listeners:event("VARIABLES_LOADED")
assert(#frames == beforeOptions + 2 and optionState.version == 99 and optionState.ShowGearDurability == false
    and optionState.InspectListGems and not optionState.CharacterListGems and not optionState.InspectListEnchants, "Settings fill missing defaults and defer controls with newer saved variables")
print("PASS audit "..locale.."; cross-class stats, cached scan, secret guards, duplicate item buttons, inspect tasks and lazy settings")
