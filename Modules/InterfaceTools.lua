local _, NemUI = ...
local T=NemUI.Tools

NemUI.Modules:Register("interfaceTools",{
    title="Interface conveniences",description="Optional talking-head hiding and reversible auto-loot, loot-position and AFK settings.",
    defaultEnabled=false,defaults={hideTalkingHead=false,autoLoot=false,lootAtMouse=false,keepAFK=false},
    ValidateOptions=function(self,o) return T:Validate(o,{"hideTalkingHead","autoLoot","lootAtMouse","keepAFK"}) end,
    TalkingHead=function(self)
        local frame=TalkingHeadFrame
        if not frame or not self:GetOptions().hideTalkingHead or NemUI:IsInCombat() then return end
        if self.hooked ~= frame then
            self.hooked=frame
            frame:HookScript("OnShow",function()
                if self.enabled and self:GetOptions().hideTalkingHead and not NemUI:IsInCombat() then frame:Hide() end
            end)
        end
        frame:Hide()
    end,
    Apply=function(self)
        T:ReleaseCVars(self)
        local o=self:GetOptions()
        local values={}
        if o.autoLoot then values.autoLootDefault=1 end
        if o.lootAtMouse then values.lootUnderMouse=1 end
        if o.keepAFK then values.autoClearAFK=0 end
        local _,warning=T:AcquireCVars(self,values); self.warning=warning
        self:TalkingHead()
    end,
    OnEnable=function(self)
        self:Apply()
        self:RegisterEvent("ADDON_LOADED","TalkingHead")
        self:RegisterEvent("TALKINGHEAD_REQUESTED","TalkingHead")
        self:RegisterEvent("PLAYER_REGEN_ENABLED","TalkingHead")
    end,
    OnOptionsChanged=function(self) self:Apply() end,
    OnDisable=function(self) T:ReleaseCVars(self) end,
})
