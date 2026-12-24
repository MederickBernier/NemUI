local _, NemUI = ...
local Options=NemUI.Options
Options.questCycles={}

local function config(id) return NemUI.profile.modules[id].options end

function Options:SelectQuestPage(key)
    self.questPage=key
    for name,page in pairs(self.questPages) do page:SetShown(name == key) end
    for name,button in pairs(self.questTabs) do button.selected=name == key end
    self:Refresh()
end

function Options:OpenQuests(key)
    self:Open(); self:ShowPage("quests"); self:SelectQuestPage(key or "display")
end

function Options:QuestCycle(parent,id,key,title,choices,x,y)
    local button=self:Button(parent,"",x,y,302,function()
        local value=config(id)[key]
        for i,choice in ipairs(choices) do
            if choice[1] == value then return NemUI.Profiles:SetModuleOption(id,key,choices[i % #choices+1][1]) end
        end
    end,true)
    self.questCycles[#self.questCycles+1]={id=id,key=key,title=title,choices=choices,button=button}
    return button
end

function Options:QuestStepper(parent,id,key,title,x,y,low,high,step,percent)
    self:LayoutStepper(parent,id .. key,title,x,y,
        function() return config(id)[key]*(percent and 100 or 1) end,
        function(value) return NemUI.Profiles:SetModuleOption(id,key,value/(percent and 100 or 1)) end,
        low,high,step,percent and "%.0f%%" or "%.0f px")
end

function Options:BuildQuests(page)
    self:Text(page,"Objectives and world quests",0,0,680,"GameFontNormalLarge")
    self.questPages,self.questTabs={},{}
    for i,item in ipairs({{"display","Tracker layout"},{"rules","Tracker behavior"},{"world","World quest list"}}) do
        local key=item[1]
        self.questTabs[key]=self:Button(page,item[2],(i-1)*232,-38,220,function() self:SelectQuestPage(key) end)
        local section=CreateFrame("Frame",nil,page)
        section:SetPoint("TOPLEFT",0,-88); section:SetSize(700,385)
        self.questPages[key]=section
    end

    local display=self.questPages.display
    self.trackerEnabled=self:ModuleSwitch(display,"tracker","Enable objective tracker",0,0)
    self:OptionSwitch(display,"tracker","locked","Lock position",350,0)
    self:QuestStepper(display,"tracker","width","Width",0,-40,260,600,20)
    self:QuestStepper(display,"tracker","height","Height",350,-40,180,900,20)
    self:QuestStepper(display,"tracker","fontSize","Font size",0,-84,10,18,1)
    self:QuestCycle(display,"tracker","groupBy","Group",{{"kind","Quest type"},{"zone","Zone"},{"none","None"}},350,-84)
    self:QuestStepper(display,"tracker","x","Position X",0,-128,0,100,5,true)
    self:QuestStepper(display,"tracker","y","Position Y",350,-128,0,100,5,true)
    self:OptionSwitch(display,"tracker","respectPanels","Keep clear of viewport panels",0,-174)
    self:OptionSwitch(display,"tracker","mouseover","Fade to 30% when away",350,-174)
    self:OptionSwitch(display,"tracker","showWorld","Include world quests",0,-208)
    self:OptionSwitch(display,"tracker","currentZone","Current zone only",350,-208)
    self:QuestCycle(display,"tracker","sort","Sort",{{"distance","Distance / selected first"},{"title","Title"},{"log","Quest-log order"}},0,-252)
    self:QuestCycle(display,"tracker","completed","Completed",{{"show","Show"},{"hide","Hide"},{"only","Only completed"}},350,-252)
    self.trackerStatus=self:Text(display,"",0,-306,680,"GameFontHighlightSmall")
    self:Text(display,"Unlock and drag the header to move. Click group headers to collapse; the top -/+ button folds the whole list.",0,-346,680,"GameFontHighlightSmall")

    local rules=self.questPages.rules
    self:OptionSwitch(rules,"tracker","watchedOnly","Tracked quests only",0,0)
    self:OptionSwitch(rules,"tracker","nearbyWorld","Include untracked local world quests",350,0)
    self:OptionSwitch(rules,"tracker","hideInCombat","Hide NemUI tracker in combat",0,-38)
    self:OptionSwitch(rules,"tracker","hideInInstances","Hide NemUI tracker in instances",350,-38)
    self:OptionSwitch(rules,"tracker","hideBlizzard","Replace supported Blizzard objectives",0,-92)
    self:Text(rules,"Replacement is on by default when enabled. NemUI handles quest/world-quest objectives. Quest-item controls, instances, additional objective types, conflicts or unknown coverage use the native tracker. Turn replacement off for a separate quest panel. Disable restores native state, after combat if needed.",0,-138,680)
    self.nativeTrackerStatus=self:Text(rules,"",0,-226,680,"GameFontHighlightSmall")
    self:Text(rules,"Shared controls\n\nLeft-click: track and select. Shift-left: toggle tracking. Right-click: map/details. Shift-right: set a supported map waypoint. Quest actions and saved settings wait until you leave combat.",0,-278,680)

    local world=self.questPages.world
    self.worldQuestsEnabled=self:ModuleSwitch(world,"worldQuests","Enable world quest list",0,0)
    self:OptionSwitch(world,"worldQuests","locked","Lock position",350,0)
    self:QuestStepper(world,"worldQuests","width","Width",0,-40,540,1100,20)
    self:QuestStepper(world,"worldQuests","height","Height",350,-40,400,1000,20)
    self:QuestStepper(world,"worldQuests","x","Position X",0,-84,0,100,5,true)
    self:QuestStepper(world,"worldQuests","y","Position Y",350,-84,0,100,5,true)
    self:OptionSwitch(world,"worldQuests","respectPanels","Keep clear of viewport panels",0,-132)
    self:Button(world,"Open / close list",350,-132,302,function()
        return NemUI.Modules.registry.worldQuests:Toggle()
    end)
    self:Text(world,"Use /nemui quests to open or close the list. Its toolbar cycles area, sort, reward and elite filters, zone and faction. Filter choices save in the active profile scope; search, page and open/closed state last for this session.",0,-186,680)
    self:Text(world,"The list uses available client map data, with 20 quests per page. Map area follows the open world map, or your local zone when closed. World (available) scans the current world map hierarchy; locked areas and other worlds may be absent. Reward and quest details can load later.",0,-258,680)
    self.worldQuestsStatus=self:Text(world,"",0,-348,680,"GameFontHighlightSmall")
    self:SelectQuestPage("display")
end

function Options:RefreshQuestOptions()
    if not self.trackerStatus then return end
    for _,control in ipairs(self.questCycles) do
        for _,choice in ipairs(control.choices) do
            if choice[1] == config(control.id)[control.key] then control.button.label:SetText(control.title .. ": " .. choice[2]) end
        end
    end
    local function status(id)
        local module=NemUI.Modules.registry[id]
        if module.status == "error" then return "Module error. Check Lua errors before enabling again." end
        if not module.enabled then return "Off. Configure settings, then enable when ready." end
        if NemUI.Layout:IsSuspended() then return "Paused during a cutscene, Edit Mode, or hidden UI." end
        if NemUI.Layout.pending then return "Layout update waiting for combat to end." end
        return "Active. Changes use the current profile scope."
    end
    self.trackerStatus:SetText(status("tracker"))
    self.worldQuestsStatus:SetText(status("worldQuests"))
    local tracker=NemUI.Modules.registry.tracker
    local conflict=tracker:NativeConflict()
    self.nativeTrackerStatus:SetText(conflict and (conflict .. ". Other NemUI tracker features remain available.")
        or "Native suppression is optional and disabled by default. Check its restoration in game before relying on it.")
end
