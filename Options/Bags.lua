local _, NemUI = ...
local O,B=NemUI.Options,NemUI.Bags
local function config() return NemUI.profile.modules.bags.options end
function O:OpenBags() self:Open(); self:ShowPage("bags") end
function O:BagTab(key)
    for name,page in pairs(self.bagPages) do page:SetShown(name == key) end
    for name,tab in pairs(self.bagTabs) do tab.selected=name == key end
    self:Refresh()
end
function O:MoveBagCategory(index,offset)
    local order=NemUI:Copy(config().categoryOrder); local destination=index+offset
    if destination < 1 or destination > #order then return false,"That category is already at the edge." end
    order[index],order[destination]=order[destination],order[index]
    return NemUI.Profiles:SetModuleOption("bags","categoryOrder",order)
end
function O:BuildBags(page)
    self:Text(page,"Bags and carried items",0,0,680,"GameFontNormalLarge")
    self.bagPages,self.bagTabs={},{}
    for i,entry in ipairs({{"layout","Window / ownership"},{"details","Item indicators"},{"categories","Category order"}}) do
        local key=entry[1]
        self.bagTabs[key]=self:Button(page,entry[2],(i-1)*232,-38,220,function() self:BagTab(key) end)
        local section=CreateFrame("Frame",nil,page); section:SetPoint("TOPLEFT",0,-88); section:SetSize(700,385); self.bagPages[key]=section
    end
    local layout=self.bagPages.layout
    self.bagsEnabled=self:ModuleSwitch(layout,"bags","Enable NemUI bags",0,0)
    self:Button(layout,"Open / close bags",350,0,302,function() local m=NemUI.Modules.registry.bags; return m:Guard(m.Toggle,m) end)
    self:QuestStepper(layout,"bags","width","Width",0,-44,760,1200,20)
    self:QuestStepper(layout,"bags","height","Height",350,-44,600,1000,20)
    self:QuestStepper(layout,"bags","iconSize","Item size",0,-88,32,64,4)
    self:QuestCycle(layout,"bags","sortView","Display order",{{"slot","Bag / slot"},{"name","Name within category"}},350,-88)
    self:QuestStepper(layout,"bags","x","Position X",0,-132,0,100,5,true)
    self:QuestStepper(layout,"bags","y","Position Y",350,-132,0,100,5,true)
    self:OptionSwitch(layout,"bags","locked","Lock header dragging",0,-178)
    self:OptionSwitch(layout,"bags","respectPanels","Keep clear of viewport panels",350,-178)
    self.bagsRouting=self:OptionSwitch(layout,"bags","nativeRouting","Use NemUI for native bag controls",0,-212)
    self.bagsNative=self:Button(layout,"Open native bags",350,-212,302,function() local m=NemUI.Modules.registry.bags; return m:Guard(m.NativeBags,m) end)
    self:Text(layout,"Normal bag keys/buttons use NemUI by default when Bags is enabled. Middle-click an item for details/rules. Combat/bank fallback stays native; saved keys are unchanged. Turn routing off only for a standalone window. Release other bag UI owners manually; their settings are not changed.",0,-264,680)
    self.bagsStatus=self:Text(layout,"",0,-350,680,"GameFontHighlightSmall")
    local details=self.bagPages.details
    for i,entry in ipairs({{"showEmpty","Show empty drop slots"},{"showLevel","Available item levels"},{"showQuality","Quality borders / details"},{"showBinding","Available binding status"},
        {"showSet","Equipment-set membership"},{"showReagent","Crafting reagent status"},{"showCollection","Transmog source status"}}) do
        self:OptionSwitch(details,"bags",entry[1],entry[2],(i-1)%2*350,-math.floor((i-1)/2)*44)
    end
    self:Text(details,"Filters/search are literal and session-only. Favorites, NemUI item-action locks, per-ID categories and category order follow profile scope. Collection status refers to the exact transmog source when available; pets, toys, mounts and appearance-wide ownership are not inferred.",0,-190,680)
    self:Text(details,"Favorites/locks protect NemUI automatic junk sales. Locking does not protect against other addons or native actions. Native sorting is blocked while a carried ID has a NemUI action lock. Display categories never move items. Existing Vendor exclusions remain separate and can be toggled in item details.",0,-270,680)
    local categories=self.bagPages.categories; self.bagCategoryRows={}
    for i=1,#B.categories do
        local index=i
        local row={label=self:Text(categories,"",8,-8-(i-1)*32,300)}
        row.up=self:Button(categories,"Up",350,-(i-1)*32,132,function() return self:MoveBagCategory(index,-1) end,true)
        row.down=self:Button(categories,"Down",496,-(i-1)*32,132,function() return self:MoveBagCategory(index,1) end,true)
        self.bagCategoryRows[i]=row
    end
    self:Text(categories,"For an item-ID override, middle-click a current item and cycle Category in its details. Auto restores automatic categorization. A display category named Favorites does not grant favorite protection; use Favorite ID for that.",0,-310,680,"GameFontHighlightSmall")
    self:BagTab("layout")
end
function O:RefreshBagsOptions()
    if not self.bagsStatus then return end
    local m=NemUI.Modules.registry.bags
    self.bagsStatus:SetText(m.status == "blocked" and ("Blocked: " .. tostring(m.blockedBy))
        or (m.status == "error" and "Bags error; native controls remain available.")
        or (m.routingYielded and "Native routing yielded to a later writer. Resolve ownership before enabling it again.")
        or (m.enabled and "Enabled. /nemui bags opens carried items. Bank and offline inventory are not included." or "Off. Configure preferences, then enable when ready."))
    local editable=NemUI:CanEdit()
    for i,row in ipairs(self.bagCategoryRows) do
        row.label:SetText(i .. ". " .. B.labels[config().categoryOrder[i]])
        row.up:SetEnabled(editable and i > 1); row.down:SetEnabled(editable and i < #B.categories)
    end
    self.bagsNative:SetEnabled(not NemUI:IsInCombat() and not NemUI.pendingApply)
end
