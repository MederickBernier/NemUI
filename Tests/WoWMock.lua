-- Small behavioral mock: these tests do not claim to emulate rendering or taint.
Test = {frames = {}, timers = {}, messages = {}, errors = {}, combat = false,
    name = "Neiwa", realm = "Zul'jin", specID = 71, specName = "Arms"}
SlashCmdList = {}
UISpecialFrames = {}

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
    local timer = {delay = delay, callback = callback, Cancel = function(self) self.cancelled = true end}
    Test.timers[#Test.timers + 1] = timer
    return timer
end}

local Frame = {}
function Frame:SetScript(script, callback) self.scripts[script] = callback end
function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:UnregisterEvent(event) self.events[event] = nil end
function Frame:UnregisterAllEvents() self.events = {} end
function Frame:Hide() self.shown = false end
function Frame:Show() self.shown = true end
function Frame:IsShown() return self.shown end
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
