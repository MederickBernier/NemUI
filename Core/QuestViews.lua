local _, NemUI = ...
local Quests = NemUI.Quests
Quests.kindNames={campaign="Campaign",daily="Dailies",weekly="Weeklies",quest="Quests",bonus="Bonus objectives",world="World quests"}
local rank={campaign=1,daily=2,weekly=3,quest=4,bonus=5,world=6}

function Quests:TimeText(record)
    if not record.expiresAt then return "Time --" end
    local seconds=math.max(0,record.expiresAt-GetTime())
    if seconds < 60 then return "<1m" end
    if seconds < 3600 then return math.ceil(seconds/60) .. "m" end
    if seconds < 86400 then return string.format("%dh %dm",math.floor(seconds/3600),math.floor(seconds%3600/60)) end
    return string.format("%dd %dh",math.floor(seconds/86400),math.floor(seconds%86400/3600))
end

function Quests:Sorted(records, sort)
    table.sort(records,function(a,b)
        if a.superTracked ~= b.superTracked and sort == "distance" then return a.superTracked end
        if sort == "distance" then
            local ad,bd=a.distance or math.huge,b.distance or math.huge
            if ad ~= bd then return ad < bd end
        elseif sort == "time" then
            local at,bt=a.expiresAt or math.huge,b.expiresAt or math.huge
            if at ~= bt then return at < bt end
        elseif sort == "zone" and a.zone ~= b.zone then return a.zone < b.zone
        elseif sort == "reward" then
            if a.rewards.sortKey ~= b.rewards.sortKey then return a.rewards.sortKey < b.rewards.sortKey end
            if a.rewards.amount ~= b.rewards.amount then return a.rewards.amount > b.rewards.amount end
        elseif sort == "log" then
            local ai,bi=a.logIndex or math.huge,b.logIndex or math.huge
            if ai ~= bi then return ai < bi end
        end
        if a.title ~= b.title then return a.title < b.title end
        return a.questID < b.questID
    end)
    return records
end

function Quests:TrackerRows(options, collapsed)
    local groups,keys={},{}
    for _,record in pairs(self.records) do
        local alive=not record.expiresAt or record.expiresAt > GetTime()
        local include=record.inLog or record.watched or (options.nearbyWorld and record.isWorld and record.isLocal)
        if options.watchedOnly and not record.watched and not (options.nearbyWorld and record.isWorld and record.isLocal) then include=false end
        if record.isWorld and not options.showWorld then include=false end
        if options.currentZone and not record.isLocal then include=false end
        if options.completed == "hide" and record.complete then include=false end
        if options.completed == "only" and not record.complete then include=false end
        if include and alive then
            local key=options.groupBy == "zone" and record.zone or (options.groupBy == "none" and "Objectives" or record.kind)
            if not groups[key] then groups[key]={}; keys[#keys+1]=key end
            groups[key][#groups[key]+1]=record
        end
    end
    table.sort(keys,function(a,b)
        if options.groupBy == "kind" then return (rank[a] or 99) < (rank[b] or 99) end
        return a < b
    end)
    local rows,count={},0
    for _,key in ipairs(keys) do
        local entries=self:Sorted(groups[key],options.sort)
        rows[#rows+1]={header=true,key=key,title=self.kindNames[key] or key,count=#entries,collapsed=collapsed and collapsed[key]}
        count=count+#entries
        if not (collapsed and collapsed[key]) then for _,record in ipairs(entries) do rows[#rows+1]={record=record} end end
    end
    return rows,count
end

function Quests:WorldRows(options, search)
    local rows,allowed={},{}
    for _,mapID in ipairs(self:MapsFor(options.scope)) do allowed[mapID]=true end
    search=(search or ""):lower()
    for _,record in pairs(self.records) do
        local include=record.isWorld and (not record.expiresAt or record.expiresAt > GetTime())
        if not allowed[record.zoneID] then include=false end
        if options.reward ~= "all" and not record.rewards.categories[options.reward] then include=false end
        if options.zoneID > 0 and options.zoneID ~= record.zoneID then include=false end
        if options.factionID > 0 and options.factionID ~= record.factionID then include=false end
        if options.trackedOnly and not record.watched then include=false end
        if options.questType == "elite" and not record.elite then include=false end
        if options.questType == "normal" and record.elite then include=false end
        if search ~= "" then
            local haystack=(record.title .. " " .. record.zone .. " " .. record.factionName .. " " .. record.rewards.summary):lower()
            if not haystack:find(search,1,true) then include=false end
        end
        if include then rows[#rows+1]=record end
    end
    return self:Sorted(rows,options.sort)
end

function Quests:Tooltip(frame,record)
    GameTooltip:SetOwner(frame,"ANCHOR_LEFT")
    GameTooltip:AddLine(record.title)
    GameTooltip:AddLine(record.zone,0.7,0.7,0.7)
    for _,objective in ipairs(record.objectives) do GameTooltip:AddLine(objective.text,1,1,1,true) end
    GameTooltip:AddLine(record.rewards.summary,0.9,0.8,0.5,true)
    if record.isWorld then GameTooltip:AddLine(self:TimeText(record),0.7,0.8,1) end
    GameTooltip:AddLine("Left: select / Shift-left: track or untrack",0.65,0.65,0.65)
    GameTooltip:AddLine("Right: map / Shift-right: waypoint",0.65,0.65,0.65)
    GameTooltip:Show()
end
