local _, NemUI = ...
local A,T=NemUI.Announcements,NemUI.Tools
local stages={UNIT_SPELLCAST_START="start",UNIT_SPELLCAST_SUCCEEDED="success",UNIT_SPELLCAST_CHANNEL_START="channel"}
local failures={UNIT_SPELLCAST_FAILED=true,UNIT_SPELLCAST_FAILED_QUIET=true,UNIT_SPELLCAST_INTERRUPTED=true}

NemUI.Modules:Register("announcements",{
    title="Spell announcements",description="Observable player casts for warrior, druid and priest. Local-only by default; per-spell opt-ins and restriction-aware group channels.",
    defaultEnabled=false,
    defaults={destination="LOCAL",solo=true,party=true,raid=true,instances=true,pvp=false,fallbackLocal=true,globalInterval=1.5,spells={}},
    ValidateOptions=function(self,o)
        local ok,err=T:Validate(o,{"solo","party","raid","instances","pvp","fallbackLocal"},{globalInterval={1,30}})
        if not ok then return false,err end
        if not A.channels[o.destination] or o.destination == "DEFAULT" then return false,"Invalid announcement destination." end
        if type(o.spells) ~= "table" then return false,"Invalid announcement spell settings." end
        local count=0
        for key,patch in pairs(o.spells) do
            count=count+1
            local id=type(key) == "string" and tonumber(key)
            if count>64 or not T:ID(id) or id>2147483647 or tostring(id) ~= key or type(patch) ~= "table" then return false,"Use up to 64 canonical numeric spell IDs." end
            local rule=A:SpellOptions(o,id)
            ok,err=T:Validate(rule,{"enabled","requireTarget"},{minInterval={1,120}})
            if not ok then return false,err end
            if not A.stages[rule.stage] or not A.channels[rule.channel] then return false,"Invalid spell event or channel." end
            ok,err=A:ValidateTemplate(rule.template)
            if not ok then return false,err end
        end
        return true
    end,
    CanEnable=function(self)
        if not C_Spell or not C_Spell.GetSpellName or not C_SpellBook or not C_SpellBook.IsSpellKnown then return false,"Current spell metadata/spellbook APIs are unavailable." end
        if C_AddOns and C_AddOns.IsAddOnLoaded("RSA") then return false,"RSA is loaded; release its announcement handling and reload first." end
        if not C_ChatInfo or not C_ChatInfo.InChatMessagingLockdown then return false,"The chat restriction capability check is unavailable." end
        return true
    end,

    Guard=function(self,callback,...)
        local ok,result,err=pcall(callback,...)
        if not ok then
            NemUI.Modules:Fail(self,"Announcement processing failed; event payloads, targets and message text were omitted.")
            return false,"Announcement processing failed. Check the module status."
        end
        return result,err
    end,

    Status=function(self,reason)
        self.lastReason=reason
        local options=NemUI.Options
        if self.enabled and options and options.currentPage == "announcements" and options.window and options.window:IsShown() and not self.statusTimer then
            self.statusTimer=self:After(0.5,function(module) module.statusTimer=nil; options:Refresh() end)
        end
    end,

    Restricted=function(self)
        if next(self.transitions or {}) then return true end
        if not C_ChatInfo or not C_ChatInfo.InChatMessagingLockdown then return true end
        local ok,locked=pcall(C_ChatInfo.InChatMessagingLockdown)
        if not ok or not T:Plain(locked) or locked ~= false then return true end
        if C_Secrets and C_Secrets.ShouldUnitSpellCastingBeSecret then
            ok,locked=pcall(C_Secrets.ShouldUnitSpellCastingBeSecret,"player")
            if not ok or not T:Plain(locked) or locked ~= false then return true end
        end
        return false
    end,

    Context=function(self)
        local o=self:GetOptions()
        local _,kind=GetInstanceInfo()
        if not T:Plain(kind) or type(kind) ~= "string" then return nil,"Instance context is unavailable." end
        if (kind == "pvp" or kind == "arena") and not o.pvp then return nil,"PvP announcements are disabled." end
        if kind ~= "none" and not o.instances then return nil,"Instance announcements are disabled." end
        local home=LE_PARTY_CATEGORY_HOME or 1
        local instance=LE_PARTY_CATEGORY_INSTANCE or 2
        local function query(fn,...)
            if not fn then return nil end
            local ok,value=pcall(fn,...)
            if ok and T:Plain(value) and type(value) == "boolean" then return value end
        end
        local group,raid=query(IsInGroup,home),query(IsInRaid,home)
        local queued,anyRaid=query(IsInGroup,instance),query(IsInRaid)
        if group == nil or raid == nil or queued == nil or anyRaid == nil then return nil,"Group context is unavailable; nothing was announced." end
        local scope=(raid or anyRaid) and "raid" or ((group or queued) and "party" or "solo")
        if not o[scope] then return nil,"Announcements are disabled for the current group context." end
        return {scope=scope,group=group,raid=raid,queued=queued}
    end,

    Route=function(self,rule)
        local context,err=self:Context()
        if not context then return nil,err end
        local channel=rule.channel == "DEFAULT" and self:GetOptions().destination or rule.channel
        if channel == "AUTO" then channel=context.queued and "INSTANCE_CHAT" or (context.raid and "RAID" or (context.group and "PARTY" or "LOCAL")) end
        if channel == "PARTY" and (not context.group or context.raid) then return nil,"A home party is unavailable." end
        if channel == "RAID" and not context.raid then return nil,"A home raid is unavailable." end
        if channel == "INSTANCE_CHAT" and not context.queued then return nil,"An instance group is unavailable." end
        return channel
    end,

    RefreshIndex=function(self)
        self.index={}
        local o=self:GetOptions()
        local ids,aliases={},{}
        for key in pairs(o.spells) do ids[#ids+1]=tonumber(key) end
        table.sort(ids)
        for _,id in ipairs(ids) do
            local rule=A:SpellOptions(o,id)
            local available,_,metadata=A:Capability(id,rule)
            if rule.enabled and available then
                self.index[id]=id
                aliases[#aliases+1]={id=id,override=metadata.override}
            end
        end
        for _,alias in ipairs(aliases) do if not self.index[alias.override] then self.index[alias.override]=alias.id end end
        self.targets={}
    end,

    Prune=function(self)
        local now=GetTime()
        for guid,entry in pairs(self.targets) do if now-entry.at>30 then self.targets[guid]=nil end end
        for guid,at in pairs(self.cancelled) do if now-at>60 then self.cancelled[guid]=nil end end
        while #self.targetOrder>32 do self.targets[table.remove(self.targetOrder,1)]=nil end
        while #self.cancelOrder>128 do self.cancelled[table.remove(self.cancelOrder,1)]=nil end
        while #self.seenOrder>128 do self.seen[table.remove(self.seenOrder,1)]=nil end
    end,

    Output=function(self,text,channel,fallback)
        self.stats.attempted=self.stats.attempted+1
        if channel == "LOCAL" then
            NemUI:Print((fallback and "[Local fallback] " or "[Announcement] ") .. text)
            self.stats.localOutput=self.stats.localOutput+1
            self:Status(fallback and "Local fallback only; no accepted group submission." or "Local cast announcement; no public chat submission.")
            return true
        end
        if self:Restricted() then self.targets={}; self:Status("Game restrictions active; nothing was sent or queued."); return false end
        local fn=C_ChatInfo and C_ChatInfo.SendChatMessage
        local ok,result=false,nil
        if fn then ok,result=pcall(fn,text,channel) end
        if ok and result ~= false then self.stats.submitted=self.stats.submitted+1; self:Status("Submitted to " .. channel .. "; delivery is not verified."); return true end
        self.stats.failed=self.stats.failed+1
        self:Status("Group send was not accepted; no retry was queued.")
        if self:GetOptions().fallbackLocal then return self:Output(text,"LOCAL",true) end
        return false
    end,

    Observe=function(self,event,unit,arg2,arg3,arg4)
        if not T:Plain(unit) or unit ~= "player" then return end
        if self:Restricted() or NemUI.pendingApply then
            self.targets={}; self:Status("Game restrictions or pending profile changes; events are discarded."); return
        end
        local guid,id,target
        if event == "UNIT_SPELLCAST_SENT" then target,guid,id=arg2,arg3,arg4 else guid,id=arg2,arg3 end
        if not T:ID(id) then self:Status("Cast data is unavailable or restricted; nothing was announced."); return end
        local base=self.index[id]
        if not base then return end
        guid=A:Text(guid,128)
        if guid == "" then guid=nil end
        self:Prune()
        local rule=A:SpellOptions(self:GetOptions(),base)
        if event == "UNIT_SPELLCAST_SENT" then
            if guid then
                self.targets[guid]={base=base,target=A:Text(target,100),at=GetTime()}
                self.targetOrder[#self.targetOrder+1]=guid; self:Prune()
            end
            return
        end
        if failures[event] then
            if guid then self.targets[guid]=nil; self.cancelled[guid]=GetTime(); self.cancelOrder[#self.cancelOrder+1]=guid; self:Prune() end
            self:Status("Player cast failed or was interrupted; no completion announcement.")
            return
        end
        local stage=stages[event]
        if not stage or rule.stage ~= stage then return end
        if guid and self.cancelled[guid] then return end
        local now=GetTime()
        local fingerprint=(guid or "no-guid") .. ":" .. base .. ":" .. stage
        if self.seen[fingerprint] and (guid or now-self.seen[fingerprint]<1) then self.stats.duplicates=self.stats.duplicates+1; return end
        self.seen[fingerprint]=now; self.seenOrder[#self.seenOrder+1]=fingerprint; self:Prune()
        if now-self.lastAttempt<self:GetOptions().globalInterval or (self.lastSpell[base] and now-self.lastSpell[base]<rule.minInterval) then
            self.stats.limited=self.stats.limited+1; self:Status("Announcement rate limit; nothing was queued."); return
        end
        local _,err=self:Context()
        if err then self:Status(err); return end
        local available,reason,metadata=A:Capability(base,rule)
        if not available then self:Status(reason); return end
        local sent=guid and self.targets[guid]
        target=sent and sent.base == base and now-sent.at<=30 and sent.target or nil
        if target == "" then target=nil end
        if rule.requireTarget and not target then self:Status("Matching cast target is unavailable; nothing was announced."); return end
        local player=A:Text(UnitFullName("player"),80)
        local link
        if C_Spell.GetSpellLink then local ok,value=pcall(C_Spell.GetSpellLink,id); if ok then link=A:Text(value) end end
        local name=metadata.name
        if id ~= base then local ok,value=pcall(C_Spell.GetSpellName,id); if ok then name=A:Text(value,160) or name end end
        local text,renderError=A:Render(rule.template,{spell=name,link=link,target=target,player=player,stage=A.stages[stage],spellID=tostring(id)})
        if not text then self:Status(renderError); return end
        local channel,routeError=self:Route(rule)
        if not channel then
            if self:GetOptions().fallbackLocal then channel="LOCAL" else self:Status(routeError); return end
        end
        self.lastAttempt=now; self.lastSpell[base]=now
        self:Output(text,channel,routeError ~= nil)
    end,

    Boundary=function(self,event,restriction,state)
        self.targets={}; self.targetOrder={}
        if event == "ADDON_RESTRICTION_STATE_CHANGED" and T:ID((T:Number(restriction,-1))+1) and NemUI:IsPlainNumber(state) then
            local types=Enum and Enum.AddOnRestrictionType
            if types and (restriction == types.Chat or restriction == types.Encounter or restriction == types.ChallengeMode or restriction == types.PvPMatch) then
                self.transitions[restriction]=state ~= 0 and true or nil
            end
        end
        self:Status("Context changed; old cast targets were discarded.")
        if event == "SPELLS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then self:RefreshIndex() end
    end,

    OnEnable=function(self)
        self.targets,self.targetOrder,self.seen,self.seenOrder,self.cancelled,self.cancelOrder,self.transitions={},{},{},{},{},{},{}
        self.lastSpell,self.lastAttempt={},-math.huge
        self.stats={attempted=0,localOutput=0,submitted=0,failed=0,duplicates=0,limited=0}
        self:RefreshIndex(); self:Status("Ready. Only enabled, accessible player casts are observed.")
        for _,event in ipairs({"UNIT_SPELLCAST_SENT","UNIT_SPELLCAST_START","UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_FAILED_QUIET","UNIT_SPELLCAST_INTERRUPTED"}) do
            self:RegisterEvent(event,function(module,eventName,...) module:Guard(module.Observe,module,eventName,...) end)
        end
        for _,event in ipairs({"ADDON_RESTRICTION_STATE_CHANGED","PLAYER_ENTERING_WORLD","GROUP_ROSTER_UPDATE","SPELLS_CHANGED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do
            self:RegisterEvent(event,function(module,eventName,...) module:Guard(module.Boundary,module,eventName,...) end)
        end
    end,
    OnOptionsChanged=function(self) self:Guard(function() self:RefreshIndex(); self:Status("Settings applied; old cast targets were discarded.") end) end,
    OnDisable=function(self) self.statusTimer=nil; self.targets={}; self.targetOrder={}; self.index={}; self.transitions={} end,
})
