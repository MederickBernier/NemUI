local _, NemUI = ...
local M,T=NemUI.Messages,NemUI.Tools
local Whispers={}
NemUI.Whispers=Whispers
local Transport={}
Transport.__index=Transport

function Whispers:Locked()
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        local ok,restricted=pcall(C_ChatInfo.InChatMessagingLockdown)
        return not ok or not T:Plain(restricted) or restricted ~= false
    end
    return false
end

function Whispers:Account(id)
    if self:Locked() or not T:ID(id) or not C_BattleNet or not C_BattleNet.GetAccountInfoByID then return end
    local info=C_BattleNet.GetAccountInfoByID(id)
    local identity=info and M:BattleTag(info.battleTag)
    if not identity or not T:ID(info.bnetAccountID) or info.bnetAccountID ~= id then return end
    identity.accountID=id
    return identity,info
end

function Whispers:Roster()
    if self:Locked() then return {} end
    local roster={}
    if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
        for i=1,math.min(200,T:Number(C_FriendList.GetNumFriends(),0)) do
            local info=C_FriendList.GetFriendInfoByIndex(i)
            local identity=info and M:Player(info.name)
            if identity then roster[#roster+1]=identity end
        end
    end
    if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
        for i=1,math.min(200,T:Number(BNGetNumFriends(),0)) do
            local info=C_BattleNet.GetFriendAccountInfo(i)
            local identity=info and M:BattleTag(info.battleTag)
            if identity and T:ID(info.bnetAccountID) then identity.accountID=info.bnetAccountID; roster[#roster+1]=identity end
        end
    end
    return roster
end

function Whispers:Resolve(identity)
    if identity.kind == "player" then return M:Player(identity.target) end
    for _,friend in ipairs(self:Roster()) do if friend.kind == "bnet" and friend.key == identity.key then return friend end end
end

function Whispers:New(module,model)
    return setmetatable({module=module,model=model,pending={},status={},seen={},seenOrder={},lastSend=-math.huge},Transport)
end

function Transport:Receive(event,text,sender,_,_,_,_,_,_,_,_,lineID,_,accountID)
    if Whispers:Locked() or not M:Text(text) or text == "" then return false end
    local direction=(event == "CHAT_MSG_WHISPER_INFORM" or event == "CHAT_MSG_BN_WHISPER_INFORM") and "out" or "in"
    local isBN=event == "CHAT_MSG_BN_WHISPER" or event == "CHAT_MSG_BN_WHISPER_INFORM"
    local identity=isBN and Whispers:Account(accountID) or (not isBN and M:Player(sender))
    if not identity then return false end
    if direction == "in" then
        if not isBN and C_FriendList and C_FriendList.IsIgnored and C_FriendList.IsIgnored(identity.target) then return false end
        if T:ID(lineID) and C_ChatInfo and C_ChatInfo.IsChatLineCensored and C_ChatInfo.IsChatLineCensored(lineID) then return false end
    end
    if T:ID(lineID) then
        local id=event .. ":" .. identity.key .. ":" .. lineID
        if self.seen[id] then return false end
        self.seen[id]=true; self.seenOrder[#self.seenOrder+1]=id
        if #self.seenOrder > 512 then self.seen[table.remove(self.seenOrder,1)]=nil end
    end
    local record=self.model:Append(identity,text,direction)
    if direction == "out" then
        local pending=self.pending[identity.key]
        if pending and pending.text == text then
            if record.draft == pending.text then self.model:SetDraft(record.key,"") end
            self.pending[identity.key]=nil
            self.status[identity.key]="Sent (game echo)."
        end
    end
    self.module:MessageChanged(record,direction)
    return true
end

function Transport:Send(key,text)
    if not self.module.enabled then return false,"Messenger is disabled." end
    if Whispers:Locked() then return false,"Chat is restricted here. Use Blizzard chat; your draft is kept." end
    if NemUI:IsInCombat() then return false,"Use Blizzard chat during combat; your draft is kept." end
    local record=self.model.conversations[key]
    if not record then return false,"Select a conversation first." end
    if not M:Text(text,255) or not text:find("%S") or text:find("[%c]") then return false,"Use one line of 1-255 bytes." end
    if self.pending[key] then return false,"Waiting for the game's outgoing echo. No duplicate was sent." end
    if GetTime()-self.lastSend < 0.5 then return false,"Wait a moment before sending again." end
    local identity=Whispers:Resolve(record)
    if not identity then return false,"That Battle.net friend is unavailable. Use Blizzard chat; your draft is kept." end
    local send
    if identity.kind == "player" then send=C_ChatInfo and C_ChatInfo.SendChatMessage else send=C_BattleNet and C_BattleNet.SendWhisper end
    if not send then return false,"Whisper sending is unavailable. Use Blizzard chat; your draft is kept." end
    local pending={text=text,at=GetTime()}
    self.pending[key]=pending; self.lastSend=GetTime()
    local ok,result
    if identity.kind == "player" then ok,result=pcall(send,text,"WHISPER",nil,identity.target)
    else ok,result=pcall(send,identity.accountID,text) end
    -- Native echoes can occur synchronously. Never include an API exception's text in diagnostics.
    if (not ok or result == false) and self.pending[key] == pending then
        self.pending[key]=nil; self.status[key]="Send was not accepted. Draft kept; check Blizzard chat."
        return false,self.status[key]
    end
    if self.pending[key] == pending then
        self.status[key]="Submitted; waiting for the game's echo."
        self.module:After(8,function(module)
            if self.pending[key] ~= pending then return end
            self.pending[key]=nil
            self.status[key]="No confirmation. Draft kept; check Blizzard chat before sending again."
            module:RequestRender()
        end)
    end
    self.module:RequestRender()
    return true
end

function Transport:NativeReply(key)
    local record=self.model.conversations[key]
    if not record then return false,"Select a conversation first." end
    local fn
    local target=record.target
    if record.kind == "player" then fn=ChatFrameUtil and ChatFrameUtil.SendTell or ChatFrame_SendTell
    else
        local identity=Whispers:Resolve(record)
        local info
        if identity then local _; _,info=Whispers:Account(identity.accountID) end
        target=info and M:Text(info.accountName,160)
        if not target then return false,"Use Blizzard's Battle.net whisper controls for this contact." end
        fn=ChatFrameUtil and ChatFrameUtil.SendBNetTell or ChatFrame_SendBNetTell
    end
    if not fn then return false,"Open the native chat whisper controls to reply." end
    -- This opens the native composer only. It does not transfer or send a draft.
    local ok=pcall(fn,target)
    return ok,not ok and "Open the native chat whisper controls to reply." or nil
end
