local _, NemUI = ...
local T=NemUI.Tools
local SPELL=131474

NemUI.Modules:Register("fishing",{
    title="Fishing",description="Manual cast button and session-only cast/interact key, optional double-click on the button, and temporary fishing sound settings.",
    defaultEnabled=false,
    defaults={key="",showButton=true,doubleClick=false,doubleClickSpeed=0.4,enhancedSound=false,sfxVolume=1,quietMusic=false,quietAmbience=true,softTarget=true,x=0.5,y=0.15,override="SHIFT"},
    ValidateOptions=function(self,o)
        local ok,err=T:Validate(o,{"showButton","doubleClick","enhancedSound","quietMusic","quietAmbience","softTarget"},
            {doubleClickSpeed={0.2,0.8},sfxVolume={0,1},x={0,1},y={0,1}})
        if not ok then return false,err end
        if type(o.key) ~= "string" or #o.key > 40 or o.key:find("[^A-Z0-9%-]",1) then return false,"Enter an uppercase key such as F8, ALT-F or BUTTON5; blank disables it." end
        if o.key == "BUTTON1" or o.key == "BUTTON2" or o.key == "ESCAPE" or o.key == "ENTER" then return false,"Choose a key other than the primary mouse buttons, Enter or Escape." end
        if o.key ~= "" then
            local parts,seen={},{}
            for part in o.key:gmatch("[^%-]+") do parts[#parts+1]=part end
            if table.concat(parts,"-") ~= o.key then return false,"Invalid fishing key." end
            for i=1,#parts-1 do
                local part=parts[i]
                if (part ~= "ALT" and part ~= "CTRL" and part ~= "SHIFT") or seen[part] then return false,"Invalid fishing key modifiers." end
                seen[part]=true
            end
            local base=parts[#parts]
            local function numberKey(prefix,low,high)
                local n=tonumber(base:match("^" .. prefix .. "(%d+)$"))
                return n and n >= low and n <= high
            end
            local named={SPACE=true,TAB=true,HOME=true,END=true,INSERT=true,DELETE=true,PAGEUP=true,PAGEDOWN=true,UP=true,DOWN=true,LEFT=true,RIGHT=true,MOUSEWHEELUP=true,MOUSEWHEELDOWN=true}
            if not base:match("^[A-Z0-9]$") and not named[base] and not numberKey("F",1,24) and not numberKey("BUTTON",3,31) and not numberKey("NUMPAD",0,9) then return false,"Unsupported fishing key. Use a letter, F-key or extra mouse button." end
        end
        return true
    end,

    CanEnable=function(self)
        if not C_Spell or not C_Spell.GetSpellName or not SetOverrideBindingSpell or not SetOverrideBinding
            or not ClearOverrideBindings or not RegisterStateDriver then return false,"Secure fishing controls are unavailable on this client." end
        if C_AddOns and C_AddOns.IsAddOnLoaded("BetterFishing") then return false,"BetterFishing is loaded; release its fishing controls and reload first." end
        return true
    end,

    Known=function(self)
        local known=C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell
        return known and (T:True(known(SPELL)) or T:True(known(131476)) or T:True(known(7620)))
    end,

    Channel=function(self)
        local name,_,_,_,_,_,_,id=UnitChannelInfo("player")
        id=T:Number(id)
        return id == SPELL or id == 131476 or id == 7620 or (T:Text(name) and name == C_Spell.GetSpellName(SPELL)) or false
    end,

    CleanupControls=function(self)
        T:ReleaseCVars(self)
        if not self.bindingOwner then return end
        local owner,button=self.bindingOwner,self.button
        NemUI.Layout:DeferRestore("fishing-controls",function()
            ClearOverrideBindings(owner)
            UnregisterStateDriver(owner,"fishingcombat")
            button:SetAttribute("type1",nil); button:Hide()
        end)
    end,

    Sync=function(self)
        if NemUI:IsInCombat() then return end
        ClearOverrideBindings(self.bindingOwner)
        self.channeling=self.active and self:Channel() or false
        local values={}
        local o=self:GetOptions()
        if self.channeling then
            if o.softTarget then values.SoftTargetInteract=3; values.SoftTargetInteractRange=30 end
            if o.enhancedSound then
                values.Sound_SFXVolume=o.sfxVolume
                if o.quietMusic then values.Sound_MusicVolume=0 end
                if o.quietAmbience then values.Sound_AmbienceVolume=0 end
            end
        end
        if self.channeling then local _,warning=T:AcquireCVars(self,values); self.warning=warning
        else T:ReleaseCVars(self); self.warning=nil end
        self.button:SetAttribute("type1",self.active and not self.channeling and "spell" or nil)
        self.button:SetShown(self.active and o.showButton)
        if self.active and o.key ~= "" then
            if self.channeling then SetOverrideBinding(self.bindingOwner,true,o.key,"INTERACTTARGET")
            else SetOverrideBindingSpell(self.bindingOwner,true,o.key,C_Spell.GetSpellName(SPELL)) end
        end
        NemUI.Layout:Place(self.button,o.x,o.y,false)
        self.button.label:SetText(self.channeling and "Line out: Interact / bobber" or (o.doubleClick and "Double-click to fish" or "Click to fish"))
        if NemUI.Options then NemUI.Options:Refresh() end
    end,

    Toggle=function(self)
        if not self.enabled then return false,"Enable Fishing in NemUI Tools settings first." end
        if NemUI:IsInCombat() then return false,"Leave combat before starting a fishing session." end
        if not self.active and not self:Known() then return false,"Learn Fishing before starting a session." end
        self.active=not self.active; self.lastClick=nil
        self:Sync()
        if self.active then
            NemUI:Print("Fishing session started. " .. (self:GetOptions().key ~= "" and (self:GetOptions().key .. ": cast; press again at the bite to interact.") or "Use the cast button and click the bobber or your native Interact key."))
        else NemUI:Print("Fishing session ended; temporary controls and settings restored.") end
        return true
    end,

    OnInitialize=function(self)
        self.bindingOwner=CreateFrame("Frame","NemUIFishingBindings",UIParent,"SecureHandlerStateTemplate")
        self.button=CreateFrame("Button","NemUIFishingCast",UIParent,"SecureActionButtonTemplate,BackdropTemplate")
        self.button:Hide(); self.button:SetSize(240,36); self.button:SetPoint("CENTER"); self.button:SetClampedToScreen(true)
        self.button:SetBackdrop({bgFile="Interface/Buttons/WHITE8X8",edgeFile="Interface/Buttons/WHITE8X8",edgeSize=1})
        self.button:SetBackdropColor(0.035,0.045,0.07,0.94); self.button:SetBackdropBorderColor(0.62,0.55,1,1)
        self.button.label=self.button:CreateFontString(nil,"OVERLAY","GameFontNormal"); self.button.label:SetPoint("CENTER")
        self.button:RegisterForClicks("AnyUp"); self.button:SetAttribute("useOnKeyDown",false); self.button:SetAttribute("spell",C_Spell.GetSpellName(SPELL))
        self.bindingOwner:SetFrameRef("cast",self.button)
        self.bindingOwner:SetAttribute("_onstate-fishingcombat",[[
            if newstate == "combat" then self:ClearBindings(); self:GetFrameRef("cast"):Hide() end
        ]])
        self.button:SetScript("PreClick",function(button,mouseButton)
            if NemUI:IsInCombat() then return end
            local cast=self.enabled and self.active and not self:Channel() and mouseButton == "LeftButton" and not T:Paused(self:GetOptions())
            if cast and self:GetOptions().doubleClick then
                local now=GetTime()
                cast=self.lastClick ~= nil and now-self.lastClick <= self:GetOptions().doubleClickSpeed
                if cast then self.lastClick=nil else self.lastClick=now end
            end
            button:SetAttribute("type1",cast and "spell" or nil)
        end)
        self.button:SetScript("PostClick",function(_,mouseButton)
            if mouseButton == "RightButton" and not NemUI:IsInCombat() and self.enabled and self.active then self:Toggle() end
        end)
    end,

    OnEnable=function(self)
        NemUI.Layout:FlushRestores()
        self.active=false; self.lastClick=nil
        RegisterStateDriver(self.bindingOwner,"fishingcombat","[combat] combat; peace")
        self:Sync()
        for _,event in ipairs({"UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_CHANNEL_STOP","UNIT_SPELLCAST_CHANNEL_UPDATE"}) do
            self:RegisterEvent(event,function(module,_,unit) if unit == "player" then module:Sync() end end)
        end
        self:RegisterEvent("PLAYER_REGEN_DISABLED",function(module)
            module.active=false; module:CleanupControls()
        end)
        self:RegisterEvent("PLAYER_REGEN_ENABLED",function(module)
            RegisterStateDriver(module.bindingOwner,"fishingcombat","[combat] combat; peace"); module:Sync()
        end)
        self:RegisterEvent("PLAYER_ENTERING_WORLD",function(module) if module.active then module.active=false; module:Sync() end end)
    end,
    OnOptionsChanged=function(self)
        T:ReleaseCVars(self); self.lastClick=nil; self:Sync()
    end,
    OnDisable=function(self) self.active=false; self.channeling=false; self:CleanupControls() end,
})
