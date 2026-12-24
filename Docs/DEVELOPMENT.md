# NemUI development notes

## Runtime structure

Files execute in the order listed in NemUI.toc. Each receives the shared private
namespace through `local addonName, NemUI = ...`. Only saved data and registered
slash commands require globals; modules use the namespace.

1. NemUI.lua defines the bootstrap and event handler.
2. Core/Utils.lua provides copying, merging, protected callbacks and error reporting.
3. Core/Codec.lua defines the bounded data-only profile format.
4. Core/Profiles.lua manages schema migration, identity, inheritance and edits.
5. Core/Modules.lua defines registration, dependency order and lifecycle helpers.
6. Core/Layout.lua supplies shared bounds, geometry snapshots, suspension,
   compatibility checks and deferred restoration.
7. Modules register before PLAYER_LOGIN; Options registers the settings entry.

ADDON_LOADED initializes saved data. PLAYER_LOGIN, or a later
PLAYER_ENTERING_WORLD if identity is unavailable, resolves the player context.
The current APIs under C_SpecializationInfo supply spec identity. Module changes
are deferred during combat and applied at PLAYER_REGEN_ENABLED.

Profile application stops old modules in reverse dependency order, resolves the
new effective configuration, and starts enabled modules in dependency order.
Each enabled module receives a copied `module.config`. This makes teardown use
the configuration the module actually started with.

## Register a module

Add a runtime file to the manifest after Core/Modules.lua, before login:

```lua
local _, NemUI = ...

NemUI.Modules:Register("example", {
    title = "Example",
    description = "Describe the player-facing behavior here.",
    defaultEnabled = false,
    defaults = {size = 120},
    dependencies = {}, -- Internal module IDs, not other addon folder names.

    ValidateOptions = function(self, options)
        if options.size < 40 or options.size > 400 then
            return false, "Size must be between 40 and 400."
        end
        return true
    end,

    OnInitialize = function(self)
        self.frame = self:TrackFrame(CreateFrame("Frame", nil, UIParent))
        self.frame:Hide()
    end,

    OnEnable = function(self)
        local options = self:GetOptions()
        self.frame:SetSize(options.size, options.size)
        self.frame:Show()
        self:RegisterEvent("PLAYER_ENTERING_WORLD", function(module, event)
            -- Update this module through supported APIs.
        end)
    end,

    OnDisable = function(self, reason)
        -- Restore any game state or external frames modified by this module.
    end,
})
```

This is an API example, not an installed module. Registering duplicate IDs or
registering after the core is ready is an error. Missing or disabled dependencies
produce a blocked module; cycles prevent the module graph from starting.

### Lifecycle and cleanup

- `OnInitialize` runs once after a successful initialization. It may create
  frames and one-time structures; it must not register module events or timers.
- `OnEnable` runs on each activation/profile reapplication. Reapply current
  options, show frames and register runtime events/timers here.
- `OnDisable` runs while the module is considered disabled. A dependency remains
  enabled while its dependents shut down. Restore modified external state here.
- `module:RegisterEvent(event, functionOrMethodName)` routes events only while
  enabled. The callback receives `(module, event, ...)`.
- `module:After(seconds, callback)` owns a cancellable timer. Its callback receives
  the module. Timers from an earlier activation cannot fire after a restart.
- `module:TrackFrame(frame)` hides the frame and clears OnUpdate on cleanup.
  The frame is retained for reuse. Reinstall any OnUpdate script in OnEnable.
- `module:AddCleanup(callback)` runs callbacks in reverse order during cleanup.
  Register per-activation cleanup during OnEnable.
- Optional `CanEnable()` returns `false, message` for expected external ownership
  conflicts. The module is blocked without generating a Lua error.

Cleanup unregisters module events, cancels timers, runs cleanup callbacks and
hides tracked frames, including after partial enable failures. OnDisable still
owns restoration of external frames, CVars or other modified game state.
Permanent hooks require a separately designed guarded lifecycle; no automatic
unhooking API is claimed here.

Failed event/timer handlers stop the affected module and its dependent chain;
unrelated modules remain active. Errors reach WoW's normal error handler and a
bounded in-memory list. Framework event payloads are not logged. Do not include
whisper contents in module error messages.

## Profile APIs

User-facing mutating methods return `true` on success or `false, message` when
unavailable or invalid. They enforce readiness, combat and reentrancy checks:

| Method | Purpose |
|---|---|
| `Profiles:List()` | Sorted list of named profiles. |
| `Profiles:Select(name)` | Use an existing named profile for this character. |
| `Profiles:Create(name, copyActive)` | Create defaults or copy effective settings; select the result. |
| `Profiles:SetScope(scope)` | Set account, character or specialization applicability/edit scope. |
| `Profiles:SetGeneral(key, value)` | Set a supported appearance setting in the current layer. |
| `Profiles:SetModuleEnabled(id, enabled)` | Set an implemented module's desired state. |
| `Profiles:SetModuleOption(id, key, value)` | Validate and write a declared option. |
| `Profiles:SetModuleOptions(id, patch)` | Atomically validate/merge related settings and sparse nested overrides. |
| `Profiles:ResetScope(moduleID)` | Clear this module, or the whole current layer when nil. |
| `Profiles:Export()` | Return an effective profile string, or nil and an error. |
| `Profiles:Import(name, text)` | Validate, create a new named profile and select it. |

The resolved `NemUI.profile` and a module's `GetOptions()` values are snapshots;
do not write to them expecting persistence. Use the profile APIs. Do not change
profiles from lifecycle callbacks: a profile application is already in progress.

### Database schema 2

```text
NemUIDB
  schemaVersion = 2
  profiles[profileName]
    general
    modules[moduleID] = { enabled, options }
  characters[characterKey]
    profileName
    scope
    overrides[profileName]
      character = { general, modules }
      specializations[specIDString] = { general, modules }
```

Resolution merges defaults, the named base and applicable overrides. Explicit
false values are preserved. Overrides are sparse and independent per named
profile. Migration works on a copy before replacing the saved database; invalid
or newer schema data is retained and initialization stops with an error.

The `NEMUI1:` export format uses typed length-prefixed data with limits of 64 KB,
2048 table entries and depth 12. It supports tables, finite numbers, strings and
booleans. It rejects executable data, duplicate keys, cycles, malformed tokens
and trailing data. Unknown module settings can survive import/export for future
modules; known module options are validated before storage.

## Layout service and native ownership

`NemUI.Layout` supplies a script-free content anchor, frame geometry snapshots,
normalized placement and a restoration queue. Active layout modules register
through `Activate(id)`/`Deactivate(id)`. Event handlers refresh viewport before
minimap before drawer, so each layer uses the current bounds.

- `Capture(frame)` retains raw frame references and all five anchor arguments,
  including nil parent references. Never deep-copy these frame snapshots.
- `Restore(frame, snapshot)` restores geometry outside combat.
- `DeferRestore(id, callback)` retains restoration until combat ends. The core
  drains this queue before applying a deferred profile.
- `SetInsets`/`GetBounds`/`Place` share viewport space without parenting protected
  native frames to WorldFrame.
- `ApplyLayout()` on a module responds to size/scale/world-entry events and
  cinematic, Edit Mode and UI visibility transitions.

WorldFrame offsets use its own parent/screen coordinates with effective-scale
conversion. Do not anchor it to UIParent or an addon frame: protected nameplate
descendants make that anchor family inappropriate. Its actual rendering must
still be checked in the client.

The minimap moves/scales the native cluster and retains native control parents.
Own widget frames follow native map visibility and normalize text scale. Mask
writes are observed through a passive secure hook; there is no assumed native
mask getter. The global shape-provider function is restored only if still owned.
Mouse-wheel handlers are similarly restored only when still owned. Known manager
conflicts block activation rather than trigger aggressive hooks or CVar changes.

The drawer accepts only visible, unprotected, non-forbidden standard LibDBIcon
buttons. It does not replace their scripts or registration. It saves parent and
geometry before collection, restores them on disable/suspension and skips
restoration if the owner has since reparented the button elsewhere. New collection
and reparenting wait during combat. Its runtime timers/events use the normal
module cleanup system.

The UIParent visibility and minimap mask-observation hooks are passive/guarded;
they never enforce layout while modules are inactive. UIParent hooks remain
registered for the session because HookScript does not have a native unhook API.
There are no continuous position-enforcement or size-change hooks on native frames.

## Run development checks

Install the development-only `lupa` package, then run from the addon repository:

```powershell
python -m pip install lupa
python Tests/run.py
```

For an isolated package installation:

```powershell
python Tests/run.py --runtime-path C:/path/to/dev-tools
```

The harness explicitly uses `lupa.lua51`. It loads actual runtime files from the
manifest and exercises them with the API mock in Tests/WoWMock.lua. No test file
is loaded by WoW. The checks cover lifecycle/error cleanup, dependency handling,
inheritance/isolation, import validation, simulated reloads, settings actions,
combat deferral, startup during combat, absent specializations, viewport geometry,
minimap metadata/zoom/restoration and conservative button collection.

The mock does not prove actual frame rendering, protected-action behavior,
Blizzard template availability or compatibility with other addons. Those require
the [live checklist](VALIDATION.md).

## API references

- [Addon loading and saved-variable timing](https://warcraft.wiki.gg/wiki/ADDON_LOADED)
- [Current specialization API](https://warcraft.wiki.gg/wiki/API_C_SpecializationInfo.GetSpecializationInfo)
- [Native settings categories](https://warcraft.wiki.gg/wiki/Creating_a_settings_menu)
- [Edit box API](https://warcraft.wiki.gg/wiki/UIOBJECT_EditBox)
- [WorldFrame behavior and anchor restrictions](https://warcraft.wiki.gg/wiki/UIOBJECT_WorldFrame)
- [Native minimap structure](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_Minimap/Mainline/Minimap.xml)
