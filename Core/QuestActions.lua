local _, NemUI = ...
local Quests = NemUI.Quests

function Quests:ActionRecord(id)
    if NemUI:IsInCombat() then return nil,"Quest tracking and map actions are unavailable during combat." end
    local record=self.records[id]
    if not record then return nil,"That quest is no longer in the current list." end
    if record.expiresAt and record.expiresAt <= GetTime() then return nil,"That world quest has expired." end
    if record.isWorld and C_TaskQuest.GetQuestTimeLeftSeconds then
        local seconds=self:Number(C_TaskQuest.GetQuestTimeLeftSeconds(id))
        if seconds and seconds <= 0 then return nil,"That world quest has expired." end
    end
    if self.removed[id] and self.removed[id] > GetTime() then return nil,"That quest has already been completed." end
    return record
end

function Quests:SetWatched(id, enabled)
    local record,err=self:ActionRecord(id)
    if not record then return false,err end
    local watched=self:ReadWatches()[id] == true
    if enabled ~= watched then
        local fn=record.isWorld and (enabled and C_QuestLog.AddWorldQuestWatch or C_QuestLog.RemoveWorldQuestWatch)
            or (enabled and C_QuestLog.AddQuestWatch or C_QuestLog.RemoveQuestWatch)
        if not fn then return false,"This client does not expose that tracking action." end
        local success
        if record.isWorld and enabled then success=fn(id,Enum and Enum.QuestWatchType and Enum.QuestWatchType.Manual or 1)
        else success=fn(id) end
        if success == false then return false,"The game could not change tracking (check the watch limit)." end
    end
    if not enabled and C_SuperTrack.GetSuperTrackedQuestID() == id then C_SuperTrack.SetSuperTrackedQuestID(0) end
    record.watched=enabled
    record.superTracked=C_SuperTrack.GetSuperTrackedQuestID() == id
    self:Notify(); self:RequestRefresh()
    return true
end

function Quests:Select(id)
    if not C_SuperTrack or not C_SuperTrack.SetSuperTrackedQuestID then return false,"Quest selection is unavailable." end
    local ok,err=self:SetWatched(id,true)
    if not ok then return false,err end
    C_SuperTrack.SetSuperTrackedQuestID(id)
    for questID,record in pairs(self.records) do record.superTracked=questID == id end
    self:Notify(); self:RequestRefresh()
    return true
end

function Quests:ToggleWatch(id)
    return self:SetWatched(id,not self:ReadWatches()[id])
end

function Quests:OpenMap(id)
    local record,err=self:ActionRecord(id)
    if not record then return false,err end
    if not WorldMapFrame and C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn("Blizzard_WorldMap") end
    if record.inLog and QuestMapFrame_OpenToQuestDetails then QuestMapFrame_OpenToQuestDetails(id)
    elseif WorldMapFrame and WorldMapFrame.SetMapID and record.zoneID then
        if ShowUIPanel then ShowUIPanel(WorldMapFrame) else WorldMapFrame:Show() end
        WorldMapFrame:SetMapID(record.zoneID)
    else return false,"Map data is unavailable for this quest." end
    if EventRegistry then EventRegistry:TriggerEvent("MapCanvas.PingQuestID",id) end
    return true
end

function Quests:SetWaypoint(id)
    local record,err=self:ActionRecord(id)
    if not record then return false,err end
    if not record.zoneID or not NemUI:IsPlainNumber(record.x) or not NemUI:IsPlainNumber(record.y)
        or record.x < 0 or record.x > 1 or record.y < 0 or record.y > 1 then return false,"Quest coordinates are unavailable." end
    if not C_Map.SetUserWaypoint or not C_Map.CanSetUserWaypointOnMap or not UiMapPoint
        or not UiMapPoint.CreateFromCoordinates or not C_SuperTrack.SetSuperTrackedUserWaypoint then return false,"Waypoints are unavailable on this client." end
    if not C_Map.CanSetUserWaypointOnMap(record.zoneID) then return false,"This map does not support waypoints." end
    local point=UiMapPoint.CreateFromCoordinates(record.zoneID,record.x,record.y)
    C_Map.SetUserWaypoint(point)
    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    return true
end

function Quests:Click(id, button)
    local shift=IsShiftKeyDown and IsShiftKeyDown()
    local ok,err
    if button == "RightButton" then
        if shift then ok,err=self:SetWaypoint(id) else ok,err=self:OpenMap(id) end
    elseif shift then ok,err=self:ToggleWatch(id)
    else ok,err=self:Select(id) end
    if not ok then NemUI:Print(err) end
    return ok,err
end
