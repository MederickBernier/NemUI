local _, NemUI = ...
local Layout = NemUI.Layout
local function panel(size)
    return {visible = true, size = size, opacity = 1, r = 0.025, g = 0.032, b = 0.05, texture = ""}
end

NemUI.Modules:Register("viewport", {
    title = "Viewport panels",
    description = "Edge panels with independent sizes, colors and textures. Optional game-view resizing.",
    defaultEnabled = false,
    defaults = {top = panel(0), bottom = panel(12), left = panel(0), right = panel(0), resizeWorld = false, locked = true},

    ValidateOptions = function(self, options)
        if type(options.resizeWorld) ~= "boolean" or type(options.locked) ~= "boolean" then return false, "Invalid viewport switches." end
        for _, side in ipairs(Layout.sides) do
            local p = options[side]
            if type(p) ~= "table" or type(p.visible) ~= "boolean" or type(p.texture) ~= "string"
                or #p.texture > 240 or p.texture:find("[%c|]") then return false, "Invalid " .. side .. " panel settings." end
            if not NemUI:IsPlainNumber(p.size) or p.size < 0 or p.size > 30 then return false, "Panel size must be 0-30 percent." end
            for _, key in ipairs({"opacity", "r", "g", "b"}) do
                if not NemUI:IsPlainNumber(p[key]) or p[key] < 0 or p[key] > 1 then return false, "Panel colors and opacity must be 0-1." end
            end
        end
        return true
    end,

    CanEnable = function(self)
        local conflict = Layout:Conflict("viewport")
        return not conflict, conflict
    end,

    RestoreWorld = function(self)
        if not self.worldSnapshot then return end
        if NemUI:IsInCombat() then return end
        Layout:Restore(WorldFrame, self.worldSnapshot)
        self.worldSnapshot = nil
    end,

    ApplyLayout = function(self)
        if NemUI:IsInCombat() then Layout.pending = true; return end
        local options = self:GetOptions()
        if Layout:IsSuspended() then
            for _, frame in pairs(self.panels) do frame:Hide() end
            Layout:SetInsets({top = 0, bottom = 0, left = 0, right = 0})
            self:RestoreWorld()
            return
        end
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        local inset = {}
        for _, side in ipairs(Layout.sides) do
            local setting = options[side]
            local dimension = (side == "left" or side == "right") and width or height
            inset[side] = setting.visible and dimension * setting.size / 100 or 0
        end
        Layout:SetInsets(inset)
        for _, side in ipairs(Layout.sides) do
            local frame, setting = self.panels[side], options[side]
            frame:ClearAllPoints()
            if side == "top" or side == "bottom" then
                frame:SetSize(width, math.max(1, inset[side]))
                frame:SetPoint(side == "top" and "TOPLEFT" or "BOTTOMLEFT", UIParent, side == "top" and "TOPLEFT" or "BOTTOMLEFT", 0, 0)
            else
                frame:SetSize(math.max(1, inset[side]), math.max(1, height - inset.top - inset.bottom))
                frame:SetPoint(side == "left" and "TOPLEFT" or "TOPRIGHT", UIParent, side == "left" and "TOPLEFT" or "TOPRIGHT", 0, -inset.top)
            end
            local asset = setting.texture ~= "" and setting.texture or "Interface/Buttons/WHITE8X8"
            local loaded = frame.fill:SetTexture(asset)
            if loaded == false then frame.fill:SetTexture("Interface/Buttons/WHITE8X8") end
            frame.fill:SetVertexColor(setting.r, setting.g, setting.b, setting.opacity)
            frame:SetShown(inset[side] > 0)
            frame.handle:SetShown(not options.locked and inset[side] > 0)
        end
        if options.resizeWorld and WorldFrame then
            if not self.worldSnapshot then self.worldSnapshot = Layout:Capture(WorldFrame) end
            -- WorldFrame uses its own parent/screen coordinates. Never anchor it
            -- to UIParent: protected nameplate descendants prohibit that family.
            local ratio = UIParent:GetEffectiveScale() / WorldFrame:GetEffectiveScale()
            WorldFrame:ClearAllPoints()
            WorldFrame:SetPoint("TOPLEFT", inset.left * ratio, -inset.top * ratio)
            WorldFrame:SetPoint("BOTTOMRIGHT", -inset.right * ratio, inset.bottom * ratio)
        else
            self:RestoreWorld()
        end
    end,

    OnInitialize = function(self)
        self.panels = {}
        for _, side in ipairs(Layout.sides) do
            local key = side
            local frame = self:TrackFrame(CreateFrame("Frame", nil, UIParent))
            frame:SetFrameStrata("BACKGROUND")
            frame.fill = frame:CreateTexture(nil, "BACKGROUND")
            frame.fill:SetAllPoints(frame)
            local handle = CreateFrame("Button", nil, frame, "BackdropTemplate")
            frame.handle = handle
            handle:SetSize(116, 22)
            local inner = ({top = "BOTTOM", bottom = "TOP", left = "RIGHT", right = "LEFT"})[side]
            handle:SetPoint(inner, frame, inner)
            handle:SetBackdrop({bgFile = "Interface/Buttons/WHITE8X8"})
            handle:SetBackdropColor(0.25, 0.20, 0.42, 0.95)
            handle.label = handle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            handle.label:SetPoint("CENTER")
            handle.label:SetText(side .. " - drag to size")
            handle:RegisterForDrag("LeftButton")
            handle:SetScript("OnDragStart", function(button)
                if NemUI:IsInCombat() then return end
                button:SetScript("OnUpdate", function()
                    if NemUI:IsInCombat() then button:SetScript("OnUpdate", nil); self:ApplyLayout(); return end
                    local x, y = GetCursorPosition()
                    local scale = UIParent:GetEffectiveScale()
                    x, y = x / scale, y / scale
                    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
                    local amount = key == "top" and (height - y) / height * 100
                        or key == "bottom" and y / height * 100
                        or key == "left" and x / width * 100 or (width - x) / width * 100
                    self.dragSize = math.floor(math.max(0, math.min(30, amount)) * 10 + 0.5) / 10
                    button.label:SetText(key .. " " .. self.dragSize .. "%")
                end)
            end)
            handle:SetScript("OnDragStop", function(button)
                button:SetScript("OnUpdate", nil)
                if self.dragSize then
                    local size = self.dragSize
                    self.dragSize = nil
                    NemUI.Profiles:SetModuleOptions("viewport", {[key] = {size = size}})
                end
                button.label:SetText(key .. " - drag to size")
            end)
            self.panels[side] = frame
        end
    end,

    OnEnable = function(self)
        Layout:Activate("viewport")
        self:ApplyLayout()
    end,

    OnDisable = function(self)
        self.dragSize = nil
        for _, frame in pairs(self.panels or {}) do
            frame.handle:SetScript("OnUpdate", nil)
            frame.handle:Hide()
        end
        local snapshot = self.worldSnapshot
        self.worldSnapshot = nil
        Layout:DeferRestore("viewport", function()
            if snapshot then Layout:Restore(WorldFrame, snapshot) end
            Layout:SetInsets({top = 0, bottom = 0, left = 0, right = 0})
        end)
        Layout:Deactivate("viewport")
    end,
})
