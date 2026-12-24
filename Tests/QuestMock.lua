Test.now=0
function GetTime() return Test.now end
function MouseIsOver(frame) return Test.mouseOver == frame end
function Test:Advance(seconds)
    local finish=self.now+seconds
    local callbacks=0
    while true do
        local nextTimer
        for _,timer in ipairs(self.timers) do
            if not timer.cancelled and not timer.fired and timer.due <= finish
                and (not nextTimer or timer.due < nextTimer.due) then nextTimer=timer end
        end
        if not nextTimer then break end
        callbacks=callbacks+1; assert(callbacks < 10000,"Timer loop")
        self.now=nextTimer.due; nextTimer.fired=true; nextTimer.callback()
    end
    self.now=finish
end
Enum={QuestFrequency={Daily=1,Weekly=2},QuestWatchType={Manual=1},UIMapType={World=1,Continent=2,Zone=3},QuestTagType={PvP=3,PetBattle=4,Profession=2,Dungeon=5}}
Test.mapInfos={
    [1]={mapID=1,name="World",mapType=1,parentMapID=0},
    [10]={mapID=10,name="Continent A",mapType=2,parentMapID=1},
    [20]={mapID=20,name="Continent B",mapType=2,parentMapID=1},
    [100]={mapID=100,name="Local Zone",mapType=3,parentMapID=10},
    [101]={mapID=101,name="Next Zone",mapType=3,parentMapID=10},
    [200]={mapID=200,name="Other Zone",mapType=3,parentMapID=20},
}
C_Map.GetMapInfo=function(id) return Test.mapInfos[id] end
C_Map.GetMapChildrenInfo=function(root,mapType,recursive)
    local children={}
    for id,info in pairs(Test.mapInfos) do
        local current=info.parentMapID
        for _=1,15 do
            if current == root then if not mapType or info.mapType == mapType then children[#children+1]=info end; break end
            if not recursive or not Test.mapInfos[current] then break end
            current=Test.mapInfos[current].parentMapID
        end
    end
    return children
end
Test.quests={
    [1001]={title="A regular quest",mapID=100,onQuest=true,distance=400,objectives={{text="Collect 2/5",type="item",numFulfilled=2,numRequired=5,finished=false}}},
    [1002]={title="Daily work",mapID=100,onQuest=true,frequency=1,distance=100,objectives={{text="Daily 0/1",numFulfilled=0,numRequired=1,finished=false}}},
    [1003]={title="Weekly work",mapID=101,onQuest=true,frequency=2,complete=true,objectives={{text="Weekly complete",numFulfilled=1,numRequired=1,finished=true}}},
    [1004]={title="Hidden bookkeeping",mapID=100,onQuest=true,hidden=true,objectives={}},
    [2001]={title="Gold world quest",mapID=100,world=true,factionID=11,timeLeft=3600,money=123400,worldType=1,objectives={{text="Defeat 1/3",numFulfilled=1,numRequired=3,finished=false}}},
    [2002]={title="Currency world quest",mapID=101,world=true,factionID=22,timeLeft=7200,elite=true,worldType=2,currencies={{name="Token",currencyID=5,totalRewardAmount=50}},objectives={}},
    [2003]={title="Distant world quest",mapID=200,world=true,timeLeft=4000,worldType=1,items={{name="Reward sword",count=1,itemID=555}},objectives={}},
}
Test.questLog={0,1001,1002,1003,1004}
Test.questItems={}
QuestUtil={QuestShowsItemByIndex=function(index) return Test.questItems[Test.questLog[index]] == true end}
Test.questWatches={1001}; Test.worldWatches={2001}; Test.superQuest=0
Test.mapQuests={
    [10]={{questID=2001,x=0.4,y=0.5}},
    [100]={{questID=2001,x=0.4,y=0.5}},
    [101]={{questID=2002,x=0.2,y=0.3}},
    [200]={{questID=2003,x=0.6,y=0.7}},
}
local function q(id) return Test.quests[id] or {} end
C_QuestLog={
    GetNumQuestLogEntries=function() return #Test.questLog end,
    GetInfo=function(index)
        local id=Test.questLog[index]
        if id == nil then return nil end
        if id == 0 then return {isHeader=true,title="Local header"} end
        local quest=q(id)
        return {questID=id,questLogIndex=index,title=not quest.noTitle and quest.title or nil,isHidden=quest.hidden,
            isOnMap=quest.mapID == 100,frequency=quest.frequency,campaignID=quest.campaignID}
    end,
    GetTitleForQuestID=function(id) if not q(id).noTitle then return q(id).title end end,
    GetQuestTagInfo=function(id) if q(id).world then return {worldQuestType=q(id).worldType or 1,isElite=q(id).elite,tagName="World quest"} end end,
    IsWorldQuest=function(id) return q(id).world == true end,
    IsOnQuest=function(id) return q(id).onQuest == true end,
    ReadyForTurnIn=function(id) return q(id).complete == true end,
    IsQuestFlaggedCompleted=function(id) return q(id).turnedIn == true end,
    GetQuestObjectives=function(id) return q(id).objectives end,
    GetDistanceSqToQuest=function(id) return q(id).distance,q(id).distance ~= nil end,
    GetNextWaypoint=function(id) return q(id).mapID,0.5,0.5 end,
    GetNumQuestWatches=function() return #Test.questWatches end,
    GetQuestIDForQuestWatchIndex=function(i) return Test.questWatches[i] end,
    GetNumWorldQuestWatches=function() return #Test.worldWatches end,
    GetQuestIDForWorldQuestWatchIndex=function(i) return Test.worldWatches[i] end,
    GetLogIndexForQuestID=function(id) for i,value in ipairs(Test.questLog) do if value == id then return i end end end,
    GetQuestRewardCurrencies=function(id) return q(id).currencies or {} end,
    RequestLoadQuestByID=function(id) Test.dataRequests=(Test.dataRequests or 0)+1 end,
}
local function watch(list,id)
    if Test.watchFailure then return false end
    for _,value in ipairs(list) do if value == id then return true end end
    list[#list+1]=id; Test:Fire("QUEST_WATCH_LIST_CHANGED",id,true); return true
end
local function unwatch(list,id)
    for i=#list,1,-1 do if list[i] == id then table.remove(list,i) end end
    Test:Fire("QUEST_WATCH_LIST_CHANGED",id,false); return true
end
C_QuestLog.AddQuestWatch=function(id) return watch(Test.questWatches,id) end
C_QuestLog.AddWorldQuestWatch=function(id) return watch(Test.worldWatches,id) end
C_QuestLog.RemoveQuestWatch=function(id) return unwatch(Test.questWatches,id) end
C_QuestLog.RemoveWorldQuestWatch=function(id) return unwatch(Test.worldWatches,id) end
C_TaskQuest={
    GetQuestInfoByQuestID=function(id) return not q(id).noTitle and q(id).title or nil,q(id).factionID end,
    GetQuestZoneID=function(id) return q(id).mapID end,
    GetQuestLocation=function(id,mapID) return 0.4,0.5 end,
    GetQuestTimeLeftSeconds=function(id) return q(id).timeLeft end,
    GetQuestsOnMap=function(mapID) return Test.mapQuests[mapID] end,
    RequestPreloadRewardData=function(id) Test.rewardRequests=(Test.rewardRequests or 0)+1 end,
}
C_SuperTrack={GetSuperTrackedQuestID=function() return Test.superQuest end,SetSuperTrackedQuestID=function(id) Test.superQuest=id end,
    SetSuperTrackedUserWaypoint=function(value) Test.superWaypoint=value end}
C_Reputation={GetFactionDataByID=function(id) return {name=id == 11 and "Faction A" or "Faction B"} end}
function HaveQuestRewardData(id) return not q(id).rewardsMissing end
function GetNumQuestLogRewards(id) return #(q(id).items or {}) end
function GetQuestLogRewardInfo(i,id) local item=q(id).items[i]; return item.name,1,item.count,1,true,item.itemID end
function GetQuestLogRewardMoney(id) return q(id).money or 0 end
function GetQuestLogRewardXP(id) return q(id).xp or 0 end
function IsShiftKeyDown() return Test.shift == true end
WorldMapFrame=CreateFrame("Frame","WorldMapFrame",UIParent)
WorldMapFrame:Hide(); WorldMapFrame.mapID=100
function WorldMapFrame:GetMapID() return self.mapID end
function WorldMapFrame:SetMapID(id) self.mapID=id end
function ShowUIPanel(frame) frame:Show() end
function QuestMapFrame_OpenToQuestDetails(id) Test.openedQuest=id; WorldMapFrame:Show() end
ObjectiveTrackerFrame=CreateFrame("Frame","ObjectiveTrackerFrame",UIParent)
QuestObjectiveTracker={HasContents=function() return true end}
WorldQuestObjectiveTracker={HasContents=function() return false end}
ObjectiveTrackerFrame.modules={QuestObjectiveTracker,WorldQuestObjectiveTracker}
function ObjectiveTrackerFrame:Update() end
UiMapPoint={CreateFromCoordinates=function(id,x,y) return {uiMapID=id,position={x=x,y=y}} end}
C_Map.CanSetUserWaypointOnMap=function(id) return not Test.noWaypoints end
C_Map.SetUserWaypoint=function(point) Test.waypoint=point end
