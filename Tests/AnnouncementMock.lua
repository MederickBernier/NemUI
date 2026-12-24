Test.class="WARRIOR"
function UnitClass() return Test.class,Test.class end
Test.announcementKnown={[355]=true,[6552]=true,[23920]=true,[20484]=true,[50769]=true,[740]=true,[2006]=true,[527]=true}
Test.announcementNames={[355]="Taunt",[6552]="Pummel",[23920]="Spell Reflection",[20484]="Rebirth",[50769]="Revive",[740]="Tranquility",[2006]="Resurrection",[527]="Purify"}
local oldName=C_Spell.GetSpellName
C_Spell.GetSpellName=function(id) return Test.announcementNames[id] or oldName(id) end
local oldKnown=C_SpellBook.IsSpellKnown
C_SpellBook.IsSpellKnown=function(id) return Test.announcementKnown[id] or oldKnown(id) end
C_Spell.GetOverrideSpell=function(id) return Test.announcementOverride and Test.announcementOverride[id] or id end
