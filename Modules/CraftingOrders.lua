local _, NemUI = ...
local T=NemUI.Tools

NemUI.Modules:Register("craftingOrders",{
    title="Crafting-order reagents",description="Color the native reagent column and add available quantities/source details to its tooltip. No orders are placed or crafted.",
    defaultEnabled=false,defaults={detailTooltip=true},
    ValidateOptions=function(self,o) return T:Validate(o,{"detailTooltip"}) end,

    ApplyCell=function(self,cell,data,fromPopulate)
        if not self.enabled or NemUI:IsInCombat() or not cell.Text or not data or not data.option then return end
        local order=data.option
        local state=T:Number(order.reagentState)
        local text=state == 0 and "|cff66dd99All|r" or (state == 1 and "|cffffcc66Some|r" or (state == 2 and "|cffff7777None|r" or "|cffaaaaaaUnknown|r"))
        local previous=self.cells[cell]
        local current=cell.Text:GetText()
        if previous and not fromPopulate and (previous.yielded or current ~= previous.applied) then previous.yielded=true; return end
        self.cells[cell]={baseline=previous and current == previous.applied and previous.baseline or current,applied=text,data=data}
        cell.Text:SetText(text)
    end,

    Tooltip=function(self,cell)
        local entry=self.cells[cell]
        if not self.enabled or not self:GetOptions().detailTooltip or not entry then return end
        local order=(cell.rowData or entry.data).option
        if not order then return end
        if not GameTooltip:IsOwned(cell) then GameTooltip:SetOwner(cell,"ANCHOR_RIGHT") end
        GameTooltip:AddLine("NemUI: reported order reagents",0.62,0.55,1)
        local count=0
        local sources={[0]="Any source",[1]="Customer",[2]="Crafter",[3]="Not supplied"}
        for _,info in ipairs(order.reagents or {}) do
            local reagent=info.reagentInfo
            local item=reagent and reagent.reagent
            if item then
                count=count+1
                if count > 12 then GameTooltip:AddLine("More reagents: open order details",1,1,1,true); break end
                local name
                if T:ID(item.itemID) then name=T:Text(C_Item.GetItemInfo(item.itemID),"Item " .. item.itemID)
                elseif T:ID(item.currencyID) then name="Currency " .. item.currencyID end
                if name then GameTooltip:AddLine((T:Number(reagent.quantity) or "?") .. " " .. name .. " / " .. (sources[T:Number(info.source)] or "Unknown source"),1,1,1,true) end
            end
        end
        if count == 0 then GameTooltip:AddLine("Detailed reagent data unavailable. Open order details.",0.8,0.8,0.8,true) end
        GameTooltip:Show()
    end,

    Refresh=function(self)
        local root=ProfessionsFrame
        if NemUI:IsInCombat() or not root or not root:IsShown() then return end
        local visited=0
        local function visit(frame,depth)
            if visited >= 512 or depth > 7 or (frame.IsForbidden and frame:IsForbidden()) then return end
            visited=visited+1
            if frame.ReagentsContainer and frame.Text and type(frame.Populate) == "function" then
                if not self.hooked[frame] then
                    self.hooked[frame]=true
                    hooksecurefunc(frame,"Populate",function(cell,data) if self.enabled then self:ApplyCell(cell,data,true) end end)
                    frame:HookScript("OnEnter",function(cell) self:Tooltip(cell) end)
                    frame:HookScript("OnLeave",function(cell) if self.enabled and GameTooltip:IsOwned(cell) then GameTooltip:Hide() end end)
                end
                self:ApplyCell(frame,frame.rowData)
            end
            if frame.GetChildren then for _,child in ipairs({frame:GetChildren()}) do visit(child,depth+1) end end
        end
        visit(root,0)
    end,

    Tick=function(self)
        self:After(1,function(module) module:Refresh(); module:Tick() end)
    end,
    OnInitialize=function(self) self.hooked=setmetatable({},{__mode="k"}); self.cells=setmetatable({},{__mode="k"}) end,
    OnEnable=function(self)
        self:Refresh(); self:Tick()
        self:RegisterEvent("ADDON_LOADED","Refresh")
        self:RegisterEvent("TRADE_SKILL_SHOW","Refresh")
    end,
    OnOptionsChanged=function(self) self:Refresh() end,
    OnDisable=function(self)
        local cells=self.cells
        NemUI.Layout:DeferRestore("crafting-order-cells",function()
            for cell,entry in pairs(cells) do
                if cell.Text:GetText() == entry.applied then cell.Text:SetText(entry.baseline) end
                if GameTooltip:IsOwned(cell) then GameTooltip:Hide() end
            end
        end)
        self.cells=setmetatable({},{__mode="k"})
    end,
})
