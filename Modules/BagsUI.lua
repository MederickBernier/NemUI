local _, NemUI = ...
local m=NemUI.Modules.registry.bags
local B,C,T,L,U=NemUI.Bags,NemUI.Character,NemUI.Tools,NemUI.Layout,NemUI.QuestUI
local backdrop={bgFile="Interface/Buttons/WHITE8X8",edgeFile="Interface/Buttons/WHITE8X8",edgeSize=1}
local function text(parent,value,x,y,width,font) return U:Text(parent,value,x,y,width,font or "GameFontHighlightSmall") end
local function button(parent,value,x,y,width,callback)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate"); b:SetSize(width,28); b:SetPoint("TOPLEFT",x,y); b:SetBackdrop(backdrop)
    b:SetBackdropColor(0.08,0.09,0.14,1); b:SetBackdropBorderColor(0.24,0.26,0.34,1)
    b.label=text(b,value,8,-7,width-16); b.label:SetWordWrap(false)
    b:SetScript("OnClick",function()
        if not m.enabled then return end
        m:Guard(function() local ok,err=callback(); if ok == false then m:Feedback(err) end end)
    end)
    return b
end
local function flag(value) if value == nil then return "Unavailable" end; return value and "Yes" or "No" end

function m:CanShow()
    return self.enabled and self.contentFits and not NemUI:IsInCombat() and not NemUI.pendingApply and not L:IsSuspended()
        and C:Call(ContainerFrame_AllowedToOpenBags)[1] == true
end
function m:Visible()
    if not self.window then return end
    self.layoutChanging=true; self.window:SetShown(self.desiredVisible == true and self:CanShow()); self.layoutChanging=false
end
function m:Close()
    self.desiredVisible=false; self.routeOwner=nil
    if self.window then self.window:Hide() end
end
function m:Open(owner)
    if not self.enabled then return false,"Enable Bags in NemUI settings first." end
    local conflict=self:Conflict(); if conflict then return false,conflict end
    if self.routingYielded then return false,"Native routing yielded to a later writer. Resolve bag ownership and toggle routing off/on or reload." end
    if NemUI:IsInCombat() or NemUI.pendingApply or L:IsSuspended() or C:Call(ContainerFrame_AllowedToOpenBags)[1] ~= true then return false,"Use native bags until this context permits NemUI bags." end
    if not self.desiredVisible then self.routeOwner=owner end
    local close=self.NativeFunction and self:NativeFunction("CloseAllBags") or CloseAllBags
    self.opening=true; local result=C:Call(close); self.opening=false
    if not result.ok or C:Call(IsAnyBagOpen)[1] ~= false then return false,"Native bags could not release their visible window. Use native bags." end
    self.desiredVisible=true; self:ApplyLayout()
    if not self.window:IsVisible() then self.desiredVisible=false; return false,"The available area cannot show NemUI bags. Use native bags." end
    self:RefreshData(); return true
end
function m:Toggle() if self.desiredVisible then self:Close(); return true end; return self:Open() end
function m:ChangeView()
    self.selected=nil; self.sortReview=nil; self.sortPopup:Hide(); self.page=1; self:CloseSplit(); self:Render()
end
function m:ApplyLayout()
    if not self.enabled or not self.window then return end
    if NemUI:IsInCombat() then self:Visible(); return end
    local o=self:GetOptions(); local _,_,width,height=L:GetBounds(o.respectPanels)
    self.contentFits=width > 24 and height > 24
    if not self.contentFits then self:Visible(); return end
    local scale=math.min(1,(width-24)/o.width,(height-24)/o.height)
    self.window:SetSize(o.width,o.height); self.window:SetScale(scale); self.window:ClearAllPoints()
    self.window:SetPoint("BOTTOMLEFT",o.respectPanels and L.anchor or UIParent,"BOTTOMLEFT",
        o.x*math.max(0,width/scale-o.width),o.y*math.max(0,height/scale-o.height))
    self.window.header:SetWidth(o.width-64); self.summary:SetWidth(o.width-32); self.statusLabel:SetWidth(o.width-32)
    self.scroll:SetSize(o.width-56,o.height-330); self.content:SetWidth(o.width-56)
    self.detailScroll:SetSize(o.width-246,104); self.detailContent:SetWidth(o.width-266); self.detailText:SetWidth(o.width-276)
    self:Visible(); self:Render()
end
function m:ReleaseRows()
    self:CloseSplit()
    if self.tooltipOwner and GameTooltip and GameTooltip:IsOwned(self.tooltipOwner) then GameTooltip:Hide() end
    self.tooltipOwner=nil
    for _,row in ipairs(self.rows) do row.reference=nil; row.hasStackSplit=nil; row:Hide() end
    for _,heading in ipairs(self.headings) do heading:Hide() end
end
function m:Tooltip(row)
    if not self.enabled or not self.window:IsVisible() or not row.reference or not B:Matches(row.reference,true) then
        if GameTooltip and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
        return
    end
    if row.reference.state == "empty" then return end
    if GameTooltip and GameTooltip.SetBagItem then
        self.tooltipOwner=row; GameTooltip:SetOwner(row,"ANCHOR_RIGHT"); GameTooltip:SetBagItem(row.reference.bag,row.reference.slot); GameTooltip:Show()
    end
end
function m:CreateRow(index)
    local row=CreateFrame("ItemButton",nil,self.bagParents[0],"ContainerFrameItemButtonTemplate")
    row.nemuiBagRow=true; row.containerFrame=self.window
    row:RegisterForClicks("LeftButtonUp","RightButtonUp","MiddleButtonUp"); row:RegisterForDrag("LeftButton")
    row.badge=text(row,"",1,-1,40); row.badge:SetWordWrap(false)
    row.level=text(row,"",1,0,40); row.level:ClearAllPoints(); row.level:SetPoint("BOTTOMLEFT",1,1)
    row:SetScript("OnClick",function(_,mouse)
        if not self.enabled then return end
        self:Guard(function()
            local ok,err
            if mouse == "MiddleButton" then ok,err=self:Select(row) else ok,err=self:Dispatch(row,mouse) end
            if ok == false then self:Feedback(err) end
        end)
    end)
    row:SetScript("OnDragStart",function() if self.enabled then self:Guard(function() local ok,err=self:Dispatch(row,"LeftButton"); if not ok then self:Feedback(err) end end) end end)
    row:SetScript("OnReceiveDrag",row:GetScript("OnDragStart"))
    row:SetScript("OnEnter",function() self:Guard(self.Tooltip,self,row) end)
    row.UpdateTooltip=function(owner) self:Guard(self.Tooltip,self,owner) end
    row:SetScript("OnLeave",function() if GameTooltip and GameTooltip:IsOwned(row) then GameTooltip:Hide() end end)
    self.rows[index]=row; return row
end
function m:BindRow(row,item,x,y)
    row:SetParent(self.bagParents[item.bag]); row:SetID(item.slot); row:ClearAllPoints(); row:SetPoint("TOPLEFT",x,-y)
    row:SetSize(self:GetOptions().iconSize,self:GetOptions().iconSize); row.reference=item
    row:SetHasItem(item.state ~= "empty"); row:SetReadable(item.readable == true)
    row:SetItemButtonTexture(item.icon or (item.state ~= "empty" and 134400 or nil))
    row:SetItemButtonCount(item.count or 0)
    if row.SetItemButtonQuality then row:SetItemButtonQuality(self:GetOptions().showQuality and item.quality or nil) end
    if row.Cooldown then row.Cooldown:Hide() end
    row.badge:SetText((item.favorite and "*" or "") .. ((item.softLocked or item.locked) and "L" or ""))
    row.level:SetText(self:GetOptions().showLevel and item.level and C:Format(item.level) or "")
    row:SetEnabled(item.signature ~= nil); row:Show()
end
function m:RenderDetails()
    if not self.detailText then return end
    local item=self.selected; local o=self:GetOptions()
    local value="Middle-click an item to review details, favorite it, lock NemUI actions or assign a display category. Left/right/drag use native item controls."
    if item then
        value=C:Display(item.name or (item.id and ("Item " .. item.id) or "Empty slot")) .. " / " .. C:Display(item.bagName) .. " / slot " .. item.slot
        if o.showLevel then value=value .. "\nItem level: " .. C:Format(item.level) end
        if o.showQuality then value=value .. " / quality: " .. C:Format(item.quality) end
        if o.showBinding then value=value .. " / bound: " .. flag(item.bound) end
        if o.showSet then value=value .. "\nEquipment set: " .. flag(item.inSet) .. (item.setNames and item.setNames ~= "" and (" (" .. C:Display(item.setNames) .. ")") or "") end
        if o.showReagent then value=value .. " / crafting reagent: " .. flag(item.reagent) end
        if o.showCollection then value=value .. "\nTransmog source known: " .. flag(item.sourceKnown) .. " (not all collection types)" end
        local excluded=item.id and NemUI.profile.modules.vendor.options.excludedItems[tostring(item.id)] == true
        value=value .. "\nVendor exclusion: " .. flag(excluded) .. ". Favorites/locks protect NemUI automatic junk sales; other addons/native actions have their own rules."
    end
    self.detailText:SetText(value); self.detailContent:SetHeight(math.max(104,self.detailText:GetStringHeight()+12))
    local editable=NemUI:CanEdit(); local enabled=editable and item ~= nil and item.id ~= nil
    self.favorite:SetEnabled(enabled); self.itemLock:SetEnabled(enabled); self.categoryItem:SetEnabled(enabled); self.vendorExclude:SetEnabled(enabled)
    self.favorite.label:SetText(item and item.favorite and "Remove favorite" or "Favorite ID")
    self.itemLock.label:SetText(item and item.softLocked and "Unlock NemUI actions" or "Lock NemUI actions")
    self.categoryItem.label:SetText("Category: " .. (item and item.id and (o.categoryOverrides[tostring(item.id)] or "auto") or "auto"))
end
function m:RenderContents()
    if not self.windowReady then return end
    local o=self:GetOptions(); local color=NemUI.themes[NemUI.profile.general.accent]
    self.window:SetBackdropBorderColor(color.r,color.g,color.b,1)
    self:ReleaseRows()
    local visible=B:View(self.snapshot,o,self.searchText,self.category,self.quality,self.bagFilter)
    local pages=math.max(1,math.ceil(#visible/96)); self.page=math.max(1,math.min(self.page or 1,pages))
    local columns=math.max(1,math.floor((o.width-64)/(o.iconSize+8)))
    local pitch=o.iconSize+8; local y,column,used,headers=0,0,0,0; local lastCategory
    for index=(self.page-1)*96+1,math.min(self.page*96,#visible) do
        local item=visible[index]
        if item.category ~= lastCategory then
            if column > 0 then y=y+pitch end
            column=0; headers=headers+1
            local heading=self.headings[headers]
            if not heading then heading=text(self.content,"",0,0,600,"GameFontNormal"); self.headings[headers]=heading end
            heading:ClearAllPoints(); heading:SetPoint("TOPLEFT",0,-y); heading:SetText(B.labels[item.category]); heading:Show()
            y=y+24; lastCategory=item.category
        end
        used=used+1; local row=self.rows[used] or self:CreateRow(used)
        self:BindRow(row,item,column*pitch,y); column=column+1
        if column >= columns then column=0; y=y+pitch end
    end
    if column > 0 then y=y+pitch end
    self.content:SetHeight(math.max(self.scroll:GetHeight(),y+8))
    local scan=self.snapshot
    self.summary:SetText(scan and ("Carried bags: " .. scan.total .. " slots / free " .. (scan.free and tostring(scan.free) or "Unavailable") .. " / matching " .. #visible .. ". Specialty-bag space is not interchangeable.") or (self.scanReason or "Current bag data unavailable / updating"))
    self.pageLabel:SetText(self.page .. " / " .. pages); self.previous:SetEnabled(self.page > 1); self.next:SetEnabled(self.page < pages)
    self.categoryFilter.label:SetText("Category: " .. (B.labels[self.category] or "All"))
    self.qualityFilter.label:SetText("Quality: " .. (self.quality == -1 and "All" or tostring(self.quality)))
    self.bagFilterButton.label:SetText("Bag: " .. (self.bagFilter == -1 and "All" or tostring(self.bagFilter)))
    self.statusLabel:SetText(self.feedbackText or "* favorite / L native or NemUI lock. Sorting is manual. Bank and offline inventory are not included.")
    self:RenderDetails()
end
function m:Render() return self:Guard(self.RenderContents,self) end

function m:CreateWindow()
    local window=self:TrackFrame(CreateFrame("Frame","NemUIBagsWindow",UIParent,"BackdropTemplate")); self.window=window
    window:Hide(); window:SetFrameStrata("DIALOG"); window:SetClampedToScreen(true); window:SetMovable(true); window:EnableMouse(true)
    window:SetBackdrop(backdrop); window:SetBackdropColor(0.035,0.045,0.07,0.98)
    window.IsCombinedBagContainer=function() return true end
    UISpecialFrames[#UISpecialFrames+1]="NemUIBagsWindow"
    local header=CreateFrame("Frame",nil,window); window.header=header; header:SetPoint("TOPLEFT",0,0); header:SetSize(936,40)
    header:EnableMouse(true); header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart",function() if not self:GetOptions().locked and not NemUI:IsInCombat() then window:StartMoving() end end)
    header:SetScript("OnDragStop",function()
        self:Guard(function()
            window:StopMovingOrSizing(); if NemUI:IsInCombat() then return end
            local o=self:GetOptions(); local left,bottom,width,height=L:GetBounds(o.respectPanels); local scale=window:GetScale()
            NemUI.Profiles:SetModuleOptions("bags",{x=math.max(0,math.min(1,(window:GetLeft()*scale-left)/math.max(1,width-window:GetWidth()*scale))),
                y=math.max(0,math.min(1,(window:GetBottom()*scale-bottom)/math.max(1,height-window:GetHeight()*scale)))})
        end)
    end)
    text(header,"NemUI bags",16,-14,500,"GameFontNormalLarge")
    local close=button(window,"X",0,0,34,function() self:Close() end); close:ClearAllPoints(); close:SetPoint("TOPRIGHT",-12,-8)
    self.summary=text(window,"",16,-48,950)
    self.search=CreateFrame("EditBox",nil,window,"InputBoxTemplate"); self.search:SetPoint("TOPLEFT",24,-76); self.search:SetSize(300,28); self.search:SetAutoFocus(false); self.search:SetMaxBytes(100)
    self.search:SetScript("OnEscapePressed",function(box) box:ClearFocus() end)
    self.search:SetScript("OnTextChanged",function(box) self:Guard(function() self.searchText=box:GetText(); self:ChangeView() end) end)
    self.categoryFilter=button(window,"",342,-76,210,function()
        local index=0; for i,key in ipairs(B.categories) do if key == self.category then index=i end end
        self.category=index == #B.categories and "all" or B.categories[index+1]; self:ChangeView()
    end)
    self.qualityFilter=button(window,"",562,-76,160,function() self.quality=self.quality == 8 and -1 or self.quality+1; self:ChangeView() end)
    self.bagFilterButton=button(window,"",16,-112,180,function()
        local last=B:LastBag() or 5; self.bagFilter=self.bagFilter == last and -1 or self.bagFilter+1; self:ChangeView()
    end)
    self.sort=button(window,"Sort bags...",210,-112,150,function() return self:PrepareSort() end)
    self.refresh=button(window,"Refresh",374,-112,130,function() self.requests={}; self.requestOrder={}; self:Invalidate(); self:RefreshData() end)
    self.native=button(window,"Native bags",518,-112,150,function() return self:NativeBags() end)
    self.scroll,self.content=U:Scroll(window,156); self.scroll:ClearAllPoints(); self.scroll:SetPoint("TOPLEFT",16,-156)
    self.rows,self.headings,self.bagParents={},{},{}
    for bag=0,B.maxBag do local parent=CreateFrame("Frame",nil,self.content); parent:SetAllPoints(self.content); parent:SetID(bag); self.bagParents[bag]=parent end
    self.detailScroll,self.detailContent=U:Scroll(window,0); self.detailScroll:ClearAllPoints(); self.detailScroll:SetPoint("BOTTOMLEFT",16,62)
    self.detailText=text(self.detailContent,"",0,-2,700)
    self.favorite=button(window,"Favorite ID",0,0,190,function()
        local item=self.selected; return self:SetSelected("favorites",item and not item.favorite or false)
    end)
    self.itemLock=button(window,"Lock NemUI actions",0,0,190,function() local item=self.selected; return self:SetSelected("lockedItems",item and not item.softLocked or false) end)
    self.categoryItem=button(window,"Category: auto",0,0,190,function()
        local item=self.selected; if not item or not item.id then return false,"Select an item first." end
        local order={"auto","favorites","gear","consumables","reagents","quest","junk","other"}
        local current=self:GetOptions().categoryOverrides[tostring(item.id)] or "auto"
        for i,key in ipairs(order) do if key == current then return self:SetSelected("categoryOverrides",order[i%#order+1]) end end
    end)
    self.vendorExclude=button(window,"Toggle vendor exclusion",0,0,190,function()
        local item=self.selected; if not item or not item.id or not B:Matches(item) then return false,"Select a current item first." end
        local options=NemUI.profile.modules.vendor.options
        local ok,err=NemUI.Profiles:SetModuleOptions("vendor",{excludedItems={[tostring(item.id)]=not options.excludedItems[tostring(item.id)]}})
        self:RenderDetails(); return ok,err
    end)
    for i,b in ipairs({self.favorite,self.itemLock,self.categoryItem,self.vendorExclude}) do b:ClearAllPoints(); b:SetPoint("BOTTOMRIGHT",-16,146-(i-1)*28) end
    self.previous=button(window,"<",16,0,44,function() self.page=self.page-1; self:Render() end); self.previous:ClearAllPoints(); self.previous:SetPoint("BOTTOMLEFT",16,28)
    self.next=button(window,">",168,0,44,function() self.page=self.page+1; self:Render() end); self.next:ClearAllPoints(); self.next:SetPoint("BOTTOMLEFT",168,28)
    self.pageLabel=text(window,"",70,0,80); self.pageLabel:ClearAllPoints(); self.pageLabel:SetPoint("BOTTOMLEFT",76,36)
    self.statusLabel=text(window,"",16,0,950); self.statusLabel:ClearAllPoints(); self.statusLabel:SetPoint("BOTTOMLEFT",16,6)
    self.sortPopup=CreateFrame("Frame",nil,window,"BackdropTemplate"); self.sortPopup:SetSize(620,200); self.sortPopup:SetPoint("CENTER"); self.sortPopup:SetFrameLevel(window:GetFrameLevel()+30)
    self.sortPopup:EnableMouse(true); self.sortPopup:SetBackdrop(backdrop); self.sortPopup:SetBackdropColor(0.06,0.07,0.11,1)
    text(self.sortPopup,"Run native Sort Bags once?\n\nThis physically moves items using native bag rules. Display categories do not control it. Active NemUI item locks or unknown/native-locked items block this action. Favorites remain protected only from NemUI automatic junk sales.",16,-16,588)
    button(self.sortPopup,"Cancel",304,-158,140,function() self.sortReview=nil; self.sortPopup:Hide() end)
    self.sortConfirm=button(self.sortPopup,"Sort once",458,-158,144,function() return self:ConfirmSort() end)
    self.sortPopup:Hide()
    window:SetScript("OnShow",function() self:Guard(self.RefreshData,self) end)
    window:SetScript("OnHide",function()
        window:StopMovingOrSizing(); self.search:ClearFocus(); self:CloseSplit(); self.sortReview=nil; self.sortPopup:Hide()
        if not self.layoutChanging then self.desiredVisible=false; self.routeOwner=nil end
        if self.tooltipOwner and GameTooltip and GameTooltip:IsOwned(self.tooltipOwner) then GameTooltip:Hide() end
        self:Invalidate()
    end)
    self.windowReady=true
end
