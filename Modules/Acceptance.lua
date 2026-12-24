local _, NemUI = ...
local T=NemUI.Tools

function T:GroupSender(sender)
    if not self:Text(sender) or not GetNumGroupMembers then return false end
    local count=GetNumGroupMembers()
    for i=1,count do
        local unit=(IsInRaid and IsInRaid()) and ("raid" .. i) or ("party" .. i)
        local name,realm=UnitFullName(unit)
        name,realm=self:Text(name),self:Text(realm)
        if name and (sender == name or (realm and realm ~= "" and sender == name .. "-" .. realm)) then return true end
    end
    return false
end

NemUI.Modules:Register("acceptance",{
    title="Resurrection and summons",description="Optional acceptance outside combat, with group-only and modifier controls. Existing confirmations remain when unavailable.",
    defaultEnabled=false,defaults={resurrect=false,summon=false,groupOnly=true,override="SHIFT"},
    ValidateOptions=function(self,o) return T:Validate(o,{"resurrect","summon","groupOnly"}) end,
    Allowed=function(self,sender)
        local o=self:GetOptions()
        if T:Paused(o) or (o.groupOnly and not T:GroupSender(sender)) then return false end
        local _,kind=GetInstanceInfo()
        return kind ~= "pvp" and kind ~= "arena"
    end,
    OnEnable=function(self)
        self.resurrectionToken=0
        self:RegisterEvent("RESURRECT_REQUEST",function(module,_,sender)
            module.resurrectionToken=module.resurrectionToken+1
            local token=module.resurrectionToken
            if not module:GetOptions().resurrect or not module:Allowed(sender) then return end
            module:After(0.1,function(m)
                if token == m.resurrectionToken and m:Allowed(sender) and UnitIsDeadOrGhost("player") and (not GetCorpseRecoveryDelay or T:Number(GetCorpseRecoveryDelay(),1) == 0)
                    and (not ResurrectHasTimer or not ResurrectHasTimer()) and AcceptResurrect then AcceptResurrect() end
            end)
        end)
        self:RegisterEvent("PLAYER_ALIVE",function(module) module.resurrectionToken=module.resurrectionToken+1 end)
        self:RegisterEvent("CONFIRM_SUMMON",function(module)
            if not module:GetOptions().summon or not C_SummonInfo then return end
            local sender=C_SummonInfo.GetSummonConfirmSummoner()
            if not module:Allowed(sender) then return end
            module:After(0.1,function(m)
                if m:Allowed(sender) and C_SummonInfo.GetSummonConfirmSummoner() == sender and T:Number(C_SummonInfo.GetSummonConfirmTimeLeft(),0) > 0
                    and (not C_SummonInfo.IsSummonSkippingStartExperience or not C_SummonInfo.IsSummonSkippingStartExperience()) then C_SummonInfo.ConfirmSummon() end
            end)
        end)
    end,
})
