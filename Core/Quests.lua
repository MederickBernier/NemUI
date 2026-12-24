local _, NemUI = ...
local Quests = {owners = {}, records = {}, requests = {}, removed = {}, generation = 0, mapLimit = 256}
NemUI.Quests = Quests

local function plain(value)
    return not (issecretvalue and issecretvalue(value))
end
function Quests:Text(value, fallback)
    return plain(value) and type(value) == "string" and value ~= "" and value or fallback
end
function Quests:Number(value, fallback)
    return NemUI:IsPlainNumber(value) and value or fallback
end
function Quests:True(value) return plain(value) and value == true end
function Quests:ValidID(value) return NemUI:IsPlainNumber(value) and value > 0 and value % 1 == 0 end

function Quests:MapInfo(id)
    if not self:ValidID(id) then return nil end
    return C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id) or nil
end

function Quests:CurrentZone()
    local id = C_Map.GetBestMapForUnit("player")
    if not self:ValidID(id) then return nil end
    local original = id
    for _ = 1, 15 do
        local info = self:MapInfo(id)
        if not info then break end
        if info.mapType == 3 then return id end
        if not self:ValidID(info.parentMapID) then break end
        id = info.parentMapID
    end
    return original
end

function Quests:Ancestor(id, mapType)
    for _ = 1, 15 do
        local info = self:MapInfo(id)
        if not info then return id end
        if info.mapType == mapType or not self:ValidID(info.parentMapID) then return id end
        id = info.parentMapID
    end
    return id
end

function Quests:MapsFor(scope)
    local zone = self:CurrentZone()
    if not zone then return {} end
    local root = zone
    if scope == "continent" then root = self:Ancestor(zone, 2)
    elseif scope == "world" then root = self:Ancestor(zone, 1)
    elseif scope == "map" and WorldMapFrame and WorldMapFrame:IsShown() then root = WorldMapFrame:GetMapID() or zone end
    local result, seen = {}, {}
    local function add(id)
        if self:ValidID(id) and not seen[id] then seen[id] = true; result[#result + 1] = id end
    end
    add(root)
    local info = self:MapInfo(root)
    if scope ~= "zone" and info and info.mapType < 3 and C_Map.GetMapChildrenInfo then
        local children = C_Map.GetMapChildrenInfo(root, 3, true) or {}
        table.sort(children, function(a,b) return a.mapID < b.mapID end)
        if scope ~= "map" then add(zone) end
        for _, child in ipairs(children) do add(child.mapID) end
    end
    return result
end

function Quests:Schedule(delay, callback)
    local generation = self.generation
    local timer
    timer = C_Timer.NewTimer(delay, function()
        self.timers[timer] = nil
        if generation ~= self.generation or not next(self.owners) then return end
        local ok, err = NemUI:SafeCall(callback)
        if not ok then
            self.scanning, self.refreshTimer = false, nil
            NemUI:ReportError("quest data", err)
        end
    end)
    self.timers[timer] = true
    return timer
end

function Quests:RequestRefresh()
    if not next(self.owners) then return end
    if self.scanning then self.dirty = true; return end
    if self.refreshTimer then return end
    self.refreshTimer = self:Schedule(0.15, function() self.refreshTimer = nil; self:Refresh() end)
end

function Quests:Notify()
    local listeners = {}
    for owner, entry in pairs(self.owners) do listeners[#listeners + 1] = {owner, entry.callback} end
    for _, entry in ipairs(listeners) do
        local owner, callback = entry[1], entry[2]
        if self.owners[owner] and owner.enabled then
            local ok, err = NemUI:SafeCall(callback, owner)
            if not ok then
                if NemUI.Modules.registry[owner.id] == owner then NemUI.Modules:Fail(owner, err)
                else self:Release(owner); NemUI:ReportError("quest subscriber",err) end
            end
        end
    end
end

function Quests:Acquire(owner, callback, maps)
    local first = not next(self.owners)
    self.owners[owner] = {callback = callback, maps = maps}
    if first then
        self.generation = self.generation + 1
        self.timers, self.requests, self.removed = {}, {}, {}
        if not self.eventFrame then
            self.eventFrame = CreateFrame("Frame")
            self.eventFrame:SetScript("OnEvent", function(_, event, id)
                if (event == "QUEST_TURNED_IN" or event == "WORLD_QUEST_COMPLETED_BY_SPELL") and self:ValidID(id) then
                    self.removed[id] = GetTime() + 60
                end
                if event == "QUEST_ACCEPTED" and self:ValidID(id) then self.removed[id] = nil end
                self:RequestRefresh()
            end)
        end
        for _, event in ipairs({"QUEST_LOG_UPDATE", "QUEST_WATCH_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_DATA_LOAD_RESULT",
            "SUPER_TRACKING_CHANGED", "QUEST_POI_UPDATE", "TASK_PROGRESS_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED",
            "QUEST_TURNED_IN", "WORLD_QUEST_COMPLETED_BY_SPELL", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA"}) do
            self.eventFrame:RegisterEvent(event)
        end
        local function poll()
            self:RequestRefresh()
            self.pollTimer = self:Schedule(30, poll)
        end
        self.pollTimer = self:Schedule(30, poll)
    end
    self:RequestRefresh()
end

function Quests:Release(owner)
    self.owners[owner] = nil
    if next(self.owners) then self:RequestRefresh(); return end
    self.generation = self.generation + 1
    if self.eventFrame then self.eventFrame:UnregisterAllEvents() end
    for timer in pairs(self.timers or {}) do timer:Cancel() end
    self.timers, self.records, self.requests, self.removed = {}, {}, {}, {}
    self.scanning, self.refreshTimer, self.dirty = false, nil, false
end

function Quests:RequestMissing(id, rewards)
    local entry = self.requests[id] or {}
    self.requests[id] = entry
    local key = rewards and "rewards" or "quest"
    if entry[key] and GetTime() - entry[key] < 10 then return end
    entry[key] = GetTime() -- Set before APIs that may fire synchronous load events.
    if rewards and C_TaskQuest.RequestPreloadRewardData then C_TaskQuest.RequestPreloadRewardData(id)
    elseif C_QuestLog.RequestLoadQuestByID then C_QuestLog.RequestLoadQuestByID(id) end
end

function Quests:ReadWatches()
    local watched = {}
    for i = 1, C_QuestLog.GetNumQuestWatches() do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        if self:ValidID(id) then watched[id] = true end
    end
    for i = 1, C_QuestLog.GetNumWorldQuestWatches() do
        local id = C_QuestLog.GetQuestIDForWorldQuestWatchIndex(i)
        if self:ValidID(id) then watched[id] = true end
    end
    return watched
end

function Quests:ReadRewards(id)
    local result = {categories = {}, entries = {}, amount = 0, kind = "other", sortKey = "other"}
    if HaveQuestRewardData and not HaveQuestRewardData(id) then
        self:RequestMissing(id,true)
        result.kind, result.summary, result.categories.pending = "pending", "Rewards loading...", true
        return result
    end
    local function add(kind, name, count, key)
        result.categories[kind] = true
        result.entries[#result.entries + 1] = {kind=kind,name=name,amount=count,key=key or kind}
    end
    local itemCount = GetNumQuestLogRewards and self:Number(GetNumQuestLogRewards(id),0) or 0
    for i = 1, math.min(10,itemCount) do
        local name, _, count, _, _, itemID = GetQuestLogRewardInfo(i,id)
        if self:Text(name) then add("item",name,self:Number(count,1),"item:" .. tostring(self:Number(itemID) or name)) end
    end
    local currencies = C_QuestLog.GetQuestRewardCurrencies and C_QuestLog.GetQuestRewardCurrencies(id) or {}
    for _, currency in ipairs(currencies or {}) do
        local amount = self:Number(currency.totalRewardAmount,0)
        if amount > 0 then add("currency",self:Text(currency.name,"Currency"),amount,"currency:" .. tostring(self:Number(currency.currencyID,0))) end
    end
    local money = GetQuestLogRewardMoney and self:Number(GetQuestLogRewardMoney(id),0) or 0
    if money > 0 then add("gold",string.format("%dg %ds",math.floor(money/10000),math.floor(money%10000/100)),money,"gold") end
    local xp = GetQuestLogRewardXP and self:Number(GetQuestLogRewardXP(id),0) or 0
    if xp > 0 then add("xp","XP",xp,"xp") end
    local summaries = {}
    for _, entry in ipairs(result.entries) do
        summaries[#summaries + 1] = entry.kind == "gold" and entry.name or (entry.amount .. " " .. entry.name)
    end
    local primary = result.entries[1]
    if primary then result.kind, result.amount, result.sortKey = primary.kind, primary.amount, primary.key
    else result.categories.other = true end
    result.summary = #summaries > 0 and table.concat(summaries, " / ") or "Other rewards"
    return result
end

function Quests:ReadRecord(id, info, location)
    if not self:ValidID(id) then return nil end
    if info and (self:True(info.isHeader) or self:True(info.isHidden) or self:True(info.isInternalOnly)) then return nil end
    if self.removed[id] and self.removed[id] > GetTime() then return nil end
    local tag = C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(id) or nil
    local isWorld = self:True(C_QuestLog.IsWorldQuest(id)) or (tag and self:Number(tag.worldQuestType) ~= nil) or false
    local title = self:Text(info and info.title) or self:Text(C_QuestLog.GetTitleForQuestID(id))
    local faction
    if isWorld then
        local taskTitle, factionID = C_TaskQuest.GetQuestInfoByQuestID(id)
        title, faction = title or self:Text(taskTitle), self:Number(factionID)
    end
    if not title then self:RequestMissing(id,false) end
    local mapID = isWorld and C_TaskQuest.GetQuestZoneID and self:Number(C_TaskQuest.GetQuestZoneID(id))
        or (location and location.mapID)
    if not self:ValidID(mapID) then mapID = location and location.mapID or nil end
    local x,y
    if isWorld and mapID and C_TaskQuest.GetQuestLocation then x,y = C_TaskQuest.GetQuestLocation(id,mapID) end
    if location and mapID == location.mapID then x,y = x or location.x, y or location.y end
    if not mapID and C_QuestLog.GetNextWaypoint then
        local nextMap, nx, ny = C_QuestLog.GetNextWaypoint(id)
        mapID,x,y = self:Number(nextMap),nx,ny
    end
    local map = mapID and self:MapInfo(mapID)
    local record = {questID=id,title=title or ("Quest " .. id .. " (loading...)"),kind="quest",isWorld=isWorld,
        inLog=self:True(C_QuestLog.IsOnQuest(id)),logIndex=info and info.questLogIndex,zoneID=mapID,
        zone=self:Text(map and map.name,location and location.zone or "Unknown zone"),x=self:Number(x),y=self:Number(y),
        factionID=faction,objectives={},watched=self.watched[id] == true,superTracked=id == self.superTracked,
        complete=self:True(C_QuestLog.ReadyForTurnIn(id)),worldType=tag and self:Number(tag.worldQuestType),
        elite=tag and self:True(tag.isElite) or false,tagName=tag and self:Text(tag.tagName,"World quest")}
    if isWorld then
        record.kind = "world"
        local seconds = C_TaskQuest.GetQuestTimeLeftSeconds and self:Number(C_TaskQuest.GetQuestTimeLeftSeconds(id))
        if seconds then
            if seconds <= 0 then return nil end
            record.expiresAt = GetTime() + seconds
        end
        if C_QuestLog.IsQuestFlaggedCompleted and self:True(C_QuestLog.IsQuestFlaggedCompleted(id)) then return nil end
    elseif info then
        if info.frequency == (Enum and Enum.QuestFrequency and Enum.QuestFrequency.Daily or 1) then record.kind="daily"
        elseif info.frequency == (Enum and Enum.QuestFrequency and Enum.QuestFrequency.Weekly or 2) then record.kind="weekly"
        elseif self:Number(info.campaignID,0) > 0 then record.kind="campaign"
        elseif self:True(info.isTask) then record.kind="bonus" end
    end
    local objectives = C_QuestLog.GetQuestObjectives(id) or {}
    local fulfilled, required = 0, 0
    for _, objective in ipairs(objectives) do
        local done, total = self:Number(objective.numFulfilled),self:Number(objective.numRequired)
        record.objectives[#record.objectives + 1] = {text=self:Text(objective.text,"Objective data unavailable"),finished=self:True(objective.finished),fulfilled=done,required=total}
        if done and total and total > 0 then fulfilled=fulfilled+math.min(done,total); required=required+total end
    end
    if required > 0 then record.progress = math.max(0,math.min(1,fulfilled/required)) end
    local distance, onContinent
    if C_QuestLog.GetDistanceSqToQuest then distance,onContinent = C_QuestLog.GetDistanceSqToQuest(id) end
    record.distance = self:True(onContinent) and self:Number(distance) or nil
    record.isLocal = mapID == self.currentZone or (info and self:True(info.isOnMap)) or false
    record.rewards = self:ReadRewards(id)
    if faction and C_Reputation and C_Reputation.GetFactionDataByID then
        local data = C_Reputation.GetFactionDataByID(faction)
        record.factionName = self:Text(data and data.name)
    end
    record.factionName = record.factionName or (faction and ("Faction " .. faction) or "No faction")
    return record
end

function Quests:Refresh()
    if self.scanning or not next(self.owners) then return end
    self.scanning,self.dirty = true,false
    self.currentZone = self:CurrentZone()
    self.watched = self:ReadWatches()
    self.superTracked = C_SuperTrack.GetSuperTrackedQuestID()
    self.records = {}
    local header = "Quests"
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info then
            if self:True(info.isHeader) then header=self:Text(info.title,"Quests")
            else
                local id=info.questID
                local record=self:ReadRecord(id,info,{zone=header})
                if record then self.records[id]=record end
            end
        end
    end
    for id in pairs(self.watched) do
        if not self.records[id] then
            local index=C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id)
            local info=index and index > 0 and C_QuestLog.GetInfo(index) or nil
            self.records[id]=self:ReadRecord(id,info)
        end
    end
    local maps, seen = {}, {}
    local function add(id)
        if self:ValidID(id) and not seen[id] then seen[id]=true; maps[#maps+1]=id end
    end
    add(self.currentZone)
    for _, entry in pairs(self.owners) do
        for _, id in ipairs(entry.maps and entry.maps() or {}) do add(id) end
    end
    self.scanTotal,self.scanDone,self.truncated = math.min(#maps,self.mapLimit),0,#maps > self.mapLimit
    local generation=self.generation
    self:Notify()
    local function batch()
        for _ = 1,4 do
            if generation ~= self.generation or not next(self.owners) then return end
            if self.scanDone >= self.scanTotal then break end
            self.scanDone=self.scanDone+1
            local mapID=maps[self.scanDone]
            for _, poi in ipairs(C_TaskQuest.GetQuestsOnMap(mapID) or {}) do
                local record=self:ReadRecord(poi.questID,nil,{mapID=mapID,x=poi.x,y=poi.y})
                if record and record.isWorld then
                    local previous=self.records[record.questID]
                    if not previous or not previous.inLog then self.records[record.questID]=record end
                end
            end
        end
        if generation ~= self.generation or not next(self.owners) then return end
        if self.scanDone < self.scanTotal then
            self:Notify()
            if generation == self.generation and next(self.owners) then self:Schedule(0.05,batch) end
        else
            self.scanning=false
            self:Notify()
            if self.dirty then self:RequestRefresh() end
        end
    end
    batch()
end
