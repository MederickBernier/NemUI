local _, NemUI = ...
local UI,Quests,Layout=NemUI.QuestUI,NemUI.Quests,NemUI.Layout
local C,T=NemUI.Character,NemUI.Tools

NemUI.Modules:Register("tracker",{
    title="Objective tracker",
    description="Quest/world-quest tracker replacement, with native fallback for objectives not yet covered by NemUI.",
    defaultEnabled=false,
    defaults={width=340,height=460,x=1,y=0.2,locked=true,respectPanels=true,fontSize=12,watchedOnly=true,nearbyWorld=false,
        showWorld=true,currentZone=false,completed="show",groupBy="kind",sort="distance",hideInCombat=false,hideInInstances=false,
        mouseover=false,hideBlizzard=true},

    ValidateOptions=function(self,o)
        local ranges={width={260,600},height={180,900},x={0,1},y={0,1},fontSize={10,18}}
        for key,range in pairs(ranges) do if not NemUI:IsPlainNumber(o[key]) or o[key]<range[1] or o[key]>range[2] then return false,"Invalid tracker " .. key end end
        for _,key in ipairs({"locked","respectPanels","watchedOnly","nearbyWorld","showWorld","currentZone","hideInCombat","hideInInstances","mouseover","hideBlizzard"}) do
            if type(o[key]) ~= "boolean" then return false,"Invalid tracker switch: " .. key end
        end
        if o.groupBy ~= "kind" and o.groupBy ~= "zone" and o.groupBy ~= "none" then return false,"Invalid tracker grouping." end
        if o.sort ~= "distance" and o.sort ~= "title" and o.sort ~= "log" then return false,"Invalid tracker sorting." end
        if o.completed ~= "show" and o.completed ~= "hide" and o.completed ~= "only" then return false,"Invalid completed-quest rule." end
        return true
    end,

    NativeConflict=function(self)
        for _,name in ipairs({"HorizonSuite","KalielsTracker","SylingTracker","SorhaQuestLog"}) do
            if C_AddOns and C_AddOns.IsAddOnLoaded(name) then return name .. " is loaded; native tracker suppression is unavailable" end
        end
    end,

    NativeFallback=function(self)
        local conflict=self:NativeConflict(); if conflict then return conflict end
        local _,kind=GetInstanceInfo()
        if kind and kind ~= "none" then return "Native tracker handles instance/scenario objectives." end
        local frame=ObjectiveTrackerFrame
        local modules=frame and frame.modules
        if not T:Plain(modules) or type(modules) ~= "table" then return "Native objective coverage is unavailable." end
        for _,module in pairs(modules) do
            if not T:Plain(module) or (type(module) ~= "table" and type(module) ~= "userdata") then return "Native objective coverage is unavailable." end
            local active=C:Call(module.HasContents,module)[1]
            if type(active) ~= "boolean" then return "Native objective coverage is unavailable." end
            if active and module ~= QuestObjectiveTracker and module ~= WorldQuestObjectiveTracker and module ~= CampaignQuestObjectiveTracker then
                return "Native tracker handles additional objective types."
            end
        end
        if type(Quests.watched) ~= "table" then return "Native tracker handles objectives while quest coverage loads." end
        for id in pairs(Quests.watched) do
            if not T:ID(id) then return "Native quest-item coverage is unavailable." end
            local index=C:Call(C_QuestLog and C_QuestLog.GetLogIndexForQuestID,id)
            if not index.ok or index.secret then return "Native quest-item coverage is unavailable." end
            if T:ID(index[1]) then
                local complete=C:Call(C_QuestLog.ReadyForTurnIn,id)[1]
                if type(complete) ~= "boolean" then return "Native quest-item coverage is unavailable." end
                local shows=C:Call(QuestUtil and QuestUtil.QuestShowsItemByIndex,index[1],complete)[1]
                if shows == true then return "Native tracker keeps quest-item controls available." end
                if shows ~= false then return "Native quest-item coverage is unavailable." end
            end
        end
    end,

    ObserveNative=function(self,frame)
        if not frame or self.hookedNative == frame then return end
        self.hookedNative=frame
        frame:HookScript("OnShow",function()
            if self.nativeChange then return end
            if self.nativeSnapshot then self.nativeSnapshot.wanted=true end
            if self.enabled then
                if not NemUI:IsInCombat() then self:Render()
                elseif self:GetOptions().hideBlizzard then self.window:Hide() end
            end
        end)
        frame:HookScript("OnHide",function()
            if self.nativeSnapshot and not self.nativeChange then self.nativeSnapshot.wanted=false end
        end)
        if type(frame.Update) == "function" then
            hooksecurefunc(frame,"Update",function()
                if not self.enabled or self.nativeSyncTimer then return end
                self.nativeSyncTimer=self:After(0.1,function(module) module.nativeSyncTimer=nil; module:Render() end)
            end)
        end
    end,

    IsVisibleContext=function(self)
        local o=self:GetOptions()
        if Layout:IsSuspended() then return false end
        if o.hideInCombat and NemUI:IsInCombat() then return false end
        local _,kind=GetInstanceInfo()
        if o.hideInInstances and kind and kind ~= "none" then return false end
        return true
    end,

    UpdateFade=function(self)
        self.window:SetAlpha(self:GetOptions().mouseover and 0.3 or 1)
        self.fadeElapsed=0
        self.window:SetScript("OnUpdate",self:GetOptions().mouseover and function(frame,elapsed)
            self.fadeElapsed=self.fadeElapsed+elapsed
            if self.fadeElapsed < 0.1 then return end
            self.fadeElapsed=0
            frame:SetAlpha(MouseIsOver(frame) and 1 or 0.3)
        end or nil)
    end,

    RestoreNative=function(self,snapshot)
        snapshot=snapshot or self.nativeSnapshot
        if not snapshot then return end
        self.nativeSnapshot=nil
        self.nativeChange=true; snapshot.frame:SetShown(snapshot.wanted); self.nativeChange=false
    end,

    SyncNative=function(self)
        if NemUI:IsInCombat() then return end
        local wanted=self.enabled and self:GetOptions().hideBlizzard and self:IsVisibleContext()
        self.nativeWarning=wanted and self:NativeFallback() or nil
        if self.nativeWarning then wanted=false end
        local frame=ObjectiveTrackerFrame
        self:ObserveNative(frame)
        if wanted and frame then
            if not self.nativeSnapshot then self.nativeSnapshot={frame=frame,wanted=frame:IsShown()} end
            self.nativeChange=true; frame:Hide(); self.nativeChange=false
        else self:RestoreNative() end
    end,

    Render=function(self)
        if not self.enabled then return end
        local entries,count=Quests:TrackerRows(self:GetOptions(),self.collapsedGroups)
        self.window.title:SetText("Objectives (" .. count .. ")")
        local width=self.window:GetWidth()-42
        local height=0
        for i,entry in ipairs(entries) do
            if i > 160 then break end
            local row=self.rows[i]
            if not row then row=UI:QuestRow(self.content); self.rows[i]=row end
            row:ClearAllPoints(); row:SetPoint("TOPLEFT",0,-height)
            height=height+UI:RenderTrackerRow(row,entry,width,self:GetOptions().fontSize,function(key)
                self.collapsedGroups[key]=not self.collapsedGroups[key]; self:Render()
            end)+4
            row:Show()
        end
        for i=#entries+1,#self.rows do self.rows[i]:Hide() end
        self.content:SetSize(width,math.max(1,height))
        self.empty:SetText(count == 0 and (Quests.scanning and "Loading objectives..." or "No quests match the tracker settings.") or "")
        local fallback=self:GetOptions().hideBlizzard and self:NativeFallback()
        self.window:SetShown(self:IsVisibleContext() and not fallback)
        self:SyncNative()
    end,

    ApplyLayout=function(self)
        if NemUI:IsInCombat() then Layout.pending=true; return end
        UI:Fit(self,self.window)
        self.scroll:SetSize(self.window:GetWidth()-36,self.window:GetHeight()-52)
        self.collapse:ClearAllPoints(); self.collapse:SetPoint("TOPRIGHT",self.window,"TOPRIGHT",-8,-5)
        self:Render()
    end,

    OnInitialize=function(self)
        self.rows,self.collapsedGroups={},{}
        self.window=UI:Panel(self,"NemUIObjectiveTracker","Objectives")
        self.scroll,self.content=UI:Scroll(self.window,38)
        self.empty=UI:Text(self.content,"",0,0,300,"GameFontHighlightSmall")
        self.collapse=UI:Button(self.window,"-",0,0,26,function()
            self.collapsed=not self.collapsed
            self.scroll:SetShown(not self.collapsed)
            self.collapse.label:SetText(self.collapsed and "+" or "-")
        end)
    end,

    OnEnable=function(self)
        Layout:Activate("tracker")
        Quests:Acquire(self,function(module) module:Render() end,function() return Quests:MapsFor("zone") end)
        self:UpdateFade()
        self:ApplyLayout()
        self:RegisterEvent("PLAYER_REGEN_DISABLED",function(module)
            local nativeShown=module:GetOptions().hideBlizzard and ObjectiveTrackerFrame and ObjectiveTrackerFrame:IsShown()
            module.window:SetShown(module:IsVisibleContext() and not nativeShown)
        end)
        self:RegisterEvent("PLAYER_REGEN_ENABLED",function(module) module:Render() end)
        self:RegisterEvent("PLAYER_ENTERING_WORLD",function(module) module:Render() end)
        self:RegisterEvent("ADDON_LOADED",function(module) module:Render() end)
    end,

    OnOptionsChanged=function(self)
        self:UpdateFade()
        self:ApplyLayout()
        Quests:RequestRefresh()
    end,

    OnDisable=function(self)
        self.nativeSyncTimer=nil
        Quests:Release(self)
        self.window:StopMovingOrSizing()
        UI:HideTooltip(self)
        local snapshot=self.nativeSnapshot; self.nativeSnapshot=nil
        if snapshot then Layout:DeferRestore("tracker",function() self:RestoreNative(snapshot) end) end
        Layout:Deactivate("tracker")
    end,
})
