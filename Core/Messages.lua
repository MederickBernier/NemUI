local _, NemUI = ...
local T=NemUI.Tools
local Messages={instances={},maxContacts=50,maxBytes=262144,maxText=2048}
NemUI.Messages=Messages
local Model={}
Model.__index=Model

function Messages:Text(value,maxBytes)
    return T:Plain(value) and type(value) == "string" and #value <= (maxBytes or self.maxText) and not value:find("%z") and value or nil
end

function Messages:Player(value)
    value=self:Text(value,160)
    if not value then return end
    value=value:match("^%s*(.-)%s*$")
    local name,realm=value:match("^([^%-]+)%-(.+)$")
    name=name or value; realm=realm or GetNormalizedRealmName()
    if name == "" or #name > 48 or name:find("[%s%c|#:/%[%]\\]") or not self:Text(realm,100) or realm == "" or realm:find("[%c|#:/%[%]\\]") then return end
    realm=realm:gsub("%s","")
    local target=name .. "-" .. realm
    return {key="player:" .. name:lower() .. "-" .. realm:lower():gsub("%-",""),kind="player",target=target,label=target}
end

function Messages:BattleTag(value)
    value=self:Text(value,96)
    if not value or not value:match("^[^%s%c|#:/%[%]\\]+#%d+$") then return end
    return {key="bnet:" .. value:lower(),kind="bnet",target=value,label=value}
end

function Messages:Identity(kind,target)
    if kind == "player" then return self:Player(target) elseif kind == "bnet" then return self:BattleTag(target) end
end

function Messages:ValidateDB(db)
    if db == nil then return true end
    if type(db) ~= "table" or db.schemaVersion ~= 1 or type(db.characters) ~= "table" then return false,"Messenger history has an unsupported format; the original data was retained." end
    local characters=0
    for key,data in pairs(db.characters) do
        characters=characters+1
        if characters > 100 or not self:Text(key,160) or type(data) ~= "table" or type(data.conversations) ~= "table" then return false,"Messenger history is invalid; the original data was retained." end
        local contacts,total=0,0
        for id,conversation in pairs(data.conversations) do
            contacts=contacts+1
            if contacts > self.maxContacts or type(conversation) ~= "table" then return false,"Messenger history exceeds its contact limit; the original data was retained." end
            local identity=self:Identity(conversation.kind,conversation.target)
            if not identity or identity.key ~= id or type(conversation.messages) ~= "table" or not self:Text(conversation.draft or "",255) then return false,"Messenger history is invalid; the original data was retained." end
            local count=0
            for index,message in pairs(conversation.messages) do
                count=count+1
                if count > 200 or not T:ID(index) or index > 200 or type(message) ~= "table" or not self:Text(message.text)
                    or (message.direction ~= "in" and message.direction ~= "out") or not NemUI:IsPlainNumber(message.at) or message.at < 0 or message.at > GetServerTime()+86400 then return false,"Messenger messages are invalid; the original data was retained." end
                total=total+#message.text
            end
            if count ~= #conversation.messages or total > self.maxBytes then return false,"Messenger history exceeds its bounds; the original data was retained." end
            if conversation.unread ~= nil and (not NemUI:IsPlainNumber(conversation.unread) or conversation.unread < 0 or conversation.unread > 999 or conversation.unread % 1 ~= 0) then return false,"Messenger unread state is invalid; the original data was retained." end
        end
    end
    return true
end

function Messages:Open(characterKey,options)
    local valid,err=self:ValidateDB(NemUIChatDB)
    if not valid then return nil,err end
    local model=self.instances[characterKey]
    if not model then
        model=setmetatable({characterKey=characterKey,conversations={},sequence=0},Model)
        local saved=NemUIChatDB and NemUIChatDB.characters[characterKey]
        for key,entry in pairs(saved and saved.conversations or {}) do
            local identity=self:Identity(entry.kind,entry.target)
            identity.messages={}; identity.draft=entry.draft or ""; identity.unread=entry.unread or 0; identity.lastAt=0
            for _,message in ipairs(entry.messages) do
                model.sequence=model.sequence+1
                identity.messages[#identity.messages+1]={id=model.sequence,text=message.text,at=message.at,direction=message.direction}
                identity.lastAt=math.max(identity.lastAt,message.at)
            end
            model.conversations[key]=identity
        end
        self.instances[characterKey]=model
    end
    model.options=NemUI:Copy(options); model:Prune(); model:Save()
    return model
end

function Model:Ensure(identity)
    local record=self.conversations[identity.key]
    if not record then
        record={key=identity.key,kind=identity.kind,target=identity.target,label=identity.label,messages={},draft="",unread=0,lastAt=GetServerTime()}
        self.conversations[record.key]=record
    end
    return record
end

function Model:Append(identity,text,direction,at)
    if not Messages:Text(text) or text == "" or (direction ~= "in" and direction ~= "out") then return end
    local record=self:Ensure(identity)
    self.sequence=self.sequence+1
    record.messages[#record.messages+1]={id=self.sequence,text=text,direction=direction,at=at or GetServerTime()}
    record.lastAt=at or GetServerTime()
    if direction == "in" then record.unread=math.min(999,record.unread+1) end
    self:Prune()
    return record
end

function Model:SetDraft(key,text)
    local record=self.conversations[key]
    if not record or not Messages:Text(text,255) then return false end
    record.draft=text
    return true
end

function Model:MarkRead(key)
    if self.conversations[key] then self.conversations[key].unread=0 end
end

function Model:Unread()
    local count=0; for _,record in pairs(self.conversations) do count=count+record.unread end
    return count
end

function Model:List(search,roster)
    search=(search or ""):lower()
    local records,seen={},{}
    local function add(record)
        if seen[record.key] then return end
        seen[record.key]=true
        local matches=search == "" or record.label:lower():find(search,1,true)
        if not matches then for _,message in ipairs(record.messages or {}) do if message.text:lower():find(search,1,true) then matches=true; break end end end
        if matches then records[#records+1]=record end
    end
    for _,record in pairs(self.conversations) do add(record) end
    for _,identity in ipairs(roster or {}) do add(identity) end
    table.sort(records,function(a,b)
        if ((a.unread or 0)>0) ~= ((b.unread or 0)>0) then return (a.unread or 0)>0 end
        if (a.lastAt or 0) ~= (b.lastAt or 0) then return (a.lastAt or 0)>(b.lastAt or 0) end
        return a.key < b.key
    end)
    return records
end

function Model:Prune()
    local now=GetServerTime()
    local cutoff=now-self.options.retentionDays*86400
    local bytes,all=0,{}
    for key,record in pairs(self.conversations) do
        local kept={}
        for _,message in ipairs(record.messages) do if message.at >= cutoff then kept[#kept+1]=message end end
        while #kept > self.options.maxMessages do table.remove(kept,1) end
        record.messages=kept; record.unread=math.min(record.unread,#kept)
        record.lastAt=#kept>0 and kept[#kept].at or record.lastAt
        for _,message in ipairs(kept) do bytes=bytes+#message.text end
        if #kept == 0 and record.draft == "" and record.lastAt < cutoff then self.conversations[key]=nil
        else all[#all+1]=record end
    end
    table.sort(all,function(a,b)
        if (a.draft ~= "") ~= (b.draft ~= "") then return a.draft == "" end
        if a.lastAt ~= b.lastAt then return a.lastAt < b.lastAt end
        return a.key < b.key
    end)
    while #all > Messages.maxContacts do
        local removed=table.remove(all,1)
        for _,message in ipairs(removed.messages) do bytes=bytes-#message.text end
        self.conversations[removed.key]=nil
    end
    while bytes > Messages.maxBytes do
        local oldest
        for _,record in ipairs(all) do if record.messages[1] and (not oldest or record.messages[1].at < oldest.messages[1].at) then oldest=record end end
        if not oldest then break end
        bytes=bytes-#oldest.messages[1].text; table.remove(oldest.messages,1); oldest.unread=math.min(oldest.unread,#oldest.messages)
    end
end

function Model:Save()
    self:Prune()
    if not self.options.persistHistory then
        if NemUIChatDB then NemUIChatDB.characters[self.characterKey]=nil end
        return
    end
    NemUIChatDB=NemUIChatDB or {schemaVersion=1,characters={}}
    local saved={conversations={}}
    for key,record in pairs(self.conversations) do
        local copy={kind=record.kind,target=record.target,messages={},unread=record.unread}
        for _,message in ipairs(record.messages) do copy.messages[#copy.messages+1]={text=message.text,direction=message.direction,at=message.at} end
        if self.options.saveDrafts then copy.draft=record.draft end
        saved.conversations[key]=copy
    end
    NemUIChatDB.characters[self.characterKey]=saved
end

function Model:Clear(key)
    if key then self.conversations[key]=nil else self.conversations={} end
    self:Save()
end

function Messages:ClearCharacter(key)
    local valid,err=self:ValidateDB(NemUIChatDB)
    if not valid then return false,err end
    if self.instances[key] then self.instances[key]:Clear() end
    if NemUIChatDB then NemUIChatDB.characters[key]=nil end
    return true
end

function Messages:ApplyPrivacy(key,options)
    if not options then return true end
    local valid,err=self:ValidateDB(NemUIChatDB)
    if not valid then return false,err end -- Unknown/corrupt history never blocks the core or gets overwritten.
    local model=self.instances[key]
    if model then model.options=NemUI:Copy(options); model:Save()
    elseif NemUIChatDB and not options.persistHistory then NemUIChatDB.characters[key]=nil
    elseif NemUIChatDB and NemUIChatDB.characters[key] then
        -- Apply retention and draft privacy on login/profile changes even with the UI module off.
        return self:Open(key,options) ~= nil
    end
    return true
end
