Test.class="WARRIOR"
function UnitClass() return Test.class,Test.class end
Test.announcementKnown={[355]=true,[6552]=true,[23920]=true,[20484]=true,[50769]=true,[740]=true,[2006]=true,[527]=true}
Test.announcementNames={[355]="Taunt",[6552]="Pummel",[23920]="Spell Reflection",[20484]="Rebirth",[50769]="Revive",[740]="Tranquility",[2006]="Resurrection",[527]="Purify"}
local oldName=C_Spell.GetSpellName
C_Spell.GetSpellName=function(id) return Test.announcementNames[id] or oldName(id) end
local oldKnown=C_SpellBook.IsSpellKnown
C_SpellBook.IsSpellKnown=function(id) return Test.announcementKnown[id] or oldKnown(id) end
C_Spell.GetOverrideSpell=function(id) return Test.announcementOverride and Test.announcementOverride[id] or id end
C_Spell.GetSpellLink=function(id) return Test.noSpellLink and nil or ("|Hspell:" .. id .. "|h[" .. C_Spell.GetSpellName(id) .. "]|h") end
LE_PARTY_CATEGORY_HOME=1; LE_PARTY_CATEGORY_INSTANCE=2
function IsInGroup(category)
    if category == 2 then return Test.instanceGroup == true end
    return Test.homeParty == true or Test.homeRaid == true or Test.raid == true
end
function IsInRaid(category)
    if category == 1 then return Test.homeRaid == true or Test.raid == true end
    if category == 2 then return Test.instanceRaid == true end
    return Test.homeRaid == true or Test.raid == true or Test.instanceRaid == true
end
Enum.AddOnRestrictionType={Combat=0,Encounter=1,ChallengeMode=2,PvPMatch=3,Map=4,Chat=5}
C_Secrets={ShouldUnitSpellCastingBeSecret=function() return Test.castRestricted == true end}
Test.announcementSends={}
local whisperSend=C_ChatInfo.SendChatMessage
C_ChatInfo.SendChatMessage=function(text,channel,...)
    if channel == "WHISPER" then return whisperSend(text,channel,...) end
    assert(not Test.chatLocked,"Chat lockdown send attempt")
    if Test.announcementSendError then error("PRIVATE_ANNOUNCEMENT_PAYLOAD " .. text) end
    Test.announcementSends[#Test.announcementSends+1]={text=text,channel=channel}
    if Test.announcementRejected then return false end
end
function Test:Cast(event,id,guid,target,unit)
    if event == "UNIT_SPELLCAST_SENT" then self:Fire(event,unit or "player",target or "",guid or "cast-fixture",id)
    else self:Fire(event,unit or "player",guid or "cast-fixture",id,1) end
end
