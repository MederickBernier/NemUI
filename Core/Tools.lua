local _, NemUI = ...
local Tools={leases={}}
NemUI.Tools=Tools

function Tools:Plain(value) return not (issecretvalue and issecretvalue(value)) end
function Tools:True(value) return self:Plain(value) and value == true end
function Tools:Number(value,fallback) return NemUI:IsPlainNumber(value) and value or fallback end
function Tools:Text(value,fallback) return self:Plain(value) and type(value) == "string" and value or fallback end
function Tools:ID(value) return NemUI:IsPlainNumber(value) and value > 0 and value % 1 == 0 end

function Tools:Paused(options)
    if NemUI:IsInCombat() then return true end
    local key=options and options.override or "SHIFT"
    return (key == "SHIFT" and IsShiftKeyDown and IsShiftKeyDown())
        or (key == "CTRL" and IsControlKeyDown and IsControlKeyDown())
        or (key == "ALT" and IsAltKeyDown and IsAltKeyDown()) or false
end

function Tools:Validate(options,booleans,ranges)
    for _,key in ipairs(booleans or {}) do
        if type(options[key]) ~= "boolean" then return false,"Invalid switch: " .. key end
    end
    for key,range in pairs(ranges or {}) do
        if not NemUI:IsPlainNumber(options[key]) or options[key] < range[1] or options[key] > range[2] then return false,"Invalid value: " .. key end
    end
    if options.override and options.override ~= "SHIFT" and options.override ~= "CTRL" and options.override ~= "ALT" and options.override ~= "NONE" then return false,"Invalid override key." end
    return true
end

function Tools:Money(copper)
    copper=math.max(0,math.floor(self:Number(copper,0)))
    return string.format("%dg %ds %dc",math.floor(copper/10000),math.floor(copper%10000/100),copper%100)
end

function Tools:ValidateIDs(values)
    if type(values) ~= "table" then return false,"Invalid ID list." end
    local total,active=0,0
    for key,value in pairs(values) do
        total=total+1; if value == true then active=active+1 end
        if total > 500 or active > 100 then return false,"Use up to 100 enabled IDs. Reset this module's scope to clear an oversized stored list." end
        if type(key) ~= "string" or not key:match("^%d+$") or not self:ID(tonumber(key)) or tostring(tonumber(key)) ~= key or type(value) ~= "boolean" then return false,"IDs must be positive whole numbers with true/false values." end
    end
    return true
end

function Tools:SameCVar(a,b)
    if a == nil or b == nil then return a == b end
    return tostring(a) == tostring(b) or (tonumber(a) ~= nil and tonumber(a) == tonumber(b))
end

-- A lease restores only a value still matching our write. Later user/addon edits win.
function Tools:AcquireCVars(owner,values)
    if NemUI:IsInCombat() then return false,"Interface settings wait for combat to end." end
    if not C_CVar or not C_CVar.GetCVar or not C_CVar.SetCVar then return false,"CVar controls are unavailable." end
    local skipped={}
    for name,value in pairs(values) do
        local lease=self.leases[name]
        local before=C_CVar.GetCVar(name)
        if before == nil or (lease and lease.owner ~= owner) or (owner.yieldedCVars and owner.yieldedCVars[name]) then skipped[#skipped+1]=name
        elseif lease and not self:SameCVar(before,lease.applied) then
            self.leases[name]=nil
            owner.yieldedCVars=owner.yieldedCVars or {}; owner.yieldedCVars[name]=true
            skipped[#skipped+1]=name
        else
            local ok=true
            if not self:SameCVar(before,value) then ok=pcall(C_CVar.SetCVar,name,tostring(value)) end
            local after=C_CVar.GetCVar(name)
            if ok and self:SameCVar(after,value) then
                self.leases[name]={owner=owner,before=lease and lease.before or before,applied=after}
            else skipped[#skipped+1]=name end
        end
    end
    return #skipped == 0,#skipped > 0 and ("Unavailable settings: " .. table.concat(skipped,", ")) or nil
end

function Tools:ReleaseCVars(owner)
    owner.yieldedCVars=nil
    local pending={}
    for name,lease in pairs(self.leases) do
        if lease.owner == owner then pending[name]=lease; self.leases[name]=nil end
    end
    if not next(pending) then return end
    NemUI.Layout:DeferRestore("tools-" .. owner.id,function()
        for name,lease in pairs(pending) do
            if not self.leases[name] and self:SameCVar(C_CVar.GetCVar(name),lease.applied) then C_CVar.SetCVar(name,lease.before) end
        end
    end)
end
