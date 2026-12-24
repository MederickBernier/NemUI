function GetServerTime() return 1800000000+math.floor(Test.now) end
Test.whisperSends={}; Test.nativeReplies={}; Test.bnFriends={{bnetAccountID=42,battleTag="Friend#1234",accountName="PRIVATE_REAL_NAME",isFriend=true}}
C_ChatInfo={
    InChatMessagingLockdown=function() return Test.chatLocked == true end,
    IsChatLineCensored=function(lineID) return Test.censoredLine == lineID end,
    SendChatMessage=function(text,kind,language,target)
        assert(not Test.chatLocked and not Test.combat)
        if Test.sendError then error("PRIVATE_API_ERROR " .. text) end
        Test.whisperSends[#Test.whisperSends+1]={text=text,target=target,kind=kind}
        if Test.syncEcho then Test:Whisper("CHAT_MSG_WHISPER_INFORM",text,target,501) end
        return not Test.sendRejected
    end,
}
C_BattleNet={
    GetAccountInfoByID=function(id) for _,friend in ipairs(Test.bnFriends) do if friend.bnetAccountID == id then return friend end end end,
    GetFriendAccountInfo=function(index) return Test.bnFriends[index] end,
    SendWhisper=function(id,text)
        assert(not Test.chatLocked and not Test.combat)
        if Test.sendError then error("PRIVATE_API_ERROR " .. text) end
        Test.whisperSends[#Test.whisperSends+1]={text=text,accountID=id,kind="bnet"}
        return not Test.sendRejected
    end,
}
function BNGetNumFriends() return #Test.bnFriends end
C_FriendList={GetNumFriends=function() return 1 end,GetFriendInfoByIndex=function(index) if index == 1 then return {name="Alice"} end end,
    IsIgnored=function(target) return Test.ignoredPlayer == target end}
ChatFrameUtil={SendTell=function(target) Test.nativeReplies[#Test.nativeReplies+1]={kind="player",target=target} end,
    SendBNetTell=function(target) Test.nativeReplies[#Test.nativeReplies+1]={kind="bnet",target=target} end}
function Test:Whisper(event,text,sender,lineID,accountID)
    self:Fire(event,text,sender,"","","","",0,0,"",0,lineID or 0,"",accountID or 0)
end
date=os.date
local Frame=getmetatable(UIParent).__index
function Frame:SetFading(value) self.fading=value end
function Frame:SetMaxLines(value) self.maxLines=value end
function Frame:SetIndentedWordWrap(value) self.indented=value end
function Frame:SetHyperlinksEnabled(value) self.hyperlinks=value end
function Frame:Clear() self.lines={} end
function Frame:AddMessage(value,...) self.lines=self.lines or {}; self.lines[#self.lines+1]=value end
function Frame:AtBottom() return (self.scrollOffset or 0) == 0 end
function Frame:GetScrollOffset() return self.scrollOffset or 0 end
function Frame:SetScrollOffset(value) self.scrollOffset=math.max(0,value) end
function Frame:ScrollToBottom() self.scrollOffset=0 end
function Frame:ScrollUp() self.scrollOffset=(self.scrollOffset or 0)+1 end
function Frame:ScrollDown() self.scrollOffset=math.max(0,(self.scrollOffset or 0)-1) end
SOUNDKIT={TELL_MESSAGE=3081}
function PlaySound(id,channel) Test.playedSounds=(Test.playedSounds or 0)+1 end
function SetItemRef(link) Test.openedLink=link end
