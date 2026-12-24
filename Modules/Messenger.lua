local _, NemUI = ...
local M,T=NemUI.Messages,NemUI.Tools

NemUI.Modules:Register("messenger",{
    title="Whisper messenger",description="Player and Battle.net conversations, unread indicators and drafts. Saved history is opt-in; Blizzard chat remains available.",
    defaultEnabled=false,
    defaults={width=900,height=620,x=0.5,y=0.5,locked=false,respectPanels=false,fontSize=12,persistHistory=false,saveDrafts=false,
        retentionDays=30,maxMessages=100,autoOpen=false,hideInCombat=true,notify=true,sound="none",timestamps=true,enterToSend=true,showFriends=true},
    ValidateOptions=function(self,o)
        local ok,err=T:Validate(o,{"locked","respectPanels","persistHistory","saveDrafts","autoOpen","hideInCombat","notify","timestamps","enterToSend","showFriends"},
            {width={700,1200},height={440,1000},x={0,1},y={0,1},fontSize={10,18},retentionDays={1,90},maxMessages={20,200}})
        if not ok then return false,err end
        if o.retentionDays % 1 ~= 0 or o.maxMessages % 1 ~= 0 or o.fontSize % 1 ~= 0 then return false,"Messenger counts must be whole numbers." end
        if o.sound ~= "none" and o.sound ~= "whisper" then return false,"Invalid messenger sound." end
        return true
    end,
    CanEnable=function(self)
        for _,name in ipairs({"WhisperMessenger","WIM"}) do
            if C_AddOns and C_AddOns.IsAddOnLoaded(name) then return false,name .. " is loaded; release its whisper handling and reload first." end
        end
        return M:ValidateDB(NemUIChatDB)
    end,
    Guard=function(self,callback,...)
        local ok,result,err=pcall(callback,...)
        if not ok then
            if not self.failing then
                self.failing=true
                local message="Messenger operation failed; private message details were omitted. Blizzard chat remains available."
                if self.enabled then NemUI.Modules:Fail(self,message) else NemUI:ReportError("messenger",message) end
                self.failing=false
            end
            return false,"Messenger operation failed. Use Blizzard chat."
        end
        return result,err
    end,
    SaveSoon=function(self)
        if self.saveTimer then return end
        self.saveTimer=self:After(0.5,function(module) module.saveTimer=nil; module:Guard(function() module.model:Save() end) end)
    end,
    RequestRender=function(self)
        if self.Render then self:Render() end
    end,
    MessageChanged=function(self,record,direction)
        self:SaveSoon()
        if self.OnMessage then self:OnMessage(record,direction) end
        self:RequestRender()
    end,
    Poll=function(self)
        self:After(1,function(module)
            module:Guard(function()
                local locked=NemUI.Whispers:Locked()
                if module.restricted ~= locked then module.restricted=locked; module:RequestRender() end
            end)
            if module.enabled then module:Poll() end
        end)
    end,
    OnEnable=function(self)
        local model,err=M:Open(NemUI.Profiles.context.characterKey,self:GetOptions())
        if not model then error(err) end
        self.model=model; self.transport=NemUI.Whispers:New(self,model); self.restricted=NemUI.Whispers:Locked()
        for _,event in ipairs({"CHAT_MSG_WHISPER","CHAT_MSG_WHISPER_INFORM","CHAT_MSG_BN_WHISPER","CHAT_MSG_BN_WHISPER_INFORM"}) do
            self:RegisterEvent(event,function(module,eventName,...)
                module:Guard(module.transport.Receive,module.transport,eventName,...)
            end)
        end
        for _,event in ipairs({"BN_FRIEND_INFO_CHANGED","BN_FRIEND_LIST_SIZE_CHANGED","BN_CONNECTED","BN_DISCONNECTED","FRIENDLIST_UPDATE"}) do
            self:RegisterEvent(event,function(module) module:Guard(function() module:RequestRender() end) end)
        end
        self:RegisterEvent("PLAYER_LOGOUT",function(module) module:Guard(function() module.model:Save() end) end)
        self:Poll()
        if self.StartWindow then self:StartWindow() end
    end,
    OnOptionsChanged=function(self)
        self:Guard(function()
            self.model.options=NemUI:Copy(self:GetOptions()); self.model:Save()
            if self.ApplyLayout then self:ApplyLayout() end
            self:RequestRender()
        end)
    end,
    OnDisable=function(self)
        self.saveTimer=nil
        if self.transport and next(self.transport.pending) then
            self.feedbackText="A send was still unconfirmed when messenger settings changed. Draft kept; check Blizzard chat."
            self.transport.pending={}
        end
        if self.model then self:Guard(function() self.model:Save() end) end
        if self.StopWindow then self:StopWindow() end
    end,
})
