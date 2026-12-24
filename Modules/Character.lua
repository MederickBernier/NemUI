local _, NemUI = ...
local C,T,L=NemUI.Character,NemUI.Tools,NemUI.Layout

NemUI.Modules:Register("character",{
    title="Character stats and gear",description="NemUI character window for stats, equipped gear, raw item comparisons and manual equipment sets; uses normal character controls when enabled.",
    defaultEnabled=false,
    defaults={width=1000,height=740,x=0.5,y=0.5,fontSize=12,locked=false,respectPanels=true,hideInCombat=true,classTint=true,nativeRouting=true,
        autoRole=true,attributes=true,secondary=true,defense=true,general=true,showDurability=true,showEnhancements=true,
        groupOrder={"attributes","secondary","defense","general"}},
    ValidateOptions=function(self,o)
        local ok,err=T:Validate(o,{"locked","respectPanels","hideInCombat","classTint","nativeRouting","autoRole","attributes","secondary","defense","general","showDurability","showEnhancements"},
            {width={860,1200},height={640,1000},x={0,1},y={0,1},fontSize={10,18}})
        if not ok then return false,err end
        if o.fontSize % 1 ~= 0 then return false,"Font size must be a whole number." end
        if type(o.groupOrder) ~= "table" then return false,"Invalid stat group order." end
        local seen,count={},0
        for index,key in pairs(o.groupOrder) do
            count=count+1
            if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > 4
                or (key ~= "attributes" and key ~= "secondary" and key ~= "defense" and key ~= "general") or seen[key] then
                return false,"Each stat group must appear once in the order."
            end
            seen[key]=true
        end
        return count == 4,count ~= 4 and "Include all four stat groups in the order." or nil
    end,
    CanEnable=function(self)
        if self.window and not self.windowReady then return false,"Reload after the incomplete character window initialization before enabling it again." end
        if type(GetInventoryItemID) ~= "function" or type(GetInventoryItemLink) ~= "function" then return false,"Player inventory APIs are unavailable." end
        return true
    end,
    Guard=function(self,fn,...)
        local ok,result,err=pcall(fn,...)
        if not ok then
            if not self.failing then
                self.failing=true
                NemUI.Modules:Fail(self,"Character panel operation failed; native API details were omitted. Native character controls remain available.")
                self.failing=false
            end
            return false,"Character panel operation failed. Use the native character window."
        end
        return result,err
    end,
    Feedback=function(self,message)
        self.feedbackText=message
        if self.statusLabel then self.statusLabel:SetText(message or "") end
    end,
    LoadItem=function(self,id)
        if not T:ID(id) or self.requests[id] then return end
        if #self.requestOrder >= 64 then self.requests[table.remove(self.requestOrder,1)]=nil end
        self.requests[id]=true; self.requestOrder[#self.requestOrder+1]=id
        C:Call(C_Item and C_Item.RequestLoadItemDataByID,id)
    end,
    RefreshData=function(self)
        if not self.enabled or not self.window or not self.window:IsVisible() then return end
        self.snapshot={stats=C:Stats(self:GetOptions()),gear=C:Gear()}
        self.snapshot.sets,self.snapshot.setReason=C:Sets()
        for _,item in ipairs(self.snapshot.gear.slots) do if item.state == "loading" or item.state == "unavailable" then self:LoadItem(item.id) end end
        local item=self.snapshot.gear.bySlot[self.selectedSlot or 1]
        if self.comparison and (not item or item.link ~= self.comparison.before.link) then self.comparison=nil end
        self.dirty=false
        if self.Render then self:Render() end
    end,
    RequestRefresh=function(self,event,unit)
        if event and event:sub(1,5) == "UNIT_" and (not T:Plain(unit) or unit ~= "player") then return end
        if event == "PLAYER_SPECIALIZATION_CHANGED" and (not T:Plain(unit) or unit ~= "player") then return end
        if event == "ADDON_RESTRICTION_STATE_CHANGED" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_EQUIPMENT_CHANGED"
            or event == "PLAYER_AVG_ITEM_LEVEL_UPDATE" or event == "PLAYER_SPECIALIZATION_CHANGED" or event == "PLAYER_TALENT_UPDATE"
            or event == "UPDATE_SHAPESHIFT_FORM" or event == "UNIT_LEVEL" or event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
            self.comparison=nil
        end
        if event == "EQUIPMENT_SWAP_PENDING" then self.swapPending=true end
        if event == "EQUIPMENT_SWAP_FINISHED" then
            self.swapPending=false
            self:Feedback(T:True(unit) and "Native equipment swap finished. Check current equipment." or "Native equipment swap did not report success. Nothing is retried.")
        end
        if event == "PLAYER_ENTERING_WORLD" then self.requests={}; self.requestOrder={} end
        self.dirty=true
        if self.tooltipOwner and GameTooltip and GameTooltip:IsOwned(self.tooltipOwner) then GameTooltip:Hide() end
        self.tooltipOwner=nil
        if self.snapshot then
            self.snapshot=nil
            if self.Render then self:Render() end
        end
        if NemUI.pendingApply then self.selectedSet=nil; self:Visible(); return end
        if self.window then self:Visible() end
        if not self.window or not self.window:IsVisible() or self.refreshTimer then return end
        self.refreshTimer=self:After(0.15,function(module)
            module.refreshTimer=nil; module:Guard(module.RefreshData,module)
        end)
    end,
    NativeCharacter=function(self,tab)
        if NemUI:IsInCombat() or NemUI.pendingApply then return false,"Leave combat and finish pending profile changes first." end
        if self.CloseReplacement then self:CloseReplacement() end
        local fn=self.NativeCharacterFunction and self:NativeCharacterFunction() or ToggleCharacter
        if not C:Call(fn,tab or "PaperDollFrame").ok then return false,"Native character controls are unavailable." end
        return true
    end,
    SelectSet=function(self,reference)
        local sets=C:Sets()
        for _,set in ipairs(sets or {}) do
            if set.id == reference.id and set.signature and set.signature == reference.signature then
                self.selectedSet=NemUI:Copy(set); self.reviewProfile=NemUI.Profiles:GetSummary(); self.reviewSpec=NemUI.Profiles.context.specID
                self:Feedback("Selected " .. C:Display(set.name) .. ". Equip selected is a manual action.")
                if self.Render then self:Render() end
                return true
            end
        end
        self.selectedSet=nil; self:RefreshData()
        return false,"That equipment set changed. Review and select it again."
    end,
    EquipSelected=function(self)
        if not self.enabled or NemUI:IsInCombat() or NemUI.pendingApply or self.swapPending then return false,"Equipment actions are unavailable during combat, pending profiles or an equipment swap." end
        if not self.selectedSet or self.reviewProfile ~= NemUI.Profiles:GetSummary() or self.reviewSpec ~= NemUI.Profiles.context.specID then return false,"Review and select an equipment set first." end
        local currentSpec=C:Context().specID
        if not currentSpec or currentSpec ~= self.reviewSpec then return false,"Current specialization is changed or unavailable. Review the equipment set again after profiles update." end
        local api=C_EquipmentSet or {}
        if C:Call(api.CanUseEquipmentSets)[1] ~= true or C:Call(CursorHasItem)[1] ~= false then return false,"Equipment sets are unavailable, or cursor state is not empty." end
        if C:Call(api.EquipmentSetContainsLockedItems,self.selectedSet.id)[1] ~= false then return false,"Equipment set items are locked or unavailable." end
        local sets=C:Sets(); local current
        for _,set in ipairs(sets or {}) do if set.id == self.selectedSet.id then current=set end end
        if not current or not current.signature or current.signature ~= self.selectedSet.signature then
            self.selectedSet=nil; self:RefreshData(); return false,"That equipment set changed. Review and select it again."
        end
        if not current.count or current.count <= 0 or current.lost ~= 0 then return false,"The selected equipment set is empty or has missing items." end
        local result=C:Call(api.UseEquipmentSet,current.id)
        self.selectedSet=nil
        self:RefreshData()
        if result[1] ~= true then return false,"The native equipment-set action was rejected or unavailable. Nothing is queued or retried." end
        self:Feedback("Native equipment-set action accepted. Check current equipment.")
        return true
    end,
    CompareLink=function(self,value)
        local slot=self.selectedSlot or 1
        local link=C:ItemLink(C:Call(GetInventoryItemLink,"player",slot)[1])
        self.comparison=nil
        if not link then return false,"Choose an equipped item with available data first." end
        local candidate=C:ItemLink(value)
        if not candidate then return false,"Paste an item link or item: string, or drop an item onto the field." end
        local result,err,loading=C:Compare(link,candidate)
        if not result then self:LoadItem(loading); if self.Render then self:Render() end; return false,err end
        self.comparison=result
        if self.Render then self:Render() end
        return true
    end,
    OnEnable=function(self)
        self.requests={}; self.requestOrder={}; self.desiredVisible=false; self.snapshot=nil; self.selectedSet=nil; self.comparison=nil
        self.swapPending=false; self.dirty=true; self.feedbackText=nil
        for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_EQUIPMENT_CHANGED","PLAYER_AVG_ITEM_LEVEL_UPDATE","UPDATE_INVENTORY_DURABILITY",
            "COMBAT_RATING_UPDATE","MASTERY_UPDATE","SPEED_UPDATE","LIFESTEAL_UPDATE","AVOIDANCE_UPDATE","PLAYER_DAMAGE_DONE_MODS",
            "PLAYER_TALENT_UPDATE","PLAYER_SPECIALIZATION_CHANGED","UPDATE_SHAPESHIFT_FORM","UNIT_STATS","UNIT_LEVEL","UNIT_MAXHEALTH","UNIT_AURA","UNIT_RESISTANCES","UNIT_SPELL_HASTE",
            "PLAYER_STARTED_MOVING","PLAYER_STOPPED_MOVING","GET_ITEM_INFO_RECEIVED","ITEM_DATA_LOAD_RESULT","EQUIPMENT_SETS_CHANGED",
            "EQUIPMENT_SWAP_PENDING","EQUIPMENT_SWAP_FINISHED","ADDON_RESTRICTION_STATE_CHANGED"}) do
            self:RegisterEvent(event,function(module,name,...) module:Guard(module.RequestRefresh,module,name,...) end)
        end
        self:RegisterEvent("PLAYER_REGEN_DISABLED",function(module) module:Guard(function() module.selectedSet=nil; module.snapshot=nil; module:ApplyLayout(); module:Render() end) end)
        self:RegisterEvent("PLAYER_REGEN_ENABLED",function(module) module:Guard(function() module:ApplyLayout(); module:RequestRefresh() end) end)
        self:RegisterEvent("ADDON_LOADED",function(module) module:Guard(function() module:ObserveCharacter(); module:UpdateCharacterRouting() end) end)
        self:Guard(function()
            if self.CreateWindow then
                if not self.window then self:CreateWindow() end
                self:ObserveCharacter(); self:UpdateCharacterRouting()
                L:Activate("character"); self:ApplyLayout()
            end
        end)
    end,
    OnOptionsChanged=function(self)
        self.selectedSet=nil; self.comparison=nil
        self:Guard(function() self:UpdateCharacterRouting(); self:ApplyLayout(); self:RequestRefresh() end)
    end,
    OnDisable=function(self)
        self.refreshTimer=nil; self.snapshot=nil; self.comparison=nil; self.selectedSet=nil; self.requests={}; self.requestOrder={}; self.desiredVisible=false
        if self.window then self.window:StopMovingOrSizing() end
        if self.compareInput then self.compareInput:SetText(""); self.compareInput:ClearFocus() end
        if self.tooltipOwner and GameTooltip and GameTooltip:IsOwned(self.tooltipOwner) then GameTooltip:Hide() end
        self.tooltipOwner=nil
        if self.ReleaseCharacterRouting then self:ReleaseCharacterRouting() end
        if self.windowReady and self.Render then self:Render() end
        L:Deactivate("character")
        if self.SyncCharacterButton then self:SyncCharacterButton() end
    end,
})
