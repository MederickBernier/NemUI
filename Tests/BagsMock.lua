Test.bagSizes={[0]=4,[1]=2,[2]=0,[3]=0,[4]=0,[5]=2}
Test.bags={[0]={},[1]={},[2]={},[3]={},[4]={},[5]={}}
Test.bagMeta={
    [101]={name="Old Junk",class=15,quality=0},[201]={name="Fixture Armor",class=4,quality=4,level=620,inSet=true},
    [301]={name="Potion [literal]",class=0,quality=1},[401]={name="Fixture Reagent",class=7,quality=2,reagent=true},
    [501]={name="Quest Paper",class=12,quality=1,quest=true},
}
function Test:BagItem(bag,slot,id,count)
    local meta=self.bagMeta[id]
    local info={itemID=id,stackCount=count or 1,quality=meta.quality,iconFileID=1234,hyperlink="item:" .. id .. ":::::::::",
        itemName=meta.name,isLocked=false,isBound=false,isReadable=false,hasLoot=false,hasNoValue=false,guid="GUID-" .. bag .. "-" .. slot .. "-" .. id}
    self.bags[bag][slot]=info; return info
end
Test:BagItem(0,1,101,2); Test:BagItem(0,2,201); Test:BagItem(0,3,301,10)
Test:BagItem(1,1,501); Test:BagItem(5,1,401,30)
C_Container.GetContainerNumSlots=function(bag) return Test.bagSizes[bag] end
C_Container.GetContainerItemID=function(bag,slot) local info=Test.bags[bag] and Test.bags[bag][slot]; return info and info.itemID end
C_Container.GetBagName=function(bag) return bag == 0 and "Backpack" or (bag == 5 and "Reagent Bag" or ("Bag " .. bag)) end
C_Container.GetContainerItemLink=function(bag,slot) local info=Test.bags[bag] and Test.bags[bag][slot]; return info and info.hyperlink end
C_Container.GetContainerNumFreeSlots=function(bag)
    local count=0; for slot=1,Test.bagSizes[bag] or 0 do if not Test.bags[bag][slot] then count=count+1 end end
    return count,bag == 5 and 1024 or 0
end
C_Container.GetContainerItemQuestInfo=function(bag,slot)
    local info=Test.bags[bag][slot]; return {isQuestItem=info and Test.bagMeta[info.itemID].quest == true or false}
end
C_Container.GetContainerItemEquipmentSetInfo=function(bag,slot)
    local info=Test.bags[bag][slot]; local meta=info and Test.bagMeta[info.itemID]
    return meta and meta.inSet == true or false,meta and meta.inSet and "Fixture set" or ""
end
ItemLocation={CreateFromBagAndSlot=function(_,bag,slot) return {bag=bag,slot=slot} end}
C_Item.GetItemGUID=function(location) local info=Test.bags[location.bag][location.slot]; return info and info.guid end
local function idOf(value) return type(value) == "number" and value or tonumber(value:match("item:(%d+)")) end
C_Item.GetItemInfo=function(value)
    local id=idOf(value); local meta=Test.bagMeta[id]; if not meta or meta.loading then return end
    return meta.name,"item:" .. id .. ":::::::::",meta.quality,meta.level,1,"Class " .. meta.class,"Subtype",20,
        meta.class == 4 and "INVTYPE_CHEST" or "",1234,25,meta.class,0,0,0,nil,meta.reagent == true
end
C_Item.GetDetailedItemLevelInfo=function(value) local meta=Test.bagMeta[idOf(value)]; return meta and not meta.loading and meta.level or nil end
Test.bagRequests={}
C_Item.RequestLoadItemDataByID=function(id) Test.bagRequests[#Test.bagRequests+1]=id end
C_TransmogCollection={GetItemInfo=function(value) if idOf(value) == 201 then return 400,500 end end,
    PlayerHasTransmogItemModifiedAppearance=function() return Test.sourceKnown == true end}
Test.nativeClicks={}; Test.pickups={}; Test.splits={}; Test.sorts=0
C_Container.PickupContainerItem=function(bag,slot) assert(not Test.combat); Test.pickups[#Test.pickups+1]={bag,slot}; Test.cursorItem=not Test.cursorItem end
C_Container.SplitContainerItem=function(bag,slot,count) assert(not Test.combat); Test.splits[#Test.splits+1]={bag,slot,count}; Test.cursorItem=true end
C_Container.SortBags=function() assert(not Test.combat); Test.sorts=Test.sorts+1 end
StackSplitFrame=CreateFrame("Frame",nil,UIParent); StackSplitFrame:Hide()
function StackSplitFrame:OpenStackSplitFrame(count,owner) self.owner=owner; self.max=count; owner.hasStackSplit=1; self:Show() end
ContainerFrameItemButtonMixin={
    GetBagID=function(self) return self:GetParent():GetID() end,
    OnClick=function(self,button)
        Test.nativeClicks[#Test.nativeClicks+1]={self:GetBagID(),self:GetID(),button}
        if Test.nativeClickError then error("PRIVATE_NATIVE_BAG_ERROR") end
        if Test.splitClick then
            self.SplitStack=function(row,count) C_Container.SplitContainerItem(row:GetBagID(),row:GetID(),count) end
            StackSplitFrame:OpenStackSplitFrame(Test.bags[self:GetBagID()][self:GetID()].stackCount,self)
        elseif button == "LeftButton" then C_Container.PickupContainerItem(self:GetBagID(),self:GetID())
        else Test.manualUses=(Test.manualUses or 0)+1; Test.nativeConfirmation=Test.needsConfirmation == true end
    end,
}
local prototype=getmetatable(UIParent).__index
function prototype:SetID(value) self.id=value end
function prototype:GetID() return self.id end
local originalCreate=CreateFrame
function CreateFrame(kind,name,parent,template)
    local frame=originalCreate(kind,name,parent,template)
    if template == "ContainerFrameItemButtonTemplate" then
        for key,value in pairs(ContainerFrameItemButtonMixin) do frame[key]=value end
        frame.icon=frame:CreateTexture(); frame.Count=frame:CreateFontString(); frame.IconBorder=frame:CreateTexture()
        function frame:SetItemButtonTexture(texture) self.icon:SetTexture(texture) end
        function frame:SetItemButtonCount(count) self.Count:SetText(count) end
        function frame:SetItemButtonQuality(quality) self.itemQuality=quality end
        function frame:SetHasItem(value) self.hasItem=value end
        function frame:SetReadable(value) self.readable=value end
    end
    return frame
end
function GameTooltip:SetBagItem(bag,slot) self.bagItem={bag,slot} end
Test.nativeBags=false
function OpenAllBags(...) Test.nativeBags=true; Test.nativeOpenArgs={...} end
function CloseAllBags(...) Test.nativeBags=false; Test.nativeCloseArgs={...} end
function ToggleAllBags() if Test.nativeBags then CloseAllBags() else OpenAllBags() end end
function OpenBackpack(...) OpenAllBags(...) end
function CloseBackpack(...) CloseAllBags(...) end
function ToggleBackpack() ToggleAllBags() end
function OpenBag(id) Test.nativeBagID=id; OpenAllBags() end
function CloseBag(id) Test.nativeBagID=id; CloseAllBags() end
function ToggleBag(id) Test.nativeBagID=id; ToggleAllBags() end
function IsAnyBagOpen() return Test.nativeBags end
function GetCursorInfo() if Test.cursorItem then return "item",Test.cursorID or 301,"item:" .. (Test.cursorID or 301) .. ":::::::::" end end
function ContainerFrame_AllowedToOpenBags() return not Test.bagsDisallowed end
BankFrame=CreateFrame("Frame",nil,UIParent); BankFrame:Hide()
