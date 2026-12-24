local _, NemUI = ...
local Layout = {members = {}, restores = {}, sides = {"top", "bottom", "left", "right"}}
NemUI.Layout = Layout

-- This anchor has no layout scripts: protected native frames may anchor to it.
Layout.anchor = CreateFrame("Frame", "NemUILayoutContent", UIParent)
Layout.anchor:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
Layout.anchor:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0)
Layout.insets = {left = 0, right = 0, top = 0, bottom = 0}

function Layout:Capture(frame)
    local result = {points = {}, width = frame:GetWidth(), height = frame:GetHeight(), scale = frame:GetScale()}
    for i = 1, frame:GetNumPoints() do result.points[i] = {frame:GetPoint(i)} end
    return result
end

function Layout:Restore(frame, snapshot)
    frame:ClearAllPoints()
    frame:SetScale(snapshot.scale)
    frame:SetSize(snapshot.width, snapshot.height)
    for _, point in ipairs(snapshot.points) do frame:SetPoint(unpack(point, 1, 5)) end
end

function Layout:IsSuspended()
    local editMode = EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive()
    return not UIParent:IsShown() or self.cinematic or self.movie or editMode or false
end

function Layout:SetInsets(insets)
    self.insets = insets
    self.anchor:ClearAllPoints()
    self.anchor:SetPoint("TOPLEFT", UIParent, "TOPLEFT", insets.left, -insets.top)
    self.anchor:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -insets.right, insets.bottom)
end

function Layout:DeferRestore(id, callback)
    self.restores[id] = callback
    self:Listen()
    if not NemUI:IsInCombat() then self:FlushRestores() end
end

function Layout:FlushRestores()
    if NemUI:IsInCombat() then return end
    local pending = self.restores
    self.restores = {}
    for id, callback in pairs(pending) do
        local ok, err = NemUI:SafeCall(callback)
        if not ok then NemUI:ReportError(id .. " restore", err) end
    end
    self:UnlistenIfIdle()
end

function Layout:Activate(id)
    self:FlushRestores()
    self.members[id] = true
    self:Listen()
end

function Layout:Deactivate(id)
    self.members[id] = nil
    self:UnlistenIfIdle()
end

function Layout:UnlistenIfIdle()
    if next(self.members) or next(self.restores) or not self.listening then return end
    self.listening = false
    self.eventFrame:UnregisterAllEvents()
    if EventRegistry and self.editCallbacks then
        EventRegistry:UnregisterCallback("EditMode.Enter", self)
        EventRegistry:UnregisterCallback("EditMode.Exit", self)
        self.editCallbacks = false
    end
end

function Layout:Listen()
    if self.listening then return end
    self.listening = true
    self.cinematic = CinematicFrame and CinematicFrame:IsShown() or false
    self.movie = MovieFrame and MovieFrame:IsShown() or false
    if not self.eventFrame then
        self.eventFrame = CreateFrame("Frame")
        self.eventFrame:SetScript("OnEvent", function(_, event)
            if event == "CINEMATIC_START" then self.cinematic = true end
            if event == "CINEMATIC_STOP" then self.cinematic = false end
            if event == "PLAY_MOVIE" then self.movie = true end
            if event == "STOP_MOVIE" then self.movie = false end
            self:Refresh()
        end)
    end
    for _, event in ipairs({"DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_ENTERING_WORLD",
        "CINEMATIC_START", "CINEMATIC_STOP", "PLAY_MOVIE", "STOP_MOVIE", "PLAYER_REGEN_ENABLED"}) do
        self.eventFrame:RegisterEvent(event)
    end
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("EditMode.Enter", function() self:Refresh() end, self)
        EventRegistry:RegisterCallback("EditMode.Exit", function() self:Refresh() end, self)
        self.editCallbacks = true
    end
end

function Layout:Refresh()
    if NemUI:IsInCombat() then
        self.pending = true
        if NemUI.Options then NemUI.Options:Refresh() end
        return
    end
    self:FlushRestores()
    self.pending = false
    -- Viewport establishes the content rectangle before the minimap is placed.
    for _, id in ipairs({"viewport", "minimap", "buttonDrawer", "tracker", "worldQuests", "messenger", "character", "bags"}) do
        local module = NemUI.Modules.registry[id]
        if module and module.enabled and module.ApplyLayout then
            local ok, err = NemUI:SafeCall(module.ApplyLayout, module)
            if not ok then NemUI.Modules:Fail(module, err) end
        end
    end
    if NemUI.Options then NemUI.Options:Refresh() end
end

function Layout:Conflict(kind)
    if not C_AddOns or not C_AddOns.IsAddOnLoaded then return end
    local candidates = kind == "viewport" and {"SunnArt", "CT_Viewport"}
        or {"HorizonSuite", "SexyMap", "Chinchilla", "ElvUI", "GW2_UI"}
    for _, name in ipairs(candidates) do
        if C_AddOns.IsAddOnLoaded(name) then return name .. " is loaded; release its " .. kind .. " controls and reload" end
    end
    if kind == "minimap" and C_AddOns.IsAddOnLoaded("Leatrix_Plus") and LeaPlusDB
        and (LeaPlusDB.SquareMinimap == "On" or LeaPlusDB.EnhanceMiniMap == "On") then
        return "Leatrix Plus minimap settings are active"
    end
end

function Layout:GetBounds(respectPanels)
    local inset = respectPanels and self.insets or {left = 0, right = 0, top = 0, bottom = 0}
    return inset.left, inset.bottom, UIParent:GetWidth() - inset.left - inset.right,
        UIParent:GetHeight() - inset.top - inset.bottom
end

function Layout:Place(frame, x, y, respectPanels)
    local _, _, width, height = self:GetBounds(respectPanels)
    local anchor = respectPanels and self.anchor or UIParent
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", x * math.max(0, width - frame:GetWidth()),
        y * math.max(0, height - frame:GetHeight()))
end

function Layout:ReadPosition(frame, respectPanels)
    local left, bottom, width, height = self:GetBounds(respectPanels)
    local x = (frame:GetLeft() - left) / math.max(1, width - frame:GetWidth())
    local y = (frame:GetBottom() - bottom) / math.max(1, height - frame:GetHeight())
    return math.max(0, math.min(1, x)), math.max(0, math.min(1, y))
end

function Layout:SetMask(asset)
    self.settingMask = true
    local ok, err = pcall(Minimap.SetMaskTexture, Minimap, asset)
    self.settingMask = false
    if not ok then error(err) end
end

-- The minimap has no documented mask getter. Observe later external mask writes
-- so takeover/cleanup can retain the actual asset rather than guess a custom one.
if hooksecurefunc and Minimap then
    hooksecurefunc(Minimap, "SetMaskTexture", function(_, asset)
        if not Layout.settingMask then
            Layout.externalMask = asset
            Layout.maskRevision = (Layout.maskRevision or 0) + 1
        end
    end)
end

-- Hiding the UI should not leave the game view shrunk behind invisible panels.
-- These guarded hooks stay inert whenever no layout modules are active.
if UIParent.HookScript then
    local function visibilityChanged()
        if next(Layout.members) then Layout:Refresh() end
    end
    UIParent:HookScript("OnHide", visibilityChanged)
    UIParent:HookScript("OnShow", visibilityChanged)
end
