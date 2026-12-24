local _, NemUI = ...
local Options = {editControls = {}, navigation = {}, pages = {}, themed = {}, moduleRows = {}}
NemUI.Options = Options

local BACKDROP = {bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = 1}
local WIDTH, HEIGHT = 980, 660

local function text(parent, value, x, y, width, font)
    local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, y)
    if width then label:SetWidth(width) end
    label:SetJustifyH("LEFT")
    label:SetJustifyV("TOP")
    label:SetWordWrap(true)
    label:SetText(value)
    return label
end

local function surface(parent, width, height, x, y)
    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    frame:SetSize(width, height)
    frame:SetPoint("TOPLEFT", x, y)
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(0.065, 0.075, 0.11, 1)
    frame:SetBackdropBorderColor(0.16, 0.18, 0.24, 1)
    return frame
end

function Options:Text(...) return text(...) end
function Options:Surface(...) return surface(...) end

function Options:GetTheme()
    local key = NemUI.profile and NemUI.profile.general.accent
    return NemUI.themes[key] or NemUI.themes.violet
end

function Options:Feedback(message, failed)
    if self.feedback then
        self.feedback:SetText(message or "")
        self.feedback:SetTextColor(failed and 1 or 0.65, failed and 0.45 or 0.85, failed and 0.45 or 0.75)
    end
end

function Options:Run(callback)
    local ok, success, message = NemUI:SafeCall(callback)
    if not ok then
        NemUI:ReportError("settings", success)
        self:Feedback("Unable to apply that change. Check Lua errors.", true)
    elseif success == false then
        self:Feedback(message or "That change is unavailable.", true)
    end
end

function Options:Button(parent, label, x, y, width, callback, editable)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, 30)
    button:SetPoint("TOPLEFT", x, y)
    button:SetBackdrop(BACKDROP)
    button:SetBackdropColor(0.10, 0.12, 0.17, 1)
    button:SetBackdropBorderColor(0.23, 0.25, 0.33, 1)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    button.label:SetPoint("CENTER")
    button.label:SetText(label)
    button:SetScript("OnClick", function() self:Run(callback) end)
    button:SetScript("OnEnter", function(frame)
        if not frame:IsEnabled() then return end
        local theme = self:GetTheme()
        frame:SetBackdropBorderColor(theme.r, theme.g, theme.b, 1)
    end)
    button:SetScript("OnLeave", function(frame)
        local theme = self:GetTheme()
        if frame.selected then frame:SetBackdropBorderColor(theme.r, theme.g, theme.b, 1)
        else frame:SetBackdropBorderColor(0.23, 0.25, 0.33, 1) end
    end)
    if editable then self.editControls[#self.editControls + 1] = button end
    self.themed[#self.themed + 1] = button
    return button
end

function Options:EditBox(parent, x, y, width, maxBytes)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 30)
    box:SetPoint("TOPLEFT", x, y)
    box:SetAutoFocus(false)
    if maxBytes then box:SetMaxBytes(maxBytes) end
    box:SetScript("OnEscapePressed", function(frame) frame:ClearFocus() end)
    self.editControls[#self.editControls + 1] = box
    return box
end

function Options:ShowPage(key)
    self.currentPage = key
    for name, page in pairs(self.pages) do page:SetShown(name == key) end
    for name, button in pairs(self.navigation) do button.selected = name == key end
    self:Refresh()
end

function Options:BuildOverview(page)
    text(page, "Your interface. Your way.", 0, 0, 680, "GameFontNormalLarge")
    text(page, "The NemUI foundation is ready. Choose a profile, configure the launcher, and build your layout one module at a time.", 0, -32, 680)
    local card = surface(page, 690, 110, 0, -92)
    self.overviewSummary = text(card, "", 16, -16, 655)
    text(page, "Appearance", 0, -230, 680, "GameFontNormalLarge")
    text(page, "Accent color", 0, -266, 160)
    self.accentButtons = {}
    for i, key in ipairs(NemUI.themeOrder) do
        local themeKey = key
        local button = self:Button(page, NemUI.themes[key].name, 170 + (i - 1) * 132, -258, 120, function()
            return NemUI.Profiles:SetGeneral("accent", themeKey)
        end, true)
        self.accentButtons[key] = button
    end
    text(page, "Window scale", 0, -320, 160)
    self.scaleLabel = text(page, "100%", 220, -320, 80)
    self:Button(page, "-", 170, -312, 36, function()
        return NemUI.Profiles:SetGeneral("windowScale", math.max(0.75, math.floor((NemUI.profile.general.windowScale - 0.05) * 100 + 0.5) / 100))
    end, true)
    self:Button(page, "+", 296, -312, 36, function()
        return NemUI.Profiles:SetGeneral("windowScale", math.min(1.25, math.floor((NemUI.profile.general.windowScale + 0.05) * 100 + 0.5) / 100))
    end, true)
    text(page, "Appearance changes use the editing scope shown above. Window scale fits your screen automatically.", 0, -364, 680)
    text(page, "Enable the modules you want. Supported native controls use their NemUI replacement by default. Native fallback keeps unfinished features accessible.", 0, -424, 680)
end

function Options:BuildModules(page)
    text(page, "Modules", 0, 0, 680, "GameFontNormalLarge")
    text(page, "Switch modules independently. Reset removes this scope's settings for that module, revealing inherited settings or defaults.", 0, -32, 680)
    local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -90)
    scroll:SetSize(670, 390)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(660, math.max(390, #NemUI.Modules.registrationOrder * 112))
    scroll:SetScrollChild(child)
    for i, id in ipairs(NemUI.Modules.registrationOrder) do
        local moduleID = id
        local module = NemUI.Modules.registry[id]
        local row = surface(child, 650, 100, 0, -(i - 1) * 112)
        local switch = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        switch:SetSize(28, 28)
        switch:SetPoint("TOPLEFT", 8, -10)
        switch:SetScript("OnClick", function(frame)
            self:Run(function() return NemUI.Profiles:SetModuleEnabled(moduleID, frame:GetChecked() == true) end)
            self:Refresh()
        end)
        self.editControls[#self.editControls + 1] = switch
        text(row, module.title or id, 42, -16, 400, "GameFontNormal")
        text(row, module.description or "", 42, -42, 470)
        local status = text(row, "", 42, -76, 470, "GameFontHighlightSmall")
        self:Button(row, "Reset", 548, -12, 86, function() self:ConfirmReset(moduleID) end, true)
        self.moduleRows[id] = {switch = switch, status = status}
    end
end

function Options:CycleProfile(direction)
    local names = NemUI.Profiles:List()
    local current = NemUI.Profiles.character.profileName
    for i, name in ipairs(names) do
        if name == current then return NemUI.Profiles:Select(names[(i - 1 + direction) % #names + 1]) end
    end
end

function Options:BuildProfiles(page)
    text(page, "Profiles", 0, 0, 680, "GameFontNormalLarge")
    text(page, "A named profile provides shared defaults. Character and specialization scopes add overrides without changing those defaults.", 0, -32, 680)
    text(page, "Base profile", 0, -96, 130)
    self:Button(page, "<", 140, -87, 36, function() return self:CycleProfile(-1) end, true)
    self.profileLabel = text(page, "", 192, -96, 330)
    self:Button(page, ">", 550, -87, 36, function() return self:CycleProfile(1) end, true)
    text(page, "Use / edit scope", 0, -145, 130)
    self.scopeButtons = {}
    local scopes = {{"account", "Account"}, {"character", "Character"}, {"specialization", "Specialization"}}
    for i, item in ipairs(scopes) do
        local scope = item[1]
        self.scopeButtons[scope] = self:Button(page, item[2], 140 + (i - 1) * 150, -136, 138, function()
            return NemUI.Profiles:SetScope(scope)
        end, true)
    end
    self.scopeExplanation = text(page, "", 0, -184, 680)
    text(page, "New profile name", 0, -252, 140)
    self.profileName = self:EditBox(page, 150, -242, 274, 48)
    self:Button(page, "Create default", 0, -288, 145, function()
        local ok, err = NemUI.Profiles:Create(self.profileName:GetText(), false)
        if ok then self.profileName:SetText(""); self:Feedback("Profile created.") end
        return ok, err
    end, true)
    self:Button(page, "Copy active", 158, -288, 145, function()
        local ok, err = NemUI.Profiles:Create(self.profileName:GetText(), true)
        if ok then self.profileName:SetText(""); self:Feedback("Effective settings copied into a new profile.") end
        return ok, err
    end, true)
    text(page, "Copy active includes the current inherited settings and overrides. Existing profiles are preserved when you switch.", 0, -334, 680)
    self:Button(page, "Export active", 0, -390, 145, function() self:ShowTransfer(false) end)
    self:Button(page, "Import as new", 158, -390, 145, function() self:ShowTransfer(true) end, true)
    self:Button(page, "Reset this scope", 316, -390, 170, function() self:ConfirmReset() end, true)
    text(page, "Reset applies only to the current named profile and editing scope. Character/spec overrides remain available when editing the account scope.", 0, -440, 680)
end

function Options:ConfirmReset(moduleID)
    if not self.confirm then
        local panel = surface(self.window, 540, 190, 220, -215)
        panel:SetFrameLevel(self.window:GetFrameLevel() + 20)
        panel:EnableMouse(true)
        panel:SetBackdropColor(0.08, 0.09, 0.14, 1)
        self.confirm = panel
        self.confirmText = text(panel, "", 20, -20, 500)
        self:Button(panel, "Cancel", 260, -135, 120, function() panel:Hide() end)
        self:Button(panel, "Reset", 394, -135, 120, function()
            local pending = self.pendingReset
            panel:Hide()
            if not pending or pending.summary ~= NemUI.Profiles:GetSummary() then return false, "The profile changed. Review the reset again." end
            local ok, err = NemUI.Profiles:ResetScope(pending.moduleID)
            if ok then self:Feedback("Settings reset for this scope.") end
            return ok, err
        end, true)
    end
    self.pendingReset = {moduleID = moduleID, summary = NemUI.Profiles:GetSummary()}
    local title = moduleID and (NemUI.Modules.registry[moduleID].title or moduleID) or "All settings"
    self.confirmText:SetText(title .. "\n\nReset the current " .. NemUI.Profiles.character.scope .. " scope for " .. NemUI.Profiles.character.profileName .. "? Inherited settings or defaults will become visible.")
    self.confirm:Show()
end

function Options:ShowTransfer(importing)
    if not self.transfer then
        local panel = surface(self.window, 720, 440, 130, -110)
        panel:SetFrameLevel(self.window:GetFrameLevel() + 15)
        panel:EnableMouse(true)
        panel:SetBackdropColor(0.07, 0.08, 0.12, 1)
        self.transfer = panel
        self.transferTitle = text(panel, "", 20, -18, 670, "GameFontNormalLarge")
        self.transferHint = text(panel, "", 20, -50, 670)
        local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 24, -110)
        scroll:SetSize(650, 205)
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetWidth(640)
        box:SetHeight(205)
        box:SetMultiLine(true)
        box:SetAutoFocus(false)
        box:SetFontObject(ChatFontNormal)
        box:SetMaxBytes(65536)
        box:SetTextInsets(6, 6, 6, 6)
        box:SetScript("OnEscapePressed", function(frame) frame:ClearFocus() end)
        box:SetScript("OnTextChanged", function(frame)
            local _, fontHeight = frame:GetFont()
            frame:SetHeight(math.max(205, frame:GetNumLines() * ((fontHeight or 12) + 4) + 20))
        end)
        scroll:SetScrollChild(box)
        self.transferBox = box
        self.transferName = self:EditBox(panel, 180, -337, 300, 48)
        self.transferNameLabel = text(panel, "New profile name", 24, -347, 145)
        self.transferSave = self:Button(panel, "Import", 540, -390, 150, function()
            local ok, err = NemUI.Profiles:Import(self.transferName:GetText(), self.transferBox:GetText())
            if ok then panel:Hide(); self:Feedback("Profile imported and selected.") end
            return ok, err
        end, true)
        self:Button(panel, "Close", 376, -390, 150, function() panel:Hide() end)
    end
    self.transferTitle:SetText(importing and "Import a NemUI profile" or "Export effective settings")
    self.transferHint:SetText(importing and "Paste a NEMUI1 profile string and choose a new name. Existing profiles will not be overwritten."
        or "Press Ctrl+A, then Ctrl+C to copy. This snapshot contains effective settings, including overrides; it contains no conversations.")
    self.transferName:SetShown(importing)
    self.transferNameLabel:SetShown(importing)
    self.transferSave:SetShown(importing)
    self.transferName:SetText("")
    local value, err = "", nil
    if not importing then value, err = NemUI.Profiles:Export() end
    if not value then self:Feedback(err, true); return end
    self.transferBox:SetText(value)
    self.transfer:Show()
    self.transferBox:SetFocus()
    if not importing then self.transferBox:HighlightText() end
end

function Options:BuildWindow()
    if self.window then return end
    local window = CreateFrame("Frame", "NemUISettingsWindow", UIParent, "BackdropTemplate")
    self.window = window
    window:Hide()
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:SetBackdrop(BACKDROP)
    window:SetBackdropColor(0.035, 0.045, 0.07, 0.99)
    window:SetBackdropBorderColor(0.25, 0.22, 0.4, 1)
    UISpecialFrames[#UISpecialFrames + 1] = "NemUISettingsWindow"
    window:SetScript("OnShow", function() self:Refresh() end)
    window:SetScript("OnHide", function()
        if self.transfer then self.transfer:Hide() end
        if self.confirm then self.confirm:Hide() end
        if self.chatClear then self.chatClear:Hide() end
    end)
    local header = CreateFrame("Frame", nil, window)
    header:SetPoint("TOPLEFT", 0, 0)
    header:SetSize(WIDTH - 70, 58)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() window:StartMoving() end)
    header:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
    self.title = text(header, "NemUI", 24, -18, 180, "GameFontNormalHuge")
    text(header, "Your interface. Your way.", 210, -25, 360)
    self:Button(window, "X", WIDTH - 54, -14, 34, function() window:Hide() end)
    self.contextLabel = text(window, "", 220, -78, 720, "GameFontHighlightSmall")
    self.scopeHeader = text(window, "", 220, -100, 720, "GameFontNormal")
    local sidebar = surface(window, 176, 474, 20, -78)
    local tabs = {{"overview", "Overview"}, {"modules", "Modules"}, {"profiles", "Profiles"}, {"viewport", "Viewport"}, {"minimap", "Minimap"}, {"quests", "Quests"}, {"tools", "Tools"}, {"messenger", "Messenger"}, {"character", "Character"}, {"bags", "Bags"}}
    for i, tab in ipairs(tabs) do
        local key = tab[1]
        self.navigation[key] = self:Button(sidebar, tab[2], 10, -12 - (i - 1) * 40, 156, function() self:ShowPage(key) end)
        local page = CreateFrame("Frame", nil, window)
        page:SetPoint("TOPLEFT", 220, -140)
        page:SetSize(710, 475)
        self.pages[key] = page
    end
    text(sidebar, "DEV v" .. NemUI.version .. "\nLive checks pending.", 14, -420, 146, "GameFontHighlightSmall")
    self.feedback = text(window, "", 220, -620, 710, "GameFontHighlightSmall")
    self:BuildOverview(self.pages.overview)
    self:BuildModules(self.pages.modules)
    self:BuildProfiles(self.pages.profiles)
    self:BuildViewport(self.pages.viewport)
    self:BuildMinimap(self.pages.minimap)
    self:BuildQuests(self.pages.quests)
    self:BuildTools(self.pages.tools)
    self:BuildMessenger(self.pages.messenger)
    self:BuildCharacter(self.pages.character)
    self:BuildBags(self.pages.bags)
    self:ShowPage("overview")
end

function Options:Initialize()
    if self.initialized then return end
    self.initialized = true
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local panel = CreateFrame("Frame")
        text(panel, "NemUI", 20, -20, 600, "GameFontNormalLarge")
        text(panel, "Open the NemUI window to manage modules, profiles and appearance. You can also type /nemui.", 20, -58, 600)
        self.nativeSummary = text(panel, "", 20, -108, 600)
        self:Button(panel, "Open NemUI", 20, -160, 180, function() self:Open() end)
        self.nativeCategory = Settings.RegisterCanvasLayoutCategory(panel, "NemUI")
        Settings.RegisterAddOnCategory(self.nativeCategory)
    end
end

function Options:Refresh()
    if not NemUI.ready or not NemUI.profile then return end
    local profiles = NemUI.Profiles
    if self.nativeSummary then self.nativeSummary:SetText(profiles:GetSummary()) end
    if not self.window then return end
    local theme = self:GetTheme()
    self.title:SetTextColor(theme.r, theme.g, theme.b)
    self.window:SetBackdropBorderColor(theme.r, theme.g, theme.b, 0.7)
    local requested = NemUI.profile.general.windowScale
    local fitted = math.min(requested, (UIParent:GetWidth() - 30) / WIDTH, (UIParent:GetHeight() - 30) / HEIGHT)
    self.window:SetScale(math.max(0.5, fitted))
    local context = profiles.context
    self.contextLabel:SetText(context.characterKey .. "  |  " .. (context.specName or "No specialization"))
    local editing = profiles.character.scope
    self.scopeHeader:SetText("Profile: " .. profiles.character.profileName .. "   /   Scope: " .. editing)
    local active, total = NemUI.Modules:GetCounts()
    self.overviewSummary:SetText("Profile: " .. profiles.character.profileName .. "\n\n" .. active .. " of " .. total .. " modules active.  " .. #NemUI.errors .. " recent errors.\n\n" .. (NemUI.pendingApply and "Profile update queued until combat ends." or (NemUI:IsInCombat() and "Combat: settings are read-only." or "Settings changes save immediately.")))
    self.scaleLabel:SetText(string.format("%d%%", math.floor(requested * 100 + 0.5)))
    self.profileLabel:SetText(profiles.character.profileName .. "  (" .. #profiles:List() .. " profiles)")
    self.scopeExplanation:SetText(editing == "account" and "Account: use and edit the shared base. Character and specialization overrides are inactive for this character."
        or (editing == "character" and "Character: use the base plus this character's overrides. Changes edit the character layer across specializations."
        or "Specialization: use the base, character overrides and current specialization overrides. Changes edit the specialization layer."))
    for key, button in pairs(self.accentButtons) do button.selected = key == NemUI.profile.general.accent end
    for key, button in pairs(self.scopeButtons) do button.selected = key == editing end
    for _, button in ipairs(self.themed) do
        if button.selected then
            button:SetBackdropColor(theme.r * 0.22, theme.g * 0.22, theme.b * 0.22, 1)
            button:SetBackdropBorderColor(theme.r, theme.g, theme.b, 1)
        else
            button:SetBackdropColor(0.10, 0.12, 0.17, 1)
            button:SetBackdropBorderColor(0.23, 0.25, 0.33, 1)
        end
    end
    local editable = NemUI:CanEdit()
    for _, control in ipairs(self.editControls) do
        control:SetEnabled(editable)
        control:SetAlpha(editable and 1 or 0.45)
    end
    if not context.specID then self.scopeButtons.specialization:Disable() end
    for id, row in pairs(self.moduleRows) do
        local module = NemUI.Modules.registry[id]
        row.switch:SetChecked(NemUI.profile.modules[id].enabled)
        row.status:SetText("Status: " .. module.status .. (module.status == "blocked" and (" - " .. tostring(module.blockedBy)) or ""))
    end
    self:RefreshLayoutOptions()
    self:RefreshQuestOptions()
    self:RefreshToolsOptions()
    self:RefreshMessengerOptions()
    self:RefreshCharacterOptions()
    self:RefreshBagsOptions()
    if self.confirm then self.confirm:Hide() end
end

function Options:Open()
    self:BuildWindow()
    self.window:Show()
    self:Refresh()
end

function Options:Toggle()
    if self.window and self.window:IsShown() then self.window:Hide() else self:Open() end
end
