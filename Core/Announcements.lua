local _, NemUI = ...
local T=NemUI.Tools
local A={catalog={},byID={}}
NemUI.Announcements=A
A.stages={start="Cast started",success="Cast succeeded",channel="Channel started",effect="Verified effect"}
A.channels={DEFAULT=true,LOCAL=true,AUTO=true,PARTY=true,RAID=true,INSTANCE_CHAT=true}
A.tokens={spell=true,link=true,target=true,player=true,stage=true,spellID=true}

local function add(class,id,name,kind,stage)
    local entry={class=class,id=id,name=name,kind=kind,stage=stage or "success"}
    A.catalog[#A.catalog+1]=entry; A.byID[id]=entry
end
add("WARRIOR",355,"Taunt","utility")
add("WARRIOR",6552,"Pummel","interrupt")
add("WARRIOR",97462,"Rallying Cry","defensive")
add("WARRIOR",23920,"Spell Reflection","defensive")
add("WARRIOR",3411,"Intervene","utility")
add("WARRIOR",871,"Shield Wall","defensive")
add("WARRIOR",12975,"Last Stand","defensive")
add("WARRIOR",184364,"Enraged Regeneration","defensive")
add("WARRIOR",6673,"Battle Shout","utility")
add("DRUID",20484,"Rebirth","resurrection","start")
add("DRUID",50769,"Revive","resurrection","start")
add("DRUID",212040,"Revitalize","resurrection","start")
add("DRUID",29166,"Innervate","utility")
add("DRUID",106898,"Stampeding Roar","utility")
add("DRUID",106839,"Skull Bash","interrupt")
add("DRUID",78675,"Solar Beam","interrupt")
add("DRUID",2908,"Soothe","dispel")
add("DRUID",2782,"Remove Corruption","dispel")
add("DRUID",88423,"Nature's Cure","dispel")
add("DRUID",102342,"Ironbark","defensive")
add("DRUID",740,"Tranquility","healing","channel")
add("PRIEST",2006,"Resurrection","resurrection","start")
add("PRIEST",212036,"Mass Resurrection","resurrection","start")
add("PRIEST",10060,"Power Infusion","utility")
add("PRIEST",73325,"Leap of Faith","utility")
add("PRIEST",33206,"Pain Suppression","defensive")
add("PRIEST",47788,"Guardian Spirit","defensive")
add("PRIEST",62618,"Power Word: Barrier","defensive")
add("PRIEST",64843,"Divine Hymn","healing","channel")
add("PRIEST",64901,"Symbol of Hope","utility","channel")
add("PRIEST",527,"Purify","dispel")
add("PRIEST",528,"Dispel Magic","dispel")
add("PRIEST",32375,"Mass Dispel","dispel")
add("PRIEST",15487,"Silence","interrupt")

function A:Text(value,limit)
    return T:Plain(value) and type(value) == "string" and #value <= (limit or 255) and not value:find("[%c]") and value or nil
end

function A:DefaultSpell(entry)
    return {enabled=false,stage=entry and entry.stage or "success",channel="DEFAULT",template="{stage}: {spell}.",requireTarget=false,minInterval=5}
end

function A:SpellOptions(options,id)
    return NemUI:Merge(self:DefaultSpell(self.byID[id]),options.spells[tostring(id)] or {})
end

function A:ValidateTemplate(value)
    if not self:Text(value,180) or not value:find("%S") or value:find("|",1,true) then return false,"Use a single-line template of 1-180 bytes without | markup." end
    local rest=value:gsub("{([%a]+)}",function(token) return self.tokens[token] and "" or "{" .. token .. "}" end)
    if rest:find("[{}]") then return false,"Unknown or malformed placeholder. Use {spell}, {link}, {target}, {player}, {stage} or {spellID}." end
    return true
end

function A:Render(template,values)
    local valid,err=self:ValidateTemplate(template)
    if not valid then return nil,err end
    local missing=false
    local text=template:gsub("{([%a]+)}",function(token)
        local value=values[token]
        if not self:Text(value) or value == "" then missing=true; return "" end
        return value
    end)
    if missing then return nil,"A requested substitution is unavailable; nothing was announced." end
    if #text > 255 then return nil,"Expanded announcement exceeds 255 bytes; nothing was announced." end
    return text
end

function A:Metadata(id)
    if not T:ID(id) or not C_Spell or not C_Spell.GetSpellName then return nil,"Spell metadata is unavailable." end
    local ok,name=pcall(C_Spell.GetSpellName,id)
    name=ok and self:Text(name,160)
    if not name or name == "" then return nil,"Spell metadata is unavailable." end
    local override=id
    if C_Spell.GetOverrideSpell then
        local success,value=pcall(C_Spell.GetOverrideSpell,id)
        if success and T:ID(value) then override=value end
    end
    local known=C_SpellBook and C_SpellBook.IsSpellKnown
    if not known then return nil,"The spellbook capability check is unavailable." end
    local success,value=pcall(known,id)
    if not success or not T:Plain(value) or type(value) ~= "boolean" then return nil,"Spellbook capability is unavailable in the current context." end
    local isKnown=value
    if not isKnown and override ~= id then
        success,value=pcall(known,override)
        if not success or not T:Plain(value) or type(value) ~= "boolean" then return nil,"Spellbook capability is unavailable in the current context." end
        isKnown=value
    end
    return {id=id,name=name,override=override,known=isKnown}
end

function A:Capability(id,options)
    local entry=self.byID[id]
    local _,class=UnitClass("player")
    class=self:Text(class,30)
    if not class then return false,"Player class information is unavailable." end
    if entry and entry.class ~= class then return false,"This catalogue entry belongs to another class." end
    local metadata,err=self:Metadata(id)
    if not metadata then return false,err end
    if not metadata.known then return false,"Not learned in the current specialization." end
    if options.stage == "effect" then return false,"Verified interrupt/dispel/resurrection effects are unavailable; a cast is not proof of an outcome." end
    if not self.stages[options.stage] then return false,"Unsupported announcement event." end
    return true,"Available for accessible player cast events; current context restrictions still apply.",metadata
end

function A:Entries(options,class)
    local entries,seen={},{}
    for _,entry in ipairs(self.catalog) do if not class or entry.class == class then entries[#entries+1]=entry; seen[entry.id]=true end end
    for key in pairs(options.spells) do
        local id=tonumber(key)
        if not self.byID[id] and not seen[id] then
            local metadata=self:Metadata(id)
            entries[#entries+1]={id=id,name=metadata and metadata.name or ("Spell " .. id),kind="custom",class="CUSTOM"}
        end
    end
    table.sort(entries,function(a,b) if a.name ~= b.name then return a.name < b.name end; return a.id < b.id end)
    return entries
end
