local _, NemUI = ...

function NemUI:Copy(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local result = {}
    seen[value] = result
    for key, entry in pairs(value) do result[self:Copy(key, seen)] = self:Copy(entry, seen) end
    return result
end

function NemUI:Merge(target, source)
    for key, value in pairs(source or {}) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            self:Merge(target[key], value)
        else
            target[key] = value
        end
    end
    return target
end

function NemUI:SafeCall(callback, ...)
    local args = {...}
    local count = select("#", ...)
    local unpackValues = unpack or table.unpack
    return xpcall(function() return callback(unpackValues(args, 1, count)) end,
        function(err) return tostring(err) end)
end

function NemUI:ReportError(source, message)
    local text = "[" .. source .. "] " .. tostring(message)
    self.errors[#self.errors + 1] = text
    if #self.errors > 10 then table.remove(self.errors, 1) end
    self:Print("A " .. source .. " error occurred. Check BugSack or the Lua error display.")
    if geterrorhandler then pcall(geterrorhandler(), "NemUI " .. text) end
end

NemUI.themes = {
    violet = {name = "Violet", r = 0.62, g = 0.55, b = 1},
    teal = {name = "Teal", r = 0.25, g = 0.85, b = 0.78},
    gold = {name = "Gold", r = 1, g = 0.77, b = 0.36},
}
NemUI.themeOrder = {"violet", "teal", "gold"}

function NemUI:IsPlainNumber(value)
    if issecretvalue and issecretvalue(value) then return false end
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end
