local _, NemUI = ...
local Layout = NemUI.Layout

local function makeText(parent, y)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOP", 0, y)
    label:SetJustifyH("CENTER")
    return label
end

NemUI.Modules:Register("minimap", {
    title = "Minimap and information",
    description = "Move and size the native minimap; choose shape, widgets and zoom while preserving native controls.",
    defaultEnabled = false,
    defaults = {size = 190, x = 1, y = 1, shape = "ROUND", border = 2, locked = true, respectPanels = true,
        showZone = true, showCoords = true, showClock = true, serverTime = false, showPerformance = true,
        showInstance = true, wheelZoom = true, autoZoom = 15},

    ValidateOptions = function(self, options)
        local ranges = {size = {100, 400}, x = {0, 1}, y = {0, 1}, border = {0, 8}, autoZoom = {0, 60}}
        for key, limits in pairs(ranges) do
            if not NemUI:IsPlainNumber(options[key]) or options[key] < limits[1] or options[key] > limits[2] then
                return false, "Invalid minimap " .. key .. "."
            end
        end
        if options.shape ~= "ROUND" and options.shape ~= "SQUARE" then return false, "Choose a round or square minimap." end
        for _, key in ipairs({"locked", "respectPanels", "showZone", "showCoords", "showClock", "serverTime", "showPerformance", "showInstance", "wheelZoom"}) do
            if type(options[key]) ~= "boolean" then return false, "Invalid minimap switch: " .. key end
        end
        return true
    end,

    CanEnable = function(self)
        if not Minimap or not MinimapCluster then return false, "native minimap is unavailable" end
        local conflict = Layout:Conflict("minimap")
        if conflict then return false, conflict end
        if GetMinimapShape and GetMinimapShape ~= self.shapeProvider and not Layout.externalMask then
            return false, "an untracked custom minimap shape is active; disable its manager and reload"
        end
        return true
    end,

    CaptureNative = function(self)
        local snapshot = {cluster = Layout:Capture(MinimapCluster), shapeProvider = GetMinimapShape,
            mask = Layout.externalMask or "Textures/MinimapMask", maskRevision = Layout.maskRevision or 0,
            wheel = Minimap:GetScript("OnMouseWheel"), mouseWheel = Minimap:IsMouseWheelEnabled(), zoom = Minimap:GetZoom(), regions = {}}
        for _, name in ipairs({"MinimapCompassTexture", "MinimapCompassTextureUnderlay"}) do
            local region = _G[name]
            if region then snapshot.regions[#snapshot.regions + 1] = {frame = region, alpha = region:GetAlpha()} end
        end
        local zone = MinimapCluster.ZoneTextButton
        if zone then snapshot.regions[#snapshot.regions + 1] = {frame = zone, alpha = zone:GetAlpha()} end
        self.snapshot = snapshot
    end,

    RestoreNative = function(self, snapshot)
        snapshot = snapshot or self.snapshot
        if not snapshot then return end
        Layout:Restore(MinimapCluster, snapshot.cluster)
        local changedMask = (Layout.maskRevision or 0) ~= snapshot.maskRevision
        Layout:SetMask(changedMask and Layout.externalMask or snapshot.mask)
        if GetMinimapShape == self.shapeProvider then GetMinimapShape = snapshot.shapeProvider end
        if Minimap:GetScript("OnMouseWheel") == self.appliedWheel then
            Minimap:SetScript("OnMouseWheel", snapshot.wheel)
            Minimap:EnableMouseWheel(snapshot.mouseWheel)
        end
        Minimap:SetZoom(snapshot.zoom)
        for _, state in ipairs(snapshot.regions) do state.frame:SetAlpha(state.alpha) end
        if self.snapshot == snapshot then self.snapshot = nil end
        local launcher = NemUI.Modules.registry.launcher
        if launcher and launcher.enabled then launcher:Position() end
    end,

    RefreshWidgets = function(self)
        local options = self:GetOptions()
        local first = {}
        if options.showCoords then
            local x, y
            if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
                local mapID = C_Map.GetBestMapForUnit("player")
                local position = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
                if position then x, y = position:GetXY() end
            end
            first[#first + 1] = NemUI:IsPlainNumber(x) and NemUI:IsPlainNumber(y)
                and string.format("%.1f, %.1f", x * 100, y * 100) or "Coords --"
        end
        if options.showClock then
            if options.serverTime then
                local hour, minute = GetGameTime()
                first[#first + 1] = string.format("ST %02d:%02d", hour, minute)
            else
                first[#first + 1] = date("%H:%M")
            end
        end
        self.line1:SetText(table.concat(first, "  /  "))
        local performance = ""
        if options.showPerformance then
            local fps = GetFramerate()
            local _, _, _, ping = GetNetStats()
            if NemUI:IsPlainNumber(fps) and NemUI:IsPlainNumber(ping) then
                performance = string.format("%d FPS  /  %d ms", math.floor(fps + 0.5), math.floor(ping + 0.5))
            end
        end
        self.line2:SetText(performance)
        local instance = ""
        if options.showInstance then
            local _, kind, _, difficulty = GetInstanceInfo()
            if kind and kind ~= "none" and type(difficulty) == "string" and not (issecretvalue and issecretvalue(difficulty)) then
                instance = difficulty
                local level = C_ChallengeMode and C_ChallengeMode.GetActiveKeystoneInfo and C_ChallengeMode.GetActiveKeystoneInfo()
                if NemUI:IsPlainNumber(level) and level > 0 then instance = instance .. "  M+" .. level end
            end
        end
        self.line3:SetText(instance)
    end,

    Tick = function(self)
        self:After(1, function(module)
            if not Layout:IsSuspended() then module:RefreshWidgets() end
            module:Tick()
        end)
    end,

    ApplyLayout = function(self)
        if NemUI:IsInCombat() then Layout.pending = true; return end
        if Layout:IsSuspended() then
            self:RestoreNative()
            self.holder:Hide()
            self.footer:Hide()
            self.borderFrame:Hide()
            self.dragHandle:Hide()
            return
        end
        if not self.snapshot then self:CaptureNative() end
        local options = self:GetOptions()
        local descendantScale = Minimap:GetEffectiveScale() / MinimapCluster:GetEffectiveScale()
        local scale = options.size / (Minimap:GetWidth() * descendantScale)
        MinimapCluster:SetScale(scale)
        self.holder:SetSize(MinimapCluster:GetWidth() * scale, MinimapCluster:GetHeight() * scale + 90)
        Layout:Place(self.holder, options.x, options.y, options.respectPanels)
        MinimapCluster:ClearAllPoints()
        MinimapCluster:SetPoint("TOPLEFT", self.holder, "TOPLEFT", 0, -24)
        Layout:SetMask(options.shape == "SQUARE" and "Interface/Buttons/WHITE8X8" or "Textures/MinimapMask")
        GetMinimapShape = self.shapeProvider
        for _, state in ipairs(self.snapshot.regions) do
            local isZone = state.frame == MinimapCluster.ZoneTextButton
            state.frame:SetAlpha(isZone and (options.showZone and state.alpha or 0)
                or (options.shape == "ROUND" and state.alpha or 0))
        end
        local theme = NemUI.themes[NemUI.profile.general.accent] or NemUI.themes.violet
        local border = options.border
        self.borderFrame:SetBackdrop({edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = math.max(1, border)})
        self.borderFrame:ClearAllPoints()
        self.borderFrame:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -border, border)
        self.borderFrame:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", border, -border)
        self.borderFrame:SetBackdropBorderColor(theme.r, theme.g, theme.b, 0.9)
        self.borderFrame:SetShown(options.shape == "SQUARE" and border > 0)
        self.footer:SetScale(UIParent:GetEffectiveScale() / Minimap:GetEffectiveScale())
        self.footer:SetSize(options.size, 55)
        self.footer:ClearAllPoints()
        self.footer:SetPoint("TOP", Minimap, "BOTTOM", 0, -28)
        self.line1:SetWidth(options.size + 30)
        self.line2:SetWidth(options.size + 30)
        self.line3:SetWidth(options.size + 30)
        self.holder:Show()
        self.footer:Show()
        self.dragHandle:SetShown(not options.locked)
        self.appliedWheel = options.wheelZoom and self.wheelHandler or nil
        Minimap:EnableMouseWheel(options.wheelZoom)
        Minimap:SetScript("OnMouseWheel", self.appliedWheel)
        local launcher = NemUI.Modules.registry.launcher
        if launcher and launcher.enabled then launcher:Position() end
        self:RefreshWidgets()
    end,

    OnInitialize = function(self)
        self.holder = self:TrackFrame(CreateFrame("Frame", nil, UIParent))
        self.holder:SetFrameStrata("LOW")
        self.holder:SetClampedToScreen(true)
        self.holder:SetMovable(true)
        -- Own decorations follow native visibility (vehicles, game rules, etc.).
        self.footer = self:TrackFrame(CreateFrame("Frame", nil, Minimap))
        self.line1, self.line2, self.line3 = makeText(self.footer, 0), makeText(self.footer, -17), makeText(self.footer, -34)
        self.borderFrame = self:TrackFrame(CreateFrame("Frame", nil, Minimap, "BackdropTemplate"))
        self.borderFrame:SetFrameLevel(Minimap:GetFrameLevel() + 1)
        local handle = self:TrackFrame(CreateFrame("Button", nil, Minimap, "BackdropTemplate"))
        self.dragHandle = handle
        handle:SetPoint("TOPLEFT", self.holder, "TOPLEFT", 0, 0)
        handle:SetPoint("TOPRIGHT", self.holder, "TOPRIGHT", 0, 0)
        handle:SetHeight(22)
        handle:SetBackdrop({bgFile = "Interface/Buttons/WHITE8X8"})
        handle:SetBackdropColor(0.22, 0.18, 0.36, 0.95)
        local label = handle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("CENTER"); label:SetText("Drag NemUI minimap")
        handle:RegisterForDrag("LeftButton")
        handle:SetScript("OnDragStart", function()
            if not NemUI:IsInCombat() and not self:GetOptions().locked then self.holder:StartMoving() end
        end)
        handle:SetScript("OnDragStop", function()
            self.holder:StopMovingOrSizing()
            if NemUI:IsInCombat() then Layout.pending = true; return end
            local x, y = Layout:ReadPosition(self.holder, self:GetOptions().respectPanels)
            NemUI.Profiles:SetModuleOptions("minimap", {x = x, y = y})
        end)
        self.shapeProvider = function() return self:GetOptions().shape end
        self.wheelHandler = function(_, direction)
            local level = math.max(0, math.min(Minimap:GetZoomLevels() - 1, Minimap:GetZoom() + (direction > 0 and 1 or -1)))
            Minimap:SetZoom(level)
            if self.zoomTimer then self.zoomTimer:Cancel(); self.timers[self.zoomTimer] = nil end
            if self:GetOptions().autoZoom > 0 then
                self.zoomTimer = self:After(self:GetOptions().autoZoom, function(module)
                    if NemUI:IsInCombat() then module.resetZoomPending = true else Minimap:SetZoom(0) end
                end)
            end
        end
    end,

    OnEnable = function(self)
        Layout:Activate("minimap")
        self:ApplyLayout()
        self:Tick()
        self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "RefreshWidgets")
        self:RegisterEvent("PLAYER_REGEN_ENABLED", function(module)
            if module.resetZoomPending then Minimap:SetZoom(0); module.resetZoomPending = nil end
        end)
        self:RegisterEvent("ADDON_LOADED", function()
            if Layout:Conflict("minimap") then NemUI:ApplyProfile("minimap-conflict") end
        end)
    end,

    OnDisable = function(self)
        if self.holder then self.holder:StopMovingOrSizing() end
        if self.dragHandle then self.dragHandle:Hide() end
        self.zoomTimer, self.resetZoomPending = nil, nil
        local snapshot = self.snapshot
        self.snapshot = nil
        if snapshot then Layout:DeferRestore("minimap", function() self:RestoreNative(snapshot) end) end
        Layout:Deactivate("minimap")
    end,
})
