local _, NemUI = ...
local C,T={groups={"attributes","secondary","defense","general"}},NemUI.Tools
NemUI.Character=C
C.slots={{1,"Head"},{2,"Neck"},{3,"Shoulders"},{15,"Back"},{5,"Chest"},{9,"Wrists"},{10,"Hands"},{6,"Waist"},{7,"Legs"},
    {8,"Feet"},{11,"Finger 1"},{12,"Finger 2"},{13,"Trinket 1"},{14,"Trinket 2"},{16,"Main hand"},{17,"Off hand"},{4,"Shirt"},{19,"Tabard"}}
C.modifiers={{"ITEM_MOD_STRENGTH_SHORT","Strength"},{"ITEM_MOD_AGILITY_SHORT","Agility"},{"ITEM_MOD_INTELLECT_SHORT","Intellect"},
    {"ITEM_MOD_STAMINA_SHORT","Stamina"},{"ITEM_MOD_CRIT_RATING_SHORT","Crit rating"},{"ITEM_MOD_HASTE_RATING_SHORT","Haste rating"},
    {"ITEM_MOD_MASTERY_RATING_SHORT","Mastery rating"},{"ITEM_MOD_VERSATILITY","Versatility rating"},
    {"ITEM_MOD_AVOIDANCE_SHORT","Avoidance rating"},{"ITEM_MOD_LIFESTEAL_SHORT","Leech rating"},{"ITEM_MOD_SPEED_SHORT","Speed rating"},{"RESISTANCE0_NAME","Armor"}}
local function pack(...) return {n=select("#",...),...} end

-- Drop API exception text and secret return values before inspecting them.
function C:Call(fn,...)
    if type(fn) ~= "function" then return {ok=false} end
    local out=pack(pcall(fn,...)); if not out[1] then return {ok=false} end
    local result={ok=true,n=out.n-1}
    for i=2,out.n do
        if T:Plain(out[i]) then result[i-1]=out[i] else result.secret=true end
    end
    return result
end
function C:Number(value)
    if NemUI:IsPlainNumber(value) then return value end
end
function C:Text(value,limit)
    if T:Plain(value) and type(value) == "string" and #value <= (limit or 160) and not value:find("[%c]") then return value end
end
function C:Display(value) return ((self:Text(value,2048) or "Unavailable"):gsub("|","||")) end
function C:Format(value,percent)
    if not self:Number(value) then return "Unavailable" end
    return string.format(percent and "%.2f%%" or "%.0f",value)
end
function C:ItemLink(value)
    value=self:Text(value,2048); if not value then return end
    local payload=value:match("^(item:[%w:%-]+)$")
        or value:match("^|c%x%x%x%x%x%x%x%x|H(item:[%w:%-]+)|h%[[^|]*%]|h|r$")
        or value:match("^|cnIQ%d+|H(item:[%w:%-]+)|h%[[^|]*%]|h|r$")
        or value:match("^|H(item:[%w:%-]+)|h%[[^|]*%]|h$")
    local id=payload and tonumber(payload:match("^item:(%d+):") or payload:match("^item:(%d+)$"))
    if T:ID(id) then return value,payload,id end
end

function C:Context()
    local api=C_SpecializationInfo
    local index=self:Call(api and api.GetSpecialization)[1]
    local spec=T:ID(index) and self:Call(api and api.GetSpecializationInfo,index) or {}
    local class=self:Call(UnitClass,"player")
    local primary=self:Number(spec[6])
    return {class=self:Text(class[2]),role=self:Text(spec[5]),specID=T:ID(spec[1]) and spec[1] or nil,
        primary=(primary == 1 or primary == 2 or primary == 4) and primary or nil}
end

function C:Stats(options)
    local result={attributes={},secondary={},defense={},general={}}
    local gate=self:Call(C_Secrets and C_Secrets.ShouldUnitStatsBeSecret)
    local restricted=C_Secrets and C_Secrets.ShouldUnitStatsBeSecret and gate[1] ~= false
    local context=self:Context(); result.context=context; result.restricted=restricted == true
    local function number(fn,index,...)
        if restricted then return end
        return self:Number(self:Call(fn,...)[index or 1])
    end
    local function add(group,key,label,value,percent,rating)
        result[group][#result[group]+1]={key=key,label=label,value=value,percent=percent,rating=rating}
    end
    for i,label in ipairs({"Strength","Agility","Stamina","Intellect"}) do
        if not options.autoRole or not context.primary or i == context.primary or i == 3 then
            add("attributes","stat" .. i,label,number(UnitStat,2,"player",i))
        end
    end
    add("attributes","health","Maximum health",number(UnitHealthMax,1,"player"))
    local caster=context.primary == 4
    local ranged=context.class == "HUNTER"
    local critID=caster and 11 or (ranged and 10 or 9)
    local hasteID=caster and 20 or (ranged and 19 or 18)
    local crit
    if caster then
        for school=2,7 do
            local value=number(GetSpellCritChance,1,school)
            if not value then crit=nil; break end
            crit=crit and math.min(crit,value) or value
        end
    else crit=number(ranged and GetRangedCritChance or GetCritChance,1) end
    add("secondary","crit",caster and "Spell crit (lowest school)" or (ranged and "Ranged crit" or "Melee crit"),crit,true,number(GetCombatRating,1,critID))
    local haste
    if caster then haste=number(UnitSpellHaste,1,"player") else haste=number(ranged and GetRangedHaste or GetMeleeHaste,1) end
    add("secondary","haste",caster and "Spell haste" or (ranged and "Ranged haste" or "Melee haste"),haste,true,number(GetCombatRating,1,hasteID))
    add("secondary","mastery","Mastery effect",number(GetMasteryEffect,1),true,number(GetCombatRating,1,26))
    for _,v in ipairs({{29,"vers","Versatility damage / healing"},{31,"versTaken","Versatility damage reduction"}}) do
        local ratingBonus,other=number(GetCombatRatingBonus,1,v[1]),number(GetVersatilityBonus,1,v[1])
        add("secondary",v[2],v[3],ratingBonus and other and ratingBonus+other or nil,true,number(GetCombatRating,1,v[1]))
    end
    add("defense","armor","Effective armor",number(UnitArmor,2,"player"))
    if not options.autoRole or context.role == "TANK" then
        add("defense","block","Block chance",number(GetBlockChance,1),true)
        add("defense","dodge","Dodge chance",number(GetDodgeChance,1),true)
        add("defense","parry","Parry chance",number(GetParryChance,1),true)
    end
    for _,v in ipairs({{"speed","Speed bonus",GetSpeed,14},{"leech","Leech",GetLifesteal,17},{"avoidance","Avoidance",GetAvoidance,21}}) do
        add("general",v[1],v[2],number(v[3],1),true,number(GetCombatRating,1,v[4]))
    end
    add("general","movement","Current movement (yards/sec)",number(GetUnitSpeed,1,"player"))
    return result
end

function C:Item(link)
    local checked,payload,id=self:ItemLink(link)
    if not checked then return {state="unavailable"} end
    local api=C_Item or {}
    local info=self:Call(api.GetItemInfo or GetItemInfo,checked)
    local name=self:Text(info[1]); local cached=self:Call(api.IsItemDataCachedByID,id)
    local result={id=id,link=checked,payload=payload,name=name,state=name and "ready" or "loading"}
    if cached.ok and cached[1] ~= true then result.state="loading" end
    result.level=self:Number(self:Call(api.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo,checked)[1])
    result.quality=self:Number(info[3]); result.equipLoc=self:Text(info[9]); result.icon=self:Number(info[10])
    if result.state ~= "ready" then return result end
    local enchant=payload:match("^item:%d+:([^:]*):")
    result.enchant=enchant and (enchant == "" and 0 or self:Number(tonumber(enchant))) or nil
    result.gems={}
    for i=1,4 do
        local gem=self:Call(api.GetItemGem or GetItemGem,checked,i)
        local gemName,gemLink=self:Text(gem[1]),self:ItemLink(gem[2])
        if gemName then result.gems[#result.gems+1]={name=gemName,link=gemLink} end
    end
    return result
end

function C:Gear()
    local result={slots={},bySlot={}}
    local averages=self:Call(GetAverageItemLevel)
    result.average=self:Number(averages[1]); result.equipped=self:Number(averages[2]); result.pvp=self:Number(averages[3])
    for _,definition in ipairs(self.slots) do
        local slot=definition[1]; local id=self:Call(GetInventoryItemID,"player",slot)
        local item={slot=slot,label=definition[2],state="unavailable"}
        if id.ok and not id.secret and id[1] == nil then item.state="empty"
        elseif T:ID(id[1]) then
            item=self:Item(self:Call(GetInventoryItemLink,"player",slot)[1])
            if item.id and item.id ~= id[1] then item={state="unavailable"} end
            item.id=id[1]; item.slot=slot; item.label=definition[2]
            local durability=self:Call(GetInventoryItemDurability,slot)
            local current,maximum=self:Number(durability[1]),self:Number(durability[2])
            if current and maximum and maximum > 0 and current >= 0 and current <= maximum then
                item.durability=current/maximum*100; item.currentDurability=current; item.maxDurability=maximum
            end
        end
        result.slots[#result.slots+1]=item; result.bySlot[slot]=item
    end
    return result
end

function C:Compare(equipped,candidate)
    local before,after=self:Item(equipped),self:Item(candidate)
    if before.state ~= "ready" or after.state ~= "ready" then return nil,"Item data is unavailable or loading. Try again after it loads.",after.id end
    local api=C_Item or {}
    local left,right=self:Call(api.GetItemStats or GetItemStats,before.link)[1],self:Call(api.GetItemStats or GetItemStats,after.link)[1]
    if type(left) ~= "table" or type(right) ~= "table" then return nil,"Item modifiers are unavailable." end
    local rows={}
    for _,v in ipairs(self.modifiers) do
        local a,b=left[v[1]],right[v[1]]
        if not T:Plain(a) or not T:Plain(b) then return nil,"Item modifiers are unavailable." end
        a=a == nil and 0 or self:Number(a); b=b == nil and 0 or self:Number(b)
        if not a or not b then return nil,"Item modifiers are unavailable." end
        if a ~= 0 or b ~= 0 then rows[#rows+1]={label=v[2],before=a,after=b,delta=b-a} end
    end
    return {before=before,after=after,rows=rows,levelDelta=before.level and after.level and after.level-before.level or nil}
end

function C:Sets()
    local api=C_EquipmentSet or {}; local ids=self:Call(api.GetEquipmentSetIDs)[1]
    if type(ids) ~= "table" then return nil,"Equipment sets are unavailable." end
    local rows={}; local count=0
    for _,id in pairs(ids) do
        count=count+1; if count > 50 then return nil,"Too many equipment sets to display." end
        if not T:Plain(id) or (not T:ID(id) and id ~= 0) then return nil,"Equipment set IDs are unavailable." end
        local info=self:Call(api.GetEquipmentSetInfo,id)
        local name=self:Text(info[1]); local items=self:Call(api.GetItemIDs,id)[1]
        if name and self:Number(info[3]) == id and type(info[4]) == "boolean" then
            local row={id=id,name=name,equipped=info[4],count=self:Number(info[5]),worn=self:Number(info[6]),bag=self:Number(info[7]),lost=self:Number(info[8]),ignored=self:Number(info[9])}
            local ignored=self:Call(api.GetIgnoredSlots,id)[1]
            local signature={id,name,row.count,row.worn,row.bag,row.lost,row.ignored}
            local valid=type(items) == "table" and type(ignored) == "table"
            for _,value in ipairs({info[5],info[6],info[7],info[8],info[9]}) do
                if not self:Number(value) or value < 0 or value > 19 or value % 1 ~= 0 then valid=false end
            end
            if not row.count or not row.worn or not row.bag or not row.lost or not row.ignored then valid=false end
            if valid then
                for slot=1,19 do
                    local value=items[slot]
                    if not T:Plain(value) or (value ~= nil and not self:Number(value)) then valid=false; break end
                    signature[#signature+1]=value or 0
                    local skip=ignored[slot]
                    if not T:Plain(skip) or (skip ~= nil and type(skip) ~= "boolean") then valid=false; break end
                    signature[#signature+1]=skip and 1 or 0
                end
            end
            row.signature=valid and table.concat(signature,":") or nil
            rows[#rows+1]=row
        end
    end
    table.sort(rows,function(a,b) if a.name == b.name then return a.id < b.id end; return a.name < b.name end)
    return rows
end
