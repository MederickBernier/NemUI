local _, NemUI = ...
local m,C,T,L=NemUI.Modules.registry.character,NemUI.Character,NemUI.Tools,NemUI.Layout
local function pack(...) return {n=select("#",...),...} end
local function native(module,fn,...)
    local previous=module.characterRoutingBusy; module.characterRoutingBusy=true
    local result=pack(pcall(fn,...)); module.characterRoutingBusy=previous
    if not result[1] then error("Native character controls were unavailable.") end
    return unpack(result,2,result.n)
end

function m:CharacterAccess()
    local rule=Enum and Enum.GameRule and Enum.GameRule.CharacterPanelDisabled
    if not rule or not C_GameRules or type(C_GameRules.IsGameRuleActive) ~= "function" then return nil end
    local disabled=C:Call(C_GameRules.IsGameRuleActive,rule)[1]
    if type(disabled) == "boolean" then return not disabled end
end
function m:CloseReplacement()
    self.desiredVisible=false; self.selectedSet=nil; self.comparison=nil; self.snapshot=nil; self.dirty=true
    if self.window then self.window:Hide() end
    self:SyncCharacterButton()
end
function m:SyncCharacterButton()
    local button=CharacterMicroButton
    if not button then return end
    if type(button.UpdateMicroButton) == "function" then C:Call(button.UpdateMicroButton,button) end
    if self.enabled and self.window and self.window:IsVisible() and type(button.SetPushed) == "function" then C:Call(button.SetPushed,button) end
end
function m:NativeCharacterFunction()
    local lease=self.characterRoute
    local fn=lease and ToggleCharacter == lease.wrapper and lease.before or ToggleCharacter
    return function(...) return native(self,fn,...) end
end
function m:ReleaseCharacterRouting()
    local lease=self.characterRoute; self.characterRoute=nil
    if not lease then return end
    L:DeferRestore("character-routing",function() if ToggleCharacter == lease.wrapper then ToggleCharacter=lease.before end end)
end
function m:OpenReplacement(onlyShow)
    if self:CharacterAccess() ~= true or NemUI:IsInCombat() or NemUI.pendingApply or L:IsSuspended() then return false,"Use native character controls in this context." end
    if self.characterRoutingYielded then return false,"Character routing yielded to a later writer. Resolve ownership before enabling replacement again." end
    if self.desiredVisible and self.window:IsVisible() and not onlyShow then self:CloseReplacement(); return true end
    if CharacterFrame and CharacterFrame:IsShown() then
        local previous=self.characterRoutingBusy; self.characterRoutingBusy=true
        local result
        if type(HideUIPanel) == "function" then result=C:Call(HideUIPanel,CharacterFrame) else result=C:Call(CharacterFrame.Hide,CharacterFrame) end
        self.characterRoutingBusy=previous
        if not result.ok or CharacterFrame:IsShown() then return false,"Native character UI could not release its window." end
    end
    self.desiredVisible=true; self:ApplyLayout()
    if not self.window:IsVisible() then self.desiredVisible=false; return false,"The available layout cannot show the character replacement." end
    self:SelectTab("gear"); self:RefreshData(); self:SyncCharacterButton()
    return true
end
function m:ObserveCharacter()
    local frame=CharacterFrame
    if frame and frame.HookScript and self.observedCharacterFrame ~= frame then
        self.observedCharacterFrame=frame
        frame:HookScript("OnShow",function()
            if CharacterFrame ~= frame then return end
            if self.enabled and not self.characterRoutingBusy and self.window and self.window:IsShown() then self:CloseReplacement() end
            self:SyncCharacterButton()
        end)
        frame:HookScript("OnHide",function() if CharacterFrame == frame then self:SyncCharacterButton() end end)
    end
    local button=CharacterMicroButton
    if button and self.observedCharacterButton ~= button and type(button.UpdateMicroButton) == "function" and type(button.SetPushed) == "function" then
        self.observedCharacterButton=button
        hooksecurefunc(button,"UpdateMicroButton",function()
            if CharacterMicroButton == button and self.enabled and self.window and self.window:IsVisible() then C:Call(button.SetPushed,button) end
        end)
    end
end
function m:UpdateCharacterRouting()
    if not self:GetOptions().nativeRouting then self:ReleaseCharacterRouting(); self.characterRoutingYielded=nil; return end
    if self.characterRoute and ToggleCharacter ~= self.characterRoute.wrapper then
        self:ReleaseCharacterRouting(); self.characterRoutingYielded=true; self:CloseReplacement()
        self:Feedback("Character routing changed externally. NemUI yielded to the later writer.")
        return
    end
    if self.characterRoute or self.characterRoutingYielded then return end
    if type(ToggleCharacter) ~= "function" then self:Feedback("Native character routing is unavailable."); return end
    local lease={before=ToggleCharacter}
    local function fallback(...)
        if self.enabled and not self.characterRoutingBusy then self:CloseReplacement() end
        return native(self,lease.before,...)
    end
    lease.wrapper=function(tab,onlyShow,...)
        if not self.enabled or self.characterRoute ~= lease or self.characterRoutingBusy then return fallback(tab,onlyShow,...) end
        if ToggleCharacter ~= lease.wrapper then
            self:ReleaseCharacterRouting(); self.characterRoutingYielded=true; self:CloseReplacement()
            return fallback(tab,onlyShow,...)
        end
        if not T:Plain(tab) or not T:Plain(onlyShow) or tab ~= "PaperDollFrame" or (onlyShow ~= nil and type(onlyShow) ~= "boolean")
            or not self:GetOptions().nativeRouting or self:CharacterAccess() ~= true or NemUI:IsInCombat() or NemUI.pendingApply or L:IsSuspended() then
            return fallback(tab,onlyShow,...)
        end
        local ok,err=self:Guard(self.OpenReplacement,self,onlyShow)
        if ok == false then self:Feedback(err); return fallback(tab,onlyShow,...) end
    end
    self.characterRoute=lease; ToggleCharacter=lease.wrapper
end
