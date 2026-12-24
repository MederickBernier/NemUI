local _, NemUI = ...
local T=NemUI.Tools

NemUI.Modules:Register("vendor",{
    title="Vendor tools",description="Sell selected junk and repair with exclusions, a stack limit and receipts. Hold the override key to pause.",
    defaultEnabled=false,
    defaults={sellJunk=false,repair=false,guildFunds=true,personalFallback=true,protectEquipment=true,maxStacks=12,excludedItems={},override="SHIFT",summary=true},

    ValidateOptions=function(self,o)
        local ok,err=T:Validate(o,{"sellJunk","repair","guildFunds","personalFallback","protectEquipment","summary"},{maxStacks={1,12}})
        if not ok then return false,err end
        if o.maxStacks % 1 ~= 0 then return false,"Invalid vendor stack limit." end
        return T:ValidateIDs(o.excludedItems)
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
        if NemUI.Bags and NemUI.Bags:Protected(info.itemID) then return end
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

    ConfirmSale=function(self,wait)
        local pending=self.pendingSale
        if not pending then return true end
        local now=C_Container.GetContainerItemInfo(pending.bag,pending.slot)
        local remaining=now and now.itemID == pending.id and T:Number(now.stackCount,pending.count) or 0
        local sold=math.max(0,pending.count-remaining)
        if T:Number(GetMoney(),0)-pending.balance < sold*pending.price then sold=0 end
        if sold == 0 and wait and (pending.retries or 0) < 5 then pending.retries=(pending.retries or 0)+1; return false end
        self.pendingSale=nil
        if sold > 0 then
            self.session.items=self.session.items+sold
            self.session.stacks=self.session.stacks+1
            self.session.money=self.session.money+sold*pending.price
        end
        return true
    end,

    CheckRepair=function(self,token,pending)
        if not self.session or self.session.token ~= token then return end
        if not self:MerchantOpen() or T:Paused(self:GetOptions()) then self:Report(); return end
        local remaining=T:Number(GetRepairAllCost())
        if remaining == 0 then
            self.session.repair=pending.cost; self.session.guild=pending.guild
            self:Report(); return
        end
        if pending.attempts < 3 then
            pending.attempts=pending.attempts+1
            self:After(0.35,function(module) module:CheckRepair(token,pending) end)
            return
        end
        if pending.guild and remaining and remaining > 0 and self:GetOptions().personalFallback and T:Number(GetMoney(),0) >= remaining then
            RepairAllItems(false)
            local fallback={cost=remaining,guild=false,attempts=1}
            self:After(0.35,function(module) module:CheckRepair(token,fallback) end)
            return
        end
        self.session.repairFailed=true; self:Report()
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
        elseif (not o.guildFunds or o.personalFallback) and T:Number(GetMoney(),0) >= cost then
            RepairAllItems(false)
        else self.session.repairFailed=true; return end
        local token=self.session.token
        self:After(0.35,function(module) module:CheckRepair(token,{cost=cost,guild=guild,attempts=1}) end)
        return true
    end,

    Finish=function(self,closed)
        if not self.session then return end
        self:ConfirmSale()
        if not closed and self:Repair() then return end
        self:Report()
    end,

    Report=function(self)
        if not self.session then return end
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
        if not self:ConfirmSale(true) then self:After(0.2,function(module) module:Step(token) end); return end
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
            module:Finish(true); module.pendingSale=nil
            module.token=(module.token or 0)+1
            module.session={token=module.token,items=0,stacks=0,money=0,attempted={}}
            local token=module.token
            if not T:Paused(module:GetOptions()) then module:After(0.1,function(m) m:Step(token) end) end
        end)
        self:RegisterEvent("MERCHANT_CLOSED",function(module) module:Finish(true); module.session=nil; module.pendingSale=nil end)
    end,
    OnDisable=function(self) self:Finish(true); self.session=nil; self.pendingSale=nil end,
})
