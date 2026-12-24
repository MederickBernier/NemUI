"""Run NemUI behavioral checks using Lua 5.1 (pip install lupa).

Optional --runtime-path points to an isolated installation of lupa.
"""
from pathlib import Path
import argparse
import random
import sys
import unittest

parser = argparse.ArgumentParser()
parser.add_argument('--runtime-path')
args, remaining = parser.parse_known_args()
if args.runtime_path:
    sys.path.insert(0, args.runtime_path)
try:
    from lupa.lua51 import LuaRuntime
except ImportError:
    raise SystemExit('Install lupa or pass --runtime-path to its isolated installation.')

ROOT = Path(__file__).resolve().parents[1]


class CoreChecks(unittest.TestCase):
    def setUp(self):
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.lua.execute((ROOT / 'Tests/WoWMock.lua').read_text(encoding='utf-8'))
        self.lua.execute((ROOT / 'Tests/QuestMock.lua').read_text(encoding='utf-8'))
        self.lua.execute((ROOT / 'Tests/ToolsMock.lua').read_text(encoding='utf-8'))
        self.lua.execute((ROOT / 'Tests/MessengerMock.lua').read_text(encoding='utf-8'))
        self.lua.execute((ROOT / 'Tests/AnnouncementMock.lua').read_text(encoding='utf-8'))
        self.ns = self.lua.table()
        self.lua.globals().NemUI = self.ns
        self.load = self.lua.eval('function(source, name, namespace) local f = assert(loadstring(source, "@" .. name)); return f("NemUI", namespace) end')
        manifest = (ROOT / 'NemUI.toc').read_text(encoding='utf-8')
        self.runtime_files = [line.strip() for line in manifest.splitlines() if line.strip() and not line.startswith('#')]
        for name in self.runtime_files:
            self.load((ROOT / name).read_text(encoding='utf-8'), name, self.ns)

    def run_lua(self, code):
        self.lua.execute(code)

    def login(self):
        self.run_lua('Test:Login()')

    def test_manifest_and_startup_order(self):
        self.run_lua('assert(not NemUI.initialized); Test:Fire("ADDON_LOADED", "OtherAddon"); assert(NemUIDB == nil)')
        self.login()
        self.run_lua('assert(NemUI.ready); assert(NemUIDB.schemaVersion == 2); assert(NemUI.profile.general.accent == "violet"); assert(#NemUI.errors == 0)')

    def test_migration_retains_unknown_data_and_future_schema_is_preserved(self):
        self.run_lua('NemUIDB = {schemaVersion=1, future={example=42}}')
        self.login()
        self.run_lua('assert(NemUIDB.future.example == 42)')
        self.run_lua('local original = {schemaVersion=999}; NemUIDB=original; local ok=NemUI.Profiles:InitializeDatabase(); assert(not ok); assert(NemUIDB == original)')

    def test_corrupt_profile_is_not_overwritten(self):
        self.run_lua('NemUIDB={schemaVersion=2, profiles={Default={general={windowScale="bad"}}}}; local before=NemUIDB; Test:Login(); assert(not NemUI.ready); assert(NemUIDB == before)')

    def test_account_character_and_spec_inheritance(self):
        self.login()
        self.run_lua('''
            local p=NemUI.Profiles
            assert(p:SetGeneral("accent", "teal"))
            assert(p:SetScope("character")); assert(p:SetGeneral("windowScale", 1.1))
            assert(p:SetScope("specialization")); assert(p:SetGeneral("accent", "gold"))
            assert(NemUI.profile.general.accent == "gold" and NemUI.profile.general.windowScale == 1.1)
            Test.specID=72; Test.specName="Fury"; Test:Fire("PLAYER_SPECIALIZATION_CHANGED", "player")
            assert(NemUI.profile.general.accent == "teal" and NemUI.profile.general.windowScale == 1.1)
            Test.specID=71; Test:Fire("PLAYER_SPECIALIZATION_CHANGED", "player")
            assert(NemUI.profile.general.accent == "gold")
            assert(p:ResetScope()); assert(NemUI.profile.general.accent == "teal")
            assert(p:SetScope("account")); assert(NemUI.profile.general.windowScale == 1)
        ''')

    def test_character_and_named_profile_isolation(self):
        self.login()
        self.run_lua('''
            local p=NemUI.Profiles
            assert(p:SetScope("character")); assert(p:SetGeneral("accent", "teal"))
            assert(p:Create("Raid", false)); assert(NemUI.profile.general.accent == "violet")
            assert(p:Select("Default")); assert(NemUI.profile.general.accent == "teal")
            Test.name="Maranzya"; NemUI:ApplyProfile("test-character")
            assert(NemUI.profile.general.accent == "violet")
            assert(p:Create("Priest", true)); assert(p:SetGeneral("accent", "gold"))
            Test.name="Neiwa"; NemUI:ApplyProfile("test-character")
            assert(p.character.profileName == "Default" and NemUI.profile.general.accent == "teal")
        ''')

    def test_combat_defers_spec_transition_and_rejects_edits(self):
        self.login()
        self.run_lua('''
            local p=NemUI.Profiles
            assert(p:SetScope("specialization")); assert(p:SetGeneral("accent", "gold"))
            Test.combat=true; Test.specID=72; Test:Fire("PLAYER_SPECIALIZATION_CHANGED", "player")
            assert(NemUI.pendingApply and p.context.specID == 71)
            assert(not p:SetGeneral("accent", "teal")); assert(not p:Create("Combat", true))
            assert(NemUI.profile.general.accent == "gold")
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED")
            assert(not NemUI.pendingApply and p.context.specID == 72)
            assert(NemUI.profile.general.accent == "violet")
        ''')

    def test_module_dependency_order_and_cleanup(self):
        self.run_lua('''
            Test.order={}
            NemUI.Modules:Register("child", {defaultEnabled=true, dependencies={"base"},
                OnEnable=function(self) table.insert(Test.order, "child+") end,
                OnDisable=function(self) table.insert(Test.order, "child-") end})
            NemUI.Modules:Register("base", {defaultEnabled=true,
                OnEnable=function(self)
                    table.insert(Test.order, "base+")
                    self:RegisterEvent("TEST_EVENT", function() Test.received=(Test.received or 0)+1 end)
                    self:After(5, function() Test.timerFired=true end)
                    if not self.visible then self.visible=self:TrackFrame(CreateFrame("Frame")) end
                    self.visible:Show()
                    self:AddCleanup(function() Test.cleaned=true end)
                end,
                OnDisable=function(self) table.insert(Test.order, "base-") end})
        ''')
        self.login()
        self.run_lua('''
            assert(table.concat(Test.order, ",") == "base+,child+")
            Test:Fire("TEST_EVENT"); assert(Test.received == 1)
            local timer=Test.timers[1]
            assert(NemUI.Profiles:SetModuleEnabled("base", false))
            assert(table.concat(Test.order, ",") == "base+,child+,child-,base-")
            assert(timer.cancelled and Test.cleaned and not NemUI.Modules.registry.base.visible:IsShown())
            Test:Fire("TEST_EVENT"); assert(Test.received == 1)
            timer.callback(); assert(not Test.timerFired)
            assert(NemUI.Modules.registry.child.status == "blocked")
        ''')

    def test_module_error_quarantines_dependants(self):
        self.run_lua('''
            NemUI.Modules:Register("base", {defaultEnabled=true, OnEnable=function(self)
                self:RegisterEvent("BROKEN", function() error("fixture failure") end)
            end})
            NemUI.Modules:Register("child", {defaultEnabled=true, dependencies={"base"}})
        ''')
        self.login()
        self.run_lua('''
            Test:Fire("BROKEN")
            assert(NemUI.Modules.registry.base.status == "error")
            assert(not NemUI.Modules.registry.child.enabled)
            assert(#NemUI.errors == 1)
        ''')

    def test_dependency_cycle_and_missing_dependency(self):
        self.run_lua('''
            NemUI.Modules:Register("orphan", {defaultEnabled=true, dependencies={"absent"}})
        ''')
        self.login()
        self.run_lua('assert(NemUI.Modules.registry.orphan.status == "blocked")')
        self.run_lua('''
            local a=NemUI.Modules.registry.orphan
            a.dependencies={"orphan"}
            NemUI:ApplyProfile("cycle")
            assert(not a.enabled and #NemUI.errors == 1)
        ''')

    def test_export_import_is_data_only_and_validates(self):
        self.login()
        self.run_lua('''
            local p=NemUI.Profiles
            assert(p:SetGeneral("accent", "gold"))
            local text=assert(p:Export())
            assert(p:Import("Imported", text)); assert(NemUI.profile.general.accent == "gold")
            local count=#p:List()
            assert(not p:Import("Invalid", "return print('never execute')"))
            local invalid=assert(NemUI.Codec:Encode({format=1,profile={general={windowScale=20},modules={}}}))
            assert(not p:Import("Invalid", invalid)); assert(#p:List() == count)
            assert(not p:Create("Imported", true)); assert(not p:Create("|cffbad", false))
        ''')

    def test_codec_preserves_utf8_false_numbers_and_rejects_bad_inputs(self):
        self.run_lua('''
            local c=NemUI.Codec
            local original={name="Elunarÿa", flag=false, [3]="numeric key", nested={value=-1.25e3}}
            local encoded=assert(c:Encode(original)); local decoded=assert(c:Decode(encoded))
            assert(decoded.name == original.name and decoded.flag == false and decoded[3] == "numeric key" and decoded.nested.value == -1250)
            assert(not c:Decode(encoded .. "garbage")); assert(not c:Decode(encoded:sub(1,-2)))
            assert(not c:Decode("NEMUI1:t999999:")); assert(not c:Decode("NEMUI1:n1e9999;"))
            assert(not c:Decode("NEMUI1:t2:s1:ab0s1:ab1")); assert(not c:Decode(string.rep("x",70000)))
            local cycle={}; cycle.self=cycle; assert(not c:Encode(cycle))
        ''')

    def test_codec_malformed_input_does_not_escape_validation(self):
        decode = self.lua.eval('function(s) local ok = pcall(function() NemUI.Codec:Decode(s) end); return ok end')
        rng = random.Random(24)
        for _ in range(200):
            value = 'NEMUI1:' + ''.join(rng.choice('stnb01:;xyz+-') for _ in range(rng.randrange(50)))
            self.assertTrue(decode(value))

    def test_settings_navigation_and_combat_controls(self):
        self.login()
        self.run_lua('''
            assert(Test.category.name == "NemUI")
            assert(NemUI.Options.window == nil)
            SlashCmdList.NEMUI("")
            local o=NemUI.Options
            assert(o.window:IsShown() and o.pages.overview:IsShown())
            o.navigation.profiles:Click()
            assert(o.pages.profiles:IsShown() and not o.pages.overview:IsShown())
            o.scopeButtons.character:Click()
            assert(NemUI.Profiles.character.scope == "character")
            o.accentButtons.teal:Click()
            assert(NemUI.profile.general.accent == "teal")
            Test.combat=true; Test:Fire("PLAYER_REGEN_DISABLED")
            assert(not o.accentButtons.gold:IsEnabled())
            o.accentButtons.gold:Click(); assert(NemUI.profile.general.accent == "teal")
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED")
            assert(o.accentButtons.gold:IsEnabled())
            assert(#NemUI.errors == 0)
        ''')

    def test_launcher_toggle_and_import_option_validation(self):
        self.login()
        self.run_lua('''
            local module=NemUI.Modules.registry.launcher
            assert(module.enabled and module.button:IsShown())
            NemUI.Options:Open()
            NemUI.Options.moduleRows.launcher.switch:Click()
            assert(not module.enabled and not module.button:IsShown())
            assert(NemUI.Profiles:ResetScope("launcher"))
            assert(module.enabled and module.button:IsShown())
            local payload={format=1,profile=NemUI:Copy(NemUI.profile)}
            payload.profile.modules.launcher.options.angle=9999
            assert(not NemUI.Profiles:Import("Invalid angle", assert(NemUI.Codec:Encode(payload))))
            assert(not NemUI.Profiles:SetModuleOption("launcher", "angle", math.huge))
            assert(#NemUI.errors == 0)
        ''')

    def test_profile_transfer_dialog_and_reset_confirmation(self):
        self.login()
        self.run_lua('''
            local o=NemUI.Options
            o:Open(); o:ShowTransfer(false)
            assert(o.transferBox:GetText():sub(1,7) == "NEMUI1:")
            local saved=o.transferBox:GetText()
            o:ShowTransfer(true); o.transferBox:SetText(saved); o.transferName:SetText("Imported UI")
            o.transferSave:Click()
            assert(NemUI.Profiles.character.profileName == "Imported UI" and not o.transfer:IsShown())
            assert(NemUI.Profiles:SetGeneral("accent", "gold"))
            o:ConfirmReset(); assert(o.confirm:IsShown())
            local reset
            for _, frame in ipairs(Test.frames) do
                if frame.parent == o.confirm and frame.label and frame.label:GetText() == "Reset" then reset=frame end
            end
            assert(reset); reset:Click()
            assert(NemUI.profile.general.accent == "violet")
            assert(#NemUI.errors == 0)
        ''')

    def test_no_specialization_and_low_resolution_layout(self):
        self.run_lua('Test.specID=nil; Test.specName=nil; UIParent:SetSize(1024, 768)')
        self.login()
        self.run_lua('''
            NemUI.Options:Open()
            assert(not NemUI.Options.scopeButtons.specialization:IsEnabled())
            assert(not NemUI.Profiles:SetScope("specialization"))
            assert(NemUI.Profiles:SetGeneral("windowScale", 1.25))
            assert(NemUI.Options.window.scale * NemUI.Options.window:GetWidth() <= UIParent:GetWidth())
            assert(#NemUI.errors == 0)
        ''')

    def test_saved_profile_and_scope_survive_reload(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:Create("Warrior", false))
            assert(NemUI.Profiles:SetScope("specialization"))
            assert(NemUI.Profiles:SetGeneral("accent", "gold"))
            assert(NemUI.Profiles:SetModuleEnabled("launcher", false))
        ''')
        saved = self.lua.eval('assert(NemUI.Codec:Encode(NemUIDB))')
        self.setUp()
        self.lua.globals().savedDatabase = saved
        self.run_lua('NemUIDB = assert(NemUI.Codec:Decode(savedDatabase))')
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles.character.profileName == "Warrior")
            assert(NemUI.Profiles.character.scope == "specialization")
            assert(NemUI.profile.general.accent == "gold")
            assert(not NemUI.Modules.registry.launcher.enabled)
            assert(#NemUI.errors == 0)
        ''')

    def test_loading_in_combat_keeps_settings_readable_and_delays_modules(self):
        self.run_lua('Test.combat=true')
        self.login()
        self.run_lua('''
            NemUI.Options:Open()
            assert(NemUI.profile.general.accent == "violet" and NemUI.pendingApply)
            assert(not NemUI.Modules.registry.launcher.enabled)
            assert(not NemUI.Options.accentButtons.teal:IsEnabled())
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED")
            assert(NemUI.Modules.registry.launcher.enabled and not NemUI.pendingApply)
            assert(#NemUI.errors == 0)
        ''')

    def test_failure_tears_down_dependants_before_dependencies(self):
        self.run_lua('''
            Test.stopped={}
            NemUI.Modules:Register("base", {defaultEnabled=true,
                OnEnable=function(self) self:RegisterEvent("BREAK", function() error("fixture") end) end,
                OnDisable=function() table.insert(Test.stopped,"base") end})
            NemUI.Modules:Register("child", {defaultEnabled=true, dependencies={"base"},
                OnDisable=function()
                    assert(NemUI.Modules.registry.base.enabled)
                    table.insert(Test.stopped,"child")
                end})
            NemUI.Modules:Register("grandchild", {defaultEnabled=true, dependencies={"child"},
                OnDisable=function() table.insert(Test.stopped,"grandchild") end})
        ''')
        self.login()
        self.run_lua('''
            Test:Fire("BREAK")
            assert(table.concat(Test.stopped,",") == "grandchild,child,base")
            assert(NemUI.Modules.registry.grandchild.status == "blocked")
            assert(NemUI.Modules.registry.launcher.enabled)
            assert(#NemUI.errors == 1)
        ''')

    def test_failed_enable_cleans_partial_resources(self):
        self.run_lua('''
            NemUI.Modules:Register("partial", {defaultEnabled=true,
                OnEnable=function(self)
                    self:RegisterEvent("PARTIAL", function() Test.leakedEvent=true end)
                    self:After(2, function() Test.leakedTimer=true end)
                    self.visible=self:TrackFrame(CreateFrame("Frame"))
                    self:AddCleanup(function() Test.cleanedPartial=true end)
                    error("enable fixture")
                end})
        ''')
        self.login()
        self.run_lua('''
            local module=NemUI.Modules.registry.partial
            assert(module.status == "error" and not module.visible:IsShown())
            assert(Test.cleanedPartial and Test.timers[1].cancelled)
            Test:Fire("PARTIAL"); Test.timers[1].callback()
            assert(not Test.leakedEvent and not Test.leakedTimer)
        ''')

    def test_old_timer_cannot_run_after_a_module_restarts(self):
        self.run_lua('''
            NemUI.Modules:Register("timer", {defaultEnabled=true,
                OnEnable=function(self) self:After(2,function() Test.timerRuns=(Test.timerRuns or 0)+1 end) end})
        ''')
        self.login()
        self.run_lua('''
            local old=Test.timers[1]
            assert(NemUI.Profiles:SetGeneral("accent", "gold"))
            assert(old.cancelled)
            old.callback(); assert(not Test.timerRuns)
            Test.timers[2].callback(); assert(Test.timerRuns == 1)
        ''')

    def test_viewport_panels_and_world_restore(self):
        self.login()
        self.run_lua('''
            local p=NemUI.Profiles
            assert(p:SetModuleOptions("viewport", {top={size=5}, bottom={size=15}, left={size=10}, right={size=4}, resizeWorld=true}))
            assert(p:SetModuleEnabled("viewport", true))
            local module=NemUI.Modules.registry.viewport
            assert(module.panels.bottom:GetHeight() == 162)
            assert(module.panels.left:GetWidth() == 192)
            assert(NemUI.Layout.insets.right == 76.8)
            local _, relative, _, x, y=WorldFrame:GetPoint(1)
            assert(relative == nil and x == 192 and y == -54)
            assert(p:SetModuleEnabled("viewport", false))
            local _, restored, _, rx, ry=WorldFrame:GetPoint(1)
            assert(restored == nil and rx == 0 and ry == 0)
            assert(NemUI.Layout.insets.bottom == 0 and not module.panels.bottom:IsShown())
            assert(#NemUI.errors == 0)
        ''')

    def test_viewport_cinematic_and_edit_mode_suspend_and_resume(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOption("viewport", "resizeWorld", true))
            assert(NemUI.Profiles:SetModuleEnabled("viewport", true))
            local v=NemUI.Modules.registry.viewport
            Test:Fire("CINEMATIC_START")
            assert(not v.panels.bottom:IsShown() and NemUI.Layout.insets.bottom == 0)
            local _, _, _, _, y=WorldFrame:GetPoint(2); assert(y == 0)
            Test:Fire("CINEMATIC_STOP"); assert(v.panels.bottom:IsShown())
            Test.editMode=true; EventRegistry:TriggerEvent("EditMode.Enter")
            assert(not v.panels.bottom:IsShown())
            Test.editMode=false; EventRegistry:TriggerEvent("EditMode.Exit")
            assert(v.panels.bottom:IsShown() and #NemUI.errors == 0)
        ''')

    def test_viewport_combat_failure_defers_restoration(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOption("viewport", "resizeWorld", true))
            assert(NemUI.Profiles:SetModuleEnabled("viewport", true))
            Test.combat=true
            NemUI.Modules:Fail(NemUI.Modules.registry.viewport,"fixture")
            local _, _, _, _, y=WorldFrame:GetPoint(2); assert(y > 0)
            assert(NemUI.Layout.restores.viewport)
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED")
            local _, _, _, _, restored=WorldFrame:GetPoint(2); assert(restored == 0)
            assert(not next(NemUI.Layout.restores))
        ''')

    def test_viewport_validates_nested_overrides_and_texture_fallback(self):
        self.login()
        self.run_lua('''
            local p=NemUI.Profiles
            assert(p:SetModuleOptions("viewport", {bottom={size=18, r=0.5}}))
            assert(p:SetScope("character"))
            assert(p:SetModuleOptions("viewport", {bottom={opacity=0.4,texture="missing-texture"}}))
            assert(NemUI.profile.modules.viewport.options.bottom.size == 18)
            assert(not p:SetModuleOptions("viewport", {bottom={size=80}}))
            assert(NemUI.profile.modules.viewport.options.bottom.size == 18)
            assert(p:SetModuleEnabled("viewport",true))
            local fill=NemUI.Modules.registry.viewport.panels.bottom.fill
            assert(fill.texture == "Interface/Buttons/WHITE8X8" and fill.vertexColor[4] == 0.4)
            assert(#NemUI.errors == 0)
        ''')

    def test_viewport_scale_conversion_and_conflict_guard(self):
        self.login()
        self.run_lua('''
            Test.loadedAddons.SunnArt=true
            assert(NemUI.Profiles:SetModuleEnabled("viewport", true))
            assert(NemUI.Modules.registry.viewport.status == "blocked")
            assert(WorldFrame:GetPoint(1) == "TOPLEFT")
            Test.loadedAddons.SunnArt=false; UIParent:SetScale(0.5)
            assert(NemUI.Profiles:SetModuleOption("viewport", "resizeWorld", true))
            local _, relative, _, _, y=WorldFrame:GetPoint(2)
            assert(relative == nil and math.abs(y - 64.8) < 0.001)
            UIParent:SetSize(2560,1440); Test:Fire("DISPLAY_SIZE_CHANGED")
            assert(NemUI.Layout.insets.bottom == 172.8)
            assert(#NemUI.errors == 0)
        ''')

    def test_minimap_shape_geometry_and_native_restoration(self):
        self.login()
        self.run_lua('''
            local originalWheel=function() end
            Minimap:SetScript("OnMouseWheel",originalWheel)
            MinimapCluster:SetScale(1.2)
            assert(NemUI.Profiles:SetModuleOptions("minimap",{shape="SQUARE",size=240}))
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            local m=NemUI.Modules.registry.minimap
            assert(m.enabled and GetMinimapShape() == "SQUARE")
            assert(Minimap:GetWidth() * Minimap:GetEffectiveScale() == 240)
            assert(MinimapCompassTexture:GetAlpha() == 0 and m.borderFrame:IsShown())
            assert(NemUI.Profiles:SetModuleEnabled("minimap",false))
            assert(MinimapCluster:GetScale() == 1.2 and GetMinimapShape == nil)
            local point, relative=MinimapCluster:GetPoint(1)
            assert(point == "TOPRIGHT" and relative == UIParent)
            assert(Minimap:GetScript("OnMouseWheel") == originalWheel and Minimap:IsMouseWheelEnabled())
            assert(Minimap.mask == "Textures/MinimapMask" and MinimapCompassTexture:GetAlpha() == 1)
            assert(#NemUI.errors == 0)
        ''')

    def test_minimap_missing_coordinates_and_instance_widgets(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            local m=NemUI.Modules.registry.minimap
            assert(m.line1:GetText():find("42.0, 63.0",1,true))
            assert(m.line2:GetText():find("120 FPS",1,true))
            Test.noMap=true; m:RefreshWidgets(); assert(m.line1:GetText():find("Coords --",1,true))
            Test.noMap=false; Test.noPosition=true; m:RefreshWidgets()
            assert(m.line1:GetText():find("Coords --",1,true))
            Test.instanceType="party"; Test.keyLevel=12; m:RefreshWidgets()
            assert(m.line3:GetText() == "Mythic  M+12")
            assert(#NemUI.errors == 0)
        ''')

    def test_minimap_wheel_zoom_auto_reset_and_disabled_wheel_restore(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            local m=NemUI.Modules.registry.minimap
            Minimap:GetScript("OnMouseWheel")(Minimap,1); assert(Minimap:GetZoom() == 1)
            local first=m.zoomTimer
            Minimap:GetScript("OnMouseWheel")(Minimap,1); assert(first.cancelled and Minimap:GetZoom() == 2)
            Test.combat=true; m.zoomTimer.callback(); assert(Minimap:GetZoom() == 2)
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED"); assert(Minimap:GetZoom() == 0)
            assert(NemUI.Profiles:SetModuleOption("minimap","wheelZoom",false))
            assert(not Minimap:IsMouseWheelEnabled())
            assert(NemUI.Profiles:SetModuleEnabled("minimap",false))
            assert(Minimap:IsMouseWheelEnabled() and #NemUI.errors == 0)
        ''')

    def test_minimap_edit_mode_resume_uses_new_native_baseline(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            Test.editMode=true; EventRegistry:TriggerEvent("EditMode.Enter")
            assert(GetMinimapShape == nil and not NemUI.Modules.registry.minimap.holder:IsShown())
            MinimapCluster:ClearAllPoints(); MinimapCluster:SetPoint("TOPLEFT",UIParent,"TOPLEFT",50,-50)
            Test.editMode=false; EventRegistry:TriggerEvent("EditMode.Exit")
            assert(NemUI.Modules.registry.minimap.holder:IsShown())
            assert(NemUI.Profiles:SetModuleEnabled("minimap",false))
            local point, relative, _, x, y=MinimapCluster:GetPoint(1)
            assert(point == "TOPLEFT" and relative == UIParent and x == 50 and y == -50)
            assert(#NemUI.errors == 0)
        ''')

    def test_minimap_external_mask_and_conflict_are_respected(self):
        self.login()
        self.run_lua('''
            GetMinimapShape=function() return "ROUND" end
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            assert(NemUI.Modules.registry.minimap.status == "blocked")
            Minimap:SetMaskTexture("observed-custom-mask")
            assert(NemUI.Profiles:SetModuleOption("minimap","shape","SQUARE"))
            assert(NemUI.Modules.registry.minimap.enabled)
            assert(NemUI.Profiles:SetModuleEnabled("minimap",false))
            assert(Minimap.mask == "observed-custom-mask" and GetMinimapShape() == "ROUND")
            Test.loadedAddons.HorizonSuite=true
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            assert(NemUI.Modules.registry.minimap.status == "blocked" and #NemUI.errors == 0)
        ''')

    def test_minimap_respects_panel_bounds_and_launcher_square_position(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("viewport",true))
            assert(NemUI.Profiles:SetModuleOption("minimap","shape","SQUARE"))
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            local holder=NemUI.Modules.registry.minimap.holder
            local _, relative=holder:GetPoint(1); assert(relative == NemUI.Layout.anchor)
            local _,_,_,x,y=NemUI.Modules.registry.launcher.button:GetPoint(1)
            assert(math.abs(x-y) < 0.001 and math.abs(x) > 80)
            assert(NemUI.Profiles:SetModuleOption("minimap","respectPanels",false))
            local _, full=holder:GetPoint(1); assert(full == UIParent)
            assert(#NemUI.errors == 0)
        ''')

    def test_drawer_only_collects_supported_buttons_and_restores_them(self):
        self.run_lua('''
            Test.icon=CreateFrame("Button","LibDBIcon10_Example",Minimap)
            Test.icon:SetSize(32,32); Test.icon:SetScale(0.8)
            Test.icon:SetPoint("CENTER",Minimap,"CENTER",77,22)
            Test.handler=function() Test.clicked=true end; Test.icon:SetScript("OnClick",Test.handler)
            Test.protected=CreateFrame("Button","LibDBIcon10_Protected",Minimap); Test.protected.protected=true
            Test.hidden=CreateFrame("Button","LibDBIcon10_Hidden",Minimap); Test.hidden:Hide()
            Test.native=CreateFrame("Button","NativeCalendar",Minimap)
        ''')
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            assert(NemUI.Profiles:SetModuleEnabled("buttonDrawer",true))
            local drawer=NemUI.Modules.registry.buttonDrawer
            assert(drawer.count == 1 and Test.icon:GetParent() == drawer.drawer)
            assert(Test.icon:GetScript("OnClick") == Test.handler)
            assert(Test.protected:GetParent() == Minimap and Test.hidden:GetParent() == Minimap)
            assert(Test.native:GetParent() == Minimap)
            drawer.toggle:Click(); assert(drawer.drawer:IsShown())
            Test.icon:Click(); assert(Test.clicked)
            assert(NemUI.Profiles:SetModuleEnabled("buttonDrawer",false))
            local _, relative, _, x, y=Test.icon:GetPoint(1)
            assert(Test.icon:GetParent() == Minimap and relative == Minimap and x == 77 and y == 22)
            assert(Test.icon:GetWidth() == 32 and Test.icon:GetScale() == 0.8 and #NemUI.errors == 0)
        ''')

    def test_drawer_late_buttons_wait_until_after_combat(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            assert(NemUI.Profiles:SetModuleEnabled("buttonDrawer",true))
            Test.combat=true
            local icon=CreateFrame("Button","LibDBIcon10_Late",Minimap)
            Test:Fire("ADDON_LOADED","LateAddon")
            assert(icon:GetParent() == Minimap)
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED")
            assert(icon:GetParent() == NemUI.Modules.registry.buttonDrawer.drawer)
            assert(#NemUI.errors == 0)
        ''')

    def test_drawer_edit_mode_and_missing_dependency_release_buttons(self):
        self.login()
        self.run_lua('''
            local icon=CreateFrame("Button","LibDBIcon10_Sample",Minimap)
            icon:SetPoint("CENTER",Minimap,"CENTER",10,20)
            assert(NemUI.Profiles:SetModuleEnabled("buttonDrawer",true))
            assert(NemUI.Modules.registry.buttonDrawer.status == "blocked" and icon:GetParent() == Minimap)
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            Test.editMode=true; EventRegistry:TriggerEvent("EditMode.Enter")
            assert(icon:GetParent() == Minimap)
            Test.editMode=false; EventRegistry:TriggerEvent("EditMode.Exit")
            assert(icon:GetParent() == NemUI.Modules.registry.buttonDrawer.drawer)
            assert(NemUI.Profiles:SetModuleEnabled("minimap",false))
            assert(icon:GetParent() == Minimap and NemUI.Modules.registry.buttonDrawer.status == "blocked")
            assert(#NemUI.errors == 0)
        ''')

    def test_layout_settings_pages_apply_profile_scoped_controls(self):
        self.login()
        self.run_lua('''
            local o=NemUI.Options
            o:Open(); o.navigation.viewport:Click()
            assert(o.pages.viewport:IsShown() and o.selectedPanel == "bottom")
            o.viewportEnabled:Click()
            assert(NemUI.Modules.registry.viewport.enabled)
            o.layoutSteppers.panelSize.plus:Click()
            assert(NemUI.profile.modules.viewport.options.bottom.size == 13)
            o.panelButtons.top:Click(); o.layoutSteppers.panelSize.plus:Click()
            assert(NemUI.profile.modules.viewport.options.top.size == 1)
            assert(NemUI.profile.modules.viewport.options.bottom.size == 13)
            o.navigation.minimap:Click(); o.minimapEnabled:Click(); o.shapeButtons.SQUARE:Click()
            o.layoutSteppers.mapSize.plus:Click()
            assert(NemUI.profile.modules.minimap.options.size == 200 and GetMinimapShape() == "SQUARE")
            assert(o.shapeButtons.SQUARE.selected and not o.shapeButtons.ROUND.selected)
            assert(o.shapeButtons.SQUARE.backdropColor[1] > 0.1 and o.shapeButtons.ROUND.backdropColor[1] == 0.1)
            assert(#NemUI.errors == 0)
        ''')

    def test_square_launcher_drag_uses_the_same_edge_projection(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOption("minimap","shape","SQUARE"))
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            local button=NemUI.Modules.registry.launcher.button
            button.scripts.OnDragStart(button)
            button.scripts.OnUpdate(button,0.1)
            local _,_,_,x,y=button:GetPoint(1)
            assert(math.abs(x-y) < 0.001 and math.abs(x) > 80)
            button.scripts.OnDragStop(button)
            assert(button.scripts.OnUpdate == nil and #NemUI.errors == 0)
        ''')

    def test_hidden_ui_restores_and_resumes_world_and_minimap(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOption("viewport","resizeWorld",true))
            assert(NemUI.Profiles:SetModuleEnabled("viewport",true))
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            UIParent:Hide()
            local _,_,_,_,y=WorldFrame:GetPoint(2)
            assert(y == 0 and GetMinimapShape == nil)
            UIParent:Show()
            local _,_,_,_,resumed=WorldFrame:GetPoint(2)
            assert(resumed > 0 and GetMinimapShape() == "ROUND")
            assert(#NemUI.errors == 0)
        ''')

    def test_minimap_combat_error_defers_native_restoration(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOption("minimap","shape","SQUARE"))
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            Test.combat=true
            NemUI.Modules:Fail(NemUI.Modules.registry.minimap,"fixture")
            assert(NemUI.Layout.restores.minimap and Minimap.mask == "Interface/Buttons/WHITE8X8")
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED")
            assert(GetMinimapShape == nil and Minimap.mask == "Textures/MinimapMask")
            assert(not next(NemUI.Layout.restores))
            local _,_,_,x=NemUI.Modules.registry.launcher.button:GetPoint(1)
            assert(math.abs(x) < 80)
        ''')

    def test_minimap_decorations_follow_native_visibility_and_keep_readable_scale(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("minimap",{size=320,locked=false}))
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            assert(NemUI.Profiles:SetModuleEnabled("buttonDrawer",true))
            local m=NemUI.Modules.registry.minimap
            local d=NemUI.Modules.registry.buttonDrawer
            assert(m.footer:IsVisible() and m.dragHandle:IsVisible() and d.toggle:IsVisible())
            assert(math.abs(m.footer:GetEffectiveScale()-UIParent:GetEffectiveScale()) < 0.001)
            Minimap:Hide()
            assert(not m.footer:IsVisible() and not m.dragHandle:IsVisible() and not d.toggle:IsVisible())
            Minimap:Show()
            assert(m.footer:IsVisible() and d.toggle:IsVisible() and #NemUI.errors == 0)
        ''')

    def test_panel_color_and_texture_settings_validate_without_losing_data(self):
        self.login()
        self.run_lua('''
            local o=NemUI.Options
            o:Open(); o:ShowPage("viewport")
            local applyColor, applyTexture
            for _, frame in ipairs(Test.frames) do
                if frame.label and frame.label:GetText() == "Apply color" then applyColor=frame end
                if frame.label and frame.label:GetText() == "Apply texture" then applyTexture=frame end
            end
            o.panelColor:SetText("336699"); applyColor:Click()
            local p=NemUI.profile.modules.viewport.options.bottom
            assert(math.abs(p.r-0.2) < 0.001 and math.abs(p.g-0.4) < 0.001 and math.abs(p.b-0.6) < 0.001)
            o.panelColor:SetText("nothex"); applyColor:Click()
            assert(NemUI.profile.modules.viewport.options.bottom.r == p.r)
            o.panelTexture:SetText("Interface/Buttons/WHITE8X8"); applyTexture:Click()
            assert(NemUI.profile.modules.viewport.options.bottom.texture == "Interface/Buttons/WHITE8X8")
            Test.combat=true; Test:Fire("PLAYER_REGEN_DISABLED")
            assert(not o.layoutSteppers.panelSize.plus:IsEnabled() and not o.minimapEnabled:IsEnabled())
            assert(#NemUI.errors == 0)
        ''')


class QuestChecks(unittest.TestCase):
    setUp = CoreChecks.setUp
    run_lua = CoreChecks.run_lua
    login = CoreChecks.login

    def acquire(self, scope='continent'):
        self.lua.globals().questScope = scope
        self.run_lua('''
            Test.owner={id="fixture",enabled=true}
            NemUI.Quests:Acquire(Test.owner,function() Test.notifications=(Test.notifications or 0)+1 end,
                function() return NemUI.Quests:MapsFor(questScope) end)
            Test:Advance(0.3)
        ''')

    def test_model_deduplicates_world_quests_and_ignores_hidden_log_entries(self):
        self.login(); self.acquire()
        self.run_lua('''
            local data=NemUI.Quests
            assert(data.records[1001].progress == 0.4 and not data.records[1004])
            assert(data.records[1002].kind == "daily" and data.records[1003].kind == "weekly")
            assert(data.records[2001].watched and data.records[2002].zone == "Next Zone")
            local count=0; for _,record in pairs(data.records) do if record.isWorld then count=count+1 end end
            assert(count == 2 and not data.scanning and data.scanDone == 3)
        ''')

    def test_native_selection_is_shared_and_untracking_only_clears_its_selection(self):
        self.login(); self.acquire()
        self.run_lua('''
            local q=NemUI.Quests
            assert(q:Select(2002)); assert(Test.superQuest == 2002 and q.records[2002].watched)
            assert(q:SetWatched(1001,false)); assert(Test.superQuest == 2002)
            assert(q:ToggleWatch(2002)); assert(Test.superQuest == 0 and not q.records[2002].watched)
            Test:Advance(0.3); assert(not q.records[2002].watched)
        ''')

    def test_watch_limit_combat_and_expiry_do_not_change_selection(self):
        self.login(); self.acquire()
        self.run_lua('''
            local q=NemUI.Quests
            Test.watchFailure=true; assert(not q:Select(2002)); assert(Test.superQuest == 0)
            Test.watchFailure=false; Test.combat=true; assert(not q:Select(2002)); assert(Test.superQuest == 0)
            Test.combat=false; Test.quests[2002].timeLeft=0
            assert(not q:Select(2002)); assert(Test.superQuest == 0)
        ''')

    def test_pending_data_requests_are_throttled_and_refresh_when_ready(self):
        self.login()
        self.run_lua('Test.quests[2002].noTitle=true; Test.quests[2002].rewardsMissing=true')
        self.acquire()
        self.run_lua('''
            assert(Test.dataRequests == 1 and Test.rewardRequests == 1)
            assert(NemUI.Quests.records[2002].rewards.kind == "pending")
            for i=1,20 do Test:Fire("QUEST_LOG_UPDATE") end
            Test:Advance(0.3)
            assert(Test.dataRequests == 1 and Test.rewardRequests == 1)
            Test.quests[2002].noTitle=false; Test.quests[2002].rewardsMissing=false
            Test:Fire("QUEST_DATA_LOAD_RESULT",2002,true); Test:Advance(0.3)
            assert(NemUI.Quests.records[2002].title == "Currency world quest")
            assert(NemUI.Quests.records[2002].rewards.kind == "currency")
        ''')

    def test_refcount_and_late_timer_cleanup(self):
        self.login(); self.acquire()
        self.run_lua('''
            Test.second={id="second",enabled=true}
            NemUI.Quests:Acquire(Test.second,function() end)
            NemUI.Quests:Release(Test.owner); assert(next(NemUI.Quests.owners))
            local count=Test.notifications
            NemUI.Quests:Release(Test.second); Test:Advance(90)
            assert(not next(NemUI.Quests.records) and not next(NemUI.Quests.owners))
            assert(Test.notifications == count and #NemUI.errors == 0)
        ''')

    def test_world_filters_sort_search_and_reward_units(self):
        self.login(); self.acquire('world')
        self.run_lua('''
            local q=NemUI.Quests
            local options={scope="world",reward="all",zoneID=0,factionID=0,trackedOnly=false,questType="all",sort="time"}
            local rows=q:WorldRows(options,""); assert(#rows == 3 and rows[1].questID == 2001)
            options.reward="currency"; rows=q:WorldRows(options,""); assert(#rows == 1 and rows[1].questID == 2002)
            options.reward="all"; options.factionID=11; assert(#q:WorldRows(options,"") == 1)
            options.factionID=0; options.questType="elite"; assert(#q:WorldRows(options,"") == 1)
            options.questType="all"; assert(q:WorldRows(options,"reward sword")[1].questID == 2003)
            assert(#q:WorldRows(options,".*not-a-pattern") == 0)
        ''')

    def test_tracker_groups_collapses_and_hides_completed(self):
        self.login(); self.acquire()
        self.run_lua('''
            local options={watchedOnly=false,nearbyWorld=false,showWorld=true,currentZone=false,completed="hide",groupBy="kind",sort="distance"}
            local rows,count=NemUI.Quests:TrackerRows(options,{daily=true})
            assert(count == 3)
            local daily=0
            for _,row in ipairs(rows) do if row.record and row.record.kind == "daily" then daily=daily+1 end end
            assert(daily == 0)
            options.watchedOnly=true; local _,watched=NemUI.Quests:TrackerRows(options)
            assert(watched == 2)
        ''')

    def test_completed_quest_tombstone_does_not_hide_reaccepted_repeatables(self):
        self.login(); self.acquire()
        self.run_lua('''
            Test:Fire("QUEST_TURNED_IN",1002); Test:Advance(0.3)
            assert(not NemUI.Quests.records[1002])
            Test:Fire("QUEST_ACCEPTED",1002); Test:Advance(0.3)
            assert(NemUI.Quests.records[1002])
        ''')

    def test_world_map_scope_and_waypoint_validate_coordinates(self):
        self.login(); self.acquire('world')
        self.run_lua('''
            WorldMapFrame:Show(); WorldMapFrame:SetMapID(20)
            local maps=NemUI.Quests:MapsFor("map"); assert(#maps == 2 and maps[2] == 200)
            assert(NemUI.Quests:OpenMap(2003)); assert(WorldMapFrame:GetMapID() == 200)
            assert(NemUI.Quests:SetWaypoint(2003)); assert(Test.waypoint.uiMapID == 200 and Test.superWaypoint)
            Test.waypoint=nil; NemUI.Quests.records[2003].x=nil
            assert(not NemUI.Quests:SetWaypoint(2003)); assert(not Test.waypoint)
        ''')

    def test_expired_rows_disappear_without_changing_native_watches(self):
        self.login(); self.acquire()
        self.run_lua('''
            NemUI.Quests.records[2001].expiresAt=GetTime()-1
            local options={scope="continent",reward="all",zoneID=0,factionID=0,trackedOnly=true,questType="all",sort="time"}
            assert(#NemUI.Quests:WorldRows(options,"") == 0)
            assert(Test.worldWatches[1] == 2001)
        ''')

    def test_tracker_and_browser_render_the_same_native_selection(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("tracker",true))
            assert(NemUI.Profiles:SetModuleEnabled("worldQuests",true))
            Test:Advance(0.3)
            local tracker=NemUI.Modules.registry.tracker
            local browser=NemUI.Modules.registry.worldQuests
            assert(tracker.window:IsShown() and browser.window:IsShown())
            assert(#browser.filteredRecords == 2 and ObjectiveTrackerFrame:IsShown())
            local target
            for _,row in ipairs(browser.rows) do if row.record.questID == 2002 then target=row end end
            assert(target); target:Click("LeftButton")
            assert(Test.superQuest == 2002)
            local shared=false
            for _,row in ipairs(tracker.rows) do
                if row:IsShown() and row.record and row.record.questID == 2002 then shared=row.record.superTracked end
            end
            assert(shared and #NemUI.errors == 0)
        ''')

    def test_live_browser_filters_do_not_restart_other_modules_or_the_shared_service(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("minimap",true))
            assert(NemUI.Profiles:SetModuleEnabled("tracker",true))
            assert(NemUI.Profiles:SetModuleEnabled("worldQuests",true))
            Test:Advance(0.3)
            local generation=NemUI.Quests.generation
            local mapGeneration=NemUI.Modules.registry.minimap.generation
            local browser=NemUI.Modules.registry.worldQuests
            assert(browser:Filter("reward","currency"))
            assert(#browser.filteredRecords == 1 and browser.filteredRecords[1].questID == 2002)
            assert(NemUI.Quests.generation == generation and NemUI.Modules.registry.minimap.generation == mapGeneration)
            assert(#NemUI.errors == 0)
        ''')

    def test_optional_native_tracker_suppression_restores_and_preserves_instances(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOption("tracker","hideBlizzard",true))
            assert(NemUI.Profiles:SetModuleEnabled("tracker",true))
            Test:Advance(0.3); assert(not ObjectiveTrackerFrame:IsShown())
            ObjectiveTrackerFrame:Show(); assert(not ObjectiveTrackerFrame:IsShown())
            Test.instanceType="party"; Test:Fire("PLAYER_ENTERING_WORLD")
            assert(ObjectiveTrackerFrame:IsShown())
            Test.instanceType="none"; Test:Fire("PLAYER_ENTERING_WORLD")
            assert(not ObjectiveTrackerFrame:IsShown())
            assert(NemUI.Profiles:SetModuleEnabled("tracker",false))
            assert(ObjectiveTrackerFrame:IsShown() and #NemUI.errors == 0)
        ''')

    def test_native_tracker_conflict_leaves_native_content_available(self):
        self.login()
        self.run_lua('''
            Test.loadedAddons.HorizonSuite=true
            assert(NemUI.Profiles:SetModuleOption("tracker","hideBlizzard",true))
            assert(NemUI.Profiles:SetModuleEnabled("tracker",true))
            Test:Advance(0.3)
            assert(ObjectiveTrackerFrame:IsShown() and NemUI.Modules.registry.tracker.nativeWarning)
            assert(#NemUI.errors == 0)
        ''')

    def test_browser_search_close_and_layout_resume(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("worldQuests",true)); Test:Advance(0.3)
            local browser=NemUI.Modules.registry.worldQuests
            browser.search:SetText("currency"); Test:Advance(0.2)
            assert(#browser.filteredRecords == 1 and browser.filteredRecords[1].questID == 2002)
            browser.window:Hide() -- Escape hides a UISpecialFrames window directly.
            NemUI.Layout:Refresh(); assert(not browser.window:IsShown())
            browser:Toggle(); assert(browser.window:IsShown())
            UIParent:Hide(); assert(not browser.window:IsShown())
            UIParent:Show(); assert(browser.window:IsShown() and #NemUI.errors == 0)
        ''')

    def test_views_release_the_shared_service_only_after_both_disable(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("tracker",true))
            assert(NemUI.Profiles:SetModuleEnabled("worldQuests",true)); Test:Advance(0.3)
            assert(NemUI.Profiles:SetModuleEnabled("worldQuests",false))
            Test:Advance(0.3); assert(next(NemUI.Quests.owners))
            assert(NemUI.Profiles:SetModuleEnabled("tracker",false))
            Test:Advance(60)
            assert(not next(NemUI.Quests.owners) and not next(NemUI.Quests.records))
            assert(not NemUI.Modules.registry.tracker.window:IsShown())
            assert(not NemUI.Modules.registry.worldQuests.window:IsShown() and #NemUI.errors == 0)
        ''')

    def test_tracker_combat_visibility_and_read_only_progress(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("tracker",true)); Test:Advance(0.3)
            local tracker=NemUI.Modules.registry.tracker
            Test.combat=true
            Test.quests[1001].objectives[1].numFulfilled=4
            Test:Fire("QUEST_WATCH_UPDATE",1001); Test:Advance(0.3)
            assert(NemUI.Quests.records[1001].progress == 0.8 and tracker.window:IsShown())
            assert(not NemUI.Quests:Select(2002))
            Test.combat=false
            assert(NemUI.Profiles:SetModuleOption("tracker","hideInCombat",true))
            Test.combat=true; Test:Fire("PLAYER_REGEN_DISABLED"); assert(not tracker.window:IsShown())
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED"); assert(tracker.window:IsShown())
            assert(#NemUI.errors == 0)
        ''')

    def test_quest_settings_commands_and_combat_read_only_controls(self):
        self.login()
        self.run_lua('''
            SlashCmdList.NEMUI("quests")
            local o=NemUI.Options
            assert(o.currentPage == "quests" and o.questPage == "world")
            assert(not NemUI.Modules.registry.worldQuests.enabled)
            o.worldQuestsEnabled:Click()
            Test:Advance(0.3)
            assert(NemUI.Modules.registry.worldQuests.window:IsShown())
            SlashCmdList.NEMUI("quests"); assert(not NemUI.Modules.registry.worldQuests.window:IsShown())
            SlashCmdList.NEMUI("quests"); assert(NemUI.Modules.registry.worldQuests.window:IsShown())
            SlashCmdList.NEMUI("tracker"); assert(o.questPage == "display")
            o.trackerEnabled:Click()
            o.layoutSteppers.trackerfontSize.plus:Click()
            assert(NemUI.profile.modules.tracker.options.fontSize == 13)
            for _,control in ipairs(o.questCycles) do
                if control.id == "tracker" and control.key == "groupBy" then control.button:Click() end
            end
            assert(NemUI.profile.modules.tracker.options.groupBy == "zone")
            Test.combat=true; Test:Fire("PLAYER_REGEN_DISABLED")
            assert(not o.trackerEnabled:IsEnabled() and not o.worldQuestsEnabled:IsEnabled())
            assert(not o.layoutSteppers.trackerfontSize.plus:IsEnabled())
            assert(#NemUI.errors == 0)
        ''')

    def test_quest_options_follow_scopes_and_export_without_changing_watches(self):
        self.login()
        self.run_lua('''
            local p=NemUI.Profiles
            assert(p:SetModuleOption("worldQuests","reward","currency"))
            assert(p:SetScope("character")); assert(p:SetModuleOption("worldQuests","factionID",22))
            assert(p:SetScope("specialization")); assert(p:SetModuleOption("tracker","fontSize",16))
            local encoded=assert(p:Export())
            assert(p:Import("Quest setup",encoded))
            assert(NemUI.profile.modules.tracker.options.fontSize == 16)
            assert(NemUI.profile.modules.worldQuests.options.reward == "currency")
            assert(NemUI.profile.modules.worldQuests.options.factionID == 22)
            assert(p:Select("Default")); assert(p:SetScope("account"))
            assert(NemUI.profile.modules.worldQuests.options.factionID == 0)
            assert(NemUI.profile.modules.tracker.options.fontSize == 12)
            assert(NemUI.profile.modules.worldQuests.options.reward == "currency")
            assert(not p:SetModuleOption("tracker","fontSize",0))
            assert(not p:SetModuleOption("worldQuests","zoneID",1.5))
            assert(Test.questWatches[1] == 1001 and Test.worldWatches[1] == 2001 and #NemUI.errors == 0)
        ''')

    def test_browser_pagination_and_narrow_toolbar_keep_actions_on_correct_quests(self):
        self.login()
        self.run_lua('''
            for id=3001,3023 do
                Test.quests[id]=NemUI:Copy(Test.quests[2001]); Test.quests[id].title="Quest " .. id
                Test.mapQuests[100][#Test.mapQuests[100]+1]={questID=id,x=0.4,y=0.5}
            end
            assert(NemUI.Profiles:SetModuleOptions("worldQuests",{width=540,sort="title"}))
            assert(NemUI.Profiles:SetModuleEnabled("worldQuests",true)); Test:Advance(0.3)
            local browser=NemUI.Modules.registry.worldQuests
            assert(#browser.filteredRecords == 25 and #browser.rows == 20)
            assert(browser.toolbar:GetScale() < 1 and browser.next:IsEnabled())
            local selected=browser.filteredRecords[21].questID
            browser.next:Click(); assert(browser.page == 2 and browser.rows[1].record.questID == selected)
            browser.rows[1]:Click("LeftButton"); assert(Test.superQuest == selected)
            assert(not browser.rows[6]:IsShown() and #NemUI.errors == 0)
        ''')

    def test_tracker_error_during_combat_defers_native_restore_and_cleans_its_tooltip(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOption("tracker","hideBlizzard",true))
            assert(NemUI.Profiles:SetModuleEnabled("tracker",true)); Test:Advance(0.3)
            local tracker=NemUI.Modules.registry.tracker
            local row
            for _,entry in ipairs(tracker.rows) do if entry.record then row=entry; break end end
            NemUI.Quests:Tooltip(row,row.record); assert(GameTooltip:IsOwned(row))
            Test.combat=true; NemUI.Modules:Fail(tracker,"fixture")
            assert(NemUI.Layout.restores.tracker and not ObjectiveTrackerFrame:IsShown())
            assert(not GameTooltip.shown and not next(NemUI.Quests.owners))
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED")
            assert(ObjectiveTrackerFrame:IsShown() and not next(NemUI.Layout.restores))
        ''')

    def test_bounded_scan_and_unknown_map_do_not_invent_quests(self):
        self.login()
        self.run_lua('NemUI.Quests.mapLimit=2')
        self.acquire('world')
        self.run_lua('''
            assert(NemUI.Quests.scanDone == 2 and NemUI.Quests.truncated)
            assert(not NemUI.Quests.records[2003])
            Test.noMap=true; Test:Fire("ZONE_CHANGED_NEW_AREA"); Test:Advance(0.3)
            assert(NemUI.Quests.scanTotal == 0 and not NemUI.Quests.scanning)
            assert(NemUI.Quests.records[1001] and #NemUI.errors == 0)
        ''')

    def test_tracker_fade_covers_child_rows_and_stops_after_disable(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("tracker",{mouseover=true}))
            assert(NemUI.Profiles:SetModuleEnabled("tracker",true)); Test:Advance(0.3)
            local tracker=NemUI.Modules.registry.tracker
            local update=tracker.window:GetScript("OnUpdate")
            assert(update and tracker.window:GetAlpha() == 0.3)
            Test.mouseOver=tracker.window; update(tracker.window,0.11)
            assert(tracker.window:GetAlpha() == 1)
            Test.mouseOver=nil; update(tracker.window,0.11)
            assert(tracker.window:GetAlpha() == 0.3)
            assert(NemUI.Profiles:SetModuleEnabled("tracker",false))
            assert(not tracker.window:GetScript("OnUpdate"))
            assert(NemUI.Profiles:SetModuleEnabled("tracker",true))
            assert(tracker.window:GetScript("OnUpdate") and #NemUI.errors == 0)
        ''')

    def test_unavailable_and_restricted_objective_values_use_placeholders(self):
        self.login()
        self.run_lua('''
            local restricted={}
            issecretvalue=function(value) return value == restricted end
            Test.quests[1001].objectives={{text=restricted,numFulfilled=restricted,numRequired=restricted,finished=restricted}}
            assert(NemUI.Profiles:SetModuleEnabled("tracker",true)); Test:Advance(0.3)
            local record=NemUI.Quests.records[1001]
            assert(record.objectives[1].text == "Objective data unavailable")
            assert(record.progress == nil and not record.objectives[1].finished)
            assert(not NemUI.Quests:Number(0/0) and not NemUI.Quests:Number(math.huge))
            assert(#NemUI.errors == 0)
        ''')

    def test_finished_scan_notifies_idle_and_mid_scan_release_does_not_reschedule(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("worldQuests",true)); Test:Advance(0.3)
            local browser=NemUI.Modules.registry.worldQuests
            assert(browser.scanLabel:GetText() == "Available client data")
            assert(NemUI.Profiles:SetModuleEnabled("worldQuests",false))
            Test.noMap=true; Test.questLog={}; Test.questWatches={}; Test.worldWatches={}
            assert(NemUI.Profiles:SetModuleEnabled("tracker",true)); Test:Advance(0.3)
            assert(NemUI.Modules.registry.tracker.empty:GetText() == "No quests match the tracker settings.")
            assert(NemUI.Profiles:SetModuleEnabled("tracker",false))
            Test.noMap=false
            for id=110,120 do Test.mapInfos[id]={mapID=id,mapType=3,parentMapID=10,name="Zone " .. id} end
            local owner={id="release-during-batch",enabled=true}
            NemUI.Quests:Acquire(owner,function(module)
                if NemUI.Quests.scanDone == 4 then NemUI.Quests:Release(module) end
            end,function() return NemUI.Quests:MapsFor("continent") end)
            Test:Advance(0.2)
            assert(not next(NemUI.Quests.owners) and not next(NemUI.Quests.timers))
            Test:Advance(60); assert(not next(NemUI.Quests.records) and #NemUI.errors == 0)
        ''')


class ToolsChecks(unittest.TestCase):
    setUp = CoreChecks.setUp
    run_lua = CoreChecks.run_lua
    login = CoreChecks.login

    def test_cvar_leases_restore_only_owned_values_and_defer_in_combat(self):
        self.login()
        self.run_lua('''
            local owner={id="fixture"}; local other={id="other"}
            assert(NemUI.Tools:AcquireCVars(owner,{Sound_SFXVolume=0.9}))
            assert(not NemUI.Tools:AcquireCVars(other,{Sound_SFXVolume=1}))
            Test.cvars.Sound_SFXVolume="0.6"; NemUI.Tools:ReleaseCVars(owner)
            assert(Test.cvars.Sound_SFXVolume == "0.6")
            assert(NemUI.Tools:AcquireCVars(owner,{Sound_SFXVolume=0.9}))
            Test.combat=true; NemUI.Tools:ReleaseCVars(owner)
            assert(Test.cvars.Sound_SFXVolume == "0.9")
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED")
            assert(Test.cvars.Sound_SFXVolume == "0.6" and not next(NemUI.Tools.leases))
            assert(not NemUI.Tools:AcquireCVars(owner,{missing=1}))
        ''')

    def test_vendor_excludes_locked_quest_equipment_set_and_protected_items(self):
        self.login()
        self.run_lua('''
            Test:Junk(1,1); Test:Junk(2,2,{isLocked=true}); Test:Junk(3,3,{quest=true})
            Test:Junk(4,4,{inSet=true}); Test:Junk(5,5); Test:Junk(6,6)
            Test.itemData[5].equipLoc="INVTYPE_HEAD"
            assert(NemUI.Profiles:SetModuleOptions("vendor",{sellJunk=true,excludedItems={["6"]=true}}))
            assert(NemUI.Profiles:SetModuleEnabled("vendor",true))
            Test:OpenMerchant(); Test:Advance(2)
            assert(#Test.sales == 1 and Test.sales[1] == 1)
            local session=NemUI.Modules.registry.vendor.session
            assert(session.items == 2 and session.money == 50 and session.reported)
            assert(Test.bags[0][2] and Test.bags[0][3] and Test.bags[0][4] and Test.bags[0][5] and Test.bags[0][6])
            assert(#NemUI.errors == 0)
        ''')

    def test_vendor_stack_limit_and_failed_sale_are_not_overreported(self):
        self.login()
        self.run_lua('''
            Test:Junk(1,1); Test:Junk(2,2)
            assert(NemUI.Profiles:SetModuleOptions("vendor",{sellJunk=true,maxStacks=1}))
            assert(NemUI.Profiles:SetModuleEnabled("vendor",true))
            Test:OpenMerchant(); Test:Advance(1)
            assert(#Test.sales == 1 and NemUI.Modules.registry.vendor.session.limit)
            Test:CloseMerchant(); Test.saleFailure=true; Test:OpenMerchant(); Test:Advance(1)
            assert(NemUI.Modules.registry.vendor.session.items == 0 and Test.bags[0][2])
        ''')

    def test_vendor_closed_cursor_combat_and_stale_open_do_not_sell(self):
        self.login()
        self.run_lua('''
            Test:Junk(1,1)
            assert(NemUI.Profiles:SetModuleOptions("vendor",{sellJunk=true}))
            assert(NemUI.Profiles:SetModuleEnabled("vendor",true))
            Test:OpenMerchant(); Test:CloseMerchant(); Test:Advance(1); assert(#Test.sales == 0)
            Test.cursorItem=true; Test:OpenMerchant(); Test:Advance(1); assert(#Test.sales == 0)
            Test.cursorItem=false; Test.combat=true; Test:OpenMerchant(); Test:Advance(1); assert(#Test.sales == 0)
            Test.combat=false; Test:CloseMerchant(); Test:OpenMerchant(); Test:CloseMerchant(); Test:OpenMerchant()
            Test:Advance(1); assert(#Test.sales == 1 and #NemUI.errors == 0)
        ''')

    def test_vendor_guild_repair_falls_back_only_when_allowed(self):
        self.login()
        self.run_lua('''
            Test.repairCost=1000; Test.guildRepair=true; Test.guildAllowance=-1; Test.guildBalance=5000
            assert(NemUI.Profiles:SetModuleOptions("vendor",{repair=true}))
            assert(NemUI.Profiles:SetModuleEnabled("vendor",true))
            Test:OpenMerchant(); Test:Advance(1)
            assert(Test.repairs[1] == true and Test.repairCost == 0)
            Test:CloseMerchant(); Test.repairCost=1000; Test.guildFailure=true
            Test:OpenMerchant(); Test:Advance(2)
            assert(Test.repairs[2] == true and Test.repairs[3] == false and Test.repairCost == 0)
            Test:CloseMerchant(); Test.repairCost=1000
            assert(NemUI.Profiles:SetModuleOption("vendor","personalFallback",false))
            Test:OpenMerchant(); Test:Advance(2)
            assert(Test.repairCost == 1000 and NemUI.Modules.registry.vendor.session.repairFailed)
            assert(#NemUI.errors == 0)
        ''')

    def test_quest_helper_keeps_choices_manual_and_suppresses_duplicate_events(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("questTools",{accept=true,turnIn=true}))
            assert(NemUI.Profiles:SetModuleEnabled("questTools",true))
            Test:Fire("QUEST_DETAIL"); Test:Fire("QUEST_DETAIL")
            assert(#Test.questActions == 1 and Test.questActions[1] == "accept")
            Test.completable=true; Test:Fire("QUEST_PROGRESS"); assert(Test.questActions[2] == "complete")
            Test.rewardChoices=2; Test:Fire("QUEST_COMPLETE"); assert(#Test.questActions == 2)
            Test.rewardChoices=0; Test:Fire("QUEST_COMPLETE"); assert(Test.questActions[3] == "reward:0")
            Test.combat=true; Test:Advance(3); Test:Fire("QUEST_DETAIL"); assert(#Test.questActions == 3)
            assert(#NemUI.errors == 0)
        ''')

    def test_gossip_uses_quest_ids_and_only_unambiguous_allowed_plain_options(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("questTools",{accept=true,turnIn=true,gossip=true,gossipIDs={["77"]=true,["78"]=true}}))
            assert(NemUI.Profiles:SetModuleEnabled("questTools",true))
            Test.availableQuests={{questID=9002,isTrivial=true},{questID=9003,isTrivial=false}}
            Test:Fire("GOSSIP_SHOW"); assert(Test.questActions[1] == "available:9003")
            Test.activeQuests={{questID=9004,isComplete=true}}
            Test:Fire("GOSSIP_SHOW"); assert(Test.questActions[2] == "active:9004")
            Test.activeQuests={}; Test.availableQuests={}
            Test.gossipOptions={{gossipOptionID=77,status=0,flags=0},{gossipOptionID=78,status=0,flags=0}}
            Test:Fire("GOSSIP_SHOW"); assert(#Test.questActions == 2)
            Test.gossipOptions[2]=nil; Test.gossipOptions[1].flags=1
            Test:Fire("GOSSIP_SHOW"); assert(#Test.questActions == 2)
            Test.gossipOptions[1].flags=0; Test:Fire("GOSSIP_SHOW"); assert(Test.questActions[3] == "gossip:77")
            assert(#NemUI.errors == 0)
        ''')

    def test_loot_requires_native_autoloot_and_leaves_confirmations_alone(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("loot",true))
            Test.lootCount=3; Test:Fire("LOOT_OPENED",false); assert(#Test.looted == 0)
            Test:Fire("LOOT_OPENED",true); assert(table.concat(Test.looted,",") == "3,2,1")
            Test:Fire("LOOT_BIND_CONFIRM",1); assert(#Test.looted == 3)
            Test:Fire("LOOT_CLOSED"); Test.combat=true; Test:Fire("LOOT_OPENED",true)
            assert(#Test.looted == 3 and #NemUI.errors == 0)
        ''')

    def test_acceptance_checks_group_timer_expiry_and_current_request(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("acceptance",{resurrect=true,summon=true}))
            assert(NemUI.Profiles:SetModuleEnabled("acceptance",true))
            Test.dead=true; Test:Fire("RESURRECT_REQUEST","Stranger"); Test:Advance(0.2); assert(not Test.resurrects)
            Test:Fire("RESURRECT_REQUEST","Friend-Realm"); Test:Fire("RESURRECT_REQUEST","Stranger")
            Test:Advance(0.2); assert(not Test.resurrects)
            Test.resTimer=true; Test:Fire("RESURRECT_REQUEST","Friend-Realm"); Test:Advance(0.2); assert(not Test.resurrects)
            Test.resTimer=false; Test:Fire("RESURRECT_REQUEST","Friend-Realm"); Test:Advance(0.2); assert(Test.resurrects == 1)
            Test.summoner="Friend-Realm"; Test.summonTime=30; Test:Fire("CONFIRM_SUMMON"); Test.summonTime=0
            Test:Advance(0.2); assert(not Test.summons)
            Test.summonTime=30; Test:Fire("CONFIRM_SUMMON"); Test:Advance(0.2); assert(Test.summons == 1)
            assert(#NemUI.errors == 0)
        ''')

    def test_interface_settings_restore_later_edits_win_and_hooks_stop_when_disabled(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("interfaceTools",{autoLoot=true,hideTalkingHead=true,lootAtMouse=true}))
            assert(NemUI.Profiles:SetModuleEnabled("interfaceTools",true))
            assert(Test.cvars.autoLootDefault == "1" and Test.cvars.lootUnderMouse == "1")
            TalkingHeadFrame:Show(); assert(not TalkingHeadFrame:IsShown())
            Test.cvars.lootUnderMouse="2"
            assert(NemUI.Profiles:SetModuleEnabled("interfaceTools",false))
            assert(Test.cvars.autoLootDefault == "0" and Test.cvars.lootUnderMouse == "2")
            TalkingHeadFrame:Show(); assert(TalkingHeadFrame:IsShown() and #NemUI.errors == 0)
        ''')

    def test_fishing_requires_session_and_manual_input_switches_cast_and_interact(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOption("fishing","key","F8"))
            assert(NemUI.Profiles:SetModuleEnabled("fishing",true))
            local f=NemUI.Modules.registry.fishing
            assert(not f.active and not f.button:IsShown() and not next(f.bindingOwner.bindings))
            assert(f:Toggle()); assert(f.bindingOwner.bindings.F8 == "SPELL Fishing")
            f.button:Click(); assert(Test.casts == 1)
            Test.channel=true; Test:Fire("UNIT_SPELLCAST_CHANNEL_START","player")
            assert(f.bindingOwner.bindings.F8 == "INTERACTTARGET" and Test.cvars.SoftTargetInteract == "3")
            f.button:Click(); assert(Test.casts == 1)
            Test.channel=false; Test:Fire("UNIT_SPELLCAST_CHANNEL_STOP","player")
            assert(f.bindingOwner.bindings.F8 == "SPELL Fishing" and Test.cvars.SoftTargetInteract == "1")
            assert(f:Toggle()); assert(not next(f.bindingOwner.bindings) and not f.button:IsShown())
            assert(#NemUI.errors == 0)
        ''')

    def test_fishing_double_click_debounces_and_does_not_cast_from_timers(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("fishing",{doubleClick=true}))
            assert(NemUI.Profiles:SetModuleEnabled("fishing",true))
            local f=NemUI.Modules.registry.fishing; assert(f:Toggle())
            f.button:Click(); assert(not Test.casts)
            Test:Advance(0.2); f.button:Click(); assert(Test.casts == 1)
            f.button:Click(); assert(Test.casts == 1)
            Test:Advance(0.9); f.button:Click(); assert(Test.casts == 1)
            Test:Advance(30); assert(Test.casts == 1)
            f.button:Click("RightButton"); assert(not f.active and #NemUI.errors == 0)
        ''')

    def test_fishing_sound_is_temporary_and_external_changes_survive_channel_updates(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("fishing",{enhancedSound=true,quietMusic=true}))
            assert(NemUI.Profiles:SetModuleEnabled("fishing",true))
            local f=NemUI.Modules.registry.fishing; assert(f:Toggle())
            assert(Test.cvars.Sound_SFXVolume == "0.3")
            Test.channel=true; Test:Fire("UNIT_SPELLCAST_CHANNEL_START","player")
            assert(Test.cvars.Sound_SFXVolume == "1" and Test.cvars.Sound_MusicVolume == "0")
            Test.cvars.Sound_SFXVolume="0.65"; Test:Fire("UNIT_SPELLCAST_CHANNEL_UPDATE","player")
            assert(Test.cvars.Sound_SFXVolume == "0.65")
            Test.channel=false; Test:Fire("UNIT_SPELLCAST_CHANNEL_STOP","player")
            assert(Test.cvars.Sound_SFXVolume == "0.65" and Test.cvars.Sound_MusicVolume == "0.5" and Test.cvars.Sound_AmbienceVolume == "0.7")
            assert(not next(NemUI.Tools.leases) and #NemUI.errors == 0)
        ''')

    def test_fishing_combat_state_clears_bindings_and_deferred_error_cleanup_is_safe(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOption("fishing","key","ALT-F"))
            assert(NemUI.Profiles:SetModuleEnabled("fishing",true))
            local f=NemUI.Modules.registry.fishing; assert(f:Toggle())
            Test.channel=true; Test:Fire("UNIT_SPELLCAST_CHANNEL_START","player")
            Test.combat=true; Test:Fire("PLAYER_REGEN_DISABLED")
            assert(not next(f.bindingOwner.bindings) and not f.active and not f.button:IsShown())
            NemUI.Modules:Fail(f,"fixture")
            assert(NemUI.Layout.restores["fishing-controls"])
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED")
            assert(not next(f.bindingOwner.drivers) and not next(NemUI.Tools.leases))
            assert(Test.cvars.SoftTargetInteract == "1" and not f.button:GetAttribute("type1"))
        ''')

    def test_fishing_rejects_missing_profession_invalid_keys_and_competing_owner(self):
        self.login()
        self.run_lua('''
            assert(not NemUI.Profiles:SetModuleOption("fishing","key","BUTTON1"))
            assert(not NemUI.Profiles:SetModuleOption("fishing","key","ALT-"))
            assert(not NemUI.Profiles:SetModuleOption("fishing","key","CTRL-CTRL-F"))
            assert(NemUI.Profiles:SetModuleEnabled("fishing",true))
            Test.noFishing=true; assert(not NemUI.Modules.registry.fishing:Toggle())
            Test.noFishing=false; Test.loadedAddons.BetterFishing=true
            NemUI:ApplyProfile("fixture")
            assert(NemUI.Modules.registry.fishing.status == "blocked" and #NemUI.errors == 0)
        ''')

    def test_crafting_reagent_cells_handle_late_loading_pool_reuse_and_restore(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleEnabled("craftingOrders",true))
            ProfessionsFrame=CreateFrame("Frame",nil,UIParent)
            local cell=CreateFrame("Frame",nil,ProfessionsFrame)
            cell.ReagentsContainer=CreateFrame("Frame",nil,cell)
            cell.Text=cell:CreateFontString(); cell.Text:SetText("Native Some")
            cell.rowData={option={reagentState=1,reagents={{source=1,reagentInfo={quantity=3,reagent={itemID=123}}}}}}
            cell.Populate=function(frame,data) frame.rowData=data; frame.Text:SetText("Native updated") end
            Test:Fire("ADDON_LOADED","Blizzard_Professions")
            assert(cell.Text:GetText() == "|cffffcc66Some|r")
            cell:Populate({option={reagentState=0,reagents={}}})
            assert(cell.Text:GetText() == "|cff66dd99All|r")
            cell:GetScript("OnEnter")(cell); assert(GameTooltip:IsOwned(cell))
            assert(NemUI.Profiles:SetModuleEnabled("craftingOrders",false))
            assert(cell.Text:GetText() == "Native updated" and not GameTooltip.shown)
            cell:Populate({option={reagentState=2,reagents={}}})
            assert(cell.Text:GetText() == "Native updated" and #NemUI.errors == 0)
        ''')

    def test_crafting_reagent_cleanup_preserves_later_external_label_changes(self):
        self.login()
        self.run_lua('''
            ProfessionsFrame=CreateFrame("Frame",nil,UIParent)
            local cell=CreateFrame("Frame",nil,ProfessionsFrame)
            cell.ReagentsContainer=CreateFrame("Frame",nil,cell); cell.Text=cell:CreateFontString()
            cell.Populate=function() end; cell.rowData={option={reagentState=2}}; cell.Text:SetText("None")
            assert(NemUI.Profiles:SetModuleEnabled("craftingOrders",true))
            cell.Text:SetText("Another addon label")
            Test:Advance(2); assert(cell.Text:GetText() == "Another addon label")
            assert(NemUI.Profiles:SetModuleEnabled("craftingOrders",false))
            assert(cell.Text:GetText() == "Another addon label" and #NemUI.errors == 0)
        ''')

    def test_tools_settings_save_keys_exclusions_and_individual_switches(self):
        self.login()
        self.run_lua('''
            SlashCmdList.NEMUI("fish")
            local o=NemUI.Options
            assert(o.currentPage == "tools" and o.toolsPage == "fishing")
            o.fishingEnabled:Click(); o.fishingKey:SetText("alt-f")
            local apply
            for _,frame in ipairs(Test.frames) do if frame.label and frame.label:GetText() == "Apply key" then apply=frame end end
            apply:Click(); assert(NemUI.profile.modules.fishing.options.key == "ALT-F")
            SlashCmdList.NEMUI("fish"); assert(NemUI.Modules.registry.fishing.active)
            SlashCmdList.NEMUI("fish"); assert(not NemUI.Modules.registry.fishing.active)
            o.vendorIDs:SetText("00123, 456"); assert(o:SaveIDs("vendor","excludedItems",o.vendorIDs))
            assert(NemUI.profile.modules.vendor.options.excludedItems["123"])
            o.vendorIDs:SetText("456"); assert(o:SaveIDs("vendor","excludedItems",o.vendorIDs))
            assert(not NemUI.profile.modules.vendor.options.excludedItems["123"])
            o.vendorIDs:SetText("456; bad"); assert(not o:SaveIDs("vendor","excludedItems",o.vendorIDs))
            o.questToolsEnabled:Click(); o.lootEnabled:Click()
            assert(NemUI.Modules.registry.questTools.enabled and NemUI.Modules.registry.loot.enabled)
            Test.combat=true; Test:Fire("PLAYER_REGEN_DISABLED")
            assert(not o.vendorEnabled:IsEnabled() and not o.fishingToggle:IsEnabled())
            assert(#NemUI.errors == 0)
        ''')

    def test_tool_modifier_overrides_and_disable_cancel_pending_acceptance(self):
        self.login()
        self.run_lua('''
            Test:Junk(1,1); assert(NemUI.Profiles:SetModuleOptions("vendor",{sellJunk=true,override="CTRL"}))
            assert(NemUI.Profiles:SetModuleEnabled("vendor",true))
            Test.ctrl=true; Test:OpenMerchant(); Test:Advance(1); assert(#Test.sales == 0)
            Test.ctrl=false; Test:CloseMerchant(); Test:OpenMerchant(); Test:Advance(1); assert(#Test.sales == 1)
            assert(NemUI.Profiles:SetModuleOptions("acceptance",{summon=true}))
            assert(NemUI.Profiles:SetModuleEnabled("acceptance",true))
            Test.summoner="Friend-Realm"; Test.summonTime=30; Test:Fire("CONFIRM_SUMMON")
            assert(NemUI.Profiles:SetModuleEnabled("acceptance",false)); Test:Advance(1)
            assert(not Test.summons and #NemUI.errors == 0)
        ''')

    def test_delayed_guild_repair_does_not_spend_personal_funds(self):
        self.login()
        self.run_lua('''
            Test.repairCost=1000; Test.guildRepair=true; Test.guildAllowance=-1; Test.guildBalance=5000; Test.repairDelay=0.6
            assert(NemUI.Profiles:SetModuleOption("vendor","repair",true))
            assert(NemUI.Profiles:SetModuleEnabled("vendor",true))
            local balance=Test.balance
            Test:OpenMerchant(); Test:Advance(2)
            assert(#Test.repairs == 1 and Test.repairs[1] == true and Test.balance == balance)
            assert(NemUI.Modules.registry.vendor.session.guild and #NemUI.errors == 0)
        ''')

    def test_fishing_uses_current_spellbook_without_deprecated_global(self):
        self.login()
        self.run_lua('''
            IsPlayerSpell=nil
            assert(NemUI.Profiles:SetModuleEnabled("fishing",true))
            local f=NemUI.Modules.registry.fishing
            assert(f:Toggle() and f.button:GetAttribute("spell") == "Fishing")
            Test.channel=true; Test.channelID=131476; Test:Fire("UNIT_SPELLCAST_CHANNEL_START","player")
            assert(f.channeling and #NemUI.errors == 0)
        ''')

    def test_vendor_waits_for_observed_sale_and_skips_refundable_or_unloaded_items(self):
        self.login()
        self.run_lua('''
            Test:Junk(1,1); Test:Junk(2,2,{refund={refundSeconds=300}}); Test:Junk(3,3)
            Test.itemData[3].unloaded=true; Test.saleDelay=0.6
            assert(NemUI.Profiles:SetModuleOption("vendor","sellJunk",true))
            assert(NemUI.Profiles:SetModuleEnabled("vendor",true))
            Test:OpenMerchant(); Test:Advance(0.5)
            assert(#Test.sales == 1 and NemUI.Modules.registry.vendor.session.items == 0)
            Test:Advance(2)
            assert(NemUI.Modules.registry.vendor.session.items == 2 and #Test.sales == 1)
            assert(Test.bags[0][2] and Test.bags[0][3] and #NemUI.errors == 0)
        ''')

    def test_tool_preferences_inherit_and_export_without_live_session_state(self):
        self.login()
        self.run_lua('''
            local p=NemUI.Profiles
            assert(p:SetModuleOption("fishing","key","F8"))
            assert(p:SetScope("character")); assert(p:SetModuleOption("vendor","excludedItems",{["123"]=true}))
            assert(p:SetScope("specialization")); assert(p:SetModuleOption("fishing","sfxVolume",0.8))
            assert(p:SetModuleEnabled("fishing",true)); assert(NemUI.Modules.registry.fishing:Toggle())
            local exported=assert(p:Export()); assert(p:Import("Tools setup",exported))
            assert(not NemUI.Modules.registry.fishing.active)
            assert(NemUI.profile.modules.fishing.options.key == "F8")
            assert(NemUI.profile.modules.fishing.options.sfxVolume == 0.8)
            assert(NemUI.profile.modules.vendor.options.excludedItems["123"])
            assert(p:Select("Default")); assert(p:SetScope("account"))
            assert(NemUI.profile.modules.fishing.options.sfxVolume == 1 and not NemUI.profile.modules.vendor.options.excludedItems["123"])
            assert(#NemUI.errors == 0)
        ''')

    def test_replacing_id_lists_counts_enabled_ids_and_preserves_sparse_disables(self):
        self.login()
        self.run_lua('''
            NemUI.Options:OpenTools("vendor")
            local first,second={},{}
            for i=1,100 do first[i]=tostring(i); second[i]=tostring(i+100) end
            local o=NemUI.Options
            o.vendorIDs:SetText(table.concat(first,",")); assert(o:SaveIDs("vendor","excludedItems",o.vendorIDs))
            o.vendorIDs:SetText(table.concat(second,",")); assert(o:SaveIDs("vendor","excludedItems",o.vendorIDs))
            local ids=NemUI.profile.modules.vendor.options.excludedItems
            assert(ids["1"] == false and ids["101"] == true)
            assert(not NemUI.Profiles:SetModuleOption("vendor","excludedItems",{["001"]=true}))
            assert(#NemUI.errors == 0)
        ''')


class MessengerChecks(unittest.TestCase):
    setUp = CoreChecks.setUp
    run_lua = CoreChecks.run_lua
    login = CoreChecks.login

    def model(self, persistent=False):
        self.login()
        self.lua.globals().persistent = persistent
        self.run_lua('''
            Test.chatOptions={persistHistory=persistent,saveDrafts=false,retentionDays=30,maxMessages=100}
            Test.chat=assert(NemUI.Messages:Open("Neiwa-Zul'jin",Test.chatOptions))
            Test.alice=assert(NemUI.Messages:Player("Alice"))
        ''')

    def enable(self):
        self.login()
        self.run_lua('assert(NemUI.Profiles:SetModuleEnabled("messenger",true)); Test.messenger=NemUI.Modules.registry.messenger')

    def test_messenger_identity_is_realm_qualified_and_battletag_separate(self):
        self.model()
        self.run_lua('''
            local m=NemUI.Messages
            assert(Test.alice.key == m:Player("alice-Zul'jin").key)
            assert(Test.alice.key ~= m:Player("Alice-OtherRealm").key)
            assert(m:BattleTag("Friend#1234").key == "bnet:friend#1234")
            assert(not m:Player("Alice|Haddon:bad") and not m:Player("Alice" .. string.char(10) .. "Name"))
            assert(not m:BattleTag("Friend") and not m:BattleTag("Bad Tag#1234"))
        ''')

    def test_message_store_defaults_to_session_only_and_saves_only_opted_in_drafts(self):
        self.model()
        self.run_lua('''
            local row=Test.chat:Append(Test.alice,"fixture body","in")
            assert(Test.chat:SetDraft(row.key,"fixture draft")); Test.chat:Save()
            assert(NemUIChatDB == nil and Test.chat:Unread() == 1)
            Test.chat.options.persistHistory=true; Test.chat:Save()
            local saved=NemUIChatDB.characters["Neiwa-Zul'jin"].conversations[row.key]
            assert(saved.messages[1].text == "fixture body" and saved.draft == nil)
            Test.chat.options.saveDrafts=true; Test.chat:Save()
            assert(NemUIChatDB.characters["Neiwa-Zul'jin"].conversations[row.key].draft == "fixture draft")
            Test.chat.options.persistHistory=false; Test.chat:Save()
            assert(not NemUIChatDB.characters["Neiwa-Zul'jin"] and #Test.chat.conversations[row.key].messages == 1)
        ''')

    def test_history_is_per_character_and_clear_does_not_touch_other_characters(self):
        self.model(True)
        self.run_lua('''
            Test.chat:Append(Test.alice,"warrior fixture","in"); Test.chat:Save()
            local priest=assert(NemUI.Messages:Open("Maranzya-Zul'jin",Test.chatOptions))
            priest:Append(Test.alice,"priest fixture","out"); priest:Save()
            assert(NemUI.Messages:ClearCharacter("Neiwa-Zul'jin"))
            assert(not next(Test.chat.conversations) and not NemUIChatDB.characters["Neiwa-Zul'jin"])
            assert(NemUIChatDB.characters["Maranzya-Zul'jin"].conversations[Test.alice.key].messages[1].text == "priest fixture")
        ''')

    def test_retention_counts_contacts_and_total_bytes_are_bounded(self):
        self.model(True)
        self.run_lua('''
            Test.chat.options.maxMessages=2
            Test.chat:Append(Test.alice,"expired fixture","in",GetServerTime()-40*86400)
            assert(not Test.chat.conversations[Test.alice.key])
            for i=1,3 do Test.chat:Append(Test.alice,"message " .. i,"in") end
            assert(#Test.chat.conversations[Test.alice.key].messages == 2)
            NemUI.Messages.maxContacts=2
            Test.chat:Append(assert(NemUI.Messages:Player("Bob")),"b","in")
            Test.chat:Append(assert(NemUI.Messages:Player("Carl")),"c","in")
            local count=0; for _ in pairs(Test.chat.conversations) do count=count+1 end; assert(count == 2)
            NemUI.Messages.maxBytes=10
            Test.chat:Append(assert(NemUI.Messages:Player("David")),"1234567890","in")
            local bytes=0; for _,c in pairs(Test.chat.conversations) do for _,m in ipairs(c.messages) do bytes=bytes+#m.text end end
            assert(bytes <= 10)
        ''')

    def test_history_search_is_literal_and_keeps_unread_contacts_first(self):
        self.model()
        self.run_lua('''
            Test.chat:Append(Test.alice,"[literal] fixture","in")
            local bob=assert(NemUI.Messages:Player("Bob"))
            Test.chat:Append(bob,"other fixture","out")
            assert(Test.chat:List("")[1].key == Test.alice.key)
            assert(#Test.chat:List("[literal]") == 1 and #Test.chat:List(".*") == 0)
            Test.chat:MarkRead(Test.alice.key); assert(Test.chat:Unread() == 0)
        ''')

    def test_corrupt_or_future_history_is_retained_without_blocking_core(self):
        self.model()
        self.run_lua('''
            local original={schemaVersion=99,characters={}}
            NemUIChatDB=original
            local model,err=NemUI.Messages:Open("Maranzya-Zul'jin",Test.chatOptions)
            assert(not model and err and NemUIChatDB == original and NemUI.ready)
            original={schemaVersion=1,characters={bad={conversations={bad={kind="player",target="Alice",messages={{text={},at=1,direction="in"}}}}}}}
            NemUIChatDB=original
            assert(not NemUI.Messages:Open("Maranzya-Zul'jin",Test.chatOptions))
            assert(NemUIChatDB == original and #NemUI.errors == 0)
        ''')

    def test_messages_do_not_enter_profile_exports(self):
        self.model(True)
        self.run_lua('''
            Test.chat:Append(Test.alice,"PRIVATE_FIXTURE_SENTINEL","in"); Test.chat:Save()
            local export=assert(NemUI.Profiles:Export())
            assert(not export:find("PRIVATE_FIXTURE_SENTINEL",1,true))
            NemUI.Messages.instances={}
            local restored=assert(NemUI.Messages:Open("Neiwa-Zul'jin",Test.chatOptions))
            assert(restored.conversations[Test.alice.key].messages[1].text == "PRIVATE_FIXTURE_SENTINEL")
        ''')

    def test_transport_deduplicates_line_ids_but_preserves_repeated_real_messages(self):
        self.enable()
        self.run_lua('''
            Test:Whisper("CHAT_MSG_WHISPER","fixture","Alice",10)
            Test:Whisper("CHAT_MSG_WHISPER","fixture","Alice",10)
            Test:Whisper("CHAT_MSG_WHISPER","fixture","Alice",11)
            local key=NemUI.Messages:Player("Alice").key
            assert(#Test.messenger.model.conversations[key].messages == 2)
            assert(Test.messenger.model:Unread() == 2 and #Test.whisperSends == 0 and #NemUI.errors == 0)
        ''')

    def test_send_waits_for_native_echo_preserves_new_draft_and_never_retries(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            local row=f.model:Ensure(assert(NemUI.Messages:Player("Alice")))
            f.model:SetDraft(row.key,"fixture outgoing")
            assert(f.transport:Send(row.key,row.draft)); assert(#row.messages == 0)
            assert(not f.transport:Send(row.key,row.draft) and #Test.whisperSends == 1)
            f.model:SetDraft(row.key,"new draft")
            Test:Whisper("CHAT_MSG_WHISPER_INFORM","fixture outgoing","Alice",20)
            assert(#row.messages == 1 and row.draft == "new draft" and not f.transport.pending[row.key])
            Test:Advance(1); assert(f.transport:Send(row.key,"not confirmed"))
            Test:Advance(9); assert(#Test.whisperSends == 2 and row.draft == "new draft")
            assert(not f.transport.pending[row.key] and f.transport.status[row.key]:find("No confirmation",1,true))
            assert(#NemUI.errors == 0)
        ''')

    def test_synchronous_echo_is_not_lost_and_api_errors_do_not_log_private_text(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            local row=f.model:Ensure(assert(NemUI.Messages:Player("Alice")))
            f.model:SetDraft(row.key,"fixture sync"); Test.syncEcho=true
            assert(f.transport:Send(row.key,row.draft)); assert(#row.messages == 1 and row.draft == "")
            Test.syncEcho=false; Test.sendError=true; Test:Advance(1)
            f.model:SetDraft(row.key,"PRIVATE_SEND_SENTINEL")
            assert(not f.transport:Send(row.key,row.draft))
            assert(row.draft == "PRIVATE_SEND_SENTINEL" and not f.transport.pending[row.key])
            for _,message in ipairs(Test.messages) do assert(not message:find("PRIVATE_SEND_SENTINEL",1,true)) end
            for _,message in ipairs(Test.errors) do assert(not message:find("PRIVATE_SEND_SENTINEL",1,true)) end
            assert(#NemUI.errors == 0)
        ''')

    def test_battlenet_uses_current_presence_id_and_never_persists_real_names_or_ids(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            Test:Whisper("CHAT_MSG_BN_WHISPER","fixture bnet","PRIVATE_REAL_NAME",30,42)
            local row=f.model.conversations["bnet:friend#1234"]
            assert(row and row.label == "Friend#1234")
            assert(f.transport:NativeReply(row.key) and Test.nativeReplies[1].kind == "bnet")
            Test.bnFriends[1].bnetAccountID=77
            assert(f.transport:Send(row.key,"fixture reply")); assert(Test.whisperSends[1].accountID == 77)
            Test:Whisper("CHAT_MSG_BN_WHISPER_INFORM","fixture reply","PRIVATE_REAL_NAME",31,77)
            assert(#row.messages == 2)
            assert(NemUI.Profiles:SetModuleOption("messenger","persistHistory",true)); f.model:Save()
            local saved=NemUIChatDB.characters[NemUI.Profiles.context.characterKey].conversations[row.key]
            assert(saved.target == "Friend#1234" and saved.accountID == nil and saved.accountName == nil)
            Test.bnFriends={}; Test:Advance(1)
            assert(not f.transport:Send(row.key,"unavailable") and #Test.whisperSends == 1)
            assert(#NemUI.errors == 0)
        ''')

    def test_lockdown_secret_ignored_and_censored_data_fall_back_without_capture_or_replay(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            local restricted={}; issecretvalue=function(value) return value == restricted end
            Test.chatLocked=true; Test:Whisper("CHAT_MSG_WHISPER",restricted,restricted,40)
            assert(not next(f.model.conversations) and #Test.whisperSends == 0)
            Test.chatLocked=false; Test:Whisper("CHAT_MSG_WHISPER",restricted,"Alice",41)
            Test.ignoredPlayer="Alice-Zul'jin"; Test:Whisper("CHAT_MSG_WHISPER","ignored fixture","Alice",42)
            Test.ignoredPlayer=nil; Test.censoredLine=43; Test:Whisper("CHAT_MSG_WHISPER","censored fixture","Alice",43)
            assert(not next(f.model.conversations))
            Test.censoredLine=nil; Test:Advance(2); Test:Whisper("CHAT_MSG_WHISPER","new accessible fixture","Alice",44)
            assert(f.model:Unread() == 1 and #NemUI.errors == 0)
        ''')

    def test_sensitive_handler_failures_are_redacted_and_native_reply_only_opens_composer(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            local row=f.model:Ensure(assert(NemUI.Messages:Player("Alice")))
            assert(f.transport:NativeReply(row.key)); assert(#Test.nativeReplies == 1 and #Test.whisperSends == 0)
            f.model.Append=function() error("PRIVATE_EVENT_SENTINEL") end
            Test:Whisper("CHAT_MSG_WHISPER","fixture","Alice",50)
            assert(not f.enabled and f.status == "error")
            for _,message in ipairs(Test.messages) do assert(not message:find("PRIVATE_EVENT_SENTINEL",1,true)) end
            for _,message in ipairs(Test.errors) do assert(not message:find("PRIVATE_EVENT_SENTINEL",1,true)) end
        ''')

    def test_window_keeps_separate_drafts_searches_history_and_sends_only_on_enter(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            assert(not f.window:IsShown()); assert(f:Toggle())
            assert(f:NewConversation("Alice"))
            f.compose:SetText("draft for Alice")
            assert(f:NewConversation("Bob")); f.compose:SetText("draft for Bob")
            assert(f:Select(assert(NemUI.Messages:Player("Alice"))))
            assert(f.compose:GetText() == "draft for Alice" and #Test.whisperSends == 0)
            f.compose:GetScript("OnEnterPressed")(); assert(#Test.whisperSends == 1)
            Test:Whisper("CHAT_MSG_WHISPER_INFORM","draft for Alice","Alice",60); Test:Advance(0.1)
            assert(f.compose:GetText() == "" and f.log.lines[#f.log.lines]:find("draft for Alice",1,true))
            f.search:SetText("draft for Alice"); Test:Advance(0.1)
            assert(#f.visibleContacts == 1 and f.visibleContacts[1].target == "Alice-Zul'jin")
            assert(#NemUI.errors == 0)
        ''')

    def test_unread_notice_badge_auto_open_and_sound_preserve_compose_focus(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            Test:Whisper("CHAT_MSG_WHISPER","first fixture","Alice",61); Test:Advance(0.1)
            assert(f.notice:IsShown() and NemUI.Modules.registry.launcher.messageBadge:GetText() == "1")
            assert(not Test.playedSounds and not f.compose:HasFocus())
            f.notice:Click(); assert(f.window:IsShown() and f.model:Unread() == 0)
            f.compose:SetText("unfinished draft"); f.compose:SetFocus()
            assert(NemUI.Profiles:SetModuleOptions("messenger",{autoOpen=true,sound="whisper"}))
            Test:Whisper("CHAT_MSG_WHISPER","other fixture","Bob",62); Test:Advance(0.1)
            assert(f.selected == NemUI.Messages:Player("Alice").key and f.compose:GetText() == "unfinished draft")
            assert(f.compose:HasFocus() and Test.playedSounds == 1)
            f.window:Hide(); Test:Whisper("CHAT_MSG_WHISPER","new fixture","Carl",63); Test:Advance(0.1)
            assert(f.window:IsShown() and f.selected == NemUI.Messages:Player("Carl").key)
            assert(not f.compose:HasFocus() and #NemUI.errors == 0)
        ''')

    def test_scrolled_history_preserves_position_and_unread_until_marked_read(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            f:Toggle(); f:NewConversation("Alice")
            Test:Whisper("CHAT_MSG_WHISPER","first","Alice",64); Test:Advance(0.1)
            f.log:SetScrollOffset(3)
            Test:Whisper("CHAT_MSG_WHISPER","second","Alice",65); Test:Advance(0.1)
            assert(f.log:GetScrollOffset() == 4 and f.model:Unread() == 1)
            f.markRead:Click(); assert(f.model:Unread() == 0 and f.log:AtBottom())
            assert(#NemUI.errors == 0)
        ''')

    def test_window_combat_and_layout_suspension_preserve_an_intentionally_closed_window(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger; f:Toggle(); assert(f.window:IsShown())
            Test.combat=true; Test:Fire("PLAYER_REGEN_DISABLED"); assert(not f.window:IsShown())
            Test.combat=false; Test:Fire("PLAYER_REGEN_ENABLED"); assert(f.window:IsShown())
            UIParent:Hide(); assert(not f.window:IsShown()); UIParent:Show(); assert(f.window:IsShown())
            f.window:Hide(); NemUI.Layout:Refresh(); assert(not f.window:IsShown())
            assert(NemUI.Profiles:SetModuleEnabled("messenger",false))
            Test:Whisper("CHAT_MSG_WHISPER","after disable","Alice",66); Test:Advance(1)
            assert(not f.notice:IsShown() and NemUI.Modules.registry.launcher.messageBadge:GetText() == "")
            assert(#Test.whisperSends == 0 and #NemUI.errors == 0)
        ''')

    def test_clear_confirmation_rechecks_new_messages_and_removes_saved_copy(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            assert(NemUI.Profiles:SetModuleOption("messenger","persistHistory",true))
            Test:Whisper("CHAT_MSG_WHISPER","fixture one","Alice",67); Test:Advance(0.6)
            f:Toggle(); local key=f.selected
            assert(f:RequestClear(key)); Test:Whisper("CHAT_MSG_WHISPER","fixture two","Alice",68); Test:Advance(0.1)
            assert(not f.confirm:IsShown() and not f:ClearConfirmed())
            assert(f:RequestClear(key)); assert(f:ClearConfirmed())
            assert(not f.model.conversations[key] and not NemUIChatDB.characters[f.model.characterKey].conversations[key])
            assert(f.compose:GetText() == "" and #NemUI.errors == 0)
        ''')

    def test_links_use_native_allowlist_and_display_drops_inline_textures(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            assert(f:Link("item:123","fixture link","LeftButton")); assert(Test.openedLink == "item:123")
            assert(not f:Link("addon:untrusted","fixture link","LeftButton"))
            assert(Test.openedLink == "item:123")
            assert(f:DisplayText("a|Ttexture:9000:9000|tb|Aatlas:9000:9000|ac") == "abc")
            assert(#NemUI.errors == 0)
        ''')

    def test_settings_commands_launcher_and_profile_controls_do_not_send_messages(self):
        self.login()
        self.run_lua('''
            SlashCmdList.NEMUI("messages")
            local o=NemUI.Options
            assert(o.currentPage == "messenger" and not NemUI.Modules.registry.messenger.enabled)
            o.messengerEnabled:Click()
            local f=NemUI.Modules.registry.messenger
            assert(f.enabled and not f.window:IsShown())
            SlashCmdList.NEMUI("messenger"); assert(f.window:IsShown())
            Test.shift=true; NemUI.Modules.registry.launcher.button:Click(); Test.shift=false
            assert(not f.window:IsShown())
            o.layoutSteppers.messengerfontSize.plus:Click()
            assert(NemUI.profile.modules.messenger.options.fontSize == 13)
            Test.combat=true; Test:Fire("PLAYER_REGEN_DISABLED")
            assert(not o.messengerEnabled:IsEnabled() and not o.messengerHistory:IsEnabled())
            assert(#Test.whisperSends == 0 and #NemUI.errors == 0)
        ''')

    def test_disabling_saved_history_purges_this_character_even_with_module_off(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            assert(NemUI.Profiles:SetModuleOption("messenger","persistHistory",true))
            Test:Whisper("CHAT_MSG_WHISPER","privacy fixture","Alice",70); Test:Advance(0.6)
            assert(NemUIChatDB.characters[f.model.characterKey])
            assert(NemUI.Profiles:SetModuleEnabled("messenger",false))
            assert(NemUI.Profiles:SetModuleOption("messenger","persistHistory",false))
            assert(not NemUIChatDB.characters[f.model.characterKey])
            assert(f.model:Unread() == 1 and #NemUI.errors == 0)
        ''')

    def test_settings_clear_reviews_new_arrivals_and_preserves_other_characters(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            assert(NemUI.Profiles:SetModuleOption("messenger","persistHistory",true))
            Test:Whisper("CHAT_MSG_WHISPER","warrior fixture","Alice",71); Test:Advance(0.6)
            local other=assert(NemUI.Messages:Open("Maranzya-Zul'jin",NemUI.profile.modules.messenger.options))
            other:Append(assert(NemUI.Messages:Player("Bob")),"priest fixture","in"); other:Save()
            local o=NemUI.Options; o:OpenMessenger(); o:ShowChatClear()
            Test:Whisper("CHAT_MSG_WHISPER","new arrival","Alice",72)
            o.chatClearConfirm:Click(); assert(not o.chatClear:IsShown() and f.model:Unread() == 2)
            o:ShowChatClear(); o.chatClearConfirm:Click()
            assert(not next(f.model.conversations) and not NemUIChatDB.characters[f.model.characterKey])
            assert(NemUIChatDB.characters["Maranzya-Zul'jin"] and #NemUI.errors == 0)
        ''')

    def test_missing_player_send_api_does_not_use_battlenet_and_conflict_is_blocked(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger
            local row=f.model:Ensure(assert(NemUI.Messages:Player("Alice")))
            C_ChatInfo.SendChatMessage=nil
            assert(not f.transport:Send(row.key,"fixture") and #Test.whisperSends == 0)
            Test.loadedAddons.WIM=true; NemUI:ApplyProfile("fixture")
            assert(f.status == "blocked" and not f.enabled)
            Test:Whisper("CHAT_MSG_WHISPER","native only fixture","Bob",73)
            assert(not f.model.conversations[NemUI.Messages:Player("Bob").key] and #NemUI.errors == 0)
        ''')

    def test_contact_limit_preserves_an_existing_draft_when_new_messages_arrive(self):
        self.model()
        self.run_lua('''
            NemUI.Messages.maxContacts=2
            local alice=Test.chat:Ensure(Test.alice); Test.chat:SetDraft(alice.key,"unfinished fixture draft")
            Test:Advance(1)
            Test.chat:Append(assert(NemUI.Messages:Player("Bob")),"fixture b","in")
            Test:Advance(1)
            Test.chat:Append(assert(NemUI.Messages:Player("Carl")),"fixture c","in")
            assert(Test.chat.conversations[alice.key].draft == "unfinished fixture draft")
            assert(not Test.chat.conversations[NemUI.Messages:Player("Bob").key])
        ''')

    def test_future_history_blocks_only_messenger_and_leaves_native_handling_available(self):
        self.login()
        self.run_lua('''
            local saved={schemaVersion=99,characters={}}
            NemUIChatDB=saved
            assert(NemUI.Profiles:SetModuleEnabled("messenger",true))
            local f=NemUI.Modules.registry.messenger
            assert(f.status == "blocked" and not f.enabled and NemUIChatDB == saved)
            assert(NemUI.ready and NemUI.Modules.registry.launcher.enabled and #NemUI.errors == 0)
            Test:Whisper("CHAT_MSG_WHISPER","native fixture","Alice",74)
            assert(#Test.whisperSends == 0)
        ''')

    def test_profile_reapplication_ends_pending_wait_without_retry_or_losing_the_draft(self):
        self.enable()
        self.run_lua('''
            local f=Test.messenger; f:Toggle(); f:NewConversation("Alice")
            f.compose:SetText("pending fixture"); assert(f:Submit())
            assert(NemUI.Profiles:SetGeneral("accent","gold"))
            Test:Advance(9)
            local row=f.model.conversations[NemUI.Messages:Player("Alice").key]
            assert(row.draft == "pending fixture" and #Test.whisperSends == 1)
            assert(f.feedbackText:find("check Blizzard chat",1,true) and #NemUI.errors == 0)
        ''')

    def test_history_and_opted_in_draft_restore_across_simulated_reload_without_sending(self):
        self.enable()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("messenger",{persistHistory=true,saveDrafts=true}))
            Test:Whisper("CHAT_MSG_WHISPER","reload fixture","Alice",75)
            local f=Test.messenger
            f.model:SetDraft(NemUI.Messages:Player("Alice").key,"saved draft fixture"); f.model:Save()
        ''')
        profile = self.lua.eval('assert(NemUI.Codec:Encode(NemUIDB))')
        history = self.lua.eval('assert(NemUI.Codec:Encode(NemUIChatDB))')
        self.setUp()
        self.lua.globals().savedProfiles = profile
        self.lua.globals().savedHistory = history
        self.run_lua('NemUIDB=assert(NemUI.Codec:Decode(savedProfiles)); NemUIChatDB=assert(NemUI.Codec:Decode(savedHistory))')
        self.login()
        self.run_lua('''
            local f=NemUI.Modules.registry.messenger
            local row=f.model.conversations[NemUI.Messages:Player("Alice").key]
            assert(row.messages[1].text == "reload fixture" and row.draft == "saved draft fixture")
            assert(row.unread == 1 and not f.window:IsShown() and #Test.whisperSends == 0 and #NemUI.errors == 0)
        ''')

    def test_inactive_history_retention_runs_when_profile_is_applied(self):
        self.login()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOption("messenger","persistHistory",true))
            local identity=assert(NemUI.Messages:Player("Alice"))
            NemUIChatDB={schemaVersion=1,characters={}}
            NemUIChatDB.characters[NemUI.Profiles.context.characterKey]={conversations={}}
            NemUIChatDB.characters[NemUI.Profiles.context.characterKey].conversations[identity.key]={kind="player",target=identity.target,messages={{text="expired fixture",at=GetServerTime()-40*86400,direction="in"}}}
            NemUI:ApplyProfile("retention fixture")
            assert(not next(NemUIChatDB.characters[NemUI.Profiles.context.characterKey].conversations))
            assert(not NemUI.Modules.registry.messenger.enabled and #Test.whisperSends == 0 and #NemUI.errors == 0)
        ''')

    def test_enabling_persistence_while_module_is_off_saves_existing_session_only(self):
        self.enable()
        self.run_lua('''
            Test:Whisper("CHAT_MSG_WHISPER","session fixture","Alice",76); Test:Advance(0.6)
            assert(NemUIChatDB == nil)
            assert(NemUI.Profiles:SetModuleEnabled("messenger",false))
            assert(NemUI.Profiles:SetModuleOption("messenger","persistHistory",true))
            local key=NemUI.Messages:Player("Alice").key
            assert(NemUIChatDB.characters[NemUI.Profiles.context.characterKey].conversations[key].messages[1].text == "session fixture")
            assert(#Test.whisperSends == 0 and #NemUI.errors == 0)
        ''')

    def test_partial_window_failure_cleans_up_and_redacts_diagnostics(self):
        self.login()
        self.run_lua('''
            NemUI.QuestUI.Scroll=function() error("PRIVATE_INTERFACE_SENTINEL") end
            assert(NemUI.Profiles:SetModuleEnabled("messenger",true))
            local f=NemUI.Modules.registry.messenger
            assert(f.status == "error" and not f.enabled and not f.window:IsShown())
            assert(#NemUI.errors == 1)
            for _,message in ipairs(Test.errors) do assert(not message:find("PRIVATE_INTERFACE_SENTINEL",1,true)) end
        ''')


class AnnouncementChecks(unittest.TestCase):
    setUp = CoreChecks.setUp
    run_lua = CoreChecks.run_lua
    login = CoreChecks.login

    def enable(self, spell=6552, patch=None):
        self.login()
        self.lua.globals().announcementSpell = str(spell)
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("announcements",{spells={[announcementSpell]={enabled=true}}}))
            assert(NemUI.Profiles:SetModuleEnabled("announcements",true)); Test.announcer=NemUI.Modules.registry.announcements
        ''')

    def test_catalogue_class_spellbook_and_verified_effect_capabilities(self):
        self.login()
        self.run_lua('''
            local a=NemUI.Announcements
            local options=a:DefaultSpell(a.byID[6552])
            assert(a:Capability(6552,options))
            assert(not a:Capability(20484,a:DefaultSpell(a.byID[20484])))
            Test.class="DRUID"; assert(a:Capability(20484,a:DefaultSpell(a.byID[20484])))
            options.stage="effect"; assert(not a:Capability(20484,options))
            Test.announcementKnown[20484]=false; options.stage="start"; assert(not a:Capability(20484,options))
            Test.class="PRIEST"; assert(a:Capability(2006,a:DefaultSpell(a.byID[2006])))
            assert(#Test.whisperSends == 0 and #NemUI.errors == 0)
        ''')

    def test_template_expansion_is_literal_bounded_and_rejects_missing_data(self):
        self.login()
        self.run_lua('''
            local a=NemUI.Announcements
            local values={spell="Pummel",spellID="6552",player="Neiwa",stage="Cast succeeded",target="100% fixture"}
            assert(a:Render("{stage}: {spell} / {target}",values) == "Cast succeeded: Pummel / 100% fixture")
            assert(not a:ValidateTemplate("Interrupted {enemySpell}"))
            assert(not a:ValidateTemplate("bad {spell"))
            assert(not a:ValidateTemplate("raw |Hspell:123|hlink|h"))
            assert(not a:Render("{link}",values))
            values.spell=string.rep("x",255); assert(not a:Render("Long {spell}",values))
            assert(a:DefaultSpell(a.byID[6552]).enabled == false)
        ''')

    def test_secret_metadata_and_missing_spellbook_api_are_unavailable(self):
        self.login()
        self.run_lua('''
            local hidden={}; issecretvalue=function(value) return value == hidden end
            Test.announcementNames[355]=hidden
            assert(not NemUI.Announcements:Metadata(355))
            Test.announcementNames[355]="Taunt"; C_SpellBook.IsSpellKnown=nil
            assert(not NemUI.Announcements:Metadata(355) and #NemUI.errors == 0)
        ''')

    def test_cast_success_defaults_to_local_and_does_not_claim_interrupt_effect(self):
        self.enable()
        self.run_lua('''
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"cast-one")
            assert(Test.announcer.stats.localOutput == 1 and #Test.announcementSends == 0)
            assert(Test.messages[#Test.messages]:find("Cast succeeded: Pummel.",1,true))
            assert(not Test.messages[#Test.messages]:find("Interrupted",1,true))
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"cast-one")
            assert(Test.announcer.stats.duplicates == 1 and Test.announcer.stats.localOutput == 1)
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"other-unit",nil,"party1")
            assert(Test.announcer.stats.localOutput == 1 and #NemUI.errors == 0)
        ''')

    def test_start_failure_and_success_are_distinct_and_target_is_correlated_to_sent_cast(self):
        self.enable(20484)
        self.run_lua('''
            Test.class="DRUID"; Test.announcer:RefreshIndex()
            assert(NemUI.Profiles:SetModuleOptions("announcements",{spells={["20484"]={template="{stage}: {spell} for {target}.",requireTarget=true}}}))
            Test:Cast("UNIT_SPELLCAST_SENT",20484,"rez-one","Alice")
            Test:Cast("UNIT_SPELLCAST_START",20484,"rez-one")
            assert(Test.announcer.stats.localOutput == 1 and Test.messages[#Test.messages]:find("Cast started: Rebirth for Alice.",1,true))
            Test:Cast("UNIT_SPELLCAST_FAILED",20484,"rez-one")
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",20484,"rez-one")
            assert(Test.announcer.stats.localOutput == 1)
            Test:Advance(6)
            Test:Cast("UNIT_SPELLCAST_START",20484,"unmatched")
            assert(Test.announcer.stats.localOutput == 1 and Test.announcer.lastReason:find("target",1,true))
            assert(#NemUI.errors == 0)
        ''')

    def test_channel_start_is_not_treated_as_completed_cast_or_verified_effect(self):
        self.enable(740)
        self.run_lua('''
            Test.class="DRUID"; Test.announcer:RefreshIndex()
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",740,"channel-one")
            assert(Test.announcer.stats.localOutput == 0)
            Test:Cast("UNIT_SPELLCAST_CHANNEL_START",740,"channel-one")
            assert(Test.announcer.stats.localOutput == 1 and Test.messages[#Test.messages]:find("Channel started",1,true))
            assert(NemUI.Profiles:SetModuleOptions("announcements",{spells={["740"]={stage="effect"}}}))
            Test:Advance(6); Test:Cast("UNIT_SPELLCAST_CHANNEL_START",740,"channel-two")
            assert(Test.announcer.stats.localOutput == 1 and #NemUI.errors == 0)
        ''')

    def test_auto_channel_chooses_instance_then_home_raid_or_party_and_solo_local(self):
        self.enable()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOption("announcements","destination","AUTO"))
            Test.homeParty=true; Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"party-one")
            assert(Test.announcementSends[1].channel == "PARTY")
            Test:Advance(6); Test.homeRaid=true; Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"raid-one")
            assert(Test.announcementSends[2].channel == "RAID")
            Test:Advance(6); Test.instanceGroup=true; Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"instance-one")
            assert(Test.announcementSends[3].channel == "INSTANCE_CHAT")
            Test:Advance(6); Test.homeParty=false; Test.homeRaid=false; Test.instanceGroup=false
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"solo-one")
            assert(#Test.announcementSends == 3 and Test.announcer.stats.localOutput == 1)
            assert(#NemUI.errors == 0)
        ''')

    def test_context_opt_outs_are_not_overridden_by_local_fallback(self):
        self.enable()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("announcements",{solo=false}))
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"solo-muted")
            assert(Test.announcer.stats.localOutput == 0)
            Test.homeParty=true; Test.instanceType="party"
            assert(NemUI.Profiles:SetModuleOptions("announcements",{instances=false}))
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"instance-muted")
            assert(Test.announcer.stats.localOutput == 0)
            Test.instanceType="arena"; Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"pvp-muted")
            assert(Test.announcer.stats.localOutput == 0 and #Test.announcementSends == 0)
        ''')

    def test_restriction_transition_discards_targets_and_does_not_replay_old_messages(self):
        self.enable()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("announcements",{spells={["6552"]={template="{spell}: {target}",requireTarget=true}}}))
            Test:Cast("UNIT_SPELLCAST_SENT",6552,"old-cast","PRIVATE_TARGET")
            Test:Fire("ADDON_RESTRICTION_STATE_CHANGED",Enum.AddOnRestrictionType.Chat,1)
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"old-cast")
            Test.chatLocked=true; Test:Advance(1)
            Test.chatLocked=false; Test:Fire("ADDON_RESTRICTION_STATE_CHANGED",Enum.AddOnRestrictionType.Chat,0)
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"old-cast")
            assert(Test.announcer.stats.localOutput == 0 and not next(Test.announcer.targets))
            Test:Cast("UNIT_SPELLCAST_SENT",6552,"new-cast","Alice")
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"new-cast")
            assert(Test.announcer.stats.localOutput == 1)
            Test:Advance(10); assert(Test.announcer.stats.localOutput == 1 and #Test.announcementSends == 0)
        ''')

    def test_secret_values_and_target_expiration_never_use_the_current_target(self):
        self.enable()
        self.run_lua('''
            local secret={}; issecretvalue=function(value) return value == secret end
            assert(NemUI.Profiles:SetModuleOptions("announcements",{spells={["6552"]={template="{spell}: {target}",requireTarget=true}}}))
            Test:Cast("UNIT_SPELLCAST_SENT",6552,"secret-target",secret)
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"secret-target")
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",secret,"secret-id")
            Test:Fire("UNIT_SPELLCAST_SUCCEEDED",secret,"guid",6552)
            Test:Cast("UNIT_SPELLCAST_SENT",6552,"expired-target","Alice"); Test:Advance(31)
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"expired-target")
            assert(Test.announcer.stats.localOutput == 0 and #NemUI.errors == 0)
        ''')

    def test_global_and_spell_intervals_drop_output_without_queues(self):
        self.enable()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("announcements",{spells={["355"]={enabled=true}}}))
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"rate-one")
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",355,"global-limited")
            Test:Advance(2); Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"spell-limited")
            assert(Test.announcer.stats.localOutput == 1 and Test.announcer.stats.limited == 2)
            Test:Advance(10); assert(Test.announcer.stats.localOutput == 1)
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"fresh-later")
            assert(Test.announcer.stats.localOutput == 2 and #NemUI.errors == 0)
        ''')

    def test_group_api_errors_are_redacted_and_fallback_is_local_only(self):
        self.enable()
        self.run_lua('''
            assert(NemUI.Profiles:SetModuleOptions("announcements",{destination="PARTY",spells={["6552"]={template="PRIVATE_TEMPLATE {spell}"}}}))
            Test.homeParty=true; Test.announcementSendError=true
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"error-one")
            assert(#Test.announcementSends == 0 and Test.announcer.stats.failed == 1 and Test.announcer.stats.localOutput == 1)
            for _,message in ipairs(Test.errors) do assert(not message:find("PRIVATE_TEMPLATE",1,true)) end
            assert(#NemUI.errors == 0)
            assert(NemUI.Profiles:SetModuleOption("announcements","fallbackLocal",false))
            Test:Advance(6); Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"error-two")
            assert(Test.announcer.stats.localOutput == 1)
        ''')

    def test_spell_editor_saves_opt_in_atomically_and_preview_is_always_local(self):
        self.login()
        self.run_lua('''
            SlashCmdList.NEMUI("announce")
            local o=NemUI.Options
            assert(o.currentPage == "announcements" and not NemUI.Modules.registry.announcements.enabled)
            o:SelectAnnouncementSpell(6552)
            o.announcementSpellEnabled:Click()
            assert(o.announcementDraft.enabled and not NemUI.Announcements:SpellOptions(NemUI.profile.modules.announcements.options,6552).enabled)
            o.announcementTemplate:SetText("{stage}: {spell} / {target}.")
            o.announcementPreview:Click()
            assert(Test.messages[#Test.messages]:find("preview - no cast observed",1,true) and #Test.announcementSends == 0)
            o.announcementSave:Click(); o.announcementsEnabled:Click()
            Test:Cast("UNIT_SPELLCAST_SENT",6552,"editor-one","Alice")
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"editor-one")
            assert(NemUI.Modules.registry.announcements.stats.localOutput == 1 and #Test.announcementSends == 0)
            Test.combat=true; Test:Fire("PLAYER_REGEN_DISABLED")
            assert(not o.announcementSave:IsEnabled() and not o.announcementsEnabled:IsEnabled())
            assert(#NemUI.errors == 0)
        ''')

    def test_invalid_spell_form_is_not_saved_and_custom_spells_start_disabled(self):
        self.login()
        self.run_lua('''
            local o=NemUI.Options; o:OpenAnnouncements()
            o:SelectAnnouncementSpell(6552)
            o.announcementTemplate:SetText("bad {unknown}")
            assert(not o:SaveAnnouncementSpell())
            assert(not NemUI.profile.modules.announcements.options.spells["6552"])
            Test.announcementNames[99991]="Custom fixture"; Test.announcementKnown[99991]=true
            o.announcementCustomID:SetText("99991"); assert(o:AddAnnouncementSpell())
            assert(o.announcementID == 99991 and not o.announcementDraft.enabled)
            assert(o.announcementTab == "spells" and o.announcementClass == "CUSTOM")
            o.announcementCustomID:SetText("not an ID"); assert(not o:AddAnnouncementSpell())
            assert(#Test.announcementSends == 0 and #NemUI.errors == 0)
        ''')

    def test_spell_overrides_resolve_deterministically_without_duplicate_output(self):
        self.enable()
        self.run_lua('''
            Test.announcementOverride={[6552]=99991}; Test.announcementKnown[99991]=true; Test.announcementNames[99991]="Override fixture"
            Test.announcer:RefreshIndex()
            assert(Test.announcer.index[99991] == 6552)
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",99991,"alias-one")
            assert(Test.announcer.stats.localOutput == 1 and Test.messages[#Test.messages]:find("Override fixture",1,true))
            assert(NemUI.Profiles:SetModuleOptions("announcements",{spells={["99991"]={enabled=true}}}))
            assert(Test.announcer.index[99991] == 99991)
            Test:Advance(6); Test:Cast("UNIT_SPELLCAST_SUCCEEDED",99991,"alias-two")
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",99991,"alias-two")
            assert(Test.announcer.stats.localOutput == 2 and #NemUI.errors == 0)
        ''')

    def test_announcement_scopes_exports_and_status_exclude_observed_targets(self):
        self.enable()
        self.run_lua('''
            local p=NemUI.Profiles
            Test:Cast("UNIT_SPELLCAST_SENT",6552,"PRIVATE_CAST_GUID","PRIVATE_CAST_TARGET")
            assert(p:SetScope("character")); assert(p:SetModuleOptions("announcements",{spells={["6552"]={template="Own {spell}."}}}))
            assert(p:SetScope("specialization")); assert(p:SetModuleOptions("announcements",{spells={["6552"]={minInterval=25}}}))
            local exported=assert(p:Export())
            assert(not exported:find("PRIVATE_CAST_TARGET",1,true) and not exported:find("PRIVATE_CAST_GUID",1,true))
            assert(p:Import("Announcement setup",exported))
            local rule=NemUI.Announcements:SpellOptions(NemUI.profile.modules.announcements.options,6552)
            assert(rule.enabled and rule.template == "Own {spell}." and rule.minInterval == 25)
            local before=#Test.messages; SlashCmdList.NEMUI("announce status")
            for i=before+1,#Test.messages do assert(not Test.messages[i]:find("PRIVATE_CAST_TARGET",1,true)) end
            assert(#Test.announcementSends == 0 and #NemUI.errors == 0)
        ''')

    def test_disable_conflict_and_handler_failure_stop_without_logging_payloads(self):
        self.enable()
        self.run_lua('''
            local a=Test.announcer
            assert(NemUI.Profiles:SetModuleEnabled("announcements",false))
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"disabled-cast"); assert(a.stats.localOutput == 0)
            Test.loadedAddons.RSA=true; assert(NemUI.Profiles:SetModuleEnabled("announcements",true))
            assert(a.status == "blocked" and not a.enabled)
            Test.loadedAddons.RSA=false; NemUI:ApplyProfile("fixture")
            a.Observe=function() error("PRIVATE_ANNOUNCEMENT_EVENT") end
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"error-cast")
            assert(a.status == "error" and not a.enabled)
            for _,message in ipairs(Test.errors) do assert(not message:find("PRIVATE_ANNOUNCEMENT_EVENT",1,true)) end
        ''')

    def test_target_and_duplicate_tracking_remains_bounded(self):
        self.enable()
        self.run_lua('''
            for i=1,160 do Test:Cast("UNIT_SPELLCAST_SENT",6552,"bounded-" .. i,"Alice") end
            local count=0; for _ in pairs(Test.announcer.targets) do count=count+1 end; assert(count <= 32)
            for i=1,160 do Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"seen-" .. i) end
            count=0; for _ in pairs(Test.announcer.seen) do count=count+1 end; assert(count <= 128)
            Test:Advance(60); assert(Test.announcer.stats.localOutput == 1 and #Test.announcementSends == 0)
            assert(#NemUI.errors == 0)
        ''')

    def test_unavailable_spellbook_is_not_reported_as_an_unlearned_spell(self):
        self.login()
        self.run_lua('''
            C_SpellBook.IsSpellKnown=function() error("PRIVATE_CAPABILITY_ERROR") end
            local data,reason=NemUI.Announcements:Metadata(6552)
            assert(not data and reason:find("unavailable",1,true))
            local hidden={}; issecretvalue=function(value) return value == hidden end
            C_SpellBook.IsSpellKnown=function() return hidden end
            assert(not NemUI.Announcements:Metadata(6552) and #NemUI.errors == 0)
        ''')

    def test_unknown_group_context_is_not_guessed_as_solo_or_sent(self):
        self.enable()
        self.run_lua('''
            local hidden={}; issecretvalue=function(value) return value == hidden end
            IsInGroup=function() return hidden end
            Test:Cast("UNIT_SPELLCAST_SUCCEEDED",6552,"unknown-group")
            assert(Test.announcer.stats.localOutput == 0 and #Test.announcementSends == 0)
            assert(Test.announcer.lastReason:find("unavailable",1,true) and #NemUI.errors == 0)
        ''')

    def test_profile_scope_changes_refresh_spell_editor_switches_immediately(self):
        self.enable()
        self.run_lua('''
            local o=NemUI.Options; o:OpenAnnouncements(); o:SelectAnnouncementSpell(6552)
            assert(o.announcementSpellEnabled:GetChecked())
            assert(NemUI.Profiles:SetScope("character"))
            assert(NemUI.Profiles:SetModuleOptions("announcements",{spells={["6552"]={enabled=false}}}))
            assert(not o.announcementSpellEnabled:GetChecked() and not o.announcementDraft.enabled)
            assert(NemUI.Profiles:SetScope("account"))
            assert(o.announcementSpellEnabled:GetChecked() and o.announcementDraft.enabled)
            assert(#Test.announcementSends == 0 and #NemUI.errors == 0)
        ''')


if __name__ == '__main__':
    unittest.main(argv=[sys.argv[0], *remaining], verbosity=2)
