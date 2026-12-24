local _, NemUI = ...
local m,C,B,L,T=NemUI.Modules.registry.bags,NemUI.Character,NemUI.Bags,NemUI.Layout,NemUI.Tools
local routes={OpenAllBags="open",OpenBackpack="open",OpenBag="openID",ToggleAllBags="toggle",ToggleBackpack="toggle",ToggleBag="toggleID",
    CloseAllBags="close",CloseBackpack="close",CloseBag="closeID"}
local function pack(...) return {n=select("#",...),...} end
local function native(module,fn,...)
    local previous=module.routingBusy; module.routingBusy=true
    local result=pack(pcall(fn,...)); module.routingBusy=previous
    if not result[1] then error("Native bag controls were unavailable.") end
    return unpack(result,2,result.n)
end

function m:NativeFunction(name)
    local lease=self.routeLeases and self.routeLeases[name]
    local fn=lease and _G[name] == lease.wrapper and lease.before or _G[name]
    return function(...) return native(self,fn,...) end
end
function m:ReleaseRouting()
    local leases=self.routeLeases or {}; self.routeLeases={}
    if not next(leases) then return end
    L:DeferRestore("bags-routing",function()
        for name,lease in pairs(leases) do if _G[name] == lease.wrapper then _G[name]=lease.before end end
    end)
end
function m:RoutingChanged()
    for name,lease in pairs(self.routeLeases or {}) do if _G[name] ~= lease.wrapper then return true end end
    return false
end
function m:UpdateRouting()
    if not self:GetOptions().nativeRouting then self:ReleaseRouting(); self.routingYielded=nil; return end
    if self:RoutingChanged() then
        self:ReleaseRouting(); self.routingYielded=true; self:Close()
        self:Feedback("Native bag routing changed externally. NemUI yielded; resolve ownership before opting in again.")
        return
    end
    if self.routingYielded or next(self.routeLeases or {}) then return end
    self.routeLeases={}
    for name,kind in pairs(routes) do
        local before=_G[name]
        if type(before) == "function" then
            local lease={before=before}
            local wrapper
            local function fallback(...)
                if self.enabled and not self.routingBusy then self:Close() end
                return native(self,before,...)
            end
            wrapper=function(...)
                if not self.enabled or not self.routeLeases or self.routeLeases[name] ~= lease or self.routingBusy then return fallback(...) end
                if self:RoutingChanged() then
                    self:ReleaseRouting(); self.routingYielded=true; self:Close()
                    self:Feedback("Native bag routing changed externally. NemUI yielded to the later writer.")
                    return fallback(...)
                end
                local first=...
                if not T:Plain(first) then return fallback(...) end
                if not self:GetOptions().nativeRouting or NemUI:IsInCombat() or NemUI.pendingApply or L:IsSuspended()
                    or (BankFrame and BankFrame:IsShown()) or C:Call(ContainerFrame_AllowedToOpenBags)[1] ~= true
                    or (kind:sub(-2) == "ID" and (not B:BagID(first) or first > (B:LastBag() or -1))) then
                    return fallback(...)
                end
                local ok,err
                if kind == "close" or kind == "closeID" then
                    if not self.desiredVisible then return fallback(...) end
                    if kind == "close" and first ~= nil and self.routeOwner ~= first then return end
                    self:Close(); return
                elseif kind == "toggle" or kind == "toggleID" then
                    if not self.desiredVisible and C:Call(IsAnyBagOpen)[1] == true then return fallback(...) end
                    ok,err=self:Guard(self.Toggle,self)
                else ok,err=self:Guard(self.Open,self,kind == "open" and first or nil) end
                if ok == false then self:Feedback(err); return fallback(...) end
            end
            lease.wrapper=wrapper; self.routeLeases[name]=lease; _G[name]=wrapper
        end
    end
end
