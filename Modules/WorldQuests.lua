local _, NemUI = ...
local UI,Q,Layout=NemUI.QuestUI,NemUI.Quests,NemUI.Layout
local scopes={"zone","continent","map","world"}
local sorts={"time","title","zone","reward"}
local rewards={"all","gold","currency","item","xp","other","pending"}
local types={"all","normal","elite"}
local names={zone="This zone",continent="This continent",map="Map area",world="World (available)",time="Time left",title="Title",reward="Reward",
    all="All",gold="Gold",currency="Currency",item="Items",xp="Experience",other="Other",pending="Loading",normal="Not elite",elite="Elite"}

local function contains(values,value) for _,entry in ipairs(values) do if entry == value then return true end end end

NemUI.Modules:Register("worldQuests",{
    title="World quest list",
    description="Browse available zones/continents, filter rewards and factions, and share tracking/map actions with Objectives.",
    defaultEnabled=false,
    defaults={width=700,height=580,x=0.5,y=0.5,locked=false,respectPanels=false,scope="continent",sort="time",reward="all",questType="all",zoneID=0,factionID=0,trackedOnly=false},

    ValidateOptions=function(self,o)
        local ranges={width={540,1100},height={400,1000},x={0,1},y={0,1},zoneID={0,100000},factionID={0,100000}}
        for key,range in pairs(ranges) do if not NemUI:IsPlainNumber(o[key]) or o[key]<range[1] or o[key]>range[2] then return false,"Invalid world-quest " .. key end end
        if o.zoneID % 1 ~= 0 or o.factionID % 1 ~= 0 then return false,"Map and faction IDs must be integers." end
        for _,key in ipairs({"locked","respectPanels","trackedOnly"}) do if type(o[key]) ~= "boolean" then return false,"Invalid world-quest switch." end end
        if not contains(scopes,o.scope) or not contains(sorts,o.sort) or not contains(rewards,o.reward) or not contains(types,o.questType) then return false,"Invalid world-quest filter." end
        return true
    end,

    Filter=function(self,key,value)
        self.page=1
        self.scroll:SetVerticalScroll(0)
        local patch={[key]=value}
        if key == "scope" then patch.zoneID=0 end
        return NemUI.Profiles:SetModuleOptions("worldQuests",patch)
    end,

    Cycle=function(self,key,values)
        local current=self:GetOptions()[key]
        for i,value in ipairs(values) do if value == current then return self:Filter(key,values[i % #values+1]) end end
        return self:Filter(key,values[1])
    end,

    AvailableChoices=function(self,key)
        local values,seen={{id=0,name="All"}},{[0]=true}
        for _,record in pairs(Q.records) do
            if record.isWorld then
                local id=record[key]
                if id and not seen[id] then
                    seen[id]=true
                    values[#values+1]={id=id,name=key == "zoneID" and record.zone or record.factionName}
                end
            end
        end
        table.sort(values,function(a,b) if a.id == b.id then return false elseif a.id == 0 then return true elseif b.id == 0 then return false end; return a.name < b.name end)
        return values
    end,

    CycleChoice=function(self,key)
        local choices=self:AvailableChoices(key)
        for i,choice in ipairs(choices) do if choice.id == self:GetOptions()[key] then return self:Filter(key,choices[i % #choices+1].id) end end
        return self:Filter(key,0)
    end,

    AttachMapHooks=function(self)
        local map=WorldMapFrame
        if not map or self.hookedMap == map then return end
        self.hookedMap=map
        local function changed()
            if self.enabled and self:GetOptions().scope == "map" then Q:RequestRefresh() end
        end
        map:HookScript("OnShow",changed); map:HookScript("OnHide",changed)
        if hooksecurefunc and map.SetMapID then hooksecurefunc(map,"SetMapID",changed) end
    end,

    Render=function(self)
        if not self.enabled then return end
        local o=self:GetOptions()
        local records=Q:WorldRows(o,self.searchText)
        self.filteredRecords=records
        local pageCount=math.max(1,math.ceil(#records/20))
        self.page=math.max(1,math.min(self.page or 1,pageCount))
        self.window.title:SetText("World quests (" .. #records .. ")")
        local height,visible=0,0
        local width=self.window:GetWidth()-42
        for index=(self.page-1)*20+1,math.min(self.page*20,#records) do
            visible=visible+1
            local record=records[index]
            local row=self.rows[visible]
            if not row then row=UI:QuestRow(self.content); self.rows[visible]=row end
            row.header,row.record=nil,record
            row:ClearAllPoints(); row:SetPoint("TOPLEFT",0,-height); row:SetWidth(width)
            row.title:SetWidth(width-18)
            row.title:SetText((record.superTracked and "> " or "") .. (record.watched and "[Tracked] " or "") .. record.title)
            local theme=UI:Theme()
            row.title:SetTextColor(record.superTracked and theme.r or 0.95,record.superTracked and theme.g or 0.90,record.superTracked and theme.b or 0.75)
            local titleHeight=math.max(12,row.title:GetStringHeight())
            row.body:ClearAllPoints(); row.body:SetPoint("TOPLEFT",8,-titleHeight-12); row.body:SetWidth(width-18)
            row.body:SetText(record.zone .. " / " .. record.factionName .. (record.elite and " / Elite" or "")
                .. "\n" .. record.rewards.summary .. " / " .. Q:TimeText(record))
            row.barBG:Hide(); row.barFill:Hide()
            local rowHeight=titleHeight+math.max(24,row.body:GetStringHeight())+22
            row:SetHeight(rowHeight); row:Show(); height=height+rowHeight+4
        end
        for i=visible+1,#self.rows do self.rows[i]:Hide() end
        self.content:SetSize(width,math.max(1,height))
        self.empty:SetText(#records == 0 and (Q.scanning and "Loading available world quests..." or "No world quests match these filters or available map data.") or "")
        self.pageLabel:SetText("Page " .. self.page .. " / " .. pageCount .. "  (20 per page)")
        self.previous:SetEnabled(self.page > 1); self.next:SetEnabled(self.page < pageCount)
        self.controls.scope.label:SetText(names[o.scope])
        self.controls.sort.label:SetText("Sort: " .. names[o.sort])
        self.controls.reward.label:SetText("Reward: " .. names[o.reward])
        self.controls.questType.label:SetText("Type: " .. names[o.questType])
        for _,key in ipairs({"zoneID","factionID"}) do
            local label=o[key] == 0 and "All" or tostring(o[key])
            for _,choice in ipairs(self:AvailableChoices(key)) do if choice.id == o[key] then label=choice.name end end
            self.controls[key].label:SetText((key == "zoneID" and "Zone: " or "Faction: ") .. label)
        end
        self.tracked:SetChecked(o.trackedOnly)
        self.tracked:SetEnabled(not NemUI:IsInCombat())
        for _,button in pairs(self.controls) do button:SetEnabled(not NemUI:IsInCombat()) end
        local progress=Q.scanning and string.format("Scanning %d/%d maps",Q.scanDone or 0,Q.scanTotal or 0) or "Available client data"
        if Q.truncated then progress=progress .. " (map limit reached)" end
        self.scanLabel:SetText(progress)
    end,

    ApplyLayout=function(self)
        if NemUI:IsInCombat() then Layout.pending=true; return end
        UI:Fit(self,self.window)
        local toolbarScale=math.min(1,(self.window:GetWidth()-16)/684)
        self.toolbar:SetScale(toolbarScale)
        self.scroll:ClearAllPoints(); self.scroll:SetPoint("TOPLEFT",10,-150*toolbarScale)
        self.scroll:SetSize(self.window:GetWidth()-36,self.window:GetHeight()-150*toolbarScale-46)
        self.close:ClearAllPoints(); self.close:SetPoint("TOPRIGHT",self.window,"TOPRIGHT",-8,-5)
        self.previous:ClearAllPoints(); self.previous:SetPoint("BOTTOMLEFT",12,8)
        self.next:ClearAllPoints(); self.next:SetPoint("BOTTOMLEFT",100,8)
        self.pageLabel:ClearAllPoints(); self.pageLabel:SetPoint("BOTTOMLEFT",196,14)
        local wasShown=self.window:IsShown()
        self.layoutChanging=true
        self.window:SetShown(self.desiredVisible ~= false and not Layout:IsSuspended())
        self.layoutChanging=false
        if not wasShown and self.window:IsShown() then Q:RequestRefresh() end
        self:Render()
    end,

    Toggle=function(self)
        if not self.enabled then return false,"Enable World quest list in NemUI settings first." end
        self.desiredVisible=not self.window:IsShown()
        if NemUI:IsInCombat() then self.window:SetShown(self.desiredVisible); self:Render()
        else self:ApplyLayout() end
        Q:RequestRefresh()
        return true
    end,

    Tick=function(self)
        self:After(5,function(module)
            if module.window:IsShown() then module:Render() end
            module:Tick()
        end)
    end,

    OnInitialize=function(self)
        self.rows,self.controls,self.page,self.searchText={}, {},1,""
        self.window=UI:Panel(self,"NemUIWorldQuestWindow","World quests")
        UISpecialFrames[#UISpecialFrames+1]="NemUIWorldQuestWindow"
        self.window:SetScript("OnHide",function()
            if not NemUI.applying and not self.layoutChanging and self.enabled and not Layout:IsSuspended() then self.desiredVisible=false end
            if not NemUI.applying then Q:RequestRefresh() end
        end)
        self.close=UI:Button(self.window,"X",0,0,26,function() self.desiredVisible=false; self.window:Hide(); Q:RequestRefresh() end)
        self.toolbar=CreateFrame("Frame",nil,self.window)
        self.toolbar:SetPoint("TOPLEFT"); self.toolbar:SetSize(700,144)
        self.controls.scope=UI:Button(self.toolbar,"",12,-42,148,function() return self:Cycle("scope",scopes) end)
        self.controls.sort=UI:Button(self.toolbar,"",166,-42,120,function() return self:Cycle("sort",sorts) end)
        self.controls.reward=UI:Button(self.toolbar,"",292,-42,150,function() return self:Cycle("reward",rewards) end)
        self.controls.questType=UI:Button(self.toolbar,"",448,-42,232,function() return self:Cycle("questType",types) end)
        self.search=CreateFrame("EditBox",nil,self.toolbar,"InputBoxTemplate")
        self.search:SetPoint("TOPLEFT",18,-78); self.search:SetSize(210,26); self.search:SetAutoFocus(false); self.search:SetMaxBytes(100)
        self.search:SetScript("OnEscapePressed",function(frame) frame:ClearFocus() end)
        self.search:SetScript("OnTextChanged",function(frame)
            self.searchText=frame:GetText(); self.page=1
            if self.searchTimer then self.searchTimer:Cancel(); self.timers[self.searchTimer]=nil end
            if self.enabled then self.searchTimer=self:After(0.15,function() self.scroll:SetVerticalScroll(0); self:Render() end) end
        end)
        UI:Button(self.toolbar,"Search",238,-78,70,function() self.page=1; self:Render() end)
        self.controls.zoneID=UI:Button(self.toolbar,"",316,-78,174,function() return self:CycleChoice("zoneID") end)
        self.controls.factionID=UI:Button(self.toolbar,"",496,-78,184,function() return self:CycleChoice("factionID") end)
        self.tracked=CreateFrame("CheckButton",nil,self.toolbar,"UICheckButtonTemplate")
        self.tracked:SetPoint("TOPLEFT",10,-112); self.tracked:SetSize(26,26)
        UI:Text(self.tracked,"Tracked only",30,-6,120,"GameFontHighlightSmall")
        self.tracked:SetScript("OnClick",function(frame)
            local ok,err=self:Filter("trackedOnly",frame:GetChecked() == true)
            if not ok then NemUI:Print(err); self:Render() end
        end)
        self.controls.reset=UI:Button(self.toolbar,"Clear filters",170,-112,126,function()
            self.page=1; self.search:SetText("")
            return NemUI.Profiles:SetModuleOptions("worldQuests",{reward="all",questType="all",zoneID=0,factionID=0,trackedOnly=false})
        end)
        UI:Button(self.toolbar,"Refresh",302,-112,100,function() Q:RequestRefresh() end)
        self.scanLabel=UI:Text(self.toolbar,"",416,-119,264,"GameFontHighlightSmall")
        self.scroll,self.content=UI:Scroll(self.window,150)
        self.empty=UI:Text(self.content,"",0,0,620,"GameFontHighlightSmall")
        self.previous=UI:Button(self.window,"Previous",0,0,80,function() self.page=self.page-1; self.scroll:SetVerticalScroll(0); self:Render() end)
        self.next=UI:Button(self.window,"Next",0,0,80,function() self.page=self.page+1; self.scroll:SetVerticalScroll(0); self:Render() end)
        self.pageLabel=UI:Text(self.window,"",196,-546,400,"GameFontHighlightSmall")
    end,

    OnEnable=function(self)
        Layout:Activate("worldQuests")
        Q:Acquire(self,function(module) module:Render() end,function()
            return Q:MapsFor(self.window:IsShown() and self:GetOptions().scope or "zone")
        end)
        self:ApplyLayout(); self:AttachMapHooks(); self:Tick()
        self:RegisterEvent("ADDON_LOADED","AttachMapHooks")
        self:RegisterEvent("PLAYER_REGEN_DISABLED","Render")
        self:RegisterEvent("PLAYER_REGEN_ENABLED","Render")
    end,

    OnOptionsChanged=function(self,previous)
        self.page=1; self.scroll:SetVerticalScroll(0)
        self:ApplyLayout()
        if previous.scope ~= self:GetOptions().scope then Q:RequestRefresh() end
    end,

    OnDisable=function(self)
        Q:Release(self)
        self.window:StopMovingOrSizing()
        UI:HideTooltip(self)
        Layout:Deactivate("worldQuests")
    end,
})
