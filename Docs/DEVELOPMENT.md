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
  nativeReplacementVersion = 1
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

Build 0.9.1 adds nativeReplacementVersion=1 within schema 2. After validation on
a copy, a one-time migration sets Bags/Character nativeRouting and Tracker
hideBlizzard to true across all named profiles and character/spec layers. Missing
options inherit the new defaults. Enable flags and unrelated preferences remain
unchanged. Later explicit false choices are preserved. Invalid or newer migration
metadata rejects initialization without replacing the original saved database.

The `NEMUI1:` export format uses typed length-prefixed data with limits of 64 KB,
2048 table entries and depth 12. It supports tables, finite numbers, strings and
booleans. It rejects executable data, duplicate keys, cycles, malformed tokens
and trailing data. Unknown module settings can survive import/export for future
modules; known module options are validated before storage.

The format-1 export root includes nativeReplacementVersion=1. Legacy imports
without this marker receive the same replacement defaults after option validation;
new exports preserve standalone opt-outs. Invalid/newer markers reject the import
before a named profile is stored.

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

Enabled Tracker defaults to replacement mode. NativeFallback checks instance
context, known owners and ObjectiveTrackerFrame.modules through guarded HasContents
calls. Active unknown/additional modules or unavailable coverage use native UI.
Watched quest coverage uses QuestUtil.QuestShowsItemByIndex with fresh log indices
and completion state; quest-item controls or unknown results also use native UI.
Fallback hides NemUI's tracker, keeping one owner. Supported coverage snapshots
explicit native visibility before suppressing the root. Guarded show/hide hooks
and a coalesced native Update observer reevaluate ownership. Suspension/teardown
restore the snapshot, with protected restoration queued until after combat.
Achievements, scenario/Delve/Mythic+ and quest-item buttons remain native features.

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

## Character data, panel and manual equipment actions

Core/Character.lua reads the current player through feature-detected native APIs.
Call filters secret top-level return values before type tests, comparisons,
arithmetic or string work, and drops native exception text. Nested item modifiers,
set contents and ignored-slot flags are individually checked before use. Stats
are fresh reads, not a last-good-value cache. The optional C_Secrets unit-stat gate
blocks stat reads when active or unknown; each payload is still checked when the
gate is absent. Secret, failed, missing and nonfinite measurements remain nil.

The model separates effective primary stats, actual secondary effects and raw
combat ratings. Auto-role display uses the native specialization's primary stat
and role; missing primary metadata displays all attributes. Spell crit is the
minimum exposed school chance; melee/ranged/spell sources are labeled. Native
item-level averages are separate fields, without custom averaging or the native
paper-doll display clamp. DR math is unavailable rather than estimated.

Gear is bounded to 18 defined equipped slots. A successful empty inventory ID is
an empty slot; failed/secret ID data is unavailable. Item metadata uses the exact
observed link with current/legacy color formats. Known ID/link mismatches discard
the link. A valid current/maximum pair supplies durability. An observed link's
permanent enchant ID and native gem names are details, not eligibility or missing
upgrade warnings. No hard-coded enchant/socket eligibility table is included.

Comparisons require two available item records and modifier tables, use 12 fixed
stat keys, reject secret/invalid values, and report raw deltas rather than derived
character stats or upgrade rankings. Other modifiers and equip compatibility are
explicitly outside the result. Typed/dropped comparison links are session-only.
Restriction, gear, spec/form and relevant metadata boundaries invalidate results.

Modules/Character.lua owns the disabled-by-default module, transient observations,
manual actions and scoped preferences. Events invalidate visible data immediately
and coalesce reads through one 0.15-second timer. Hidden panels do not poll/scan.
At most 64 item-load request IDs are retained, preventing repeated requests for a
pending item. Refresh resets that bounded request set for an explicit retry.
There is no equip timer, retry or automatic spec-to-set application.

Native set ID zero is valid. A reviewed set signature includes name, counts,
per-slot item IDs and ignored-slot flags. Missing signatures remain viewable but
cannot be selected for equip. A deliberate Equip click checks enabled/combat/
pending-swap state, the reviewed profile/spec, the freshly queried native spec,
CanUseEquipmentSets, an empty cursor, item locks, fresh set signature and missing
items before one UseEquipmentSet call. Failure text is generic. Selection is
cleared after a submitted action; native swap events refresh observations rather
than retrying. Creating/editing/deleting sets remains native UI work.

Modules/CharacterUI.lua uses an owned window without reparenting native character
frames or rewriting bindings. It has Stats, Gear, Compare items and
Equipment sets views; all potentially long content has scrolling/paging. Layout
uses the configured dimensions and a fit scale within content bounds, preserves
normalized position, and suspends with shared layout state. Gear hover/modified
clicks recheck the current slot link, and data changes dismiss an owned tooltip.
Drop reads a native cursor item link and clears the cursor without an equip action.
Callbacks use a redacting Guard; unexpected failures stop the module. Partial
window failures hide tracked resources and require reload before another enable.

Modules/CharacterRouting.lua leases ToggleCharacter by default when enabled.
Only PaperDollFrame requests with recognized arguments route to NemUI Gear;
onlyShow is honored. Combat, unavailable game-rule permission, pending profiles,
suspension, unsupported tabs or a failed open fall back to the captured original.
NativeCharacter uses a nesting guard to reach original Reputation, Currencies or
PaperDoll views. Per-object native frame observers close an overlapping NemUI
window; micro-button hooks maintain pressed state and become inert after disable
or object replacement. Later function writers are preserved and cause yielding.
Release restores only still-owned references, deferring protected writes in combat.
Standalone mode can still work when the native permission API is absent.

Options/Character.lua supplies layout and stat/gear preferences plus permutation-
validated group ordering in existing profile scopes. Only preferences are saved
or exported; stats, equipped items, comparisons and set selections have no saved
storage. Disable clears observations/events/timers, hides the independent window
and releases layout membership. Native character UI requires no restoration.

## Bags model, actions and ownership

Core/Bags.lua uses the shared plain-value reader from Core/Character.lua. It scans
only carried bag indices (current client total, bounded to 0..8), with at most 128
slots per bag. Negative bank IDs are not scanned. Every empty slot requires both
successful empty container-detail and independent item-ID reads; missing detail
with a live ID is unavailable/loading, not a drop target. Failed/secret/nonfinite
fields remain unknown. Free-space totals are withheld after incomplete or
inconsistent reads; specialty-bag family information is retained separately.

Occupied signatures contain bag/slot, live ID, exact link, stack count, nonempty
plain item GUID and current bag capacity. Native locks and required plain item
flags additionally gate actions. Read-only tooltip checks can inspect a native-
locked item with a matching signature. Search is literal, filters are combined,
and category/name ordering is purely a display transform. Observed binding,
equipment-set, reagent and exact transmog-source information is optional; it is
not a general collection database. Favorite/lock/rule maps are preference data.
The existing vendor junk check consults favorites/locks even with the bags UI off.
Protection cannot reverse a native item action already requested.

Modules/Bags.lua has disabled defaults and an independent session model. One
0.15-second timer coalesces visible data updates; invalidation immediately clears
references, reviewed sorts, selection, owned tooltips and split dialogs. Hidden
windows do not scan/poll. Item-load request identity is bounded to 64 IDs and
Refresh permits a deliberate retry. There are no item-action/sort/retry timers.

ActionAllowed requires enabled/visible state, native bag permission, no combat or
pending profile, no unfinished NemUI vendor work, the exact current snapshot
reference and a freshly matching slot. NemUI locks apply to both the target and
an identified cursor item. Unknown cursor/identity/lock state blocks actions.
The current ContainerFrameItemButtonMixin.OnClick handles left/right/modified
clicks and drag/drop, including native confirmation behavior. A split callback
captures its review and reference, then verifies dialog ownership/visibility,
unchanged slot, current cursor and quantity before the original callback once.
Row reuse, close, refresh and context changes invalidate the review.

Native sorting has a separate review. The confirmation rechecks its profile,
native spec and full fresh slot signature, rejects active locks/unknown data or
vendor/cursor work, then calls SortBags once. Native sorting, favorite protection,
and display categories are distinct mechanisms. A category named Favorites is
not the favorite switch. Existing vendor exclusions remain their original scoped
preference list; this module adds no seller or deletion workflow.

Modules/BagsUI.lua uses native ContainerFrameItemButtonTemplate buttons parented
to bag-ID frames with slot IDs, retaining native address semantics. A page has
at most 96 pooled buttons and nine group headings; scrolling handles longer
category layouts. Native item tooltips revalidate current slots. Middle click
reviews details without using an item. Long details scroll; the shared layout
provides bounds/suspension and a fit scale. Native frames are not reparented or
reskinned. Unexpected UI/model exceptions use a redacting Guard and module cleanup.

Modules/BagsRouting.lua is a default-on lease for enabled Bags on nine held-bag
open/toggle/close functions. Captured originals execute through a nesting guard,
so native fallbacks cannot re-enter NemUI via another routed function. Combat,
bank/non-carried bags, inaccessible UI and unknown inputs use that native path.
Frame-origin automatic closes affect only their own opening. Saved bindings and
CVars are untouched. Secure visibility observers close NemUI if native bags open
while routing is off; they become inert when the module is disabled.

Only still-owned function references are restored. Later writers remain installed;
NemUI yields and old wrappers become inert. Protected cleanup defers via shared
layout restoration during combat. Explicit disable/error can reopen native bags;
ordinary profile reapplication does not. Known loaded bag UI owners block enable
and an ownership addon loaded later stops the module. These conservative checks
are not a promise of compatibility with every external bag/key/UI implementation.

Options/Bags.lua supplies layout/ownership, indicator and category-order tabs.
Ordering must be a complete permutation. Existing bounded ID-list validation
allows up to 100 enabled favorites/locks and 500 stored entries per list; item
category overrides have at most 100 stored IDs including Auto entries. Scoped
module reset clears its layer. Profiles export preferences and selected rule IDs,
not observed bag contents, GUIDs/counts, search, selection or reviews. No saved
inventory database is introduced before phase 0.10.

## Removed announcement module

Build 0.7.1 removes the announcement core, runtime, editor, manifest entries and
commands. The full implementation is preserved at `3915bff`; removal is `7b0bc88`.
No announcement adapter or event handler is registered by the active build.

Profile validation already retains unknown module preferences. Older announcement
rules therefore remain inert data across loading and profile transfer, without
requiring a destructive database migration. The compatibility check covers an
old enabled rule, settings navigation, spell events and removed commands. Do not
add a second live feature merely to interpret these retired settings.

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
manifest and exercises them with Tests/WoWMock.lua, Tests/QuestMock.lua,
Tests/ToolsMock.lua and Tests/MessengerMock.lua. CharacterChecks additionally
loads Tests/CharacterMock.lua for current-player item/stat/equipment APIs.
BagsChecks additionally loads Tests/BagsMock.lua for inventory and native-control
contracts. No test file
is loaded by WoW. The checks cover lifecycle/error cleanup, dependency handling,
inheritance/isolation, import validation, simulated reloads, settings actions,
combat deferral, startup during combat, absent specializations, viewport geometry,
minimap metadata/zoom/restoration and conservative button collection. Quest checks
cover watch/selection consistency, filters/sorting/pagination, delayed metadata,
expiration, bounded scans, subscriber cleanup, map/waypoint guards, profile scopes,
read-only combat data, settings actions and native tracker restoration. There are
173 passing checks in build 0.9.1, including tool profile scopes/exports, secure
handler snippets, manual cast/double-click behavior, channel/key/CVar restoration,
delayed vendor transactions, exclusions, acceptance/loot guards and native cell reuse.
Messenger checks cover bounded storage/retention, character separation, profile
export privacy, draft protection, simulated reloads, current BN IDs, native echoes,
send failure/redaction, no automatic retries, restricted/secret/ignored/censored
events, native composer opening, unread/scroll/focus behavior, layout/combat,
reviewed clearing and partial initialization cleanup. All sends are mocked; no
test calls the user's live game chat or messages another person.

The removal compatibility check ensures old enabled announcement preferences
survive loading/export/import without a module, settings page or spell-driven
output. The original 21 announcement checks are archived with the removed code.

The original 20 character checks cover native averages, spec/role sources, plain/secret/
failed stats, item links/metadata/enhancements, comparisons, set signatures and
ignored slots, manual-action gates, API failures, delayed/bounded requests, live
boundary invalidation, layout/scrolling, native tooltip/cursor/modified-click
controls, commands/settings, profile scopes/export isolation and failure cleanup.
All equipment APIs in these checks are mocks; no actual game equipment was moved.

The 22 bag checks cover bounded carried/reagent scans, independent empty proof,
plain/secret/error data, exact fingerprints, filters/rules, pending metadata,
explicit native clicks/drops, lock/cursor checks, delayed split cancellation,
reviewed sorting, vendor protection, request bounds, combat/UI/native fallback,
conflicts, routing ownership/restoration/nesting, later writers, rule/profile
exports, settings and redacted failures. Native item handlers are contract mocks;
no actual item was used, equipped, sold, split, moved or sorted by these checks.

Ten suite-integration checks add one-time migration across layers, invalid/newer
metadata retention, legacy/new profile sharing, native character toggle/onlyShow/
micro-button state, native tabs/escape, combat/permission/late-writer/error cleanup,
and tracker additional-objective/unknown/quest-item fallback with resumption.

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

- [Native character stat sources and item-level display](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/PaperDollFrame.lua)
- [Native character toggle and original tabs](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/CharacterFrame.lua)
- [Native character micro-menu controls](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_MicroMenu/Mainline/MainMenuBarMicroButtons.lua)
- [Objective-tracker module coverage](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerContainer.lua)
- [Native quest-item control eligibility](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_QuestObjectiveTracker.lua)
- [Unit stat fields and restriction metadata](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua)
- [Item metadata, gems, modifiers and data loading](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua)
- [Equipment sets, ignored slots and swap events](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/EquipmentManagerDocumentation.lua)
- [Specialization role and primary-stat metadata](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpecializationInfoDocumentation.lua)
- [Current item-string fields and quality-color changes](https://warcraft.wiki.gg/wiki/ItemLink)

- [Native bag lifecycle, item clicks and split handlers](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua)
- [Native container item-button template](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.xml)
- [Intrinsic item-button controls](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_ItemButton/Shared/ItemButtonTemplate.xml)
