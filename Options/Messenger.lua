local _, NemUI = ...
local Options=NemUI.Options
local function config() return NemUI.profile.modules.messenger.options end

function Options:OpenMessenger()
    self:Open(); self:ShowPage("messenger")
end

function Options:ShowChatClear()
    if not self.chatClear then
        self.chatClear=self:Surface(self.window,540,200,220,-210)
        self.chatClear:SetFrameLevel(self.window:GetFrameLevel()+25); self.chatClear:EnableMouse(true)
        self.chatClearText=self:Text(self.chatClear,"",18,-18,504)
        self:Button(self.chatClear,"Cancel",260,-150,120,function() self.chatClear:Hide() end)
        self.chatClearConfirm=self:Button(self.chatClear,"Clear",394,-150,120,function()
            if self.clearChatCharacter ~= NemUI.Profiles.context.characterKey then self.chatClear:Hide(); return false,"Character changed. Review this clear action again." end
            local messenger=NemUI.Modules.registry.messenger
            if messenger.enabled and messenger.transport and next(messenger.transport.pending) then return false,"Check pending sends in Blizzard chat before clearing history." end
            local model=NemUI.Messages.instances[self.clearChatCharacter]
            if (model and model.sequence or 0) ~= self.clearChatSequence then self.chatClear:Hide(); return false,"New messages arrived. Review this clear action again." end
            local ok,err=NemUI.Messages:ClearCharacter(self.clearChatCharacter)
            if not ok then return false,err end
            self.chatClear:Hide()
            if messenger.enabled then
                messenger.selected=nil; messenger.logKey=nil
                messenger:Guard(function() messenger.syncingDraft=true; messenger.compose:SetText(""); messenger.syncingDraft=false; messenger:Render() end)
            end
            self:Feedback("Messenger messages and drafts cleared for this character.")
            return true
        end,true)
    end
    self.clearChatCharacter=NemUI.Profiles.context.characterKey
    local model=NemUI.Messages.instances[self.clearChatCharacter]
    self.clearChatSequence=model and model.sequence or 0
    self.chatClearText:SetText("Clear all NemUI messenger messages and drafts for " .. self.clearChatCharacter .. "?\n\nThis clears session conversations and their saved copy. Other characters and profile settings are unchanged. New whispers can start conversations again.")
    self.chatClear:Show()
end

function Options:BuildMessenger(page)
    self:Text(page,"Whisper messenger",0,0,680,"GameFontNormalLarge")
    self.messengerPages,self.messengerTabs={},{}
    local function selectTab(key)
        for name,section in pairs(self.messengerPages) do section:SetShown(name == key) end
        for name,tab in pairs(self.messengerTabs) do tab.selected=name == key end
        self:Refresh()
    end
    for i,item in ipairs({{"layout","Window layout"},{"privacy","Privacy and behavior"}}) do
        local key=item[1]
        self.messengerTabs[key]=self:Button(page,item[2],(i-1)*348,-38,334,function() selectTab(key) end)
        local section=CreateFrame("Frame",nil,page); section:SetPoint("TOPLEFT",0,-88); section:SetSize(700,385)
        self.messengerPages[key]=section
    end
    local layout=self.messengerPages.layout
    self.messengerEnabled=self:ModuleSwitch(layout,"messenger","Enable whisper messenger",0,0)
    self:Button(layout,"Open / close conversations",350,0,302,function()
        local messenger=NemUI.Modules.registry.messenger
        if not messenger.enabled then return false,"Enable Whisper messenger first." end
        return messenger:Guard(messenger.Toggle,messenger)
    end)
    self:QuestStepper(layout,"messenger","width","Width",0,-44,700,1200,20)
    self:QuestStepper(layout,"messenger","height","Height",350,-44,440,1000,20)
    self:QuestStepper(layout,"messenger","fontSize","Message font",0,-88,10,18,1)
    self:OptionSwitch(layout,"messenger","locked","Lock header dragging",350,-88)
    self:QuestStepper(layout,"messenger","x","Position X",0,-132,0,100,5,true)
    self:QuestStepper(layout,"messenger","y","Position Y",350,-132,0,100,5,true)
    self:OptionSwitch(layout,"messenger","respectPanels","Keep clear of viewport panels",0,-178)
    self:OptionSwitch(layout,"messenger","showFriends","Include current friends in contacts",350,-178)
    self:OptionSwitch(layout,"messenger","timestamps","Show message timestamps",0,-212)
    self:OptionSwitch(layout,"messenger","enterToSend","Enter sends the current draft",350,-212)
    self:Text(layout,"Use /nemui messages or Shift-left on the NemUI minimap button. Search finds contact names and captured message text. Click New chat for Name-Realm or a current friend's BattleTag. Blizzard reply opens the native composer without sending or transferring your draft.",0,-262,680)
    self.messengerStatus=self:Text(layout,"",0,-352,680,"GameFontHighlightSmall")

    local privacy=self.messengerPages.privacy
    self.messengerHistory=self:OptionSwitch(privacy,"messenger","persistHistory","Save history across reloads (opt-in)",0,0)
    self:OptionSwitch(privacy,"messenger","saveDrafts","Also save drafts with history",350,0)
    self:LayoutStepper(privacy,"messengerRetention","Retention",0,-44,function() return config().retentionDays end,
        function(value) return NemUI.Profiles:SetModuleOption("messenger","retentionDays",value) end,1,90,1,"%.0f days")
    self:LayoutStepper(privacy,"messengerMessages","Messages/contact",350,-44,function() return config().maxMessages end,
        function(value) return NemUI.Profiles:SetModuleOption("messenger","maxMessages",value) end,20,200,20,"%.0f")
    self:OptionSwitch(privacy,"messenger","autoOpen","Auto-open incoming outside combat",0,-92)
    self:OptionSwitch(privacy,"messenger","hideInCombat","Hide window / notice in combat",350,-92)
    self:OptionSwitch(privacy,"messenger","notify","Show count-only unread notification",0,-126)
    self:QuestCycle(privacy,"messenger","sound","Extra alert sound",{{"none","None"},{"whisper","Game whisper sound"}},350,-126)
    self:Text(privacy,"History and drafts are session-only by default. Turning saved history off removes this character's saved copy, including when the module is off; session conversations remain in memory. Preferences follow profile scope, while history is per character and stays out of profile exports. Up to 50 conversations and 256 KiB of message text are retained.",0,-178,680)
    self:Button(privacy,"Clear this character's history / drafts",0,-282,320,function() self:ShowChatClear() end,true)
    self:Text(privacy,"Clearing requires review. Retention limits apply to saved and session messages; older data is removed first.",350,-286,320,"GameFontHighlightSmall")
    self.messengerPrivacyStatus=self:Text(privacy,"",0,-350,680,"GameFontHighlightSmall")
    selectTab("layout")
end

function Options:RefreshMessengerOptions()
    if not self.messengerStatus then return end
    local messenger=NemUI.Modules.registry.messenger
    local status=messenger.status == "blocked" and ("Blocked: " .. tostring(messenger.blockedBy))
        or (messenger.status == "error" and "Module error; private details are omitted from diagnostics.")
        or (messenger.enabled and "Enabled. /nemui messages opens conversations." or "Off. Configure preferences, then enable when ready.")
    self.messengerStatus:SetText(status)
    self.messengerPrivacyStatus:SetText(NemUI.Whispers:Locked() and "Chat restrictions active. Blizzard handles whispers; NemUI does not capture, queue or replay restricted messages."
        or "Blizzard chat stays active. Sends require your input; no automatic retry or delivery/read receipt is claimed.")
    if self.chatClear and self.clearChatCharacter ~= NemUI.Profiles.context.characterKey then self.chatClear:Hide() end
end
