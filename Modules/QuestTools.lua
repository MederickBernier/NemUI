local _, NemUI = ...
local T=NemUI.Tools

NemUI.Modules:Register("questTools",{
    title="Quest helpers",description="Opt-in quest acceptance/turn-in and explicitly allowed gossip. Reward choices stay manual; hold the override key to pause.",
    defaultEnabled=false,
    defaults={accept=false,turnIn=false,gossip=false,includeTrivial=false,gossipIDs={},override="SHIFT"},
    ValidateOptions=function(self,o)
        local ok,err=T:Validate(o,{"accept","turnIn","gossip","includeTrivial"})
        if not ok then return false,err end
        if type(o.gossipIDs) ~= "table" then return false,"Invalid gossip allow list." end
        local count=0
        for id,value in pairs(o.gossipIDs) do
            count=count+1
            if count > 100 or type(id) ~= "string" or not id:match("^%d+$") or not T:ID(tonumber(id)) or type(value) ~= "boolean" then return false,"Use at most 100 valid gossip option IDs." end
        end
        return true
    end,

    Once=function(self,key,callback)
        local now=GetTime()
        if self.recent[key] and now-self.recent[key] < 2 then return end
        self.recent[key]=now
        callback()
    end,

    Gossip=function(self)
        local o=self:GetOptions()
        if T:Paused(o) or not C_GossipInfo then return end
        if o.turnIn then
            for _,quest in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
                if T:True(quest.isComplete) and T:ID(quest.questID) then
                    self:Once("active:" .. quest.questID,function() C_GossipInfo.SelectActiveQuest(quest.questID) end); return
                end
            end
        end
        if o.accept then
            for _,quest in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
                if T:ID(quest.questID) and not T:True(quest.isIgnored) and (o.includeTrivial or (T:Plain(quest.isTrivial) and not quest.isTrivial)) then
                    self:Once("available:" .. quest.questID,function() C_GossipInfo.SelectAvailableQuest(quest.questID) end); return
                end
            end
        end
        if o.gossip then
            local candidate
            for _,option in ipairs(C_GossipInfo.GetOptions() or {}) do
                if T:ID(option.gossipOptionID) and o.gossipIDs[tostring(option.gossipOptionID)]
                    and T:Number(option.status) == 0 and T:Number(option.flags) == 0 and option.spellID == nil then
                    if candidate then return end -- Ambiguous choices remain manual.
                    candidate=option.gossipOptionID
                end
            end
            if candidate then self:Once("gossip:" .. candidate,function() C_GossipInfo.SelectOption(candidate) end) end
        end
    end,

    Quest=function(self,event)
        local o=self:GetOptions()
        if T:Paused(o) then return end
        local id=GetQuestID and GetQuestID()
        if not T:ID(id) then return end
        if event == "QUEST_DETAIL" and o.accept and AcceptQuest then
            if QuestGetAutoAccept and QuestGetAutoAccept() then return end
            self:Once(event .. id,AcceptQuest)
        elseif event == "QUEST_PROGRESS" and o.turnIn and IsQuestCompletable and T:True(IsQuestCompletable()) and CompleteQuest then
            self:Once(event .. id,CompleteQuest)
        elseif event == "QUEST_COMPLETE" and o.turnIn and GetNumQuestChoices and GetQuestReward then
            local choices=T:Number(GetNumQuestChoices())
            if choices == 0 then self:Once(event .. id,function() GetQuestReward(0) end)
            elseif choices and choices > 0 then self:Once("choice:" .. id,function() NemUI:Print("Choose a quest reward in Blizzard's quest window; NemUI keeps reward choices manual.") end) end
        end
    end,

    OnEnable=function(self)
        self.recent={}
        self:RegisterEvent("GOSSIP_SHOW","Gossip")
        self:RegisterEvent("GOSSIP_CLOSED",function(module) module.recent={} end)
        for _,event in ipairs({"QUEST_DETAIL","QUEST_PROGRESS","QUEST_COMPLETE"}) do self:RegisterEvent(event,"Quest") end
    end,
    OnDisable=function(self) self.recent={} end,
})
