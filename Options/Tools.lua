local _, NemUI = ...
local Options,T=NemUI.Options,NemUI.Tools
local function config(id) return NemUI.profile.modules[id].options end
local overrides={{"SHIFT","Shift"},{"CTRL","Ctrl"},{"ALT","Alt"},{"NONE","None"}}

function Options:SelectToolsPage(key)
    self.toolsPage=key
    for name,page in pairs(self.toolsPages) do page:SetShown(name == key) end
    for name,button in pairs(self.toolsTabs) do button.selected=name == key end
    self:Refresh()
end

function Options:OpenTools(key)
    self:Open(); self:ShowPage("tools"); self:SelectToolsPage(key or "fishing")
end

function Options:IDsText(id,key)
    local values={}
    for item,enabled in pairs(config(id)[key]) do if enabled then values[#values+1]=tonumber(item) end end
    table.sort(values)
    for i,value in ipairs(values) do values[i]=tostring(value) end
    return table.concat(values,", ")
end

function Options:SaveIDs(id,key,box)
    local value=box:GetText()
    if value:find("[^%d,%s]") then return false,"Enter numeric IDs separated by commas or spaces." end
    local patch,count,seen={},0,{}
    for item in pairs(config(id)[key]) do patch[item]=false end
    for item in value:gmatch("%d+") do
        local number=tonumber(item)
        if not T:ID(number) then return false,"IDs must be positive whole numbers." end
        item=tostring(number)
        if not seen[item] then count=count+1; seen[item]=true end
        if count > 100 then return false,"Use at most 100 IDs." end
        patch[item]=true
    end
    local ok,err=NemUI.Profiles:SetModuleOption(id,key,patch)
    if ok then box:ClearFocus(); self:Feedback("ID list saved for this scope.") end
    return ok,err
end

function Options:BuildTools(page)
    self:Text(page,"Fishing and convenience tools",0,0,680,"GameFontNormalLarge")
    self.toolsPages,self.toolsTabs={},{}
    for i,item in ipairs({{"fishing","Fishing"},{"vendor","Vendor"},{"quests","Quests / loot"},{"other","Other tools"}}) do
        local key=item[1]
        self.toolsTabs[key]=self:Button(page,item[2],(i-1)*174,-38,164,function() self:SelectToolsPage(key) end)
        local section=CreateFrame("Frame",nil,page)
        section:SetPoint("TOPLEFT",0,-88); section:SetSize(700,385)
        self.toolsPages[key]=section
    end
    local fishing=self.toolsPages.fishing
    self.fishingEnabled=self:ModuleSwitch(fishing,"fishing","Enable fishing controls",0,0)
    self.fishingToggle=self:Button(fishing,"Start / end fishing session",350,0,302,function() return NemUI.Modules.registry.fishing:Toggle() end,true)
    self:Text(fishing,"Session key",0,-48,130)
    self.fishingKey=self:EditBox(fishing,140,-40,190,40)
    self:Button(fishing,"Apply key",350,-40,142,function()
        local key=self.fishingKey:GetText():upper():gsub("%s","")
        local ok,err=NemUI.Profiles:SetModuleOption("fishing","key",key)
        if ok then self.fishingKey:ClearFocus() end
        return ok,err
    end,true)
    self:Text(fishing,"E.g. F8 or ALT-F. Temporarily overrides this key only during a session; blank disables it.",0,-78,680,"GameFontHighlightSmall")
    self:OptionSwitch(fishing,"fishing","showButton","Show cast button",0,-104)
    self:OptionSwitch(fishing,"fishing","doubleClick","Double-click the cast button",350,-104)
    self:OptionSwitch(fishing,"fishing","softTarget","Enable bobber soft targeting temporarily",0,-138)
    self:OptionSwitch(fishing,"fishing","enhancedSound","Enhance sound during fishing channel",350,-138)
    self:OptionSwitch(fishing,"fishing","quietAmbience","Quiet ambience with enhanced sound",0,-172)
    self:OptionSwitch(fishing,"fishing","quietMusic","Quiet music with enhanced sound",350,-172)
    self:LayoutStepper(fishing,"fishingVolume","Effects volume",0,-216,function() return config("fishing").sfxVolume*100 end,
        function(value) return NemUI.Profiles:SetModuleOption("fishing","sfxVolume",value/100) end,0,100,5,"%.0f%%")
    self:LayoutStepper(fishing,"fishingDouble","Double-click gap",350,-216,function() return config("fishing").doubleClickSpeed end,
        function(value) return NemUI.Profiles:SetModuleOption("fishing","doubleClickSpeed",value) end,0.2,0.8,0.05,"%.2f sec")
    self:QuestStepper(fishing,"fishing","x","Button X",0,-260,0,100,5,true)
    self:QuestStepper(fishing,"fishing","y","Button Y",350,-260,0,100,5,true)
    self:QuestCycle(fishing,"fishing","override","Pause mouse cast",overrides,0,-304)
    self.fishingStatus=self:Text(fishing,"",0,-352,680,"GameFontHighlightSmall")

    local vendor=self.toolsPages.vendor
    self.vendorEnabled=self:ModuleSwitch(vendor,"vendor","Enable vendor tools",0,0)
    self:OptionSwitch(vendor,"vendor","sellJunk","Sell eligible poor-quality junk",350,0)
    self:OptionSwitch(vendor,"vendor","repair","Repair automatically",0,-38)
    self:OptionSwitch(vendor,"vendor","guildFunds","Prefer guild repair funds",350,-38)
    self:OptionSwitch(vendor,"vendor","personalFallback","Allow personal-funds fallback",0,-76)
    self:OptionSwitch(vendor,"vendor","protectEquipment","Keep equippable junk",350,-76)
    self:OptionSwitch(vendor,"vendor","summary","Print sale and repair receipts",0,-114)
    self:LayoutStepper(vendor,"vendorStacks","Stack limit",350,-114,function() return config("vendor").maxStacks end,
        function(value) return NemUI.Profiles:SetModuleOption("vendor","maxStacks",value) end,1,12,1,"%.0f")
    self:Text(vendor,"Excluded item IDs",0,-166,150)
    self.vendorIDs=self:EditBox(vendor,160,-158,490,600)
    self:Button(vendor,"Save exclusions",0,-202,200,function() return self:SaveIDs("vendor","excludedItems",self.vendorIDs) end,true)
    self:Text(vendor,"Comma-separated IDs. Locked, quest, equipment-set and refundable items stay protected. Items with unavailable price data are skipped.",224,-206,450,"GameFontHighlightSmall")
    self:QuestCycle(vendor,"vendor","override","Pause vendor tools",overrides,0,-258)
    self:Text(vendor,"Sales run only at an open vendor, one stack at a time. The limit applies per visit. Receipts count observed sales; review exclusions before enabling selling.",0,-308,680,"GameFontHighlightSmall")
    self.vendorStatus=self:Text(vendor,"",0,-362,680,"GameFontHighlightSmall")

    local quests=self.toolsPages.quests
    self.questToolsEnabled=self:ModuleSwitch(quests,"questTools","Enable quest helpers",0,0)
    self.lootEnabled=self:ModuleSwitch(quests,"loot","Enable fast looting",350,0)
    self:OptionSwitch(quests,"questTools","accept","Accept quests",0,-38)
    self:OptionSwitch(quests,"questTools","turnIn","Complete / turn in quests",350,-38)
    self:OptionSwitch(quests,"questTools","includeTrivial","Include trivial gossip quests",0,-76)
    self:OptionSwitch(quests,"questTools","gossip","Select allowed gossip options",350,-76)
    self:Text(quests,"Allowed gossip IDs",0,-132,150)
    self.gossipIDs=self:EditBox(quests,160,-124,490,600)
    self:Button(quests,"Save gossip IDs",0,-168,200,function() return self:SaveIDs("questTools","gossipIDs",self.gossipIDs) end,true)
    self:Text(quests,"Only one matching, available, unflagged option may be selected. Confirmation/code prompts stay manual.",224,-172,450,"GameFontHighlightSmall")
    self:QuestCycle(quests,"questTools","override","Pause quest helpers",overrides,0,-222)
    self:QuestCycle(quests,"loot","override","Pause fast looting",overrides,350,-222)
    self:Text(quests,"Reward choices always stay in Blizzard's quest window, including a single selectable reward. Fast looting follows native auto-loot and keeps item confirmations, full-bag feedback and rolls available. No bag items are deleted.",0,-278,680)

    local other=self.toolsPages.other
    self.acceptanceEnabled=self:ModuleSwitch(other,"acceptance","Enable resurrection / summon tools",0,0)
    self.interfaceToolsEnabled=self:ModuleSwitch(other,"interfaceTools","Enable interface conveniences",350,0)
    self:OptionSwitch(other,"acceptance","resurrect","Accept resurrection outside combat",0,-38)
    self:OptionSwitch(other,"acceptance","summon","Accept summons outside combat",350,-38)
    self:OptionSwitch(other,"acceptance","groupOnly","Accept only from group members",0,-76)
    self:QuestCycle(other,"acceptance","override","Pause acceptance",overrides,350,-76)
    self:OptionSwitch(other,"interfaceTools","hideTalkingHead","Hide talking-head presentations",0,-132)
    self:OptionSwitch(other,"interfaceTools","autoLoot","Enable native auto-loot temporarily",350,-132)
    self:OptionSwitch(other,"interfaceTools","lootAtMouse","Position native loot at mouse",0,-170)
    self:OptionSwitch(other,"interfaceTools","keepAFK","Keep AFK status when moving",350,-170)
    self:ModuleSwitch(other,"craftingOrders","Enhance crafting-order reagent column",0,-212)
    self:OptionSwitch(other,"craftingOrders","detailTooltip","Add reported reagent quantities to tooltip",350,-212)
    self:Text(other,"Acceptance pauses in combat, battlegrounds/arenas and resurrection timers. Interface settings restore on disable unless changed afterward. Dismissed talking heads are not replayed. Reagent details depend on available order data.",0,-270,680)
    self.otherToolsStatus=self:Text(other,"",0,-354,680,"GameFontHighlightSmall")
    self:SelectToolsPage("fishing")
end

function Options:RefreshToolsOptions()
    if not self.fishingStatus then return end
    if not self.fishingKey:HasFocus() then self.fishingKey:SetText(config("fishing").key) end
    if not self.vendorIDs:HasFocus() then self.vendorIDs:SetText(self:IDsText("vendor","excludedItems")) end
    if not self.gossipIDs:HasFocus() then self.gossipIDs:SetText(self:IDsText("questTools","gossipIDs")) end
    local function status(id)
        local module=NemUI.Modules.registry[id]
        if module.status == "blocked" then return "Blocked: " .. tostring(module.blockedBy) end
        if module.status == "error" then return "Module error; check Lua errors." end
        return module.enabled and "Enabled" or "Off"
    end
    local f=NemUI.Modules.registry.fishing
    self.fishingStatus:SetText(status("fishing") .. ": " .. (f.active and (f.channeling and "Line out; use Interact or click the bobber." or "Session ready; cast when you choose.") or "No active session. /nemui fish starts or ends one.") .. (f.warning and (" " .. f.warning) or ""))
    self.vendorStatus:SetText(status("vendor") .. ". All changes save in the current profile scope.")
    self.otherToolsStatus:SetText(status("interfaceTools") .. (NemUI.Modules.registry.interfaceTools.warning and (": " .. NemUI.Modules.registry.interfaceTools.warning) or "") .. ". Changes use the current profile scope.")
end
