local _, NemUI = ...
local B,C,T,L=NemUI.Bags,NemUI.Character,NemUI.Tools,NemUI.Layout
local competitors={"Baganator","Bagnon","AdiBags","BetterBags","ArkInventory","Inventorian","ElvUI","GW2_UI"}

NemUI.Modules:Register("bags",{
    title="Bags",description="Current carried bags, search, display categories and deliberate native item actions. Bank/alt inventory is separate future work.",defaultEnabled=false,
    defaults={width=1000,height=740,x=0.5,y=0.5,iconSize=40,locked=false,respectPanels=true,showEmpty=true,nativeRouting=false,
        sortView="slot",showLevel=true,showQuality=true,showBinding=true,showSet=true,showReagent=true,showCollection=true,
        favorites={},lockedItems={},categoryOverrides={},categoryOrder=NemUI:Copy(B.categories)},
    ValidateOptions=function(self,o) return B:ValidateOptions(o) end,
    Conflict=function(self)
        if not C_AddOns or type(C_AddOns.IsAddOnLoaded) ~= "function" then return "Bag ownership checks are unavailable." end
        for _,name in ipairs(competitors) do
            local loaded=C:Call(C_AddOns.IsAddOnLoaded,name)[1]
            if loaded == true then return name .. " is loaded; release its bags UI and reload before enabling NemUI bags." end
            if loaded ~= false then return "Bag ownership information is unavailable." end
        end
    end,
    CanEnable=function(self)
        local conflict=self:Conflict(); if conflict then return false,conflict end
        if self.window and not self.windowReady then return false,"Reload after the incomplete bags window initialization." end
        if not C_Container or type(C_Container.GetContainerNumSlots) ~= "function" or type(C_Container.GetContainerItemInfo) ~= "function" or type(C_Container.GetContainerItemID) ~= "function"
            or not ContainerFrameItemButtonMixin or type(ContainerFrameItemButtonMixin.OnClick) ~= "function"
            or type(ContainerFrame_AllowedToOpenBags) ~= "function" then return false,"Native bag APIs/item controls are unavailable." end
        return true
    end,
    Guard=function(self,fn,...)
        local ok,result,err=pcall(fn,...)
        if not ok then
            if not self.failing then
                self.failing=true; NemUI.Modules:Fail(self,"Bags operation failed; native item details were omitted. Use native bags."); self.failing=false
            end
            return false,"Bags operation failed. Use native bags."
        end
        return result,err
    end,
    ObserveNative=function(self)
        if self.observedNative then return end
        for _,name in ipairs({"OpenAllBags","OpenBackpack","OpenBag"}) do
            if type(_G[name]) == "function" then
                local result=C:Call(hooksecurefunc,_G,name,function()
                    if self.enabled and not self.routingBusy and not self.opening and self.window and self.window:IsVisible() then self:Guard(self.Close,self) end
                end)
                if not result.ok then error("Native bag visibility observation is unavailable.") end
            end
        end
        self.observedNative=true
    end,
    Feedback=function(self,message) self.feedbackText=message; if self.statusLabel then self.statusLabel:SetText(message or "") end end,
    CloseSplit=function(self)
        self.splitReview=nil
        if StackSplitFrame and StackSplitFrame.owner and StackSplitFrame.owner.nemuiBagRow then StackSplitFrame:Hide() end
    end,
    Invalidate=function(self)
        self.snapshot=nil; self.selected=nil; self.sortReview=nil
        if self.sortPopup then self.sortPopup:Hide() end
        self:CloseSplit()
        if self.tooltipOwner and GameTooltip and GameTooltip:IsOwned(self.tooltipOwner) then GameTooltip:Hide() end
        self.tooltipOwner=nil
        if self.rows then for _,row in ipairs(self.rows) do row.reference=nil; row:Disable() end end
        if self.windowReady then self:Render() end
    end,
    RequestRefresh=function(self,event,bag)
        if (event == "BAG_UPDATE" or event == "ITEM_LOCK_CHANGED") and bag ~= nil and not B:BagID(bag) then return end
        if event == "PLAYER_ENTERING_WORLD" then self.requests={}; self.requestOrder={} end
        self:Invalidate()
        if self.window then self:Visible() end
        if not self.window or not self.window:IsVisible() or self.refreshTimer then return end
        self.refreshTimer=self:After(0.15,function(module) module.refreshTimer=nil; module:Guard(module.RefreshData,module) end)
    end,
    LoadItem=function(self,id)
        if not T:ID(id) or self.requests[id] then return end
        if #self.requestOrder >= 64 then self.requests[table.remove(self.requestOrder,1)]=nil end
        self.requests[id]=true; self.requestOrder[#self.requestOrder+1]=id
        C:Call(C_Item and C_Item.RequestLoadItemDataByID,id)
    end,
    RefreshData=function(self)
        if not self.enabled or not self.window or not self.window:IsVisible() or NemUI:IsInCombat() then return end
        self.snapshot,self.scanReason=B:Scan(self:GetOptions())
        if self.snapshot then for _,item in ipairs(self.snapshot.items) do if item.loading then self:LoadItem(item.id) end end end
        self:Render()
    end,
    ActionAllowed=function(self,reference)
        if not self.enabled or not self.window or not self.window:IsVisible() or NemUI:IsInCombat() or NemUI.pendingApply or L:IsSuspended() then return nil,"Bag actions are unavailable in this context." end
        if C:Call(ContainerFrame_AllowedToOpenBags)[1] ~= true then return nil,"Native bag access is unavailable." end
        local vendor=NemUI.Modules.registry.vendor
        if vendor and vendor.enabled and (vendor.pendingSale or (vendor.session and not vendor.session.reported)) then return nil,"Wait for NemUI vendor work to finish first." end
        if not self.snapshot or not reference or self.snapshot.byKey[reference.key] ~= reference then return nil,"Bag data changed. Wait for refresh and choose the current slot." end
        local current=B:Matches(reference)
        if not current then return nil,"That slot changed, is locked or has unavailable identity data." end
        if current.id and self:GetOptions().lockedItems[tostring(current.id)] then return nil,"This item ID is locked against NemUI item actions." end
        local hasCursor=C:Call(CursorHasItem)[1]
        if type(hasCursor) ~= "boolean" then return nil,"Current cursor state is unavailable." end
        if hasCursor then
            local cursor=C:Call(GetCursorInfo)
            if cursor[1] ~= "item" or not T:ID(cursor[2]) then return nil,"The cursor item cannot be identified. Use native bags." end
            if self:GetOptions().lockedItems[tostring(cursor[2])] then return nil,"The cursor item ID is locked against NemUI item actions." end
        end
        return current
    end,
    Dispatch=function(self,row,button)
        local reference=row.reference
        local current,err=self:ActionAllowed(reference); if not current then return false,err end
        if button == "RightButton" and current.state == "empty" then return false,"Choose an occupied slot to use an item." end
        local result=C:Call(ContainerFrameItemButtonMixin.OnClick,row,button)
        if StackSplitFrame and StackSplitFrame.owner == row and StackSplitFrame:IsShown() and type(row.SplitStack) == "function" then
            local original=row.SplitStack
            local review={row=row,reference=reference}; self.splitReview=review
            row.SplitStack=function(owner,count)
                self:Guard(function()
                    local active,message=self:ActionAllowed(reference)
                    if self.splitReview ~= review or not StackSplitFrame:IsShown() or StackSplitFrame.owner ~= row
                        or owner ~= row or row.reference ~= reference or not active or not T:ID(count) or count >= (active.count or 0)
                        or C:Call(CursorHasItem)[1] ~= false then
                        self:CloseSplit(); self:Feedback(message or "The split target/count changed. Select the item again."); return
                    end
                    local split=C:Call(original,row,count); self:CloseSplit(); self:RequestRefresh()
                    if not split.ok then self:Feedback("Native stack split was unavailable. Nothing is retried.") end
                end)
            end
        else self:RequestRefresh() end
        if not result.ok then return false,"Native item action was unavailable. Nothing is queued or retried." end
        return true
    end,
    Select=function(self,row)
        if not self.snapshot or not row.reference or self.snapshot.byKey[row.reference.key] ~= row.reference then return false,"Wait for current bag data." end
        self.selected=row.reference; self:RenderDetails(); return true
    end,
    SetSelected=function(self,field,value)
        local ref=self.selected
        if not ref or not ref.id or not B:Matches(ref) or not self.snapshot or self.snapshot.byKey[ref.key] ~= ref then return false,"Middle-click a current item to review its details first." end
        return NemUI.Profiles:SetModuleOptions("bags",{[field]={[tostring(ref.id)]=value}})
    end,
    SortSignature=function(self)
        if not self.enabled or NemUI:IsInCombat() or NemUI.pendingApply or C:Call(CursorHasItem)[1] ~= false then return nil,"Clear the cursor and leave combat before sorting." end
        local conflict=self:Conflict(); if conflict then return nil,conflict end
        local vendor=NemUI.Modules.registry.vendor
        if vendor and vendor.enabled and (vendor.pendingSale or (vendor.session and not vendor.session.reported)) then return nil,"Wait for NemUI vendor work to finish before sorting." end
        local scan=B:Scan(self:GetOptions())
        if not scan or not scan.complete then return nil,"Complete current bag data is required before sorting." end
        local tokens={}
        for _,item in ipairs(scan.items) do
            if not item.signature or not item.actionable or item.softLocked then return nil,"Remove NemUI item locks and wait for all native locks/unknown items before sorting." end
            tokens[#tokens+1]=item.signature
        end
        return table.concat(tokens,"\n")
    end,
    PrepareSort=function(self)
        local signature,err=self:SortSignature(); if not signature then return false,err end
        self.sortReview={signature=signature,profile=NemUI.Profiles:GetSummary(),spec=C:Context().specID}
        self.sortPopup:Show(); return true
    end,
    ConfirmSort=function(self)
        local review=self.sortReview; self.sortReview=nil; self.sortPopup:Hide()
        if not review or review.profile ~= NemUI.Profiles:GetSummary() then return false,"Review native sorting again after the profile change." end
        if review.spec ~= C:Context().specID then return false,"The specialization changed. Review native sorting again after profiles update." end
        local signature,err=self:SortSignature()
        if not signature or signature ~= review.signature then return false,err or "Bag contents changed. Review sorting again." end
        if C:Call(ContainerFrame_AllowedToOpenBags)[1] ~= true then return false,"Native bag access is unavailable." end
        local result=C:Call(C_Container.SortBags); self:RequestRefresh()
        if not result.ok then return false,"Native sorting was unavailable. Nothing is retried." end
        self:Feedback("Native sorting requested once. Check current bags; display categories do not control physical sorting.")
        return true
    end,
    NativeBags=function(self)
        if NemUI:IsInCombat() then return false,"Use the native bag controls in combat." end
        self:Close()
        local fn=self.NativeFunction and self:NativeFunction("OpenAllBags") or OpenAllBags
        if not C:Call(fn).ok then return false,"Native bags are unavailable." end
        return true
    end,
    OnEnable=function(self)
        self.requests={}; self.requestOrder={}; self.page=1; self.searchText=""; self.category="all"; self.quality=-1; self.bagFilter=-1
        self.snapshot=nil; self.selected=nil; self.desiredVisible=false; self.feedbackText=nil
        for _,event in ipairs({"BAG_UPDATE","BAG_UPDATE_DELAYED","BAG_CONTAINER_UPDATE","ITEM_LOCK_CHANGED","ITEM_DATA_LOAD_RESULT","GET_ITEM_INFO_RECEIVED",
            "PLAYER_ENTERING_WORLD","PLAYER_EQUIPMENT_CHANGED","EQUIPMENT_SETS_CHANGED","TRANSMOG_COLLECTION_UPDATED","ADDON_RESTRICTION_STATE_CHANGED"}) do
            self:RegisterEvent(event,function(module,name,...) module:Guard(module.RequestRefresh,module,name,...) end)
        end
        self:RegisterEvent("ADDON_LOADED",function(module)
            local conflict=module:Conflict()
            if conflict then NemUI.Modules:Stop(module,"ownership-change"); module.status="blocked"; module.blockedBy=conflict; if NemUI.Options then NemUI.Options:Refresh() end end
        end)
        self:RegisterEvent("PLAYER_REGEN_DISABLED",function(module) module:Guard(function() module:Invalidate(); module:Visible() end) end)
        self:RegisterEvent("PLAYER_REGEN_ENABLED",function(module) module:Guard(function() module:ApplyLayout(); module:RequestRefresh() end) end)
        self:Guard(function()
            if not self.window then self:CreateWindow() end
            self:ObserveNative()
            if self.UpdateRouting then self:UpdateRouting() end
            L:Activate("bags"); self:ApplyLayout()
        end)
    end,
    OnOptionsChanged=function(self)
        self:Guard(function()
            self:Invalidate(); if self.UpdateRouting then self:UpdateRouting() end
            self:ApplyLayout(); self:RequestRefresh()
        end)
    end,
    OnDisable=function(self,reason)
        local wasVisible=self.window and self.window:IsVisible()
        self.desiredVisible=false; self.refreshTimer=nil; self:Invalidate(); self.requests={}; self.requestOrder={}
        if self.ReleaseRouting then self:ReleaseRouting() end
        if self.window then self.window:StopMovingOrSizing() end
        L:Deactivate("bags")
        local resolved=C:Call(NemUI.Profiles.Resolve,NemUI.Profiles)[1]
        local requested=type(resolved) == "table" and resolved.modules and resolved.modules.bags and resolved.modules.bags.enabled
        if wasVisible and (reason == "error" or reason == "ownership-change" or requested == false) then
            L:DeferRestore("bags-native",function() if not NemUI.Modules.registry.bags.enabled then C:Call(OpenAllBags) end end)
        end
    end,
})
