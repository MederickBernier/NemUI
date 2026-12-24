Test.class="WARRIOR"; Test.role="DAMAGER"; Test.primary=1
local oldSpec=C_SpecializationInfo.GetSpecializationInfo
C_SpecializationInfo.GetSpecializationInfo=function(index)
    local id,name=oldSpec(index); return id,name,"",123,Test.role,Test.primary
end
function UnitClass() return Test.class,Test.class,1 end
function UnitStat(_,index) return 100*index,120*index,20*index,0 end
function UnitHealthMax() return 100000 end
function UnitArmor() return 1000,1250,1000,250,0 end
function GetCritChance() return 20 end
function GetRangedCritChance() return 21 end
function GetSpellCritChance(school) return 25+school end
function GetMeleeHaste() return 15 end
function GetRangedHaste() return 16 end
function UnitSpellHaste() return 17 end
function GetMasteryEffect() return 30,1 end
function GetCombatRating(id) return id*100 end
function GetCombatRatingBonus() return 4 end
function GetVersatilityBonus() return 2 end
function GetBlockChance() return 10 end
function GetDodgeChance() return 11 end
function GetParryChance() return 12 end
function GetSpeed() return 3 end
function GetLifesteal() return 4 end
function GetAvoidance() return 5 end
function GetUnitSpeed() return 7 end
function GetAverageItemLevel() return 620.5,615.2,630 end
C_Secrets={ShouldUnitStatsBeSecret=function() return Test.statsRestricted == true end}
Test.gear={[1]=1001,[16]=1002}; Test.itemRequests={}
Test.items={
    [1001]={name="Fixture Helm",link="|cnIQ4|Hitem:1001:555:2001::::::::|h[Fixture Helm]|h|r",level=615,equipLoc="INVTYPE_HEAD",loaded=true,
        stats={ITEM_MOD_STRENGTH_SHORT=100,ITEM_MOD_CRIT_RATING_SHORT=50},gem="Fixture Gem"},
    [1002]={name="Fixture Sword",link="|cffa335ee|Hitem:1002:::::::::::|h[Fixture Sword]|h|r",level=620,equipLoc="INVTYPE_WEAPON",loaded=true,
        stats={ITEM_MOD_STRENGTH_SHORT=150}},
    [1003]={name="Other Helm",link="item:1003:::::::::",level=625,equipLoc="INVTYPE_HEAD",loaded=true,
        stats={ITEM_MOD_STRENGTH_SHORT=125,ITEM_MOD_HASTE_RATING_SHORT=40}},
}
local function item(value)
    local id=type(value) == "number" and value or tonumber(value:match("item:(%d+)"))
    return Test.items[id],id
end
function GetInventoryItemID(_,slot) return Test.gear[slot] end
function GetInventoryItemLink(_,slot) local info=Test.items[Test.gear[slot]]; return info and info.link end
function GetInventoryItemDurability(slot) if Test.gear[slot] then return 72,100 end end
C_Item=C_Item or {}
C_Item.GetItemInfo=function(value)
    local info=item(value)
    if info and info.loaded then return info.name,info.link,4,info.level,1,"Armor","Plate",1,info.equipLoc,1234 end
end
C_Item.IsItemDataCachedByID=function(id) return Test.items[id] and Test.items[id].loaded == true or false end
C_Item.GetDetailedItemLevelInfo=function(value) local info=item(value); return info and info.loaded and info.level or nil end
C_Item.GetItemGem=function(value,index) local info=item(value); if info and index == 1 and info.gem then return info.gem,"item:2001::::::::" end end
C_Item.GetItemStats=function(value) local info=item(value); return info and info.loaded and info.stats end
C_Item.RequestLoadItemDataByID=function(id) Test.itemRequests[#Test.itemRequests+1]=id end
Test.sets={
    [0]={name="Tank",worn=1,bag=1,lost=0,items={[1]=1001,[16]=1002}},
    [2]={name="Questing",worn=2,bag=0,lost=0,items={[1]=1003,[16]=1002}},
}
Test.equippedSets={}
C_EquipmentSet={
    CanUseEquipmentSets=function() return true end,
    GetEquipmentSetIDs=function() local ids={}; for id in pairs(Test.sets) do ids[#ids+1]=id end; return ids end,
    GetEquipmentSetInfo=function(id)
        local set=Test.sets[id]; if set then return set.name,123,id,set.bag == 0,2,set.worn,set.bag,set.lost,0 end
    end,
    GetItemIDs=function(id) return Test.sets[id] and Test.sets[id].items end,
    GetIgnoredSlots=function(id) return Test.sets[id] and (Test.sets[id].ignored or {}) end,
    EquipmentSetContainsLockedItems=function() return Test.setLocked == true end,
    UseEquipmentSet=function(id) Test.equippedSets[#Test.equippedSets+1]=id; return not Test.rejectSet end,
}
function CursorHasItem() return Test.cursorItem == true end
Enum.GameRule=Enum.GameRule or {}; Enum.GameRule.CharacterPanelDisabled=1001
C_GameRules={IsGameRuleActive=function() return Test.characterDisallowed == true end}
CharacterFrame=CreateFrame("Frame","CharacterFrame",UIParent); CharacterFrame:Hide()
function HideUIPanel(frame) frame:Hide() end
function ToggleCharacter(tab,onlyShow)
    if Test.characterDisallowed then return end
    Test.nativeCharacter=tab
    if CharacterFrame:IsShown() and CharacterFrame.activeSubframe == tab and not onlyShow then CharacterFrame:Hide()
    else CharacterFrame.activeSubframe=tab; CharacterFrame:Show() end
end
CharacterMicroButton=CreateFrame("Button",nil,UIParent)
function CharacterMicroButton:SetPushed() self.pushed=true end
function CharacterMicroButton:SetNormal() self.pushed=false end
function CharacterMicroButton:UpdateMicroButton() self.pushed=CharacterFrame:IsShown() end
CharacterMicroButton:SetScript("OnClick",function() ToggleCharacter("PaperDollFrame") end)
function GetCursorInfo() if Test.cursorLink then return "item",1003,Test.cursorLink end end
function ClearCursor() Test.cursorLink=nil; Test.cursorItem=false end
function HandleModifiedItemClick(link) if Test.modifiedClick then Test.linkOpened=link end end
function GameTooltip:SetInventoryItem(unit,slot) self.inventoryItem={unit,slot} end
