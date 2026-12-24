local addonName, NemUI = ...

NemUI.name = addonName
NemUI.version = "0.9.1-dev"
NemUI.initialized = false
NemUI.ready = false
NemUI.errors = {}

local PREFIX = "|cff9d8bffNemUI|r: "

function NemUI:Print(message)
    print(PREFIX .. message)
end

function NemUI:IsInCombat()
    return InCombatLockdown and InCombatLockdown() or false
end

function NemUI:CanEdit()
    if not self.ready then
        return false, "NemUI is not ready yet."
    end
    if self:IsInCombat() then
        return false, "Leave combat before changing profiles or module settings."
    end
    if self.applying then
        return false, "Wait for the current profile change to finish."
    end
    return true
end

function NemUI:ApplyProfile(reason)
    if not self.ready then return end
    if self:IsInCombat() then
        self.pendingApply = true
        if self.Options then self.Options:Refresh() end
        return
    end
    if self.applying then return end
    self.applying = true
    local ok, err = self:SafeCall(function()
        self.Modules:StopAll(reason or "profile-change")
        local contextOK, contextError = self.Profiles:RefreshContext()
        if not contextOK then error(contextError) end
        self.profile = self.Profiles:Resolve()
        if self.Messages then self.Messages:ApplyPrivacy(self.Profiles.context.characterKey,self.profile.modules.messenger and self.profile.modules.messenger.options) end
        self.Modules:StartAll()
    end)
    self.applying = false
    self.pendingApply = false
    if not ok then self:ReportError("profile", err) end
    if self.Options then self.Options:Refresh() end
end

function NemUI:Start()
    if not self.initialized or self.ready then return end
    local ok, err = self.Profiles:RefreshContext()
    if not ok then return end -- Retry on PLAYER_ENTERING_WORLD if identity is not ready.
    -- Read-only settings remain available if the addon is loaded during combat.
    self.profile = self.Profiles:Resolve()
    self.ready = true
    if self.Options then self.Options:Initialize() end
    self:ApplyProfile("login")
end

function NemUI:ApplyModuleOptions(id)
    local module=self.Modules.registry[id]
    if not module or not module.enabled or not module.OnOptionsChanged then
        self:ApplyProfile("module-option")
        return
    end
    self.applying=true
    local previous=module.config
    self.profile=self.Profiles:Resolve()
    module.config=self:Copy(self.profile.modules[id])
    local ok,err=self:SafeCall(module.OnOptionsChanged,module,previous.options)
    self.applying=false
    if not ok then self.Modules:Fail(module,err) end
    if self.Options then self.Options:Refresh() end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:SetScript("OnEvent", function(self, event, loadedAddonName)
    if event == "ADDON_LOADED" then
        if loadedAddonName ~= addonName then return end
        local ok, err = NemUI.Profiles:InitializeDatabase()
        if not ok then
            NemUI:ReportError("database", err)
            self:UnregisterAllEvents()
            return
        end
        NemUI.initialized = true
        self:UnregisterEvent("ADDON_LOADED")
        if IsLoggedIn and IsLoggedIn() then NemUI:Start() end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        if not NemUI.ready then NemUI:Start() end
    elseif event == "PLAYER_SPECIALIZATION_CHANGED" then
        if loadedAddonName == "player" then NemUI:ApplyProfile("specialization-change") end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if NemUI.Layout then NemUI.Layout:FlushRestores() end
        if NemUI.pendingApply then NemUI:ApplyProfile("after-combat") end
        if NemUI.Options then NemUI.Options:Refresh() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if NemUI.Options then NemUI.Options:Refresh() end
    end
end)

SLASH_NEMUI1 = "/nemui"
SlashCmdList["NEMUI"] = function(message)
    local command = (message or ""):match("^%s*(%S*)"):lower()

    if command == "" or command == "settings" then
        if NemUI.ready and NemUI.Options then
            NemUI.Options:Toggle()
        elseif NemUI.ready then
            NemUI:Print("The core is ready; the settings window is not installed in this build.")
        else
            NemUI:Print("Not ready yet. Check Lua errors and /nemui status.")
        end
    elseif command == "messages" or command == "messenger" then
        if not NemUI.ready then NemUI:Print("NemUI is not ready yet."); return end
        local module=NemUI.Modules.registry.messenger
        if module.enabled then
            local ok,err=module:Guard(module.Toggle,module); if ok == false then NemUI:Print(err) end
        else NemUI.Options:OpenMessenger(); NemUI:Print("Enable Whisper messenger here to open conversations.") end
    elseif command == "character" or command == "stats" or command == "gear" then
        if not NemUI.ready then NemUI:Print("NemUI is not ready yet."); return end
        local module=NemUI.Modules.registry.character
        local sub=(message or ""):match("^%s*%S+%s+(%S+)")
        if sub == "native" then
            local ok,err=module:Guard(module.NativeCharacter,module); if ok == false then NemUI:Print(err) end
        elseif not module.enabled or sub == "settings" then
            NemUI.Options:OpenCharacter()
            if not module.enabled then NemUI:Print("Enable Character stats and gear here to open the panel.") end
        else
            local ok,err=module:Guard(function()
                if command == "character" then return module:Toggle() end
                if module:GetOptions().nativeRouting then
                    local opened,openError=module:OpenReplacement(true)
                    if not opened then return false,openError end
                end
                module.desiredVisible=true; module:ApplyLayout(); module:SelectTab(command == "gear" and "gear" or "stats")
                return true
            end)
            if ok == false then NemUI:Print(err) end
        end
    elseif command == "bags" then
        if not NemUI.ready then NemUI:Print("NemUI is not ready yet."); return end
        local module=NemUI.Modules.registry.bags
        local sub=(message or ""):match("^%s*%S+%s+(%S+)")
        if sub == "native" then
            local ok,err=module:Guard(module.NativeBags,module); if ok == false then NemUI:Print(err) end
        elseif not module.enabled or sub == "settings" then
            NemUI.Options:OpenBags()
            if not module.enabled then NemUI:Print("Enable Bags here after releasing the existing bag UI owner.") end
        else local ok,err=module:Guard(module.Toggle,module); if ok == false then NemUI:Print(err) end end
    elseif command == "tools" then
        if NemUI.ready then NemUI.Options:OpenTools() else NemUI:Print("NemUI is not ready yet.") end
    elseif command == "fish" then
        if not NemUI.ready then NemUI:Print("NemUI is not ready yet."); return end
        local module=NemUI.Modules.registry.fishing
        if not module.enabled then NemUI.Options:OpenTools("fishing"); NemUI:Print("Enable Fishing here before starting a session.")
        else local ok,err=module:Toggle(); if not ok then NemUI:Print(err) end end
    elseif command == "quests" then
        if not NemUI.ready then NemUI:Print("NemUI is not ready yet."); return end
        local module=NemUI.Modules.registry.worldQuests
        if module.enabled then
            local ok,err=module:Toggle(); if not ok then NemUI:Print(err) end
        else
            NemUI.Options:OpenQuests("world")
            NemUI:Print("Enable World quest list here to use /nemui quests.")
        end
    elseif command == "tracker" then
        if NemUI.ready then NemUI.Options:OpenQuests("display")
        else NemUI:Print("NemUI is not ready yet.") end
    elseif command == "status" then
        NemUI:Print("v" .. NemUI.version .. " - " .. (NemUI.ready and "ready" or "not ready") .. ".")
        if NemUI.ready then
            NemUI:Print(NemUI.Profiles:GetSummary())
            local active, total = NemUI.Modules:GetCounts()
            NemUI:Print(active .. "/" .. total .. " modules active; " .. #NemUI.errors .. " recent errors.")
            if NemUI.pendingApply then NemUI:Print("Profile update waiting for combat to end.") end
        end
    elseif command == "version" then
        NemUI:Print("v" .. NemUI.version)
    elseif command == "help" then
        NemUI:Print("/nemui opens settings. Also: bags, character, stats, gear, messages, messenger, fish, tools, quests, tracker, status, version, help.")
    else
        NemUI:Print("Unknown command. Type /nemui help for available commands.")
    end
end
