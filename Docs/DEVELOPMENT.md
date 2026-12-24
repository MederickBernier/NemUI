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
7. Core/Quests.lua owns quest records/events/scans. QuestActions.lua and
   QuestViews.lua add actions and projections; QuestUI.lua supplies owned widgets.
8. Modules register before PLAYER_LOGIN; Options registers the settings entry.

ADDON_LOADED initializes saved data. PLAYER_LOGIN, or a later
PLAYER_ENTERING_WORLD if identity is unavailable, resolves the player context.
The current APIs under C_SpecializationInfo supply spec identity. Module changes
are deferred during combat and applied at PLAYER_REGEN_ENABLED.

Profile application stops old modules in reverse dependency order, resolves the
new effective configuration, and starts enabled modules in dependency order.
Each enabled module receives a copied `module.config`. This makes teardown use
the configuration the module actually started with.

An enabled module may implement `OnOptionsChanged(previousOptions)` to apply a
validated option patch without stopping other modules. `ApplyModuleOptions(id)`
resolves the profile, replaces that module's config snapshot, and calls the hook
under the reentrancy guard. Failure stops the module through normal error
cleanup. Tracker and worldQuests use this path. Modules without the hook, enable
switches, scope/profile changes, resets and imports use full profile application.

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
minimap before drawer, then tracker and worldQuests, so each layer uses current bounds.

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

## Shared quest data, actions and views

`NemUI.Quests:Acquire(owner, callback, maps)` registers an enabled consumer.
`callback(owner)` receives refresh notifications; `maps()` returns requested map
IDs. `Release(owner)` removes it. The first consumer starts one event listener
and 30-second fallback poll; the last release unregisters events, cancels timers
and clears records/requests/tombstones. Timer generations reject stale work.

Quest data uses the native regular and world-quest watch lists as its tracking
authority. Records combine accepted quests, watched quests and world-quest POIs,
deduplicated by quest ID. Quest/reward notifications debounce for 0.15 seconds;
scans process four maps per batch with a 0.05-second yield and a 256-map cap.
Refreshes arriving mid-scan schedule another pass. Missing data requests are
throttled to one per quest/kind per ten seconds. Completion tombstones suppress
stale POIs for 60 seconds; accepting a repeatable quest clears its tombstone.

The model normalizes objective text/booleans/numbers before arithmetic or display.
Unavailable or restricted values use placeholders. The mock can exercise these
branches, but cannot simulate the client's actual secret-value enforcement.
Distance is squared and only used when the API reports the same continent.
Expiration is a monotonic GetTime deadline, not a persisted wall-clock time.

`TrackerRows(options, collapsed)` and `WorldRows(options, search)` are projections
of the same records. Sorts use a quest-ID tie-breaker. Search is literal text;
reward sorting compares amounts within the same type/ID, not economic values
between currencies/items. World filters and layout save through Profiles. Search,
page, collapsed groups and open/closed state are session state. No quest records,
native watch list or reward cache is serialized into NemUIDB.

`Select`, `ToggleWatch`, `OpenMap` and `SetWaypoint` validate the current record
and reject actions in combat or on expired/completed entries. Selection adds a
native watch before super-tracking; a failed watch does not replace selection.
Untracking clears selection only for that same quest. Map actions lazy-load the
world map where necessary; waypoints require exposed coordinates and map support.
Expired view rows do not automatically mutate the native watch list.

Quest windows are owned, unprotected frames. They use the shared layout service
and defer geometry updates in combat. The browser shows at most 20 rows per page
and scales its toolbar on narrow layouts. Tracker mouseover fading uses an owned
OnUpdate throttled to 0.1 seconds only while fading is enabled; cleanup removes it.
Browser countdown rendering uses a module-owned five-second timer while open.
Map hooks are passive and guarded by module state and map scope.

The tracker leaves Blizzard's ObjectiveTrackerFrame visible by default. Optional
whole-frame suppression snapshots explicit visibility, observes later show/hide
requests through guarded hooks, and restores in instances, during suspension or
on teardown. Combat restoration uses Layout's queue. Known tracker managers block
suppression. This is not a replacement for native achievements, scenario/Delve/
Mythic+ modules or secure quest-item buttons. Do not disable those workflows by
default or claim they have been implemented.

## Fishing and convenience modules

`NemUI.Tools` supplies plain-value normalization, option validation, modifier
guards, currency formatting and CVar leases. Each lease records its owner,
baseline and applied value. A consumer that detects a later external edit yields
that setting for the remainder of its lease period. Release restores only
still-matching values and defers protected writes in combat through Layout.
Unexposed/failed CVar writes return a warning rather than a guessed success.

The seven phase 0.5 modules have independent switches and start disabled:

| Module ID | Responsibility |
|---|---|
| `fishing` | Explicit session, secure cast button, temporary cast/Interact key and channel CVars. |
| `vendor` | Eligible junk sales, exclusions, repair/fallback and receipts. |
| `questTools` | Acceptance, completion and explicitly allowed gossip; choices stay manual. |
| `loot` | Accelerate a native-auto-loot event without suppressing confirmations. |
| `acceptance` | Optional resurrection/summon acceptance with sender/context/timer guards. |
| `interfaceTools` | Talking-head hiding and selected leased interface CVars. |
| `craftingOrders` | Decorate native reagent cells and append available reagent details. |

Fishing uses `C_SpellBook.IsSpellKnown` with a legacy fallback, localized spell
names for casting, and known fishing channel IDs/name matching. Casting stays in
SecureActionButtonTemplate or Blizzard's spell binding; a channel switches the
session key to INTERACTTARGET. No timer casts or detects a bite. A restricted
state handler clears the owner's bindings and hides its button on combat entry;
unsecure callbacks do not mutate protected attributes during combat. The module
manually owns its secure controls rather than passing them to generic TrackFrame
cleanup, which would attempt an insecure Hide on an error during combat.
Double-click filtering applies to the cast button only. Session state is not
saved/exported. Sound enhancement changes existing game CVars only; it never
enables sound channels or touches master/system volume.

Vendor sessions have tokens so timers from a prior merchant cannot act in a new
visit. Sales verify bag quantity and money changes with bounded delayed checks,
skip unavailable metadata and cap stacks at 12. Repair waits for updated costs,
checks guild permission/allowance/balance, and uses personal funds only when
configured. Closed/paused sessions cannot trigger subsequent transactions.
Receipts distinguish confirmed completion from an unconfirmed/failed operation.
Vendor and quest ID maps allow 100 enabled entries and 500 stored true/false
entries; false values explicitly disable inherited IDs in sparse profile layers.

Quest/gossip helpers suppress duplicate events and never auto-confirm payments,
code entry or selectable quest rewards. Fast loot follows LOOT_OPENED's native
autoLoot argument and leaves the native loot UI/confirmations/rolls in place.
Acceptance checks are delayed briefly and recheck context, sender and expiry;
superseded resurrection requests and disabled-module timers cannot accept later.
Talking-head hooks dismiss presentations only while enabled; they do not replay
the old presentation on disable.

Crafting-order decoration uses guarded hooks on discovered native reagent
cells, their existing rowData and current reagentInfo/reagent structures. It
handles late professions loading and pooled Populate calls, preserving native
sorting, size and scripts. Discovery is limited to 512 frames/depth 7, once per
second while the professions window is shown. Later external label changes
yield until a native Populate; teardown restores still-owned labels and closes
owned tooltips. No order requests, claims, placements or crafts are automated.

## Messenger data and transport

Core/Messages.lua owns per-character session models. `Messages:Open(key, options)`
validates the separate NemUIChatDB schema 1, copies supported saved fields into
the session model, applies retention and persists only opted-in data. Preferences
remain in NemUIDB schema 2; no chat content enters profile exports. The model has
realm-qualified player keys and BattleTag keys, messages with direction/time,
unread state and a per-conversation draft. Live Battle.net account IDs and account
names are neither saved nor used as persistent identity.

```text
NemUIChatDB
  schemaVersion = 1
  characters[characterKey]
    conversations[stableKey]
      kind, target, messages[{text, direction, at}], unread
      draft  # Only when history and draft saving are both enabled.
```

Messages are session-only by default. Turning off saved history removes the
current character's saved copy while retaining its in-memory model. Bootstrap
`ApplyPrivacy` applies that choice, retention and draft preferences even when the
Messenger module is off. Unknown/newer or invalid chat data is retained and blocks
only Messenger; it does not replace the main settings database or stop native chat.
Clear controls target one conversation or the current character, review the
action and recheck arrivals/context. They do not clear another character, native
chat logs, other addons or external backups. WoW's normal SavedVariables write
timing applies; the separate variable is not a separate encrypted file.

The store accepts at most 50 conversations, 200 messages/contact, 2 KiB/message
and 256 KiB of message text/character. Effective options further restrict count
and age. Contact eviction prefers records without drafts; draft size is capped
at 255 bytes. Saved input validation checks identity, contiguous message arrays,
timestamps, lengths and unread bounds before applying it. Message IDs are local
session sequence numbers; native line-ID deduplication is separate and not saved.

Core/Whispers.lua subscribes through the module to the four native player/BN
whisper and inform events. It first checks InChatMessagingLockdown and secret
values, then resolves accessible identities, native ignored/censored state and
line-ID deduplication. Its seen-ID ring is capped at 512. It does not register
native message filters or suppress/replace chat windows, inspect native logs for
missed text, replay restricted payloads, or run third-party filters again.

Send is called only from deliberate composer actions. It accepts one 1–255-byte
line, checks restrictions/combat/identity, resolves current BN IDs, rate-limits
submission and calls C_ChatInfo.SendChatMessage or C_BattleNet.SendWhisper under
pcall. An exception's text is discarded. Submission creates runtime pending
state, not an optimistic history entry. Only native inform events append outgoing
history; matching echoes clear an unchanged draft. The eight-second timeout never
retries and does not imply delivery. Reapplication/disable ends pending waits,
retains the draft and asks the user to check native chat. Synchronous echoes are
handled because pending state exists before the API call.

Modules/Messenger.lua wraps payload-bearing handlers in a redacting Guard before
the generic framework can log an exception. Error cleanup uses fixed messages,
including partial UI failure and recursive cleanup protection. Runtime pending
text, chat event payloads and drafts must never be included in diagnostics or
sent by automated development checks. Native composer integration opens a tell
target only; it does not transfer or send a draft. Native reply bindings remain
untouched.

MessengerUI.lua provides the owned window, paged contacts/search, scrolling log,
draft editor and count-only notice/badge. It uses shared layout bounds, suspends
on UI/cinematic/Edit Mode transitions, and supports optional combat hiding.
Incoming messages never focus the editor or replace an open conversation. Scroll
offset/read state survives new lines while reading older history. Only a standard
native read-only link allow list reaches SetItemRef; inline texture/atlas markup
is stripped for rendering. The UI does not change the stored/captured body.
Callbacks, UI events and render paths use the redacting Guard. Options/Messenger.lua
owns layout, privacy, notification behavior and reviewed whole-character clearing.

## Spell announcement capabilities and event policy

Core/Announcements.lua defines 34 warrior/druid/priest catalogue entries, fallback
rule defaults, strict template expansion and capability checks. A rule's sparse
settings live under `modules.announcements.options.spells[spellIDString]`; nothing
about observed casts is saved. The module and every rule start disabled. The
default destination is LOCAL. Supported templates use {spell}, {link}, {target},
{player}, {stage} and {spellID}, reject raw markup/control characters and unknown
tokens, and suppress missing substitutions or output over 255 bytes. Native spell
links enter through the link value rather than user-supplied raw markup.

Metadata uses C_Spell/C_SpellBook with pcall/plain-value checks. Unknown/failed or
restricted knowledge is unavailable, not inferred as false. Another class,
unlearned spells and unsupported verified effects cannot enter the runtime index.
Official spell overrides are indexed deterministically; an explicitly configured
actual spell ID takes priority over an alias. Output names/IDs refer to the
available observed variant. Up to 64 configured IDs are supported, including
currently learned custom IDs. Passive/instant/channel behavior still depends on
the actual events emitted by the client; knowledge alone proves no event coverage.

Modules/Announcements.lua observes player-only SENT, START, SUCCEEDED,
CHANNEL_START and failed/interrupted cast events. The stage labels describe those
events exactly. INTERRUPTED means the player's cast was interrupted. SUCCEEDED
does not prove a hit, dispel, reflected spell, interrupt outcome or accepted
resurrection. The effect stage is deliberately unavailable; no combat-log or
other inferred-outcome adapter is registered.

SENT records an accessible intended target by plain cast GUID and configured
spell identity. Correlation is valid for at most 30 seconds and bounded to 32
target entries. Missing/secret GUIDs cannot correlate a target; missing/secret
names cannot substitute {target}. The current target is never queried as a
fallback. Failed casts invalidate their correlation and suppress later matching
completion; cancellation/duplicate tracking is bounded to 128 entries. Repeated
guideless events have short-window suppression in addition to the global and
spell intervals. Old data is dropped on context/settings/restriction transitions.

Chat lockdown, optional C_Secrets spell-cast gating, plain payload checks and
pending profile changes gate event processing before output. ADDON_RESTRICTION_
STATE_CHANGED handles activating states before the native gate becomes active.
Restricted events/targets are discarded, not buffered or replayed. No castbar-ID
or alternative-unit inference is used to recover inaccessible information.

Route selection uses validated instance/group booleans. Unknown group data
suppresses output instead of assuming solo. Scope/map/PvP opt-outs mute output
before fallback. AUTO prefers instance group, home raid, home party, then local.
Explicit home-party/raid and instance-group routes require the corresponding
group. The only network routes are PARTY, RAID and INSTANCE_CHAT; hardware-event
SAY/YELL/custom channels, whispers, guild and addon-message routes are absent.

API group sends use pcall, discard exception text, and report submission rather
than delivery. An unavailable/rejected route may fall back to clearly labeled
local output when configured. Restrictions never trigger local replay. There is
no send queue, retry or timer-driven output. The 1–30-second global interval and
1–120-second per-spell interval drop excess announcements; defaults are 1.5/5.
Counters and fixed status text are the only diagnostic data. Actual local
announcements intentionally display their rendered message; error diagnostics
never receive target/GUID/template payloads. Unexpected handler failures stop
the module through a redacting Guard.

Options/Announcements.lua has routing/context, spell editor and capability tabs.
The editor keeps a form separate from its last saved rule, then saves all fields
atomically in the current profile scope. Scope/reset changes refresh the form
before shared checkbox/stepper refresh. Local preview uses explicit sample values
and a no-cast-observed prefix, never the network output path. Restore defaults is
also a form edit until saved. Live status refresh is debounced while the page is
visible. No automated development check sends a real announcement.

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
manifest and exercises them with Tests/WoWMock.lua, Tests/QuestMock.lua and
Tests/ToolsMock.lua, Tests/MessengerMock.lua and Tests/AnnouncementMock.lua. No test file
is loaded by WoW. The checks cover lifecycle/error cleanup, dependency handling,
inheritance/isolation, import validation, simulated reloads, settings actions,
combat deferral, startup during combat, absent specializations, viewport geometry,
minimap metadata/zoom/restoration and conservative button collection. Quest checks
cover watch/selection consistency, filters/sorting/pagination, delayed metadata,
expiration, bounded scans, subscriber cleanup, map/waypoint guards, profile scopes,
read-only combat data, settings actions and native tracker restoration. There are
141 passing checks in phase 0.7, including tool profile scopes/exports, secure
handler snippets, manual cast/double-click behavior, channel/key/CVar restoration,
delayed vendor transactions, exclusions, acceptance/loot guards and native cell reuse.
Messenger checks cover bounded storage/retention, character separation, profile
export privacy, draft protection, simulated reloads, current BN IDs, native echoes,
send failure/redaction, no automatic retries, restricted/secret/ignored/censored
events, native composer opening, unread/scroll/focus behavior, layout/combat,
reviewed clearing and partial initialization cleanup. All sends are mocked; no
test calls the user's live game chat or messages another person.
Announcement checks cover catalogue/capability, strict expansion, stage meaning,
matching intended targets, cancellation/expiry, class/spec knowledge and aliases,
channel/context policy, deduplication/rate limits, restriction discard/resumption,
secret/unknown fields, bounded caches, redacted API/handler failures, profile
scopes/exports, atomic forms, local preview, custom spell defaults and cleanup.
Every public-channel call is intercepted by the Lua mock.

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
- [Quest-log entry data](https://warcraft.wiki.gg/wiki/API_C_QuestLog.GetInfo)
- [World-quest map data](https://warcraft.wiki.gg/wiki/API_C_TaskQuest.GetQuestsOnMap)
- [Quest reward currencies](https://warcraft.wiki.gg/wiki/API_C_QuestLog.GetQuestRewardCurrencies)
- [Map hierarchy](https://warcraft.wiki.gg/wiki/API_C_Map.GetMapChildrenInfo)
- [Native quest details](https://warcraft.wiki.gg/wiki/API_QuestMapFrame_OpenToQuestDetails)
- [Current spellbook knowledge API](https://warcraft.wiki.gg/wiki/API_C_SpellBook.IsSpellKnown)
- [Temporary spell/click bindings](https://warcraft.wiki.gg/wiki/Creating_key_bindings)
- [Native secure action handlers](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua)
- [Native container API](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua)
- [Native gossip API](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/GossipInfoDocumentation.lua)
- [Native summon API](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/SummonInfoDocumentation.lua)
- [Native crafting-order reagent cells](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_ProfessionsTemplates/Blizzard_ProfessionsTemplates.lua)
- [Current chat APIs and whisper event fields](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua)
- [Current Battle.net APIs and stable account metadata](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/BattleNetDocumentation.lua)
- [Native tell composer utilities](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua)
- [Native unit spellcast event fields](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua)
- [Current spell metadata and override APIs](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua)
- [Chat channel and hardware-event requirements](https://warcraft.wiki.gg/wiki/API_C_ChatInfo.SendChatMessage)
- [Addon restriction state transitions](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua)
