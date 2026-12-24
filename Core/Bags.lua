local _, NemUI = ...
local B,C,T={maxSlots=128,maxBag=8},NemUI.Character,NemUI.Tools
NemUI.Bags=B
B.categories={"favorites","gear","consumables","reagents","quest","junk","other","empty","unknown"}
B.labels={favorites="Favorites",gear="Gear",consumables="Consumables",reagents="Reagents / trade goods",quest="Quest items",junk="Poor quality",other="Other",empty="Empty slots",unknown="Unavailable"}

function B:BagID(id) return NemUI:IsPlainNumber(id) and id >= 0 and id <= self.maxBag and id % 1 == 0 end
function B:LastBag()
    local n=C:Number(NUM_TOTAL_EQUIPPED_BAG_SLOTS)
    if not n then
        local inventory=Constants and Constants.InventoryConstants
        local normal,reagent=inventory and C:Number(inventory.NumBagSlots),inventory and C:Number(inventory.NumReagentBagSlots)
        n=normal and reagent and normal+reagent or 5
    end
    if not self:BagID(n) then return end
    return n
end
function B:Location(bag,slot)
    if not ItemLocation or type(ItemLocation.CreateFromBagAndSlot) ~= "function" then return end
    return C:Call(ItemLocation.CreateFromBagAndSlot,ItemLocation,bag,slot)[1]
end
function B:Boolean(value) if T:Plain(value) and type(value) == "boolean" then return value end end
function B:Category(item,o)
    if item.state == "empty" then return "empty" end
    if not item.id then return "unknown" end
    local key=tostring(item.id); local override=o.categoryOverrides[key]
    if override and override ~= "auto" then return override end
    if o.favorites[key] then return "favorites" end
    if item.quest == true then return "quest" end
    if item.classID == 2 or item.classID == 4 then return "gear" end
    if item.reagent == true or item.classID == 7 then return "reagents" end
    if item.classID == 0 then return "consumables" end
    if item.quality == 0 then return "junk" end
    return item.state == "unavailable" and "unknown" or "other"
end
function B:ReadSlot(bag,slot,size)
    if not self:BagID(bag) or not T:ID(slot) then return end
    size=size or C:Call(C_Container and C_Container.GetContainerNumSlots,bag)[1]
    if not T:ID(size) or size > self.maxSlots or slot > size then return end
    local item={bag=bag,slot=slot,key=bag .. ":" .. slot,state="unavailable",size=size}
    local identity=C:Call(C_Container and C_Container.GetContainerItemID,bag,slot)
    local response=C:Call(C_Container and C_Container.GetContainerItemInfo,bag,slot)
    local info=response[1]
    if response.ok and not response.secret and info == nil and identity.ok and not identity.secret and identity[1] == nil then
        item.state="empty"; item.signature=item.key .. ":empty:" .. size; item.actionable=true
        return item
    end
    if response.ok and info == nil and T:ID(identity[1]) then item.id=identity[1]; item.loading=true end
    if type(info) ~= "table" then return item end
    item.id=T:ID(info.itemID) and info.itemID or nil
    if not T:ID(identity[1]) or identity[1] ~= item.id then
        item.id=T:ID(identity[1]) and identity[1] or nil; return item
    end
    item.count=C:Number(info.stackCount); item.locked=self:Boolean(info.isLocked)
    item.link=C:ItemLink(info.hyperlink); item.quality=C:Number(info.quality); item.icon=C:Number(info.iconFileID)
    item.bound=self:Boolean(info.isBound); item.readable=self:Boolean(info.isReadable)
    if item.quality and (item.quality < 0 or item.quality > 8 or item.quality % 1 ~= 0) then item.quality=nil end
    local location=self:Location(bag,slot)
    item.guid=location and C:Text(C:Call(C_Item and C_Item.GetItemGUID,location)[1],128) or nil
    if item.guid == "" then item.guid=nil end
    if not item.id or not item.link or not item.count or item.count < 1 or item.count % 1 ~= 0 then return item end
    local _,_,linkID=C:ItemLink(item.link)
    if linkID ~= item.id then item.link=nil; return item end
    item.state="ready"
    item.signature=item.guid and table.concat({item.key,item.id,item.link,item.count,item.guid,size},":") or nil
    item.actionable=item.signature ~= nil and item.locked == false and self:Boolean(info.isReadable) ~= nil
        and self:Boolean(info.hasLoot) ~= nil and self:Boolean(info.hasNoValue) ~= nil and item.bound ~= nil
    local api=C_Item or {}; local meta=C:Call(api.GetItemInfo or GetItemInfo,item.link)
    item.name=C:Text(meta[1]) or C:Text(info.itemName)
    item.classID=C:Number(meta[12]); item.subclassID=C:Number(meta[13]); item.type=C:Text(meta[6]); item.subtype=C:Text(meta[7])
    item.level=C:Number(C:Call(api.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo,item.link)[1])
    item.reagent=self:Boolean(meta[17]); item.loading=not C:Text(meta[1])
    local quest=C:Call(C_Container.GetContainerItemQuestInfo,bag,slot)[1]
    if type(quest) == "table" then item.quest=self:Boolean(quest.isQuestItem) end
    local set=C:Call(C_Container.GetContainerItemEquipmentSetInfo,bag,slot)
    item.inSet=self:Boolean(set[1]); item.setNames=C:Text(set[2],256)
    local transmog=C_TransmogCollection or {}
    local appearance=C:Call(transmog.GetItemInfo,item.link)
    if T:ID(appearance[2]) then item.sourceKnown=self:Boolean(C:Call(transmog.PlayerHasTransmogItemModifiedAppearance,appearance[2])[1]) end
    return item
end
function B:Scan(o)
    local last=self:LastBag(); if last == nil then return nil,"Bag indices are unavailable." end
    local result={items={},bags={},byKey={},total=0,free=0,complete=true}
    for bag=0,last do
        local size=C:Call(C_Container and C_Container.GetContainerNumSlots,bag)[1]
        local record={id=bag,name=C:Text(C:Call(C_Container and C_Container.GetBagName,bag)[1]) or ("Bag " .. bag)}
        if not C:Number(size) or size < 0 or size > self.maxSlots or size % 1 ~= 0 then result.complete=false
        else
            record.size=size; record.free=0; result.total=result.total+size
            local free=C:Call(C_Container.GetContainerNumFreeSlots,bag)
            record.nativeFree=C:Number(free[1]); record.family=C:Number(free[2])
            for slot=1,size do
                local item=self:ReadSlot(bag,slot,size)
                item.bagName=record.name; item.category=self:Category(item,o)
                item.favorite=item.id and o.favorites[tostring(item.id)] == true or false
                item.softLocked=item.id and o.lockedItems[tostring(item.id)] == true or false
                result.items[#result.items+1]=item; result.byKey[item.key]=item
                if item.state == "empty" then record.free=record.free+1
                elseif item.state == "unavailable" then result.complete=false end
            end
            result.free=result.free+record.free
            if record.nativeFree ~= nil and record.nativeFree ~= record.free then result.complete=false end
        end
        result.bags[#result.bags+1]=record
    end
    if not result.complete then result.free=nil end
    return result
end
function B:Matches(reference,readOnly)
    if type(reference) ~= "table" or not reference.signature then return end
    local current=self:ReadSlot(reference.bag,reference.slot)
    if current and current.signature and current.signature == reference.signature and (readOnly or current.actionable) then return current end
end
function B:View(snapshot,o,search,category,quality,bagFilter)
    if not snapshot then return {} end
    search=(C:Text(search,100) or ""):lower()
    local rank={}; for i,key in ipairs(o.categoryOrder) do rank[key]=i end
    local rows={}
    for _,item in ipairs(snapshot.items) do
        local text=table.concat({item.name or "",item.id or "",item.bagName or "",item.type or "",item.subtype or "",item.key," " .. (self.labels[item.category] or "")}," "):lower()
        if (o.showEmpty or item.state ~= "empty") and (not category or category == "all" or category == item.category)
            and (not quality or quality == -1 or quality == item.quality) and (not bagFilter or bagFilter == -1 or bagFilter == item.bag)
            and (search == "" or text:find(search,1,true)) then rows[#rows+1]=item end
    end
    table.sort(rows,function(a,b)
        local ar,br=rank[a.category] or 99,rank[b.category] or 99
        if ar ~= br then return ar < br end
        if o.sortView == "name" and (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    return rows
end
function B:Protected(id)
    if not T:ID(id) then return false end
    local entry=NemUI.profile and NemUI.profile.modules.bags
    local o=entry and entry.options
    return o and (o.favorites[tostring(id)] == true or o.lockedItems[tostring(id)] == true) or false
end
function B:ValidateOptions(o)
    local ok,err=T:Validate(o,{"locked","respectPanels","showEmpty","nativeRouting","showLevel","showQuality","showBinding","showSet","showReagent","showCollection"},
        {width={760,1200},height={600,1000},x={0,1},y={0,1},iconSize={32,64}})
    if not ok then return false,err end
    if o.iconSize % 1 ~= 0 or (o.sortView ~= "slot" and o.sortView ~= "name") then return false,"Invalid bag display layout." end
    for _,key in ipairs({"favorites","lockedItems"}) do local valid,message=T:ValidateIDs(o[key]); if not valid then return false,message end end
    local allowed={}; for _,key in ipairs(self.categories) do allowed[key]=true end
    local seen,count={},0
    if type(o.categoryOrder) ~= "table" then return false,"Invalid bag category order." end
    for index,key in pairs(o.categoryOrder) do
        count=count+1
        if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #self.categories or not allowed[key] or seen[key] then return false,"Each bag category must appear once." end
        seen[key]=true
    end
    if count ~= #self.categories then return false,"Include every bag category." end
    count=0
    if type(o.categoryOverrides) ~= "table" then return false,"Invalid item category rules." end
    for id,key in pairs(o.categoryOverrides) do
        count=count+1
        if count > 100 or type(id) ~= "string" or not id:match("^%d+$") or not T:ID(tonumber(id)) or tostring(tonumber(id)) ~= id
            or (key ~= "auto" and (not allowed[key] or key == "empty" or key == "unknown")) then return false,"Use up to 100 valid item-ID category rules." end
    end
    return true
end
