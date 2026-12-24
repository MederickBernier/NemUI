local _, NemUI = ...
local Options = NemUI.Options
Options.layoutChecks, Options.layoutSteppers = {}, {}
Options.selectedPanel = "bottom"

local function config(id) return NemUI.profile.modules[id].options end

function Options:LayoutCheck(parent, label, x, y, getter, setter)
    local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    box:SetPoint("TOPLEFT", x, y)
    box:SetSize(28, 28)
    self:Text(box, label, 32, -7, 290)
    box:SetScript("OnClick", function(frame)
        self:Run(function() return setter(frame:GetChecked() == true) end)
        self:Refresh()
    end)
    self.layoutChecks[#self.layoutChecks + 1] = {frame = box, getter = getter}
    self.editControls[#self.editControls + 1] = box
    return box
end

function Options:LayoutStepper(parent, id, title, x, y, getter, setter, low, high, step, format)
    self:Text(parent, title, x, y - 8, 135)
    local value = self:Text(parent, "", x + 180, y - 8, 80)
    local minus = self:Button(parent, "-", x + 140, y, 32, function()
        return setter(math.max(low, math.floor((getter() - step) * 100 + 0.5) / 100))
    end, true)
    local plus = self:Button(parent, "+", x + 270, y, 32, function()
        return setter(math.min(high, math.floor((getter() + step) * 100 + 0.5) / 100))
    end, true)
    self.layoutSteppers[id] = {label = value, getter = getter, format = format or "%.0f", minus = minus, plus = plus}
end

function Options:ModuleSwitch(parent, id, label, x, y)
    return self:LayoutCheck(parent, label, x, y,
        function() return NemUI.profile.modules[id].enabled end,
        function(enabled) return NemUI.Profiles:SetModuleEnabled(id, enabled) end)
end

function Options:OptionSwitch(parent, id, key, label, x, y)
    return self:LayoutCheck(parent, label, x, y,
        function() return config(id)[key] end,
        function(value) return NemUI.Profiles:SetModuleOption(id, key, value) end)
end

function Options:WritePanel(patch)
    return NemUI.Profiles:SetModuleOptions("viewport", {[self.selectedPanel] = patch})
end

function Options:BuildViewport(page)
    self:Text(page, "Viewport panels", 0, 0, 680, "GameFontNormalLarge")
    self:Text(page, "Reserve space along the screen edges. Configure each panel separately; enable game-view resizing only if you want the world to fit inside them.", 0, -30, 680)
    self.viewportEnabled = self:ModuleSwitch(page, "viewport", "Enable panels", 0, -66)
    self:OptionSwitch(page, "viewport", "locked", "Lock resize handles", 350, -66)
    self.panelButtons = {}
    for i, side in ipairs(NemUI.Layout.sides) do
        local key = side
        self.panelButtons[side] = self:Button(page, side:sub(1,1):upper() .. side:sub(2), (i - 1) * 172, -114, 158, function()
            self.selectedPanel = key
            self.panelColor:ClearFocus(); self.panelTexture:ClearFocus()
            self:Refresh()
        end)
    end
    local function selected() return config("viewport")[self.selectedPanel] end
    self:LayoutStepper(page, "panelSize", "Thickness", 0, -174,
        function() return selected().size end, function(value) return self:WritePanel({size = value}) end, 0, 30, 1, "%.1f%%")
    self:LayoutStepper(page, "panelOpacity", "Opacity", 350, -174,
        function() return selected().opacity * 100 end, function(value) return self:WritePanel({opacity = value / 100}) end, 0, 100, 5, "%.0f%%")
    self:LayoutCheck(page, "Show this panel", 0, -226, function() return selected().visible end,
        function(value) return self:WritePanel({visible = value}) end)
    self:Text(page, "Color", 350, -234, 70)
    self.panelColor = self:EditBox(page, 418, -226, 100, 7)
    self:Button(page, "Apply color", 535, -226, 116, function()
        local hex = self.panelColor:GetText():match("^%s*(.-)%s*$"):gsub("^#", "")
        if #hex ~= 6 or not hex:match("^%x+$") then return false, "Use a six-digit color, for example 101522." end
        return self:WritePanel({r = tonumber(hex:sub(1,2),16) / 255, g = tonumber(hex:sub(3,4),16) / 255, b = tonumber(hex:sub(5,6),16) / 255})
    end, true)
    self:Text(page, "Texture path (optional)", 0, -278, 670)
    self.panelTexture = self:EditBox(page, 6, -305, 510, 240)
    self:Button(page, "Apply texture", 535, -305, 116, function()
        return self:WritePanel({texture = self.panelTexture:GetText():match("^%s*(.-)%s*$")})
    end, true)
    self:Text(page, "Use a local texture path, or leave blank for a plain panel. Unavailable textures fall back to a plain fill.", 0, -350, 680, "GameFontHighlightSmall")
    self:OptionSwitch(page, "viewport", "resizeWorld", "Resize game view to fit panels", 0, -388)
    self.viewportStatus = self:Text(page, "", 0, -442, 680, "GameFontHighlightSmall")
end

function Options:BuildMinimap(page)
    self:Text(page, "Minimap", 0, 0, 680, "GameFontNormalLarge")
    self:Text(page, "Position and style the native map. Blizzard's calendar, tracking, mail and queue controls remain available.", 0, -30, 680)
    self.minimapEnabled = self:ModuleSwitch(page, "minimap", "Enable minimap layout", 0, -66)
    self:OptionSwitch(page, "minimap", "locked", "Lock position", 350, -66)
    self:Text(page, "Shape", 0, -124, 130)
    self.shapeButtons = {}
    for i, shape in ipairs({"ROUND", "SQUARE"}) do
        local key = shape
        self.shapeButtons[shape] = self:Button(page, shape == "ROUND" and "Round" or "Square", 140 + (i - 1) * 145, -114, 132, function()
            return NemUI.Profiles:SetModuleOption("minimap", "shape", key)
        end, true)
    end
    self:LayoutStepper(page, "mapSize", "Map size", 0, -164, function() return config("minimap").size end,
        function(value) return NemUI.Profiles:SetModuleOption("minimap", "size", value) end, 100, 400, 10, "%.0f px")
    self:LayoutStepper(page, "mapBorder", "Square border", 350, -164, function() return config("minimap").border end,
        function(value) return NemUI.Profiles:SetModuleOption("minimap", "border", value) end, 0, 8, 1, "%.0f px")
    self:LayoutStepper(page, "mapX", "Position X", 0, -210, function() return config("minimap").x * 100 end,
        function(value) return NemUI.Profiles:SetModuleOption("minimap", "x", value / 100) end, 0, 100, 5, "%.0f%%")
    self:LayoutStepper(page, "mapY", "Position Y", 350, -210, function() return config("minimap").y * 100 end,
        function(value) return NemUI.Profiles:SetModuleOption("minimap", "y", value / 100) end, 0, 100, 5, "%.0f%%")
    self:OptionSwitch(page, "minimap", "respectPanels", "Keep clear of viewport panels", 0, -256)
    self:OptionSwitch(page, "minimap", "serverTime", "Use server time", 350, -256)
    self:OptionSwitch(page, "minimap", "showZone", "Zone name", 0, -290)
    self:OptionSwitch(page, "minimap", "showCoords", "Coordinates", 350, -290)
    self:OptionSwitch(page, "minimap", "showClock", "Clock", 0, -324)
    self:OptionSwitch(page, "minimap", "showPerformance", "FPS and latency", 350, -324)
    self:OptionSwitch(page, "minimap", "showInstance", "Instance / keystone information", 0, -358)
    self:OptionSwitch(page, "minimap", "wheelZoom", "Mouse-wheel zoom", 350, -358)
    self:ModuleSwitch(page, "buttonDrawer", "Collect addon buttons", 0, -398)
    self:LayoutStepper(page, "autoZoom", "Zoom reset delay", 350, -398,
        function() return config("minimap").autoZoom end,
        function(value) return NemUI.Profiles:SetModuleOption("minimap", "autoZoom", value) end, 0, 60, 5, "%.0f sec")
    self.minimapStatus = self:Text(page, "", 0, -450, 680, "GameFontHighlightSmall")
end

function Options:RefreshLayoutOptions()
    for _, control in ipairs(self.layoutChecks) do control.frame:SetChecked(control.getter()) end
    for _, control in pairs(self.layoutSteppers) do control.label:SetText(string.format(control.format, control.getter())) end
    if not self.panelButtons then return end
    local theme = self:GetTheme()
    local function highlight(button, selected)
        button.selected = selected
        if selected then
            button:SetBackdropBorderColor(theme.r, theme.g, theme.b, 1)
            button:SetBackdropColor(theme.r * 0.22, theme.g * 0.22, theme.b * 0.22, 1)
        else
            button:SetBackdropBorderColor(0.23, 0.25, 0.33, 1)
            button:SetBackdropColor(0.10, 0.12, 0.17, 1)
        end
    end
    for side, button in pairs(self.panelButtons) do
        highlight(button, side == self.selectedPanel)
    end
    for shape, button in pairs(self.shapeButtons) do
        highlight(button, shape == config("minimap").shape)
    end
    local panel = config("viewport")[self.selectedPanel]
    if not self.panelColor:HasFocus() then
        self.panelColor:SetText(string.format("%02X%02X%02X", math.floor(panel.r * 255 + 0.5), math.floor(panel.g * 255 + 0.5), math.floor(panel.b * 255 + 0.5)))
    end
    if not self.panelTexture:HasFocus() then self.panelTexture:SetText(panel.texture) end
    local function status(id)
        local module = NemUI.Modules.registry[id]
        if module.status == "blocked" then return "Blocked: " .. tostring(module.blockedBy) end
        if module.status == "error" then return "Module error. Check the Lua error display." end
        if not module.enabled then return "Off. Configure settings first, then enable above when ready." end
        if NemUI.Layout:IsSuspended() then return "Paused while the UI is hidden, during a cutscene, or in Blizzard Edit Mode." end
        if NemUI.Layout.pending then return "Layout update waiting for combat to end." end
        return "Active. All changes use your current profile scope."
    end
    self.viewportStatus:SetText(status("viewport"))
    self.minimapStatus:SetText(status("minimap") .. "  A zoom reset delay of 0 disables automatic reset.")
end
