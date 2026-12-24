local _, NemUI = ...
local O=NemUI.Options
local function config() return NemUI.profile.modules.character.options end
local titles={attributes="Attributes",secondary="Secondary stats",defense="Defense",general="General"}

function O:OpenCharacter()
    self:Open(); self:ShowPage("character")
end
function O:CharacterTab(key)
    for name,page in pairs(self.characterPages) do page:SetShown(name == key) end
    for name,tab in pairs(self.characterTabs) do tab.selected=name == key end
    self:Refresh()
end
function O:MoveCharacterGroup(index,offset)
    local order=NemUI:Copy(config().groupOrder); local destination=index+offset
    if destination < 1 or destination > 4 then return false,"That group is already at the edge." end
    order[index],order[destination]=order[destination],order[index]
    return NemUI.Profiles:SetModuleOption("character","groupOrder",order)
end
function O:BuildCharacter(page)
    self:Text(page,"Character stats and gear",0,0,680,"GameFontNormalLarge")
    self.characterPages,self.characterTabs={},{}
    for i,entry in ipairs({{"layout","Window layout"},{"details","Stats and gear details"}}) do
        local key=entry[1]
        self.characterTabs[key]=self:Button(page,entry[2],(i-1)*348,-38,334,function() self:CharacterTab(key) end)
        local section=CreateFrame("Frame",nil,page); section:SetPoint("TOPLEFT",0,-88); section:SetSize(700,385)
        self.characterPages[key]=section
    end
    local layout=self.characterPages.layout
    self.characterEnabled=self:ModuleSwitch(layout,"character","Enable character stats and gear",0,0)
    self:Button(layout,"Open / close character panel",350,0,302,function()
        local module=NemUI.Modules.registry.character
        return module:Guard(module.Toggle,module)
    end)
    self:QuestStepper(layout,"character","width","Width",0,-44,860,1200,20)
    self:QuestStepper(layout,"character","height","Height",350,-44,640,1000,20)
    self:QuestStepper(layout,"character","fontSize","Detail font",0,-88,10,18,1)
    self:OptionSwitch(layout,"character","classTint","Class-colored accent",350,-88)
    self:QuestStepper(layout,"character","x","Position X",0,-132,0,100,5,true)
    self:QuestStepper(layout,"character","y","Position Y",350,-132,0,100,5,true)
    self:OptionSwitch(layout,"character","locked","Lock header dragging",0,-178)
    self:OptionSwitch(layout,"character","respectPanels","Keep clear of viewport panels",350,-178)
    self:OptionSwitch(layout,"character","hideInCombat","Hide panel in combat",0,-212)
    self.characterNative=self:Button(layout,"Open native character",350,-212,302,function()
        local module=NemUI.Modules.registry.character
        return module:Guard(module.NativeCharacter,module)
    end)
    self.characterRouting=self:OptionSwitch(layout,"character","nativeRouting","Replace native character controls",0,-246)
    self:Text(layout,"The normal character key and micro-menu button open NemUI Gear when enabled. Reputation/Currencies and Native character remain available. /nemui character native bypasses replacement. Turn replacement off only for a standalone panel; saved key bindings stay unchanged.",0,-292,680)
    self.characterStatus=self:Text(layout,"",0,-362,680,"GameFontHighlightSmall")

    local details=self.characterPages.details
    self:OptionSwitch(details,"character","attributes","Show attributes",0,0)
    self:OptionSwitch(details,"character","secondary","Show secondary stats",350,0)
    self:OptionSwitch(details,"character","defense","Show defense",0,-34)
    self:OptionSwitch(details,"character","general","Show general stats",350,-34)
    self:OptionSwitch(details,"character","autoRole","Select primary/defense rows by spec and role",0,-68)
    self:OptionSwitch(details,"character","showDurability","Show available durability",0,-102)
    self:OptionSwitch(details,"character","showEnhancements","Show reported gems / enchant IDs",350,-102)
    self:Text(details,"Stat group order",0,-148,680,"GameFontNormal")
    self.characterOrder={}
    for i=1,4 do
        local index=i
        local row={label=self:Text(details,"",12,-186-(i-1)*34,300)}
        row.up=self:Button(details,"Move up",350,-178-(i-1)*34,140,function() return self:MoveCharacterGroup(index,-1) end,true)
        row.down=self:Button(details,"Move down",502,-178-(i-1)*34,140,function() return self:MoveCharacterGroup(index,1) end,true)
        self.characterOrder[i]=row
    end
    self:Text(details,"Ratings and percentages are separate. Values can be unavailable during restrictions. Diminishing-return calculations and upgrade rankings are not provided. Gem/enchant observations do not establish socket or enchant eligibility.",0,-328,680,"GameFontHighlightSmall")
    self:CharacterTab("layout")
end

function O:RefreshCharacterOptions()
    if not self.characterStatus then return end
    local module=NemUI.Modules.registry.character
    local message=module.status == "blocked" and ("Blocked: " .. tostring(module.blockedBy))
        or (module.status == "error" and "Character panel error. Native character controls remain available.")
        or (module.characterRoutingYielded and "Native character routing yielded to a later writer. Resolve ownership before enabling it again.")
        or (module.enabled and "Enabled. Stats, Gear, Compare items and Equipment sets are available in the panel." or "Off by default. Configure preferences, then enable when ready.")
    self.characterStatus:SetText(message)
    local editable=NemUI:CanEdit()
    for i,row in ipairs(self.characterOrder) do
        row.label:SetText(i .. ". " .. titles[config().groupOrder[i]])
        row.up:SetEnabled(editable and i > 1); row.down:SetEnabled(editable and i < 4)
    end
    self.characterNative:SetEnabled(not NemUI:IsInCombat() and not NemUI.pendingApply)
end
