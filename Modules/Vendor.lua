local _, NemUI = ...
local T=NemUI.Tools

NemUI.Modules:Register("vendor",{
    title="Vendor tools",description="Sell selected junk and repair with exclusions, a stack limit and receipts. Hold the override key to pause.",
    defaultEnabled=false,
    defaults={sellJunk=false,repair=false,guildFunds=true,personalFallback=true,protectEquipment=true,maxStacks=12,excludedItems={},override="SHIFT",summary=true},

    ValidateOptions=function(self,o)
        local ok,err=T:Validate(o,{"sellJunk","repair","guildFunds","personalFallback","protectEquipment","summary"},{maxStacks={1,12}})
        if not ok then return false,err end
        if o.maxStacks % 1 ~= 0 or type(o.excludedItems) ~= "table" then return false,"Invalid vendor exclusions or stack limit." end
        local count=0
        for key,value in pairs(o.excludedItems) do
            count=count+1
            if count > 100 or type(key) ~= "string" or not key:match("^%d+$") or not T:ID(tonumber(key)) or type(value) ~= "boolean" then return false,"Use at most 100 valid excluded item IDs." end
        end
        return true
    end,

    MerchantOpen=function(self)
        return self.session and MerchantFrame and MerchantFrame:IsShown() and (not MerchantFrame.selectedTab or MerchantFrame.selectedTab == 1)
    end,

    Junk=function(self,bag,slot)
        local info=C_Container.GetContainerItemInfo(bag,slot)
        if not info or not T:ID(info.itemID) or T:Number(info.quality) ~= 0 or not T:Plain(info.isLocked) or info.isLocked
            or not T:Plain(info.hasNoValue) or info.hasNoValue or T:Number(info.stackCount,0) < 1 then return end
        local o=self:GetOptions()
        if o.excludedItems[tostring(info.itemID)] then return end
        if C_Container.GetContainerItemQuestInfo then
            local quest=C_Container.GetContainerItemQuestInfo(bag,slot)
            if quest and (not T:Plain(quest.isQuestItem) or quest.isQuestItem or quest.questID) then return end
        end
        if C_Container.GetContainerItemEquipmentSetInfo then
            local inSet=C_Container.GetContainerItemEquipmentSetInfo(bag,slot)
            if not T:Plain(inSet) or inSet then return end
        end
        if C_Container.GetContainerItemPurchaseInfo then
            local purchase=C_Container.GetContainerItemPurchaseInfo(bag,slot,false)
            if purchase and T:Number(purchase.refundSeconds,0) > 0 then return end
        end
        local name,_,quality,_,_,_,_,_,equipLoc,_,price=C_Item.GetItemInfo(info.itemID)
        price=T:Number(price,0)
        if not T:Text(name) or T:Number(quality) ~= 0 or price <= 0 or (o.protectEquipment and (not T:Text(equipLoc) or equipLoc ~= "")) then return end
        return info,price
    end,

    ConfirmSale=function(self)
        local pending=self.pendingSale
        if not pending then return end
        self.pendingSale=nil
        local now=C_Container.GetContainerItemInfo(pending.bag,pending.slot)
        local remaining=now and now.itemID == pending.id and T:Number(now.stackCount,pending.count) or 0
        local sold=math.max(0,pending.count-remaining)
        if T:Number(GetMoney(),0)-pending.balance < sold*pending.price then sold=0 end
        if sold > 0 then
            self.session.items=self.session.items+sold
            self.session.stacks=self.session.stacks+1
            self.session.money=self.session.money+sold*pending.price
        end
    end,

    Repair=function(self)
        local o=self:GetOptions()
        if not o.repair or not self:MerchantOpen() or T:Paused(o) or not CanMerchantRepair or not CanMerchantRepair() then return end
        local cost,canRepair=GetRepairAllCost()
        cost=T:Number(cost,0)
        if not T:True(canRepair) or cost <= 0 then return end
        local guild=false
        if o.guildFunds and CanGuildBankRepair and CanGuildBankRepair() and GetGuildBankWithdrawMoney and GetGuildBankMoney then
            local allowance=T:Number(GetGuildBankWithdrawMoney(),0)
            guild=(allowance == -1 or allowance >= cost) and T:Number(GetGuildBankMoney(),0) >= cost
        end
        if guild then
            RepairAllItems(true)
            local remaining=T:Number(GetRepairAllCost(),cost)
            if remaining == 0 then self.session.repair=cost; self.session.guild=true; return end
            cost=remaining
        end
        if (not o.guildFunds or o.personalFallback) and T:Number(GetMoney(),0) >= cost then
            RepairAllItems(false)
            if T:Number(GetRepairAllCost(),cost) == 0 then self.session.repair=cost; self.session.guild=false; return end
        end
        self.session.repairFailed=true
    end,

    Finish=function(self,closed)
        if not self.session then return end
        self:ConfirmSale()
        if not closed then self:Repair() end
        local s=self.session
        if not s.reported and self:GetOptions().summary then
            if s.items > 0 then NemUI:Print("Sold " .. s.items .. " junk items (" .. s.stacks .. " stacks): " .. T:Money(s.money) .. ".") end
            if s.repair then NemUI:Print("Repaired: " .. T:Money(s.repair) .. (s.guild and " (guild funds)." or " (personal funds).")) end
            if s.repairFailed then NemUI:Print("Repair was not completed; check funds and guild permissions.") end
            if s.limit then NemUI:Print("Junk stack limit reached. Remaining items were kept; reopen the vendor to continue.") end
        end
        s.reported=true
    end,

    Step=function(self,token)
        if not self.session or self.session.token ~= token then return end
        self:ConfirmSale()
        if not self:MerchantOpen() or T:Paused(self:GetOptions()) or (CursorHasItem and CursorHasItem()) then self:Finish(true); return end
        local o=self:GetOptions()
        if o.sellJunk then
            if self.session.stacks >= o.maxStacks then self.session.limit=true
            else
                for bag=0,(NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5) do
                    for slot=1,C_Container.GetContainerNumSlots(bag) do
                        local key=bag .. ":" .. slot
                        if not self.session.attempted[key] then
                            local info,price=self:Junk(bag,slot)
                            if info then
                                self.session.attempted[key]=true
                                self.pendingSale={bag=bag,slot=slot,id=info.itemID,count=info.stackCount,price=price,balance=T:Number(GetMoney(),0)}
                                C_Container.UseContainerItem(bag,slot)
                                self:After(0.2,function(module) module:Step(token) end)
                                return
                            end
                        end
                    end
                end
            end
        end
        self:Finish()
    end,

    OnEnable=function(self)
        self:RegisterEvent("MERCHANT_SHOW",function(module)
            module.token=(module.token or 0)+1
            module.session={token=module.token,items=0,stacks=0,money=0,attempted={}}
            local token=module.token
            if not T:Paused(module:GetOptions()) then module:After(0.1,function(m) m:Step(token) end) end
        end)
        self:RegisterEvent("MERCHANT_CLOSED",function(module) module:Finish(true); module.session=nil; module.pendingSale=nil end)
    end,
    OnDisable=function(self) self:Finish(true); self.session=nil; self.pendingSale=nil end,
})
