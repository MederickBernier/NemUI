local _, NemUI = ...
local Layout = NemUI.Layout

NemUI.Modules:Register("buttonDrawer", {
    title = "Addon button drawer",
    description = "Collect visible, unprotected LibDBIcon buttons. Native controls and custom buttons remain untouched.",
    dependencies = {"minimap"},
    defaultEnabled = false,
    defaults = {columns = 6},

    ValidateOptions = function(self, options)
        if not NemUI:IsPlainNumber(options.columns) or options.columns % 1 ~= 0 or options.columns < 2 or options.columns > 10 then
            return false, "Drawer columns must be an integer between 2 and 10."
        end
        return true
    end,

    IsCandidate = function(self, frame)
        if frame.IsForbidden and frame:IsForbidden() then return false end
        if frame.IsProtected and frame:IsProtected() then return false end
        local name = frame:GetName()
        return frame:IsObjectType("Button") and type(name) == "string"
            and name:match("^LibDBIcon10_") ~= nil and frame:IsShown()
    end,

    Release = function(self, entries)
        for button, state in pairs(entries) do
            local ok, err = NemUI:SafeCall(function()
                -- Do not undo a later explicit reparenting by the button's owner.
                if button:GetParent() == self.drawer then
                    button:SetParent(state.parent)
                    Layout:Restore(button, state.geometry)
                end
            end)
            if not ok then NemUI:ReportError("button drawer restore", err) end
        end
    end,

    Scan = function(self)
        if NemUI:IsInCombat() then self.needsScan = true; return end
        if Layout:IsSuspended() then return end
        self.needsScan = false
        for _, parent in ipairs({Minimap, MinimapCluster, MinimapCluster.MinimapContainer}) do
            for _, button in ipairs({parent:GetChildren()}) do
                if not self.entries[button] and self:IsCandidate(button) then
                    self.entries[button] = {parent = button:GetParent(), geometry = Layout:Capture(button)}
                    button:SetParent(self.drawer)
                    button:SetScale(1)
                    button:SetSize(28, 28)
                end
            end
        end
        local buttons = {}
        for button in pairs(self.entries) do
            if button:GetParent() == self.drawer and button:IsShown() then buttons[#buttons + 1] = button end
        end
        table.sort(buttons, function(a, b) return a:GetName() < b:GetName() end)
        local columns = self:GetOptions().columns
        for i, button in ipairs(buttons) do
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", self.drawer, "TOPLEFT", 8 + ((i - 1) % columns) * 34, -8 - math.floor((i - 1) / columns) * 34)
        end
        self.count = #buttons
        self.drawer:SetSize(math.min(columns, math.max(1, #buttons)) * 34 + 10,
            math.max(1, math.ceil(#buttons / columns)) * 34 + 10)
        self.label:SetText("Addons (" .. #buttons .. ")")
    end,

    Tick = function(self)
        self:After(5, function(module) module:Scan(); module:Tick() end)
    end,

    ApplyLayout = function(self)
        if NemUI:IsInCombat() then Layout.pending = true; return end
        if Layout:IsSuspended() then
            self:Release(self.entries)
            self.entries = {}
            self.toggle:Hide(); self.drawer:Hide()
            return
        end
        local scale = UIParent:GetEffectiveScale() / Minimap:GetEffectiveScale()
        self.toggle:SetScale(scale)
        self.drawer:SetScale(scale)
        self.toggle:ClearAllPoints()
        self.toggle:SetPoint("TOPLEFT", Minimap, "BOTTOMLEFT", 0, -90)
        self.drawer:ClearAllPoints()
        self.drawer:SetPoint("TOPLEFT", self.toggle, "BOTTOMLEFT", 0, -6)
        self.toggle:Show()
        self:Scan()
    end,

    OnInitialize = function(self)
        self.entries = {}
        self.drawer = self:TrackFrame(CreateFrame("Frame", nil, Minimap, "BackdropTemplate"))
        self.drawer:SetFrameStrata("DIALOG")
        self.drawer:SetClampedToScreen(true)
        self.drawer:SetClipsChildren(true)
        self.drawer:SetBackdrop({bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = 1})
        self.drawer:SetBackdropColor(0.04, 0.05, 0.08, 0.98)
        self.toggle = self:TrackFrame(CreateFrame("Button", nil, Minimap, "BackdropTemplate"))
        self.toggle:SetFrameStrata("MEDIUM")
        self.toggle:SetSize(130, 22)
        self.toggle:SetBackdrop({bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = 1})
        self.toggle:SetBackdropColor(0.06, 0.07, 0.11, 0.95)
        self.label = self.toggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        self.label:SetPoint("CENTER")
        self.toggle:SetScript("OnClick", function()
            self:Scan()
            self.drawer:SetShown(not self.drawer:IsShown())
        end)
    end,

    OnEnable = function(self)
        Layout:Activate("buttonDrawer")
        local theme = NemUI.themes[NemUI.profile.general.accent] or NemUI.themes.violet
        self.drawer:SetBackdropBorderColor(theme.r, theme.g, theme.b)
        self.toggle:SetBackdropBorderColor(theme.r, theme.g, theme.b)
        self.drawer:Hide()
        self:ApplyLayout()
        self:Tick()
        self:RegisterEvent("ADDON_LOADED", "Scan")
        self:RegisterEvent("PLAYER_REGEN_ENABLED", function(module) if module.needsScan then module:Scan() end end)
    end,

    OnDisable = function(self)
        local entries = self.entries or {}
        self.entries, self.needsScan = {}, false
        Layout:DeferRestore("buttonDrawer", function() self:Release(entries) end)
        Layout:Deactivate("buttonDrawer")
    end,
})
