Test.cvars={SoftTargetInteract="1",SoftTargetInteractRange="10",Sound_SFXVolume="0.3",Sound_AmbienceVolume="0.7",Sound_MusicVolume="0.5",autoLootDefault="0",cameraDistanceMaxZoomFactor="1.9",autoClearAFK="1",lootUnderMouse="0"}
C_CVar={GetCVar=function(name) return Test.cvars[name] end,SetCVar=function(name,value)
    assert(not Test.combat,"Protected CVar write during combat")
    if Test.failedCVar ~= name then Test.cvars[name]=tostring(value) end
end}
function IsControlKeyDown() return Test.ctrl or false end
function IsAltKeyDown() return Test.alt or false end
Test.bags={[0]={},[1]={},[2]={},[3]={},[4]={},[5]={}}
Test.itemData={}
Test.balance=1000000
Test.sales={}
NUM_TOTAL_EQUIPPED_BAG_SLOTS=5
MerchantFrame=CreateFrame("Frame",nil,UIParent); MerchantFrame:Hide()
C_Container={
    GetContainerNumSlots=function(bag) return 16 end,
    GetContainerItemInfo=function(bag,slot) return Test.bags[bag] and Test.bags[bag][slot] end,
    GetContainerItemQuestInfo=function(bag,slot) return {isQuestItem=(Test.bags[bag][slot] or {}).quest == true} end,
    GetContainerItemEquipmentSetInfo=function(bag,slot) return (Test.bags[bag][slot] or {}).inSet == true end,
    UseContainerItem=function(bag,slot)
        assert(MerchantFrame:IsShown() and not Test.combat)
        local info=Test.bags[bag][slot]
        Test.sales[#Test.sales+1]=info.itemID
        if Test.saleFailure then return end
        Test.balance=Test.balance+info.stackCount*Test.itemData[info.itemID].price
        Test.bags[bag][slot]=nil
    end,
}
C_Item={GetItemInfo=function(id)
    local item=Test.itemData[id]
    if not item or item.unloaded then return end
    return item.name or "Item",nil,item.quality or 0,nil,nil,nil,nil,nil,item.equipLoc or "",nil,item.price
end}
function GetMoney() return Test.balance end
function CursorHasItem() return Test.cursorItem == true end
function CanMerchantRepair() return not Test.noRepairs end
function GetRepairAllCost() return Test.repairCost or 0,true end
function CanGuildBankRepair() return Test.guildRepair == true end
function GetGuildBankWithdrawMoney() return Test.guildAllowance or 0 end
function GetGuildBankMoney() return Test.guildBalance or 0 end
function RepairAllItems(guild)
    assert(MerchantFrame:IsShown() and not Test.combat)
    Test.repairs=Test.repairs or {}; Test.repairs[#Test.repairs+1]=guild
    if Test.repairFailure or (guild and Test.guildFailure) then return end
    if guild then Test.guildBalance=Test.guildBalance-Test.repairCost
    else Test.balance=Test.balance-Test.repairCost end
    Test.repairCost=0
end
function Test:OpenMerchant() MerchantFrame:Show(); self:Fire("MERCHANT_SHOW") end
function Test:CloseMerchant() MerchantFrame:Hide(); self:Fire("MERCHANT_CLOSED") end
function Test:Junk(slot,id,options)
    self.itemData[id]={name="Junk " .. id,price=25,quality=0}
    local item={itemID=id,stackCount=2,quality=0,isLocked=false,hasNoValue=false}
    for key,value in pairs(options or {}) do item[key]=value end
    self.bags[0][slot]=item
    return item
end

Test.availableQuests={}; Test.activeQuests={}; Test.gossipOptions={}; Test.questActions={}
C_GossipInfo={
    GetActiveQuests=function() return Test.activeQuests end,
    GetAvailableQuests=function() return Test.availableQuests end,
    GetOptions=function() return Test.gossipOptions end,
    SelectActiveQuest=function(id) Test.questActions[#Test.questActions+1]="active:" .. id end,
    SelectAvailableQuest=function(id) Test.questActions[#Test.questActions+1]="available:" .. id end,
    SelectOption=function(id,_,confirmed) assert(not confirmed); Test.questActions[#Test.questActions+1]="gossip:" .. id end,
}
function GetQuestID() return Test.offeredQuest or 9001 end
function QuestGetAutoAccept() return false end
function AcceptQuest() Test.questActions[#Test.questActions+1]="accept" end
function IsQuestCompletable() return Test.completable == true end
function CompleteQuest() Test.questActions[#Test.questActions+1]="complete" end
function GetNumQuestChoices() return Test.rewardChoices or 0 end
function GetQuestReward(choice) Test.questActions[#Test.questActions+1]="reward:" .. choice end
Test.looted={}
function GetNumLootItems() return Test.lootCount or 0 end
function LootSlot(slot) Test.looted[#Test.looted+1]=slot end
Test.group={party1={"Friend","Realm"}}
local playerName=UnitFullName
function UnitFullName(unit)
    if not unit or unit == "player" then return playerName() end
    if Test.group[unit] then return unpack(Test.group[unit]) end
end
function GetNumGroupMembers() return 2 end
function IsInRaid() return Test.raid == true end
function UnitIsDeadOrGhost() return Test.dead == true end
function GetCorpseRecoveryDelay() return Test.corpseDelay or 0 end
function ResurrectHasTimer() return Test.resTimer == true end
function AcceptResurrect() Test.resurrects=(Test.resurrects or 0)+1 end
C_SummonInfo={
    GetSummonConfirmSummoner=function() return Test.summoner end,
    GetSummonConfirmTimeLeft=function() return Test.summonTime or 0 end,
    IsSummonSkippingStartExperience=function() return Test.skipExperience == true end,
    ConfirmSummon=function() Test.summons=(Test.summons or 0)+1; Test.summonTime=0 end,
}
TalkingHeadFrame=CreateFrame("Frame",nil,UIParent); TalkingHeadFrame:Hide()
