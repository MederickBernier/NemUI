local _, NemUI = ...
local T=NemUI.Tools

NemUI.Modules:Register("loot",{
    title="Fast looting",description="Loot opened loot windows when native auto-loot is active. Confirmations, rolls and failed items remain with Blizzard.",
    defaultEnabled=false,defaults={override="SHIFT"},
    ValidateOptions=function(self,o) return T:Validate(o) end,
    Collect=function(self)
        if self.collecting or not self.open or T:Paused(self:GetOptions()) then return end
        self.collecting=true
        for slot=GetNumLootItems(),1,-1 do
            if not self.open or T:Paused(self:GetOptions()) then break end
            if not self.attempted[slot] then
                self.attempted[slot]=true
                LootSlot(slot)
            end
        end
        self.collecting=false
    end,
    OnEnable=function(self)
        self:RegisterEvent("LOOT_OPENED",function(module,_,autoLoot)
            module.open=T:True(autoLoot); module.attempted={}; module:Collect()
        end)
        self:RegisterEvent("LOOT_CLOSED",function(module) module.open=false; module.attempted={} end)
    end,
    OnDisable=function(self) self.open=false; self.collecting=false; self.attempted={} end,
})
