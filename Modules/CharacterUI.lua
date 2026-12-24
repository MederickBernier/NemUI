local _, NemUI = ...
local m=NemUI.Modules.registry.character
local C,T,L,U=NemUI.Character,NemUI.Tools,NemUI.Layout,NemUI.QuestUI
local backdrop={bgFile="Interface/Buttons/WHITE8X8",edgeFile="Interface/Buttons/WHITE8X8",edgeSize=1}
local titles={attributes="Attributes",secondary="Secondary stats",defense="Defense",general="General"}

local function label(parent,value,x,y,width,font)
    return U:Text(parent,value,x,y,width,font or "GameFontHighlightSmall")
end
local function button(parent,value,x,y,width,callback)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:SetSize(width,28); b:SetPoint("TOPLEFT",x,y); b:SetBackdrop(backdrop)
    b:SetBackdropColor(0.08,0.09,0.14,1); b:SetBackdropBorderColor(0.24,0.26,0.34,1)
    b.label=label(b,value,8,-7,width-16); b.label:SetWordWrap(false)
    b:SetScript("OnClick",function()
        if not m.enabled then return end
        m:Guard(function() local ok,err=callback(); if ok == false then m:Feedback(err) end end)
    end)
    return b
end
local function font(text,size) text:SetFont("Fonts/FRIZQT__.TTF",size,"") end

function m:CanShow()
    local access=self:CharacterAccess()
    return self.enabled and self.contentFits and not L:IsSuspended() and not NemUI.pendingApply
        and (access == true or (access == nil and not self:GetOptions().nativeRouting))
        and (not self:GetOptions().hideInCombat or not NemUI:IsInCombat())
end
function m:Visible()
    self.layoutChanging=true
    self.window:SetShown(self.desiredVisible == true and self:CanShow())
    self.layoutChanging=false
    self:SyncCharacterButton()
end
function m:Toggle()
    if not self.enabled then return false,"Enable Character stats and gear in settings first." end
    if self:GetOptions().nativeRouting then return self:OpenReplacement(false) end
    self.desiredVisible=not self.desiredVisible; self:ApplyLayout()
    if self.window:IsVisible() then self:RefreshData() end
    return true
end
function m:SelectTab(key)
    self.tab=key
    for name,page in pairs(self.pages) do page:SetShown(name == key) end
    if self.dirty then self:RefreshData() else self:Render() end
end
function m:ApplyLayout()
    if not self.enabled or not self.window then return end
    if NemUI:IsInCombat() then self:Visible(); return end
    local o=self:GetOptions(); local _,_,width,height=L:GetBounds(o.respectPanels)
    self.contentFits=width > 24 and height > 24
    if not self.contentFits then self:Visible(); return end
    local scale=math.min(1,(width-24)/o.width,(height-24)/o.height)
    self.window:SetSize(o.width,o.height); self.window:SetScale(scale)
    self.window:ClearAllPoints()
    self.window:SetPoint("BOTTOMLEFT",o.respectPanels and L.anchor or UIParent,"BOTTOMLEFT",
        o.x*math.max(0,width/scale-o.width),o.y*math.max(0,height/scale-o.height))
    self.window.header:SetWidth(o.width-64)
    for _,page in pairs(self.pages) do page:SetSize(o.width-32,o.height-196) end
    self.statsScroll:SetSize(o.width-56,o.height-204); self.statsContent:SetWidth(o.width-74)
    self.compareScroll:SetSize(o.width-56,o.height-350); self.compareContent:SetWidth(o.width-74)
    self.statusLabel:SetWidth(o.width-32); self.summary:SetWidth(o.width-32)
    self.compareInput:SetWidth(o.width-360)
    self.compareRun:ClearAllPoints(); self.compareRun:SetPoint("TOPRIGHT",self.pages.compare,"TOPRIGHT",-8,-48)
    self.gearDetail:SetWidth(o.width-74)
    self.setSummary:SetWidth(o.width-60)
    self:Visible(); self:Render()
end
function m:Accent()
    local color=NemUI.themes[NemUI.profile.general.accent]
    if self:GetOptions().classTint then
        local class=C:Context().class; local candidate=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if type(candidate) == "table" and C:Number(candidate.r) and C:Number(candidate.g) and C:Number(candidate.b) then color=candidate end
    end
    return color
end

function m:RenderStats()
    local o=self:GetOptions(); local data=self.snapshot and self.snapshot.stats
    local used,y=0,0; local width=self.statsContent:GetWidth()
    local function row(title,value,rating,heading)
        used=used+1
        local r=self.statRows[used]
        if not r then
            r=CreateFrame("Frame",nil,self.statsContent)
            r.title=label(r,"",0,0,300); r.value=label(r,"",0,0,200); r.rating=label(r,"",0,0,180)
            self.statRows[used]=r
        end
        r:ClearAllPoints(); r:SetPoint("TOPLEFT",0,-y); r:SetSize(width,30)
        r.title:ClearAllPoints(); r.title:SetPoint("TOPLEFT",4,-4); r.title:SetWidth(width*0.48)
        r.value:ClearAllPoints(); r.value:SetPoint("TOPLEFT",width*0.5,-4); r.value:SetWidth(width*0.25)
        r.rating:ClearAllPoints(); r.rating:SetPoint("TOPLEFT",width*0.77,-4); r.rating:SetWidth(width*0.22)
        r.title:SetText(title); r.value:SetText(value or ""); r.rating:SetText(rating or "")
        for _,text in ipairs({r.title,r.value,r.rating}) do font(text,o.fontSize) end
        local color=heading and self:Accent() or {r=0.88,g=0.9,b=0.95}
        r.title:SetTextColor(color.r,color.g,color.b); r:Show(); y=y+o.fontSize+15
    end
    if not data then row("Current values unavailable / updating","","")
    else
        row("Statistic","Value / effect","Raw rating",true)
        for _,group in ipairs(o.groupOrder) do
            if o[group] then
                row(titles[group],"","",true)
                for _,stat in ipairs(data[group]) do
                    local value=stat.key == "movement" and C:Number(stat.value) and string.format("%.2f",stat.value) or C:Format(stat.value,stat.percent)
                    row(stat.label,value,stat.rating ~= nil and C:Format(stat.rating) or (group == "secondary" and "Unavailable" or ""))
                end
            end
        end
        row("DR calculation","Unavailable","")
    end
    self.statsContent:SetHeight(math.max(self.statsScroll:GetHeight(),y))
    for i=used+1,#self.statRows do self.statRows[i]:Hide() end
end

function m:GearTooltip(row)
    if not self.enabled or not self.window:IsVisible() then return end
    local current=C:ItemLink(C:Call(GetInventoryItemLink,"player",row.slot)[1])
    if not row.link or current ~= row.link then self:RequestRefresh(); return end
    if GameTooltip and GameTooltip.SetInventoryItem then
        self.tooltipOwner=row
        GameTooltip:SetOwner(row,"ANCHOR_RIGHT"); GameTooltip:SetInventoryItem("player",row.slot); GameTooltip:Show()
    end
end
function m:SelectSlot(slot)
    self.selectedSlot=slot; self.comparison=nil; self:Render()
end
function m:RenderGear()
    local o=self:GetOptions(); local data=self.snapshot and self.snapshot.gear
    local colWidth=(self.window:GetWidth()-44)/2
    local rowHeight=math.floor((self.window:GetHeight()-360)/9)
    for i,definition in ipairs(C.slots) do
        local r=self.gearRows[i]; local item=data and data.bySlot[definition[1]]
        local column=i <= 9 and 0 or 1; local index=(i-1)%9
        r:ClearAllPoints(); r:SetPoint("TOPLEFT",column*(colWidth+12),-index*rowHeight); r:SetSize(colWidth,rowHeight-3)
        r.label:SetWidth(colWidth-16); r.detail:SetWidth(colWidth-16)
        font(r.label,math.min(o.fontSize,14)); font(r.detail,10)
        r.slot=definition[1]; r.link=item and item.state == "ready" and item.link or nil
        local name=item and (item.state == "empty" and "Empty" or (item.state == "ready" and C:Display(item.name) or (item.state == "loading" and "Loading..." or "Unavailable"))) or "Updating..."
        r.label:SetText(definition[2] .. ": " .. name)
        local details=""
        if item and item.state == "ready" then
            details="ilvl " .. C:Format(item.level)
            if o.showDurability then details=details .. "  /  durability " .. C:Format(item.durability,true) end
        end
        r.detail:SetText(details)
        local accent=self:Accent()
        r:SetBackdropBorderColor(self.selectedSlot == definition[1] and accent.r or 0.24,self.selectedSlot == definition[1] and accent.g or 0.26,self.selectedSlot == definition[1] and accent.b or 0.34,1)
    end
    self.gearDetailScroll:ClearAllPoints(); self.gearDetailScroll:SetPoint("TOPLEFT",0,-9*rowHeight-8)
    self.gearDetailScroll:SetSize(self.window:GetWidth()-56,self.pages.gear:GetHeight()-9*rowHeight-8)
    self.gearDetailContent:SetWidth(self.window:GetWidth()-74)
    local selected=data and data.bySlot[self.selectedSlot or 1]
    local text="Select a slot. Hover for its current native item tooltip; modified clicks use native item-link handling."
    if selected and selected.state == "ready" then
        text=selected.label .. ": " .. C:Display(selected.name) .. "\nItem level: " .. C:Format(selected.level)
        if o.showDurability then text=text .. "   Durability: " .. C:Format(selected.durability,true) end
        if o.showEnhancements then
            text=text .. "\nPermanent enchant: " .. (selected.enchant and (selected.enchant == 0 and "none recorded in link" or ("ID " .. selected.enchant)) or "unavailable")
            local gems={}; for _,gem in ipairs(selected.gems or {}) do gems[#gems+1]=C:Display(gem.name) end
            text=text .. "\nGems reported: " .. (#gems > 0 and table.concat(gems,", ") or "none available")
            text=text .. "\nThese are observations, not missing-enhancement warnings. See the native tooltip for full details."
        end
    end
    font(self.gearDetail,o.fontSize); self.gearDetail:SetText(text)
    self.gearDetailContent:SetHeight(math.max(self.gearDetailScroll:GetHeight(),self.gearDetail:GetStringHeight()+16))
end

function m:RenderComparison()
    local selected
    for _,slot in ipairs(C.slots) do if slot[1] == (self.selectedSlot or 1) then selected=slot[2] end end
    self.compareSlot.label:SetText("Against: " .. (selected or "Head") .. " (cycle)")
    local result=self.comparison; local lines={}
    if result and self.snapshot then
        lines[#lines+1]=C:Display(result.after.name) .. " minus " .. C:Display(result.before.name)
        lines[#lines+1]="Item level difference: " .. (result.levelDelta and string.format("%+.1f",result.levelDelta) or "Unavailable")
        for _,row in ipairs(result.rows) do lines[#lines+1]=string.format("%s: %.0f -> %.0f   (%+.0f)",row.label,row.before,row.after,row.delta) end
        if #result.rows == 0 then lines[#lines+1]="No compared modifiers were reported." end
    else lines[1]="Choose an equipped slot and enter another item link, then click Compare." end
    self.compareText:SetWidth(self.window:GetWidth()-88); font(self.compareText,self:GetOptions().fontSize)
    self.compareText:SetText(table.concat(lines,"\n\n"))
    self.compareContent:SetHeight(math.max(self.compareScroll:GetHeight(),self.compareText:GetStringHeight()+16))
end

function m:RenderSets()
    local sets=self.snapshot and self.snapshot.sets
    local perPage=math.max(3,math.min(8,math.floor((self.window:GetHeight()-380)/46)))
    local pages=math.max(1,math.ceil(#(sets or {})/perPage))
    self.setPage=math.max(1,math.min(self.setPage or 1,pages))
    for i=1,8 do
        local row=self.setRows[i]; local set=sets and i <= perPage and sets[(self.setPage-1)*perPage+i] or nil
        row.reference=set
        row:SetWidth(self.window:GetWidth()-48); row.label:SetWidth(self.window:GetWidth()-70)
        if set then
            row.label:SetText(C:Display(set.name) .. (set.equipped and " (equipped)" or "") .. " / in bags " .. C:Format(set.bag) .. " / missing " .. C:Format(set.lost))
        end
        row:SetShown(set ~= nil)
    end
    self.setPageLabel:SetText(self.setPage .. " / " .. pages)
    self.setPrevious:SetEnabled(self.setPage > 1); self.setNext:SetEnabled(self.setPage < pages)
    local selected=self.selectedSet
    self.setSummary:SetText(selected and ("Selected: " .. C:Display(selected.name) .. ". Equip applies the native set once, after current contents, locks, cursor and missing items are checked.")
        or (self.snapshot and self.snapshot.setReason or "Select a native equipment set to review it. Create/edit sets in the native character window."))
    self.equipButton:SetEnabled(selected ~= nil and not NemUI:IsInCombat() and not NemUI.pendingApply and not self.swapPending)
    self.equipButton:SetShown(self.tab == "sets")
end

function m:RenderContents()
    if not self.window then return end
    local color=self:Accent(); self.window:SetBackdropBorderColor(color.r,color.g,color.b,1)
    self.window.title:SetTextColor(color.r,color.g,color.b)
    local context=NemUI.Profiles.context
    self.window.title:SetText(C:Display(context.characterName) .. " - " .. C:Display(context.specName or "No specialization"))
    local gear=self.snapshot and self.snapshot.gear
    self.summary:SetText(gear and ("Equipped average: " .. C:Format(gear.equipped) .. "   /   Native overall average: " .. C:Format(gear.average) .. "   /   PvP average: " .. C:Format(gear.pvp)) or "Current character data unavailable / updating")
    for key,b in pairs(self.tabs) do b:SetBackdropBorderColor(key == self.tab and color.r or 0.24,key == self.tab and color.g or 0.26,key == self.tab and color.b or 0.34,1) end
    self:RenderStats(); self:RenderGear(); self:RenderComparison(); self:RenderSets()
    self.statusLabel:SetText(self.feedbackText or (self.snapshot and self.snapshot.stats.restricted and "Stats are currently restricted. Unavailable values are not inferred or retained."
        or "Current player only. Raw item differences do not predict upgrades. DR calculations are unavailable."))
    self.nativeButton:SetEnabled(not NemUI:IsInCombat() and not NemUI.pendingApply)
    self.reputationButton:SetEnabled(not NemUI:IsInCombat() and not NemUI.pendingApply)
    self.currencyButton:SetEnabled(not NemUI:IsInCombat() and not NemUI.pendingApply)
end
function m:Render() return self:Guard(self.RenderContents,self) end

function m:CaptureCursor()
    local info=C:Call(GetCursorInfo)
    if info[1] ~= "item" or not C:ItemLink(info[3]) then return false,"Drop an accessible item onto the comparison field." end
    self.compareInput:SetText(info[3]); C:Call(ClearCursor)
    return true
end

function m:CreateWindow()
    local window=self:TrackFrame(CreateFrame("Frame","NemUICharacterWindow",UIParent,"BackdropTemplate")); self.window=window
    window:Hide(); window:SetFrameStrata("DIALOG"); window:SetClampedToScreen(true); window:SetMovable(true); window:EnableMouse(true)
    window:SetBackdrop(backdrop); window:SetBackdropColor(0.035,0.045,0.07,0.98)
    UISpecialFrames[#UISpecialFrames+1]="NemUICharacterWindow"
    local header=CreateFrame("Frame",nil,window); window.header=header; header:SetPoint("TOPLEFT",0,0); header:SetSize(936,42)
    header:EnableMouse(true); header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart",function() if not self:GetOptions().locked and not NemUI:IsInCombat() then window:StartMoving() end end)
    header:SetScript("OnDragStop",function()
        self:Guard(function()
            window:StopMovingOrSizing()
            if NemUI:IsInCombat() then return end
            local o=self:GetOptions(); local left,bottom,width,height=L:GetBounds(o.respectPanels); local scale=window:GetScale()
            local x=(window:GetLeft()*scale-left)/math.max(1,width-window:GetWidth()*scale)
            local y=(window:GetBottom()*scale-bottom)/math.max(1,height-window:GetHeight()*scale)
            NemUI.Profiles:SetModuleOptions("character",{x=math.max(0,math.min(1,x)),y=math.max(0,math.min(1,y))})
        end)
    end)
    window.title=label(header,"Character stats and gear",16,-14,500,"GameFontNormalLarge")
    local close=button(window,"X",0,0,34,function() self.desiredVisible=false; window:Hide() end)
    close:ClearAllPoints(); close:SetPoint("TOPRIGHT",-12,-8)
    self.summary=label(window,"",16,-48,950)
    self.tabs,self.pages={},{}
    for i,entry in ipairs({{"stats","Stats"},{"gear","Gear"},{"compare","Compare items"},{"sets","Equipment sets"}}) do
        local key=entry[1]
        self.tabs[key]=button(window,entry[2],16+(i-1)*176,-76,164,function() self:SelectTab(key) end)
        local page=CreateFrame("Frame",nil,window); page:SetPoint("TOPLEFT",16,-116); self.pages[key]=page
    end
    self.refreshButton=button(window,"Refresh",720,-76,120,function()
        self.requests={}; self.requestOrder={}; self.comparison=nil; self.feedbackText=nil; self:RefreshData()
    end)
    self.statsScroll,self.statsContent=U:Scroll(self.pages.stats,0); self.statsScroll:ClearAllPoints(); self.statsScroll:SetPoint("TOPLEFT",0,0)
    self.statRows={}; self.gearRows={}; self.setRows={}
    for i,entry in ipairs(C.slots) do
        local row=button(self.pages.gear,"",0,0,460,function() self:SelectSlot(entry[1]) end)
        row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT",8,-3)
        row.detail=label(row,"",8,-20,440)
        row:SetScript("OnClick",function(_,mouseButton)
            if not self.enabled then return end
            self:Guard(function()
                self:SelectSlot(entry[1])
                local current=C:ItemLink(C:Call(GetInventoryItemLink,"player",entry[1])[1])
                if row.link and current == row.link and HandleModifiedItemClick then HandleModifiedItemClick(current) end
            end)
        end)
        row:SetScript("OnEnter",function() self:Guard(self.GearTooltip,self,row) end)
        row:SetScript("OnLeave",function() if GameTooltip and GameTooltip:IsOwned(row) then GameTooltip:Hide() end end)
        self.gearRows[i]=row
    end
    self.gearDetailScroll,self.gearDetailContent=U:Scroll(self.pages.gear,0)
    self.gearDetail=label(self.gearDetailContent,"",4,-4,940)
    self.compareSlot=button(self.pages.compare,"",0,0,360,function()
        local index=1; for i,slot in ipairs(C.slots) do if slot[1] == (self.selectedSlot or 1) then index=i end end
        self:SelectSlot(C.slots[index%#C.slots+1][1])
    end)
    self.compareInput=CreateFrame("EditBox",nil,self.pages.compare,"InputBoxTemplate")
    self.compareInput:SetPoint("TOPLEFT",8,-48); self.compareInput:SetSize(640,28); self.compareInput:SetAutoFocus(false); self.compareInput:SetMaxBytes(2048)
    self.compareInput:SetScript("OnEscapePressed",function(box) box:ClearFocus() end)
    self.compareInput:SetScript("OnTextChanged",function() self.comparison=nil; if self.compareText then self:RenderComparison() end end)
    self.compareInput:SetScript("OnReceiveDrag",function() self:Guard(function() local ok,err=self:CaptureCursor(); if not ok then self:Feedback(err) end end) end)
    self.compareRun=button(self.pages.compare,"Compare",700,-48,180,function() return self:CompareLink(self.compareInput:GetText()) end)
    label(self.pages.compare,"Raw item bonuses and item level only. Other modifiers, sockets, set effects, slot compatibility and two-hand conflicts are not evaluated. No automatic equip or upgrade ranking.",0,-92,810)
    self.compareScroll,self.compareContent=U:Scroll(self.pages.compare,142); self.compareScroll:ClearAllPoints(); self.compareScroll:SetPoint("TOPLEFT",0,-142)
    self.compareText=label(self.compareContent,"",4,-4,900)
    for i=1,8 do
        local row
        row=button(self.pages.sets,"",0,-(i-1)*46,940,function() if row.reference then return self:SelectSet(row.reference) end end)
        row:SetHeight(40); self.setRows[i]=row
    end
    self.setPrevious=button(self.pages.sets,"<",0,0,44,function() self.setPage=self.setPage-1; self:RenderSets() end)
    self.setPrevious:ClearAllPoints(); self.setPrevious:SetPoint("BOTTOMLEFT",0,74)
    self.setNext=button(self.pages.sets,">",0,0,44,function() self.setPage=self.setPage+1; self:RenderSets() end)
    self.setNext:ClearAllPoints(); self.setNext:SetPoint("BOTTOMLEFT",154,74)
    self.setPageLabel=label(self.pages.sets,"",70,0,80); self.setPageLabel:ClearAllPoints(); self.setPageLabel:SetPoint("BOTTOMLEFT",70,82)
    self.setSummary=label(self.pages.sets,"",0,0,940); self.setSummary:ClearAllPoints(); self.setSummary:SetPoint("BOTTOMLEFT",0,26)
    self.equipButton=button(window,"Equip selected set",16,0,210,function() return self:EquipSelected() end)
    self.equipButton:ClearAllPoints(); self.equipButton:SetPoint("BOTTOMLEFT",16,44)
    self.nativeButton=button(window,"Native character",244,0,190,function() return self:NativeCharacter() end)
    self.nativeButton:ClearAllPoints(); self.nativeButton:SetPoint("BOTTOMRIGHT",-16,44)
    self.reputationButton=button(window,"Reputation",244,0,136,function() return self:NativeCharacter("ReputationFrame") end)
    self.reputationButton:ClearAllPoints(); self.reputationButton:SetPoint("BOTTOMLEFT",244,44)
    self.currencyButton=button(window,"Currencies",392,0,136,function() return self:NativeCharacter("TokenFrame") end)
    self.currencyButton:ClearAllPoints(); self.currencyButton:SetPoint("BOTTOMLEFT",392,44)
    self.statusLabel=label(window,"",16,0,950); self.statusLabel:ClearAllPoints(); self.statusLabel:SetPoint("BOTTOMLEFT",16,12)
    window:SetScript("OnShow",function() self:Guard(self.RefreshData,self) end)
    window:SetScript("OnHide",function()
        window:StopMovingOrSizing(); self.compareInput:ClearFocus()
        if not self.layoutChanging then self.desiredVisible=false end
        if self.tooltipOwner and GameTooltip and GameTooltip:IsOwned(self.tooltipOwner) then GameTooltip:Hide() end
        self:SyncCharacterButton()
    end)
    self.selectedSlot=1; self.tab="stats"
    for key,page in pairs(self.pages) do page:SetShown(key == "stats") end
    self.windowReady=true
end
