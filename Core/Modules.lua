local _, NemUI = ...
local Modules = {registry = {}, registrationOrder = {}}
NemUI.Modules = Modules
local Methods = {}

function Methods:RegisterEvent(event, callback)
    if not self.enabled then error("Register events from OnEnable, not OnInitialize.") end
    if not self.eventFrame then
        self.eventFrame = CreateFrame("Frame")
        self.eventFrame:SetScript("OnEvent", function(_, eventName, ...)
            if not self.enabled then return end
            local handler = self.events[eventName]
            if type(handler) == "string" then handler = self[handler] end
            if not handler then return end
            local ok, err = NemUI:SafeCall(handler, self, eventName, ...)
            if not ok then Modules:Fail(self, err) end
        end)
    end
    if type(callback) ~= "function" and not (type(callback) == "string" and type(self[callback]) == "function") then error("Invalid event callback.") end
    self.events[event] = callback
    self.eventFrame:RegisterEvent(event)
end

function Methods:After(delay, callback)
    if not self.enabled then error("Create timers from an enabled module.") end
    local timer
    local generation = self.generation
    timer = C_Timer.NewTimer(delay, function()
        self.timers[timer] = nil
        if not self.enabled or self.generation ~= generation then return end
        local ok, err = NemUI:SafeCall(callback, self)
        if not ok then Modules:Fail(self, err) end
    end)
    self.timers[timer] = true
    return timer
end

function Methods:TrackFrame(frame)
    self.frames[frame] = true
    return frame
end

function Methods:AddCleanup(callback)
    self.cleanups[#self.cleanups + 1] = callback
end

function Methods:GetOptions()
    return self.config and self.config.options or self.defaults or {}
end

function Modules:Register(id, definition)
    assert(type(id) == "string" and id:match("^[a-z][a-zA-Z0-9_]*$"), "Invalid module ID")
    assert(not self.registry[id], "Duplicate NemUI module: " .. id)
    assert(type(definition) == "table", "Module definition must be a table")
    assert(not NemUI.ready, "Register modules before PLAYER_LOGIN")
    definition.id = id
    definition.events, definition.timers, definition.frames, definition.cleanups = {}, {}, {}, {}
    definition.status = "disabled"
    setmetatable(definition, {__index = Methods})
    self.registry[id] = definition
    self.registrationOrder[#self.registrationOrder + 1] = id
    return definition
end

function Modules:GetOrder()
    local order, visiting, visited = {}, {}, {}
    local function visit(id)
        if visited[id] then return end
        if visiting[id] then error("Module dependency cycle at " .. id) end
        local module = self.registry[id]
        if not module then return end -- Missing dependencies are shown as blocked.
        visiting[id] = true
        for _, dep in ipairs(module.dependencies or {}) do visit(dep) end
        visiting[id], visited[id] = nil, true
        order[#order + 1] = id
    end
    for _, id in ipairs(self.registrationOrder) do visit(id) end
    return order
end

function Modules:Cleanup(module)
    if module.eventFrame then module.eventFrame:UnregisterAllEvents() end
    module.events = {}
    for timer in pairs(module.timers) do timer:Cancel() end
    module.timers = {}
    for i = #module.cleanups, 1, -1 do
        local ok, err = NemUI:SafeCall(module.cleanups[i])
        if not ok then NemUI:ReportError(module.id .. " cleanup", err) end
    end
    module.cleanups = {}
    for frame in pairs(module.frames) do
        local ok, err = NemUI:SafeCall(function()
            frame:SetScript("OnUpdate", nil)
            frame:Hide()
        end)
        if not ok then NemUI:ReportError(module.id .. " frame cleanup", err) end
    end
end

function Modules:Stop(module, reason)
    local wasEnabled = module.enabled
    module.enabled = false
    if wasEnabled and module.OnDisable then
        local ok, err = NemUI:SafeCall(module.OnDisable, module, reason)
        if not ok then NemUI:ReportError(module.id .. " disable", err) end
    end
    self:Cleanup(module)
    module.status = "disabled"
end

function Modules:StopAll(reason)
    local order = self.order or self.registrationOrder
    for i = #order, 1, -1 do self:Stop(self.registry[order[i]], reason) end
end

function Modules:Fail(module, err)
    -- Find the full dependent chain, then stop children before their resources.
    local affected = {[module.id] = true}
    local order = self.order or self.registrationOrder
    for _, id in ipairs(order) do
        for _, dependency in ipairs(self.registry[id].dependencies or {}) do
            if affected[dependency] then affected[id] = true; break end
        end
    end
    for i = #order, 1, -1 do
        local target = self.registry[order[i]]
        if affected[target.id] and (target.enabled or target == module) then
            self:Stop(target, target == module and "error" or "dependency-error")
            if target ~= module then
                target.status, target.blockedBy = "blocked", module.id
            end
        end
    end
    module.status, module.lastError = "error", tostring(err)
    NemUI:ReportError(module.id, err)
    if NemUI.Options then NemUI.Options:Refresh() end
end

function Modules:StartAll()
    local ok, order = NemUI:SafeCall(function() return self:GetOrder() end)
    if not ok then error(order) end
    self.order = order
    for _, id in ipairs(order) do
        local module = self.registry[id]
        module.config = NemUI:Copy(NemUI.profile.modules[id] or {})
        module.lastError = nil
        if module.config.enabled then
            local blocked
            for _, dep in ipairs(module.dependencies or {}) do
                if not self.registry[dep] or not self.registry[dep].enabled then blocked = dep; break end
            end
            if not blocked and module.CanEnable then
                local allowed, message = module:CanEnable()
                if not allowed then blocked = message or "unavailable" end
            end
            if blocked then
                module.status, module.blockedBy = "blocked", blocked
            else
                if not module.initialized then
                    local initOK, err = true, nil
                    if module.OnInitialize then initOK, err = NemUI:SafeCall(module.OnInitialize, module) end
                    if initOK then module.initialized = true else self:Fail(module, err) end
                end
                if module.initialized then
                    module.generation = (module.generation or 0) + 1
                    module.enabled, module.status, module.blockedBy = true, "enabled", nil
                    local enableOK, err = true, nil
                    if module.OnEnable then enableOK, err = NemUI:SafeCall(module.OnEnable, module) end
                    if not enableOK then self:Fail(module, err) end
                end
            end
        end
    end
end

function Modules:GetCounts()
    local active, total = 0, 0
    for _, module in pairs(self.registry) do
        total = total + 1
        if module.enabled then active = active + 1 end
    end
    return active, total
end
