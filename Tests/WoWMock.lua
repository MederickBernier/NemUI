-- Small behavioral mock: these tests do not claim to emulate rendering or taint.
Test = {frames = {}, timers = {}, messages = {}, errors = {}, combat = false,
    name = "Neiwa", realm = "Zul'jin", specID = 71, specName = "Arms", loadedAddons = {}}
SlashCmdList = {}
UISpecialFrames = {}
ChatFontNormal = {}

function print(message) Test.messages[#Test.messages + 1] = tostring(message) end
function geterrorhandler() return function(message) Test.errors[#Test.errors + 1] = message end end
function InCombatLockdown() return Test.combat end
function IsLoggedIn() return false end
function UnitFullName() return Test.name, Test.realm end
function GetNormalizedRealmName() return Test.realm end
C_SpecializationInfo = {
    GetSpecialization = function() if Test.specID then return 1 end end,
    GetSpecializationInfo = function() return Test.specID, Test.specName end,
}
C_Timer = {NewTimer = function(delay, callback)
    local timer = {delay = delay, due=(Test.now or 0)+delay, callback = callback, Cancel = function(self) self.cancelled = true end}
    Test.timers[#Test.timers + 1] = timer
    return timer
end}

local Frame = {}
function Frame:SetScript(script, callback) self.scripts[script] = callback end
function Frame:HookScript(script, callback)
    local original = self.scripts[script]
    self.scripts[script] = function(...)
        if original then original(...) end
        callback(...)
    end
end
function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:UnregisterEvent(event) self.events[event] = nil end
function Frame:UnregisterAllEvents() self.events = {} end
function Frame:Hide()
    local wasShown = self.shown
    self.shown = false
    if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Frame:Show()
    local wasShown = self.shown
    self.shown = true
    if not wasShown and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Frame:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Frame:SetEnabled(enabled) self.enabled = enabled == true end
function Frame:Enable() self.enabled = true end
function Frame:Disable() self.enabled = false end
function Frame:IsEnabled() return self.enabled ~= false end
function Frame:SetAlpha(alpha) self.alpha = alpha end
function Frame:SetSize(width, height) self.width, self.height = width, height end
function Frame:SetWidth(width) self.width = width end
function Frame:SetHeight(height) self.height = height end
function Frame:GetWidth() return self.width or 100 end
function Frame:GetHeight() return self.height or 100 end
function Frame:SetPoint(point, relative, relativePoint, x, y)
    if type(relative) == "number" then x, y, relative, relativePoint = relative, relativePoint, self.parent, point end
    if relative == nil then relative = self.parent end
    relativePoint, x, y = relativePoint or point, x or 0, y or 0
    self.points = self.points or {}
    for i = #self.points, 1, -1 do if self.points[i][1] == point then table.remove(self.points, i) end end
    self.point = {point, relative, relativePoint, x, y}
    self.points[#self.points + 1] = self.point
end
function Frame:GetPoint(index) return unpack((self.points or {})[index or 1] or {}, 1, 5) end
function Frame:GetNumPoints() return #(self.points or {}) end
function Frame:ClearAllPoints() self.point, self.points = nil, {} end
function Frame:SetFrameStrata(strata) self.strata = strata end
function Frame:SetFrameLevel(level) self.level = level end
function Frame:GetFrameLevel() return self.level or 1 end
function Frame:SetBackdrop(backdrop) self.backdrop = backdrop end
function Frame:SetBackdropColor(...) self.backdropColor = {...} end
function Frame:SetBackdropBorderColor(...) self.borderColor = {...} end
function Frame:SetTextColor(...) self.textColor = {...} end
function Frame:SetClampedToScreen(value) self.clamped = value end
function Frame:SetMovable(value) self.movable = value end
function Frame:EnableMouse(value) self.mouseEnabled = value end
function Frame:RegisterForDrag(...) self.dragButtons = {...} end
function Frame:RegisterForClicks(...) self.clickButtons = {...} end
function Frame:StartMoving() self.moving = true end
function Frame:StopMovingOrSizing() self.moving = false end
function Frame:SetScale(value) self.scale = value end
function Frame:GetScale() return self.scale or 1 end
function Frame:GetEffectiveScale() return (self.scale or 1) * (self.parent and self.parent:GetEffectiveScale() or 1) end
function Frame:GetParent() return self.parent end
function Frame:SetParent(parent) self.parent = parent end
function Frame:GetName() return self.name end
function Frame:IsProtected() return self.protected == true end
function Frame:IsForbidden() return self.forbidden == true end
function Frame:IsObjectType(kind) return self.kind == kind end
function Frame:GetChildren()
    local children = {}
    for _, frame in ipairs(Test.frames) do if frame.parent == self then children[#children + 1] = frame end end
    return unpack(children)
end
function Frame:SetClipsChildren(value) self.clipsChildren = value end
function Frame:GetAlpha() return self.alpha or 1 end
function Frame:GetScript(script) return self.scripts[script] end
function Frame:GetLeft() return self.left or 0 end
function Frame:GetBottom() return self.bottom or 0 end
function Frame:SetAllPoints(frame)
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    self:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
end
function Frame:GetCenter() return 100, 100 end
function Frame:SetJustifyH(value) self.justifyH = value end
function Frame:SetJustifyV(value) self.justifyV = value end
function Frame:SetWordWrap(value) self.wordWrap = value end
function Frame:SetText(value)
    self.text = value or ""
    if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end
end
function Frame:GetText() return self.text or "" end
function Frame:GetNumLines()
    local _, newlines = self:GetText():gsub("\n", "")
    return newlines + 1
end
function Frame:SetAutoFocus(value) self.autoFocus = value end
function Frame:SetMaxBytes(value) self.maxBytes = value end
function Frame:SetMultiLine(value) self.multiLine = value end
function Frame:SetFontObject(value) assert(value, "Font object is required"); self.fontObject = value end
function Frame:GetFont() return "Fonts/FRIZQT__.TTF", 12, "" end
function Frame:SetFont(path,height,flags) self.fontPath,self.fontHeight,self.fontFlags=path,height,flags end
function Frame:GetStringHeight()
    local value=self:GetText()
    local _,lines=value:gsub("\n","")
    local wrap=math.ceil(#value/math.max(1,(self.width or 300)/7))
    return math.max(lines+1,wrap)*(self.fontHeight or 12)
end
function Frame:SetTextInsets(...) self.insets = {...} end
function Frame:SetFocus() self.focus = true end
function Frame:ClearFocus() self.focus = false end
function Frame:HasFocus() return self.focus == true end
function Frame:HighlightText() self.highlighted = true end
function Frame:SetScrollChild(child) self.scrollChild = child end
function Frame:SetVerticalScroll(value) self.verticalScroll=value end
function Frame:GetVerticalScroll() return self.verticalScroll or 0 end
function Frame:SetChecked(value) self.checked = value end
function Frame:GetChecked() return self.checked == true end
function Frame:CreateFontString(name, layer, template)
    return setmetatable({name = name, layer = layer, template = template, scripts = {}, shown = true}, {__index = Frame})
end
function Frame:CreateTexture(name, layer)
    return setmetatable({name = name, layer = layer, scripts = {}, shown = true}, {__index = Frame})
end
function Frame:SetTexture(asset)
    self.texture = asset
    return asset ~= "missing-texture"
end
function Frame:SetVertexColor(...) self.vertexColor = {...} end
function Frame:SetColorTexture(...) self.colorTexture={...} end
function Frame:SetMaskTexture(asset) self.mask = asset end
function Frame:EnableMouseWheel(value) self.mouseWheel = value end
function Frame:IsMouseWheelEnabled() return self.mouseWheel == true end
function Frame:GetZoom() return self.zoom or 0 end
function Frame:SetZoom(value) self.zoom = value end
function Frame:GetZoomLevels() return 6 end
function Frame:Click(button)
    if not self:IsEnabled() then return end
    if self.kind == "CheckButton" then self.checked = not self.checked end
    if self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton") end
end
function Frame:Fire(event, ...)
    if self.events[event] and self.scripts.OnEvent then self.scripts.OnEvent(self, event, ...) end
end
function CreateFrame(kind, name, parent, template)
    local frame = setmetatable({kind = kind, name = name, parent = parent, template = template,
        scripts = {}, events = {}, shown = true}, {__index = Frame})
    Test.frames[#Test.frames + 1] = frame
    if name then _G[name] = frame end
    return frame
end
UIParent = CreateFrame("Frame", "UIParent")
UIParent:SetSize(1920, 1080)
MinimapCluster = CreateFrame("Frame", "MinimapCluster", UIParent)
MinimapCluster:SetSize(256, 256)
MinimapCluster:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, 0)
MinimapCluster.MinimapContainer = CreateFrame("Frame", nil, MinimapCluster)
Minimap = CreateFrame("Frame", "Minimap", MinimapCluster.MinimapContainer)
Minimap:SetSize(160, 160)
Minimap:SetMaskTexture("Textures/MinimapMask")
Minimap:EnableMouseWheel(true)
MinimapCompassTexture = Minimap:CreateTexture("MinimapCompassTexture", "OVERLAY")
MinimapCompassTextureUnderlay = Minimap:CreateTexture("MinimapCompassTextureUnderlay", "OVERLAY")
MinimapCluster.ZoneTextButton = CreateFrame("Button", nil, MinimapCluster)
function hooksecurefunc(object, method, callback)
    local original = object[method]
    object[method] = function(self, ...)
        local result = original(self, ...)
        callback(self, ...)
        return result
    end
end
WorldFrame = CreateFrame("Frame", "WorldFrame")
WorldFrame:SetSize(1920, 1080)
WorldFrame:SetPoint("TOPLEFT", nil, "TOPLEFT", 0, 0)
WorldFrame:SetPoint("BOTTOMRIGHT", nil, "BOTTOMRIGHT", 0, 0)
EditModeManagerFrame = {IsEditModeActive = function() return Test.editMode == true end}
EventRegistry = {callbacks = {}}
function EventRegistry:RegisterCallback(event, callback, owner)
    self.callbacks[event] = self.callbacks[event] or {}
    self.callbacks[event][owner] = callback
end
function EventRegistry:UnregisterCallback(event, owner)
    if self.callbacks[event] then self.callbacks[event][owner] = nil end
end
function EventRegistry:TriggerEvent(event, ...)
    for owner, callback in pairs(self.callbacks[event] or {}) do callback(owner, ...) end
end
C_AddOns = {IsAddOnLoaded = function(name) return Test.loadedAddons[name] == true end}
C_Map = {
    GetBestMapForUnit = function() if not Test.noMap then return 100 end end,
    GetPlayerMapPosition = function() if not Test.noPosition then return {GetXY = function() return 0.42, 0.63 end} end end,
}
function date() return "12:34" end
function GetGameTime() return 14, 45 end
function GetFramerate() return 120 end
function GetNetStats() return 0, 0, 10, 30 end
function GetInstanceInfo() return "Example dungeon", Test.instanceType or "none", 8, "Mythic" end
C_ChallengeMode = {GetActiveKeystoneInfo = function() return Test.keyLevel or 0 end}
GameTooltip = {
    SetOwner = function(self, owner) self.owner = owner end,
    IsOwned = function(self, owner) return self.owner == owner end,
    AddLine = function() end,
    Show = function(self) self.shown = true end,
    Hide = function(self) self.shown, self.owner = false, nil end,
}
function GetCursorPosition() return 200, 200 end
Settings = {
    RegisterCanvasLayoutCategory = function(panel, name)
        Test.settingsPanel = panel
        return {GetID = function() return 101 end, name = name}
    end,
    RegisterAddOnCategory = function(category) Test.category = category end,
}
function Test:Fire(event, ...)
    -- Snapshot: an event handler can create frames without receiving this event twice.
    local frames = {}
    for i, frame in ipairs(self.frames) do frames[i] = frame end
    for _, frame in ipairs(frames) do frame:Fire(event, ...) end
end
function Test:Login()
    self:Fire("ADDON_LOADED", "NemUI")
    self:Fire("PLAYER_LOGIN")
end
