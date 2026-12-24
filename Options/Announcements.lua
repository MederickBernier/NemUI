local _, NemUI = ...
local O,A,T=NemUI.Options,NemUI.Announcements,NemUI.Tools
local channels={{"LOCAL","Local only"},{"AUTO","Automatic group"},{"PARTY","Home party"},{"RAID","Home raid"},{"INSTANCE_CHAT","Instance group"}}
local stages={{"success","Cast succeeded"},{"start","Cast started"},{"channel","Channel started"},{"effect","Verified effect (unavailable)"}}
local function config() return NemUI.profile.modules.announcements.options end
local function announcer() return NemUI.Modules.registry.announcements end

function O:OpenAnnouncements()
    self:Open(); self:ShowPage("announcements")
end

function O:AnnouncementTab(key)
    self.announcementTab=key
    for name,page in pairs(self.announcementPages) do page:SetShown(name == key) end
    for name,tab in pairs(self.announcementTabs) do tab.selected=name == key end
    self:Refresh()
end

function O:LoadAnnouncementSpell(id)
    self.announcementID=id
    self.announcementSaved=A:SpellOptions(config(),id)
    self.announcementDraft=NemUI:Copy(self.announcementSaved)
    self.announcementProfile=NemUI.Profiles:GetSummary()
    self.loadingAnnouncement=true
    self.announcementTemplate:SetText(self.announcementDraft.template)
    self.loadingAnnouncement=false
end

function O:SelectAnnouncementSpell(id)
    self:LoadAnnouncementSpell(id); self:Refresh()
end

function O:CycleAnnouncement(field,choices)
    local draft=self.announcementDraft
    for i,choice in ipairs(choices) do if choice[1] == draft[field] then draft[field]=choices[i % #choices+1][1]; break end end
    self:Refresh()
end

function O:SaveAnnouncementSpell()
    local rule=NemUI:Copy(self.announcementDraft)
    rule.template=self.announcementTemplate:GetText()
    local ok,err=NemUI.Profiles:SetModuleOptions("announcements",{spells={[tostring(self.announcementID)]=rule}})
    if ok then self:LoadAnnouncementSpell(self.announcementID); self:Feedback("Spell settings saved in the current profile scope."); self:Refresh() end
    return ok,err
end

function O:PreviewAnnouncement()
    local rule=NemUI:Copy(self.announcementDraft)
    rule.template=self.announcementTemplate:GetText()
    local metadata,err=A:Metadata(self.announcementID)
    if not metadata then return false,err end
    local link
    if C_Spell.GetSpellLink then local ok,value=pcall(C_Spell.GetSpellLink,self.announcementID); if ok then link=A:Text(value) end end
    local text,message=A:Render(rule.template,{spell=metadata.name,link=link,target="Preview target",player="Preview player",stage=A.stages[rule.stage],spellID=tostring(self.announcementID)})
    if not text then return false,message end
    NemUI:Print("[Announcement preview - no cast observed] " .. text)
    self:Feedback("Preview printed locally. Nothing was submitted to group chat.")
    return true
end

function O:AddAnnouncementSpell()
    local value=self.announcementCustomID:GetText():match("^%s*(.-)%s*$")
    local id=value:match("^%d+$") and tonumber(value)
    if not T:ID(id) or id>2147483647 then return false,"Enter a valid numeric spell ID." end
    local metadata,err=A:Metadata(id)
    if not metadata then return false,err end
    if not metadata.known then return false,"Add a spell learned by the current character; use the catalogue for the other classes." end
    if not A.byID[id] and not config().spells[tostring(id)] then
        local ok,message=NemUI.Profiles:SetModuleOptions("announcements",{spells={[tostring(id)]=A:DefaultSpell()}})
        if not ok then return false,message end
    end
    self.announcementClass=A.byID[id] and A.byID[id].class or "CUSTOM"
    self.announcementSearch:SetText(""); self.announcementPage=1
    self:LoadAnnouncementSpell(id); self:AnnouncementTab("spells")
    return true
end

function O:AnnouncementReport()
    local module=announcer()
    local stats=module.stats or {}
    NemUI:Print("Announcements: " .. module.status .. "; default output " .. config().destination .. ".")
    NemUI:Print(module:Restricted() and "Chat/cast restrictions currently discard events." or "Chat/cast gate currently accessible; individual fields may still be unavailable.")
    NemUI:Print(string.format("Local outputs %d; group submissions %d; failures %d; duplicates %d; rate-limited %d.",stats.localOutput or 0,stats.submitted or 0,stats.failed or 0,stats.duplicates or 0,stats.limited or 0))
    NemUI:Print(module.lastReason or "No cast events observed by this module.")
end

function O:BuildAnnouncements(page)
    self:Text(page,"Spell announcements",0,0,680,"GameFontNormalLarge")
    self.announcementPages,self.announcementTabs,self.announcementRows={},{},{}
    for i,item in ipairs({{"routing","Routing / contexts"},{"spells","Spell editor"},{"capabilities","Capabilities"}}) do
        local key=item[1]
        self.announcementTabs[key]=self:Button(page,item[2],(i-1)*232,-38,220,function() self:AnnouncementTab(key) end)
        local section=CreateFrame("Frame",nil,page); section:SetPoint("TOPLEFT",0,-88); section:SetSize(700,385)
        self.announcementPages[key]=section
    end
    local routing=self.announcementPages.routing
    self.announcementsEnabled=self:ModuleSwitch(routing,"announcements","Enable spell announcements",0,0)
    self:QuestCycle(routing,"announcements","destination","Default output",channels,350,0)
    self:OptionSwitch(routing,"announcements","solo","Solo",0,-44)
    self:OptionSwitch(routing,"announcements","party","Party",350,-44)
    self:OptionSwitch(routing,"announcements","raid","Raid",0,-78)
    self:OptionSwitch(routing,"announcements","instances","Allow inside instances",350,-78)
    self:OptionSwitch(routing,"announcements","pvp","Allow PvP contexts when unrestricted",0,-112)
    self:OptionSwitch(routing,"announcements","fallbackLocal","Local fallback for unavailable group output",350,-112)
    self:LayoutStepper(routing,"announcementGlobal","Global interval",0,-158,function() return config().globalInterval end,
        function(value) return NemUI.Profiles:SetModuleOption("announcements","globalInterval",value) end,1,30,0.5,"%.1f sec")
    self:Button(routing,"Print local status report",350,-158,302,function() self:AnnouncementReport() end)
    self:Text(routing,"Local only is the default. Automatic group prefers the instance group, then your home raid/party; solo falls back locally. Explicit party/raid destinations require that home group. Context opt-outs always mute output. No SAY, YELL, whisper or guild automation is included.",0,-218,680)
    self:Text(routing,"Only matching player cast events are observed. Chat/cast restrictions discard events and targets; nothing is queued for later. Local preview never sends to a group. Configure and save each spell before enabling it.",0,-306,680,"GameFontHighlightSmall")
    self.announcementRoutingStatus=self:Text(routing,"",0,-366,680,"GameFontHighlightSmall")

    local spells=self.announcementPages.spells
    local _,class=UnitClass("player")
    self.announcementClass=(class == "WARRIOR" or class == "DRUID" or class == "PRIEST") and class or "CUSTOM"
    self.announcementClassButton=self:Button(spells,"",0,0,214,function()
        local values={"WARRIOR","DRUID","PRIEST","CUSTOM"}
        for i,value in ipairs(values) do if value == self.announcementClass then self.announcementClass=values[i % #values+1]; break end end
        self.announcementPage=1; self:Refresh()
    end)
    self.announcementSearch=self:EditBox(spells,8,-42,198,80)
    self.announcementSearch:SetScript("OnTextChanged",function() self.announcementPage=1; self:Refresh() end)
    self.announcementSpellTitle=self:Text(spells,"",240,0,440,"GameFontNormalLarge")
    self.announcementSpellInfo=self:Text(spells,"",240,-30,440,"GameFontHighlightSmall")
    self.announcementSpellEnabled=self:LayoutCheck(spells,"Enable after Save",240,-54,function() return self.announcementDraft and self.announcementDraft.enabled or false end,
        function(value) self.announcementDraft.enabled=value; return true end)
    self:LayoutCheck(spells,"Require cast target",450,-54,function() return self.announcementDraft and self.announcementDraft.requireTarget or false end,
        function(value) self.announcementDraft.requireTarget=value; return true end)
    self.announcementStage=self:Button(spells,"",240,-98,212,function() self:CycleAnnouncement("stage",stages) end,true)
    local perChannels={{"DEFAULT","Use default"}}
    for _,choice in ipairs(channels) do perChannels[#perChannels+1]=choice end
    self.announcementChannel=self:Button(spells,"",464,-98,216,function() self:CycleAnnouncement("channel",perChannels) end,true)
    self:LayoutStepper(spells,"announcementSpellInterval","Spell interval",240,-144,function() return self.announcementDraft and self.announcementDraft.minInterval or 5 end,
        function(value) self.announcementDraft.minInterval=value; return true end,1,120,1,"%.0f sec")
    self:Text(spells,"Message template (save applies all spell edits)",240,-194,440,"GameFontHighlightSmall")
    self.announcementTemplate=self:EditBox(spells,246,-214,428,180)
    self.announcementTemplate:SetScript("OnTextChanged",function(box) if not self.loadingAnnouncement and self.announcementDraft then self.announcementDraft.template=box:GetText() end end)
    self.announcementSave=self:Button(spells,"Save spell",240,-262,136,function() return self:SaveAnnouncementSpell() end,true)
    self.announcementPreview=self:Button(spells,"Preview locally",386,-262,136,function() return self:PreviewAnnouncement() end)
    self:Button(spells,"Restore defaults",532,-262,136,function()
        self.announcementDraft=A:DefaultSpell(A.byID[self.announcementID]); self.announcementTemplate:SetText(self.announcementDraft.template); self:Refresh()
        self:Feedback("Default spell form loaded. Save to apply it in this scope.")
    end,true)
    self.announcementSpellStatus=self:Text(spells,"",240,-306,440,"GameFontHighlightSmall")
    self:Text(spells,"Tokens: {spell}, {link}, {target}, {player}, {stage}, {spellID}. Target means the intended cast target, never a verified effect.",240,-350,440,"GameFontHighlightSmall")
    self.announcementPrevious=self:Button(spells,"<",0,-346,60,function() self.announcementPage=self.announcementPage-1; self:Refresh() end)
    self.announcementNext=self:Button(spells,">",154,-346,60,function() self.announcementPage=self.announcementPage+1; self:Refresh() end)
    self.announcementPageLabel=self:Text(spells,"",76,-354,70,"GameFontHighlightSmall")
    self:LoadAnnouncementSpell((class == "DRUID" and 20484) or (class == "PRIEST" and 2006) or 6552)

    local capabilities=self.announcementPages.capabilities
    self.announcementCapabilities=self:Text(capabilities,"",0,0,680)
    self:Text(capabilities,"A successful cast does not prove an interrupt, dispel, reflection, healing application or accepted resurrection. Verified effect output is unavailable. Instant casts may have no cast-start event; channels are not completed casts. Only events the client actually exposes can produce output.",0,-110,680)
    self:Text(capabilities,"Custom learned spell ID",0,-226,160)
    self.announcementCustomID=self:EditBox(capabilities,172,-218,172,10)
    self.announcementAdd=self:Button(capabilities,"Add / edit spell",360,-218,180,function() return self:AddAnnouncementSpell() end,true)
    self:Text(capabilities,"Add a currently learned spell by ID. New entries start off. The catalogue can also be configured for your other characters. Spell knowledge is a prerequisite, not a guarantee of an emitted event in every context.",0,-270,680,"GameFontHighlightSmall")
    self.announcementLiveStatus=self:Text(capabilities,"",0,-340,680,"GameFontHighlightSmall")
    self:AnnouncementTab("routing")
end

function O:RefreshAnnouncementOptions()
    if not self.announcementRoutingStatus then return end
    local module=announcer()
    local summary=NemUI.Profiles:GetSummary()
    local saved=A:SpellOptions(config(),self.announcementID)
    local same=self.announcementSaved ~= nil
    for _,key in ipairs({"enabled","stage","channel","template","requireTarget","minInterval"}) do if not self.announcementSaved or saved[key] ~= self.announcementSaved[key] then same=false end end
    if self.announcementProfile ~= summary or not same then self:LoadAnnouncementSpell(self.announcementID) end
    local draft=self.announcementDraft
    self.announcementClassButton.label:SetText(self.announcementClass .. " / custom")
    local entries={}
    local query=self.announcementSearch:GetText():lower()
    for _,entry in ipairs(A:Entries(config(),self.announcementClass)) do
        if query == "" or (entry.name .. " " .. entry.id):lower():find(query,1,true) then entries[#entries+1]=entry end
    end
    local pages=math.max(1,math.ceil(#entries/7))
    self.announcementPage=math.max(1,math.min(self.announcementPage or 1,pages))
    local visible=0
    for i=(self.announcementPage-1)*7+1,math.min(self.announcementPage*7,#entries) do
        visible=visible+1
        local row=self.announcementRows[visible]
        if not row then
            row=self:Button(self.announcementPages.spells,"",0,-80-(visible-1)*36,214,function() end)
            row:SetScript("OnClick",function() self:Run(function() self:SelectAnnouncementSpell(row.spellID) end) end)
            self.announcementRows[visible]=row
        end
        local entry=entries[i]
        row.spellID=entry.id
        row.label:SetWidth(200); row.label:SetWordWrap(false)
        row.label:SetText((A:SpellOptions(config(),entry.id).enabled and "+ " or "") .. entry.name)
        row.selected=entry.id == self.announcementID
        local theme=self:GetTheme()
        row:SetBackdropBorderColor(row.selected and theme.r or 0.23,row.selected and theme.g or 0.25,row.selected and theme.b or 0.33,1)
        row:SetBackdropColor(row.selected and theme.r*0.22 or 0.10,row.selected and theme.g*0.22 or 0.12,row.selected and theme.b*0.22 or 0.17,1)
        row:Show()
    end
    for i=visible+1,#self.announcementRows do self.announcementRows[i]:Hide() end
    self.announcementPrevious:SetEnabled(self.announcementPage>1); self.announcementNext:SetEnabled(self.announcementPage<pages)
    self.announcementPageLabel:SetText(self.announcementPage .. " / " .. pages)
    local entry=A.byID[self.announcementID]
    local metadata=A:Metadata(self.announcementID)
    self.announcementSpellTitle:SetText(metadata and metadata.name or (entry and entry.name or ("Spell " .. self.announcementID)))
    self.announcementSpellInfo:SetText((entry and (entry.class .. " / " .. entry.kind) or "Custom spell") .. " / ID " .. self.announcementID)
    self.announcementStage.label:SetText(A.stages[draft.stage])
    local channelLabels={DEFAULT="Use default",LOCAL="Local only",AUTO="Auto group",PARTY="Home party",RAID="Home raid",INSTANCE_CHAT="Instance group"}
    self.announcementChannel.label:SetText(channelLabels[draft.channel])
    local available,reason=A:Capability(self.announcementID,draft)
    self.announcementSpellStatus:SetText((available and "Capability: " or "Unavailable: ") .. reason)
    local status=module.status == "blocked" and ("Blocked: " .. tostring(module.blockedBy))
        or (module.status == "error" and "Module error. Event payloads and messages are omitted from diagnostics.")
        or (module.enabled and (module:Restricted() and "Chat/cast restrictions active; events and targets are discarded." or module.lastReason or "Ready.") or "Off. Configure spells, save their opt-ins, then enable the module.")
    self.announcementRoutingStatus:SetText(status)
    local _,class=UnitClass("player")
    local configured,availableHere=0,0
    for key,patch in pairs(config().spells) do
        if patch.enabled then
            configured=configured+1
            if A:Capability(tonumber(key),A:SpellOptions(config(),tonumber(key))) then availableHere=availableHere+1 end
        end
    end
    self.announcementCapabilities:SetText("Current class: " .. (A:Text(class,30) or "Unavailable") .. "\n\nConfigured opt-ins: " .. configured .. "; available for this class/spec: " .. availableHere .. ". Default: " .. config().destination .. ".\n\nChat/cast gate: " .. (module:Restricted() and "restricted/unavailable; events will be discarded." or "currently accessible; individual spell/target fields may still be unavailable."))
    local s=module.stats or {}
    self.announcementLiveStatus:SetText(string.format("Local %d / group submissions %d / failed %d / duplicates %d / rate-limited %d. No delivery confirmation or public retry queue.",s.localOutput or 0,s.submitted or 0,s.failed or 0,s.duplicates or 0,s.limited or 0))
end
