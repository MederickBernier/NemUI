local _, NemUI = ...

local function offset(angle)
    local radius = math.max(Minimap:GetWidth(), Minimap:GetHeight()) / 2 + 7
    local radians = math.rad(angle)
    local x, y = math.cos(radians), math.sin(radians)
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape == "SQUARE" then
        local stretch = math.max(math.abs(x), math.abs(y))
        x, y = x / stretch, y / stretch
    end
    return x * radius, y * radius
end

NemUI.Modules:Register("launcher", {
    title = "Minimap launcher",
    description = "Open NemUI from the minimap. Drag to reposition; right-click for status.",
    defaultEnabled = true,
    defaults = {angle = 225},

    ValidateOptions = function(self, options)
        local angle = options.angle
        if type(angle) ~= "number" or angle ~= angle or angle < -360 or angle > 360 then
            return false, "Launcher angle must be between -360 and 360 degrees."
        end
        return true
    end,

    Position = function(self)
        local angle = self:GetOptions().angle
        self.button:ClearAllPoints()
        self.button:SetPoint("CENTER", Minimap, "CENTER", offset(angle))
    end,

    OnInitialize = function(self)
        local button = self:TrackFrame(CreateFrame("Button", nil, Minimap, "BackdropTemplate"))
        self.button = button
        button:SetSize(30, 30)
        button:SetFrameStrata("MEDIUM")
        button:SetBackdrop({bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = 1})
        button:SetBackdropColor(0.06, 0.07, 0.11, 0.95)
        local text = button:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        text:SetPoint("CENTER")
        text:SetText("N")
        self.label = text
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        button:RegisterForDrag("LeftButton")
        button:SetScript("OnClick", function(_, mouseButton)
            if mouseButton == "RightButton" then SlashCmdList.NEMUI("status")
            elseif IsShiftKeyDown and IsShiftKeyDown() then SlashCmdList.NEMUI("messages") else NemUI.Options:Toggle() end
        end)
        button:SetScript("OnEnter", function(frame)
            GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
            GameTooltip:AddLine("NemUI")
            GameTooltip:AddLine("Left-click: settings", 1, 1, 1)
            GameTooltip:AddLine("Right-click: status", 1, 1, 1)
            GameTooltip:AddLine("Shift-left: whisper messenger", 1, 1, 1)
            GameTooltip:AddLine("Drag: move around the minimap", 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        button:SetScript("OnDragStart", function(frame)
            if NemUI:IsInCombat() then return end
            GameTooltip:Hide()
            frame:SetScript("OnUpdate", function()
                if NemUI:IsInCombat() then frame:SetScript("OnUpdate", nil); self:Position(); return end
                local x, y = GetCursorPosition()
                local cx, cy = Minimap:GetCenter()
                local scale = Minimap:GetEffectiveScale()
                local atan2 = math.atan2 or function(dy, dx) return math.atan(dy, dx) end
                self.dragAngle = math.deg(atan2(y / scale - cy, x / scale - cx))
                frame:ClearAllPoints()
                frame:SetPoint("CENTER", Minimap, "CENTER", offset(self.dragAngle))
            end)
        end)
        button:SetScript("OnDragStop", function(frame)
            frame:SetScript("OnUpdate", nil)
            if self.dragAngle then
                local angle = self.dragAngle
                self.dragAngle = nil
                local ok = NemUI.Profiles:SetModuleOption("launcher", "angle", angle)
                if not ok then self:Position() end
            end
        end)
    end,

    OnEnable = function(self)
        local theme = NemUI.themes[NemUI.profile.general.accent] or NemUI.themes.violet
        self.label:SetTextColor(theme.r, theme.g, theme.b)
        self.button:SetBackdropBorderColor(theme.r, theme.g, theme.b, 0.9)
        self:Position()
        self.button:Show()
    end,

    OnDisable = function(self)
        self.dragAngle = nil
        if GameTooltip:IsOwned(self.button) then GameTooltip:Hide() end
    end,
})
