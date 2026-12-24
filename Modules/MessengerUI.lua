local _, NemUI = ...
local module=NemUI.Modules.registry.messenger
local UI,M,T,Layout=NemUI.QuestUI,NemUI.Messages,NemUI.Tools,NemUI.Layout
local backdrop={bgFile="Interface/Buttons/WHITE8X8",edgeFile="Interface/Buttons/WHITE8X8",edgeSize=1}
local links={item=true,spell=true,quest=true,achievement=true,currency=true,enchant=true,battlepet=true,keystone=true,transmogappearance=true}

local function button(parent,label,width,callback)
    local frame=CreateFrame("Button",nil,parent,"BackdropTemplate")
    frame:SetSize(width,28); frame:SetBackdrop(backdrop)
    frame:SetBackdropColor(0.075,0.09,0.14,0.98); frame:SetBackdropBorderColor(0.22,0.24,0.32,1)
    frame.label=UI:Text(frame,label,6,-7,width-12,"GameFontHighlightSmall"); frame.label:SetWordWrap(false)
    frame:SetScript("OnClick",function()
        module:Guard(function()
            local ok,err=callback()
            if ok == false then module:Feedback(err) end
        end)
    end)
    return frame
end

local function input(parent,width,limit)
    local frame=CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
    frame:SetSize(width,28); frame:SetAutoFocus(false); frame:SetMaxBytes(limit)
    frame:SetScript("OnEscapePressed",function(box) box:ClearFocus() end)
    return frame
end

function module:Feedback(text)
    self.feedbackText=text
    self:RequestRender()
end

function module:CanShow()
    return not Layout:IsSuspended() and (not self:GetOptions().hideInCombat or not NemUI:IsInCombat())
end

function module:Visible()
    if not self.window then return end
    self.layoutChanging=true
    self.window:SetShown(self.desiredVisible == true and self:CanShow())
    self.layoutChanging=false
    self:UpdateNotice()
end

function module:UpdateNotice()
    local unread=self.model and self.model:Unread() or 0
    local launcher=NemUI.Modules.registry.launcher
    if launcher and launcher.button then
        if not launcher.messageBadge then launcher.messageBadge=UI:Text(launcher.button,"",16,-18,32,"GameFontNormalSmall") end
        launcher.messageBadge:SetText(self.enabled and unread > 0 and tostring(math.min(99,unread)) or "")
    end
    if not self.notice then return end
    self.notice.label:SetText("Whispers: " .. unread .. " unread - click to open")
    self.notice:SetShown(self.enabled and unread > 0 and self:GetOptions().notify and self:CanShow() and not (self.window and self.window:IsVisible()))
end

function module:OnMessage(record,direction)
    if direction ~= "in" then return end
    local reading=self.window:IsVisible() and self.selected == record.key and self.log:AtBottom()
    if reading then self.model:MarkRead(record.key)
    elseif self:GetOptions().autoOpen and not self.window:IsVisible() and not NemUI:IsInCombat() and self:CanShow() then
        self.desiredVisible=true; self:Visible(); self:Select(record)
    end
    if not reading and self:GetOptions().notify and self:CanShow() and self:GetOptions().sound == "whisper" and SOUNDKIT and SOUNDKIT.TELL_MESSAGE and PlaySound then
        pcall(PlaySound,SOUNDKIT.TELL_MESSAGE,"SFX")
    end
    self:UpdateNotice()
end

function module:Select(identity,focus)
    if not identity then return false,"Choose a contact first." end
    local record=self.model:Ensure(identity)
    self.model:Prune()
    if not self.model.conversations[record.key] then return false,"The conversation limit was reached. Clear an older conversation first." end
    self.selected=record.key; self.feedbackText=nil; self.logKey=nil
    self.syncingDraft=true; self.compose:SetText(record.draft); self.syncingDraft=false
    self.log:ScrollToBottom()
    if self.window:IsVisible() then self.model:MarkRead(record.key); self:SaveSoon() end
    self:Render()
    if focus and not NemUI:IsInCombat() then self.compose:SetFocus() end
    return true
end

function module:NewConversation(value)
    local identity
    if M:Text(value,160) and value:find("#",1,true) then
        identity=M:BattleTag(value:match("^%s*(.-)%s*$"))
        identity=identity and NemUI.Whispers:Resolve(identity)
        if not identity then return false,"Choose a current Battle.net friend or enter their exact BattleTag." end
    else identity=M:Player(value) end
    if not identity then return false,"Enter a character name (optionally Name-Realm) or a friend's BattleTag." end
    self.newChat:Hide(); self.desiredVisible=true; self:Visible()
    return self:Select(identity,true)
end

function module:Submit()
    local record=self.selected and self.model.conversations[self.selected]
    if not record then return false,"Select a conversation first." end
    self.model:SetDraft(record.key,self.compose:GetText()); self:SaveSoon()
    self.feedbackText=nil
    local ok,err=self.transport:Send(record.key,record.draft)
    if not ok then self:Feedback(err) end
    self:Render()
    return ok,err
end

function module:RequestClear(key)
    if key and self.transport.pending[key] then return false,"Check the pending send in Blizzard chat before clearing this conversation." end
    self.clearKey,self.clearCharacter,self.clearSequence=key,self.model.characterKey,self.model.sequence
    self.confirmText:SetText(key and "Clear this conversation's messages and draft? This removes its saved copy too. Other contacts are unchanged."
        or "Clear all messenger messages and drafts for this character? Other characters are unchanged.")
    self.confirm:Show()
    return true
end

function module:ClearConfirmed()
    if self.clearCharacter ~= self.model.characterKey or self.clearSequence ~= self.model.sequence then return false,"The conversation changed. Review the clear action again." end
    self.model:Clear(self.clearKey)
    if not self.clearKey or self.selected == self.clearKey then self.selected=nil; self.syncingDraft=true; self.compose:SetText(""); self.syncingDraft=false end
    self.confirm:Hide(); self.logKey=nil; self:Render()
    return true
end

function module:Link(link,text,mouseButton)
    link=M:Text(link,1024)
    local kind=link and link:match("^([^:]+):")
    if not links[kind] or not SetItemRef then return false,"That link type is not opened by NemUI. Use Blizzard chat if needed." end
    SetItemRef(link,text,mouseButton,self.log)
    return true
end

function module:DisplayText(text)
    return text:gsub("|T.-|t",""):gsub("|A.-|a",""):gsub("[%c]"," ")
end

function module:RenderContents()
    if not self.enabled or not self.window then return end
    local o=self:GetOptions()
    self:UpdateNotice()
    self.window.title:SetText("Whisper messenger (" .. self.model:Unread() .. " unread)")
    local roster=o.showFriends and NemUI.Whispers:Roster() or {}
    local contacts=self.model:List(self.searchText,roster)
    self.visibleContacts=contacts
    local perPage=math.max(4,math.min(16,math.floor((self.window:GetHeight()-230)/44)))
    local pages=math.max(1,math.ceil(#contacts/perPage))
    self.page=math.max(1,math.min(self.page or 1,pages))
    local visible=0
    for i=(self.page-1)*perPage+1,math.min(self.page*perPage,#contacts) do
        visible=visible+1
        local identity=contacts[i]
        local row=self.contactRows[visible]
        if not row then
            row=button(self.contactContent,"",204,function() end)
            -- Each pooled row keeps its own callback; do not capture a changing page index.
            row:SetScript("OnClick",function() self:Guard(function() local ok,err=self:Select(row.identity,true); if not ok then self:Feedback(err) end end) end)
            row:SetHeight(40); row.label:SetHeight(14)
            row.detail=UI:Text(row,"",6,-23,192,"GameFontHighlightSmall")
            self.contactRows[visible]=row
        end
        row.identity=identity
        row:ClearAllPoints(); row:SetPoint("TOPLEFT",0,-(visible-1)*44)
        row.label:SetText(identity.label)
        row.detail:SetText((identity.kind == "bnet" and "Battle.net" or "Character") .. ((identity.unread or 0)>0 and (" / " .. identity.unread .. " unread") or ""))
        local theme=UI:Theme()
        row:SetBackdropBorderColor(self.selected == identity.key and theme.r or 0.22,self.selected == identity.key and theme.g or 0.24,self.selected == identity.key and theme.b or 0.32,1)
        row:Show()
    end
    for i=visible+1,#self.contactRows do self.contactRows[i]:Hide() end
    self.contactContent:SetSize(204,math.max(1,visible*44))
    self.pagesLabel:SetText(self.page .. " / " .. pages)
    self.previous:SetEnabled(self.page>1); self.next:SetEnabled(self.page<pages)
    local record=self.selected and self.model.conversations[self.selected]
    if not record and self.compose:GetText() ~= "" then self.selected=nil; self.syncingDraft=true; self.compose:SetText(""); self.syncingDraft=false end
    self.contactTitle:SetText(record and record.label or "Choose a conversation")
    self.contactType:SetText(record and (record.kind == "bnet" and "Battle.net friend" or "Character whisper") or "Search contacts or start a new conversation.")
    local restricted=NemUI.Whispers:Locked()
    local status=restricted and "Chat is restricted here. Blizzard chat handles whispers; drafts stay here."
        or (NemUI:IsInCombat() and "Use Blizzard chat to send during combat. Drafts stay here." or (self.feedbackText or (record and self.transport.status[record.key]) or "Blizzard chat remains available. No automatic retries."))
    self.statusLabel:SetText(status)
    self.byteCount:SetText((record and #record.draft or 0) .. "/255 bytes")
    self.send:SetEnabled(record ~= nil and not restricted and not NemUI:IsInCombat() and not self.transport.pending[record.key])
    self.native:SetEnabled(record ~= nil)
    self.clear:SetEnabled(record ~= nil and not NemUI:IsInCombat())
    self.markRead:SetEnabled(record ~= nil)
    if record and self.compose:GetText() ~= record.draft then self.syncingDraft=true; self.compose:SetText(record.draft); self.syncingDraft=false end
    local last=record and record.messages[#record.messages]
    local first=record and record.messages[1]
    local signature=table.concat({record and record.key or "",first and first.id or 0,last and last.id or 0,o.fontSize,tostring(o.timestamps)},":")
    if self.logKey ~= signature then
        local wasBottom=self.log:AtBottom() or self.logConversation ~= self.selected
        local offset=self.log:GetScrollOffset()
        local added=0
        if record and self.logConversation == self.selected then for _,message in ipairs(record.messages) do if message.id>(self.logLastID or 0) then added=added+1 end end end
        self.log:Clear()
        local font,_,flags=self.log:GetFont(); self.log:SetFont(font,o.fontSize,flags)
        if record then
            for _,message in ipairs(record.messages) do
                local stamp=o.timestamps and (date("%H:%M",message.at) .. " ") or ""
                local who=message.direction == "out" and "You" or record.label
                self.log:AddMessage(stamp .. who .. ": " .. self:DisplayText(message.text),message.direction == "out" and 0.78 or 0.92,0.84,1)
            end
        else self.log:AddMessage("Choose a contact on the left, or use New chat. Saved history is optional.",0.7,0.7,0.8) end
        if wasBottom then self.log:ScrollToBottom() else self.log:SetScrollOffset(offset+added) end
        self.logKey,self.logConversation,self.logLastID=signature,self.selected,last and last.id or 0
    end
    if self.confirm:IsShown() and (self.clearSequence ~= self.model.sequence or self.clearCharacter ~= self.model.characterKey) then self.confirm:Hide() end
end

function module:Render() return self:Guard(self.RenderContents,self) end

function module:RequestRender()
    if not self.window or not self.enabled or self.renderTimer then return end
    self.renderTimer=self:After(0.05,function(m) m.renderTimer=nil; m:Render() end)
end

function module:LayoutContents()
    if not self.window then return end
    if NemUI:IsInCombat() then Layout.pending=true; self:Visible(); return end
    UI:Fit(self,self.window)
    local w,h=self.window:GetWidth(),self.window:GetHeight()
    self.window.title:SetWidth(w-80)
    self.close:ClearAllPoints(); self.close:SetPoint("TOPRIGHT",-8,-5)
    self.contacts:SetSize(204,h-230)
    self.log:SetSize(w-270,h-204)
    self.contactTitle:SetWidth(w-270); self.contactType:SetWidth(w-270)
    self.compose:ClearAllPoints(); self.compose:SetPoint("BOTTOMLEFT",250,70); self.compose:SetWidth(w-370)
    self.send:ClearAllPoints(); self.send:SetPoint("BOTTOMRIGHT",-14,70)
    self.statusLabel:ClearAllPoints(); self.statusLabel:SetPoint("BOTTOMLEFT",246,46); self.statusLabel:SetWidth(w-264)
    self.byteCount:ClearAllPoints(); self.byteCount:SetPoint("BOTTOMLEFT",12,46)
    self.previous:ClearAllPoints(); self.previous:SetPoint("BOTTOMLEFT",12,76)
    self.next:ClearAllPoints(); self.next:SetPoint("BOTTOMLEFT",148,76)
    self.pagesLabel:ClearAllPoints(); self.pagesLabel:SetPoint("BOTTOMLEFT",87,82)
    self.native:ClearAllPoints(); self.native:SetPoint("BOTTOMLEFT",246,10)
    self.markRead:ClearAllPoints(); self.markRead:SetPoint("BOTTOMLEFT",364,10)
    self.clear:ClearAllPoints(); self.clear:SetPoint("BOTTOMLEFT",482,10)
    self.settings:ClearAllPoints(); self.settings:SetPoint("BOTTOMRIGHT",-14,10)
    self.confirm:ClearAllPoints(); self.confirm:SetPoint("CENTER",self.window,"CENTER")
    self:Visible(); self:Render()
end

function module:ApplyLayout() return self:Guard(self.LayoutContents,self) end

function module:Toggle()
    if not self.enabled then return false,"Enable Whisper messenger in NemUI settings first." end
    self.desiredVisible=not self.window:IsShown()
    self:ApplyLayout()
    if self.window:IsVisible() then
        if not self.selected then
            local rows=self.model:List("")
            if rows[1] then self:Select(rows[1]) end
        elseif self.log:AtBottom() then self.model:MarkRead(self.selected); self:SaveSoon(); self:Render() end
    end
    return true
end

function module:CreateWindow()
    self.page,self.contactRows,self.searchText=1,{},""
    self.window=UI:Panel(self,"NemUIWhisperWindow","Whisper messenger")
    UISpecialFrames[#UISpecialFrames+1]="NemUIWhisperWindow"
    self.window:SetScript("OnHide",function()
        if self.compose then self.compose:ClearFocus() end
        if self.target then self.target:ClearFocus() end
        if self.search then self.search:ClearFocus() end
        if self.newChat then self.newChat:Hide() end
        if self.confirm then self.confirm:Hide() end
        if not NemUI.applying and not self.layoutChanging and not Layout:IsSuspended() then self.desiredVisible=false end
        if self.model then self:Guard(self.UpdateNotice,self) end
    end)
    self.close=button(self.window,"X",26,function() self.desiredVisible=false; self:Visible() end)
    self.search=input(self.window,198,100); self.search:SetPoint("TOPLEFT",18,-44)
    self.search:SetScript("OnTextChanged",function(box) self:Guard(function() self.searchText=box:GetText(); self.page=1; self:RequestRender() end) end)
    self.new=button(self.window,"New chat",204,function() self.newChat:Show(); self.target:SetFocus() end); self.new:SetPoint("TOPLEFT",12,-78)
    self.contacts,self.contactContent=UI:Scroll(self.window,112); self.contacts:ClearAllPoints(); self.contacts:SetPoint("TOPLEFT",12,-112)
    self.contactTitle=UI:Text(self.window,"",246,-44,550,"GameFontNormalLarge")
    self.contactType=UI:Text(self.window,"",246,-70,550,"GameFontHighlightSmall")
    self.log=CreateFrame("ScrollingMessageFrame",nil,self.window)
    self.log:SetPoint("TOPLEFT",246,-98); self.log:SetFontObject(ChatFontNormal)
    self.log:SetFading(false); self.log:SetMaxLines(250); self.log:SetJustifyH("LEFT"); self.log:SetIndentedWordWrap(true); self.log:SetHyperlinksEnabled(true)
    self.log:EnableMouseWheel(true)
    self.log:SetScript("OnMouseWheel",function(frame,delta)
        self:Guard(function()
            if delta>0 then frame:ScrollUp() else frame:ScrollDown() end
            if frame:AtBottom() and self.selected then self.model:MarkRead(self.selected); self:SaveSoon(); self:RequestRender() end
        end)
    end)
    self.log:SetScript("OnHyperlinkClick",function(_,link,text,mouseButton) self:Guard(function() local ok,err=self:Link(link,text,mouseButton); if not ok then self:Feedback(err) end end) end)
    self.compose=input(self.window,500,255)
    self.compose:SetScript("OnTextChanged",function(box)
        self:Guard(function() if not self.syncingDraft and self.selected then self.model:SetDraft(self.selected,box:GetText()); self:SaveSoon(); self:RequestRender() end end)
    end)
    self.compose:SetScript("OnEnterPressed",function() if self:GetOptions().enterToSend then self:Guard(self.Submit,self) end end)
    self.send=button(self.window,"Send",100,function() return self:Submit() end)
    self.statusLabel=UI:Text(self.window,"",246,-520,550,"GameFontHighlightSmall")
    self.byteCount=UI:Text(self.window,"",12,-520,200,"GameFontHighlightSmall")
    self.previous=button(self.window,"<",64,function() self.page=self.page-1; self:Render() end)
    self.next=button(self.window,">",64,function() self.page=self.page+1; self:Render() end)
    self.pagesLabel=UI:Text(self.window,"",87,-510,55,"GameFontHighlightSmall")
    self.native=button(self.window,"Blizzard reply",110,function() return self.transport:NativeReply(self.selected) end)
    self.markRead=button(self.window,"Mark read",110,function()
        if self.selected then self.log:ScrollToBottom(); self.model:MarkRead(self.selected); self:SaveSoon(); self:Render() end
    end)
    self.clear=button(self.window,"Clear chat",110,function() return self:RequestClear(self.selected) end)
    self.settings=button(self.window,"Settings",90,function() NemUI.Options:OpenMessenger() end)
    self.newChat=CreateFrame("Frame",nil,self.window,"BackdropTemplate"); self.newChat:SetSize(500,150); self.newChat:SetPoint("CENTER"); self.newChat:SetBackdrop(backdrop)
    self.newChat:SetBackdropColor(0.06,0.075,0.12,1); self.newChat:SetFrameLevel(self.window:GetFrameLevel()+20); self.newChat:EnableMouse(true)
    UI:Text(self.newChat,"Character name / Name-Realm / friend's BattleTag",16,-18,468)
    self.target=input(self.newChat,458,160); self.target:SetPoint("TOPLEFT",22,-48)
    self.target:SetScript("OnEnterPressed",function() self:Guard(function() local ok,err=self:NewConversation(self.target:GetText()); if not ok then self:Feedback(err) end end) end)
    local open=button(self.newChat,"Open",110,function() return self:NewConversation(self.target:GetText()) end); open:SetPoint("BOTTOMRIGHT",-16,16)
    local cancel=button(self.newChat,"Cancel",110,function() self.newChat:Hide(); self.target:ClearFocus() end); cancel:SetPoint("BOTTOMRIGHT",-136,16)
    self.newChat:Hide()
    self.confirm=CreateFrame("Frame",nil,self.window,"BackdropTemplate"); self.confirm:SetSize(500,180); self.confirm:SetBackdrop(backdrop)
    self.confirm:SetBackdropColor(0.06,0.075,0.12,1); self.confirm:SetFrameLevel(self.window:GetFrameLevel()+25); self.confirm:EnableMouse(true)
    self.confirmText=UI:Text(self.confirm,"",16,-18,468)
    local confirm=button(self.confirm,"Clear",110,function() return self:ClearConfirmed() end); confirm:SetPoint("BOTTOMRIGHT",-16,16)
    self.confirmButton=confirm
    local keep=button(self.confirm,"Cancel",110,function() self.confirm:Hide() end); keep:SetPoint("BOTTOMRIGHT",-136,16)
    self.confirm:Hide()
    self.notice=self:TrackFrame(button(UIParent,"",280,function()
        self.desiredVisible=true; self:ApplyLayout()
        local rows=self.model:List(""); if rows[1] then self:Select(rows[1]) end
    end))
    self.notice:SetPoint("TOPRIGHT",UIParent,"TOPRIGHT",-24,-170); self.notice:SetClampedToScreen(true); self.notice:Hide()
end

function module:StartWindow()
    self:Guard(function()
        if not self.window then self:CreateWindow() end
        if self.model.characterKey ~= self.windowCharacter then self.selected=nil; self.desiredVisible=false; self.logKey=nil end
        self.windowCharacter=self.model.characterKey
        Layout:Activate("messenger"); self:ApplyLayout()
        self:RegisterEvent("PLAYER_REGEN_DISABLED",function(m) m:Guard(function() m:Visible(); m:Render() end) end)
        self:RegisterEvent("PLAYER_REGEN_ENABLED",function(m) m:Guard(function() m:ApplyLayout() end) end)
    end)
end

function module:StopWindow()
    self.renderTimer=nil
    if self.window then self.window:StopMovingOrSizing() end
    if self.compose then self.compose:ClearFocus() end
    if self.log and GameTooltip:IsOwned(self.log) then GameTooltip:Hide() end
    if self.notice then self.notice:Hide() end
    local launcher=NemUI.Modules.registry.launcher
    if launcher and launcher.messageBadge then launcher.messageBadge:SetText("") end
    Layout:Deactivate("messenger")
end
