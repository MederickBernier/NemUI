# NemUI

Your interface. Your way.

NemUI is a modular Retail WoW interface suite named for Neiwa, Elunarÿa and
Maranzya. Version **0.9.1-dev** provides the core, profiles, layout, quest tools,
fishing, conveniences, whisper messenger, character stats/gear and optional bags.

The active roadmap now prioritizes **character stats/gear, bags and bank/alt
inventory**, followed by previously deferred tools. RSA replacement has been
dropped as a release goal and removed from the loaded build. See the
[revised scope and settings review](Docs/CHARACTER-INVENTORY-PLAN.md).

## Suite integration

Enabled modules use supported native controls by default: bag keys/buttons open
NemUI Bags, the character key/button opens NemUI Gear, and covered objectives use
NemUI Tracker. Minimap and viewport already work on the native surfaces. Each
replacement has an opt-out or native fallback. The world-quest browser supplements
the full quest journal; the normal journal control keeps regular quests accessible.

Build 0.9.1 updates these three replacement preferences once across existing
named, character and specialization profiles, including legacy imports. Module
enable choices and other addon settings stay unchanged. Later explicit opt-outs
are preserved, including in new exports. New modules still start disabled.
Restart WoW for the added runtime file, then enable the modules you want.

## Open settings

Restart WoW if the addon or its new files were added while the client was open.
Check NemUI in the AddOns list and enter `/nemui`. You can also use the minimap
button or **Options > AddOns > NemUI > Open NemUI**.

| Command | Behavior |
|---|---|
| `/nemui` or `/nemui settings` | Open/close the settings window. |
| `/nemui quests` | Toggle the world-quest list; open its settings if disabled. |
| `/nemui tracker` | Open tracker settings. |
| `/nemui tools` | Open fishing and convenience settings. |
| `/nemui fish` | Start/end a fishing session; open settings if the module is disabled. |
| `/nemui messages` or `/nemui messenger` | Toggle conversations; open Messenger settings if disabled. |
| `/nemui character` | Toggle the character panel; open Character settings if disabled. |
| `/nemui stats` or `/nemui gear` | Open the matching character view; open settings if disabled. |
| `/nemui character settings` | Open Character settings. |
| `/nemui character native` | Close NemUI Character and open the original character window. |
| `/nemui bags` | Toggle carried bags; open Bags settings if disabled. |
| `/nemui bags settings` | Open Bags settings. |
| `/nemui bags native` | Close NemUI bags and open the native/current original bag controls. |
| `/nemui status` | Print readiness, current profile/scope and module/error counts. |
| `/nemui version` | Print the development version. |
| `/nemui help` | List commands. |

The minimap button opens settings on left-click, reports status on right-click,
and opens the messenger on Shift-left. Its unread badge appears while Messenger
is enabled. Drag to reposition. Disable the launcher on Modules if desired;
the slash command and native settings entry remain available.

## Settings

- **Overview:** active profile and module summary, accent colors and window scale.
- **Modules:** enable/disable implemented modules and reset their current scope.
- **Profiles:** switch named profiles, choose scope, create/copy, import/export
  and reset. Changes save immediately.
- **Viewport:** configure four edge panels, textures/colors and optional game-view resizing.
- **Minimap:** configure map layout, information widgets, zoom and button collection.
- **Quests:** configure tracker layout/behavior and world-quest list layout.
- **Tools:** Fishing, Vendor, Quests / loot, and Other tools sections.
- **Messenger:** window layout, opening/notification behavior and history privacy.
- **Character:** panel layout, stat groups/order, role selection and gear details.
- **Bags:** window/ownership, available item indicators and display-category order.

The window is draggable by its header and closes with Escape. It scales down to
fit the screen when necessary. Its position is session-only in this build.

## Phase 0.9: carried bags

Restart WoW for the new files, then open `/nemui bags`. Enable **Bags** after
releasing the existing bag UI owner, then run the command again to open the
window. It starts disabled and closed. NemUI conservatively blocks loaded bag
UI addons such as Baganator/Bagnon/BetterBags and several full UI replacements;
it does not change their settings or enabled states. Keep the current addon
available until the live checks pass. Bank/Warband and offline alt inventory
remain phase 0.10 work.

The window combines backpack, equipped bags and the reagent bag. The header
shows current capacity/free space; unknown or inconsistent reads do not become
free slots. Specialty-bag capacity is not general-purpose space. An empty slot
requires both an empty item-detail read and an independently empty native item
ID. Items without enough current identity/permission information remain read-only.

Search matches literal names, item IDs, bag names and available type labels.
Category, quality and bag-number filters combine with it. Items are grouped in
configurable display categories, then ordered by bag/slot or name. Results use
scrolling and pages of up to 96 slots. A selected slot's details show its actual
bag name and slot. Search/filter/page choices are session-only. Display grouping
and filtering do not physically move anything.

- Left-click/right-click and drag/drop delegate to the current native item
  handler after NemUI rechecks the slot, GUID/link/count, native locks, cursor,
  current context and its own item locks. Native confirmation dialogs remain in
  control. These actions require a visible panel outside combat.
- Native modified clicks provide link/preview/socket/split behavior when the
  current client supports it. A stack split rechecks its original item and count
  at confirmation; a closed dialog, data change or reused button cancels it.
- **Middle-click** selects an item for read-only details and its rule buttons.
  **Favorite ID**, **Lock NemUI actions**, **Category** and **Toggle vendor
  exclusion** edit scoped preferences; they do not use/equip/move the item.
- **Sort bags...** opens a review. **Sort once** rechecks contents/profile/spec,
  cursor, native locks and current permissions before one native sort request.
  Unknown items, active NemUI locks and unfinished NemUI vendor work block it.
  The native sort uses native bag rules, independently of display categories.

Favorites and NemUI action locks apply by item ID, across carried copies, and
protect the existing NemUI automatic junk seller even while the bags UI is off.
Locks also block NemUI drops involving a locked cursor item. They do not alter
other addons, native sorting outside NemUI, or native manual item rules. Favorites
alone do not prevent a deliberate native item action. Existing Vendor exclusions
are separate; changing them in details uses the same Vendor preference list.
A manual display-category override named Favorites does not grant protection.

Available item-level, quality, binding, equipment-set, reagent and transmog-source
indicators can be switched independently. Unknown data is labeled unavailable.
The collection indicator means the exact reported transmog source is known; it
does not infer appearance-wide, pet, mount, toy or other collection ownership.
Native tooltips provide their normal additional details. No auto-delete path or
second junk seller is added.

**Use NemUI for native bag controls** is on by default when Bags is enabled. It routes
held-bag open/toggle/close functions, so existing keyboard/bag-button calls can
use NemUI without rewriting saved key bindings. Combat, bank, restricted/UI-hidden
contexts and non-carried bag requests fall through to the captured native
functions as a whole, including nested calls. A caller that opened the window
can close its own automatic opening; unrelated callers do not close a manual one.
Using a native fallback leaves native bags in charge until NemUI is opened again.
**Native bags** or `/nemui bags native` always offers an explicit escape route.

Routing ownership is reversible. On disable/error, NemUI restores only function
references still matching its own writes, preserving a later writer. An externally
changed route makes NemUI yield rather than overwrite it; resolve ownership before
toggling routing off/on or reloading. Opening native bags with routing off closes
the NemUI window. Native frames and their saved preferences are not reparented or
reskinned by this module. Protected restoration waits for combat to end.

Layout, category order, per-ID categories, favorites, locks and indicator choices
follow account/character/spec scope. Up to 100 active favorite IDs, 100 active lock
IDs and 100 stored category-rule IDs are supported. Rule/favorite IDs export as
preferences; observed contents, GUIDs, counts, slot selections, searches and action
reviews do not. A profile reapply closes the window without opening native bags
merely because settings changed. Explicit disable/error restores native access.

Bag events invalidate old controls immediately and coalesce visible refreshes.
Hidden windows do not poll or scan contents. Item-data requests are bounded and
coalesced; **Refresh** allows an explicit retry after a failed load. No item action,
split or sort is queued or automatically retried. All development item operations
were mocked; actual actions, confirmation dialogs, layout, keys and taint still
require the [live checklist](Docs/VALIDATION.md).

## Phase 0.8: character stats and gear

Restart WoW after adding the new runtime files. Open `/nemui character`, enable
**Character stats and gear** in settings, then run the command again to open the
panel. It starts disabled and closed. `/nemui stats` and `/nemui gear` open a
specific view. `/nemui character settings` always opens its settings page.

With Character enabled, the normal character key and micro-menu button open
NemUI's Gear view, and toggle it closed when already open. Saved bindings remain
unchanged. **Replace native character controls** can be turned off for a
standalone panel. **Reputation**, **Currencies**, **Native character** and
`/nemui character native` open the original views. Unsupported tabs, combat and
unavailable character-panel permissions fall back to native handling. No existing
addon is disabled.

| View | What it provides |
|---|---|
| Stats | Current primary attributes, maximum health, secondary effects/ratings, armor and selected defense/general values. |
| Gear | 18 equipped slots, available item levels/durability, native hover tooltips and reported enhancements. |
| Compare items | A manually entered/dropped item link compared with the selected equipped slot. |
| Equipment sets | Native named sets, available item counts, deliberate selection and a manual Equip action. |

Stats use the current player's available native values. **Select primary/defense
rows by spec and role** shows the current primary attribute plus Stamina and shows
block/dodge/parry rows for tanks. Turn it off to show all primary/defense rows.
Crit/haste labels distinguish melee, ranged or spell sources; spell crit uses the
lowest exposed spell-school chance. Mastery shows its effect percentage.
Versatility separates damage/healing from damage reduction. Ratings occupy their
own column. Current movement is reported in yards/second. Missing/secret/erroring
values are **Unavailable**, never filled from an older successful observation.
Diminishing-return calculations are explicitly unavailable in this build.

The header distinguishes native equipped, overall and PvP item-level averages;
these are API values, not a custom gear score or the native frame's minimum-level
clamp. Per-slot levels use the actual item link. Empty slots, loading data and
unavailable data are separate states. Durability is displayed only when a valid
current/maximum pair is exposed; otherwise it is unavailable.

Select a gear slot for its detail area; hover for the native item tooltip and use
native modified-click handling for links/previews. The detail area can show the
permanent enchant ID from the observed item link and gem names exposed by the
client. An empty enhancement field is not an eligibility test or a missing-enchant/
missing-socket warning. Temporary enchants and full enhancement descriptions stay
with the native tooltip. Old tooltips close when character data changes.

To compare, choose a slot in Gear or cycle **Against** on Compare items, then paste
an item link/item: string or drop an item onto the field and click **Compare**.
The drop reads its link and clears the cursor; it does not equip the item. The
result subtracts the equipped item's reported bonuses from the candidate's for
12 selected stat keys, plus item level when known. Other modifiers, slot/unique/
two-hand rules, set bonuses, socket effects and derived character performance
are not assessed. This is not an upgrade recommendation. Relevant gear/spec/form/
restriction changes invalidate the comparison; enter/compare again after data loads.

Equipment sets must be selected before **Equip selected set** is available. A
click rechecks the current character/spec/profile, set name/contents/ignored slots,
missing items, native permissions, item locks, cursor and pending swap/combat state.
Changed or unavailable data requires another review. A permitted click calls the
native equip API once; nothing is queued, auto-selected by spec or retried. The
native character window owns creating, editing and deleting sets. No development
check performed an actual game equipment swap.

Character settings control width/height, position/lock, font size, class/accent
color, viewport clearance, combat hiding, stat group switches/order and gear
observations. These preferences follow account/character/spec scope. The panel
scales down to fit available bounds and suspends with hidden UI/cinematics/Edit
Mode. Settings/profile changes can close it; open it again with the commands.
Observed stats/items/comparisons/set selections are session data, outside profile
exports. Disabling the module hides its panel and clears its observations/events/
timers; it releases its native-control routing while preserving later writers.

Data events coalesce while the window is visible. A hidden panel does not poll or
scan gear. Item-data requests are bounded and deduplicated. **Refresh** rereads
current values and allows a manual retry if an item failed to load. Actual
rendering, forms, restrictions and equipment actions still require the
[live checklist](Docs/VALIDATION.md).

## Build 0.7.1: revised scope

Spell announcements, their settings page and their slash commands have been
removed. The full previous implementation is preserved at commit `3915bff`;
removal is recorded separately at `7b0bc88`. Existing saved announcement options
remain inert data, so loading/importing an older profile neither activates the
removed feature nor requires deleting the rest of that profile.

Restart WoW to unload code from an already-running session. Existing RSA and
other addon settings have not been changed. Character stats/gear are implemented
in 0.8 and carried bags in 0.9; bank/alt inventory follows, then the deferred tools.

## Phase 0.6: whisper messenger

Restart WoW after adding the new runtime files. Open `/nemui`, choose
**Messenger**, and enable **Whisper messenger**. It starts disabled. Configure
window layout and **Privacy and behavior** first if desired. WhisperMessenger
or WIM must release their whisper handling and the client must reload before
NemUI's module can activate. NemUI does not change their settings or enabled states.

### Conversations and drafts

Use `/nemui messages`, `/nemui messenger`, Shift-left on NemUI's minimap launcher,
or the settings **Open / close conversations** button. The window starts closed;
automatic opening is optional. Search matches contact names and captured message
text literally. Contacts include recent conversations and, optionally, current
Warcraft/Battle.net friends. They are paged to fit the window; unread contacts
come first. **New chat** accepts a character name, `Name-Realm`, or the exact
BattleTag of a current friend. Character names are realm-qualified; Battle.net
contacts use BattleTags rather than saved session IDs or Real ID names.

Each conversation has its own draft. Send or Enter submits the selected draft,
up to 255 bytes on one line. Turn off Enter-to-send to require the button. NemUI
does not split, queue or retry messages. Outgoing history is added only when the
game reports an outgoing whisper event; submission alone does not create a sent
message. An observed matching echo clears only an unchanged draft. If no echo
arrives within eight seconds, the draft stays and feedback asks you to check
Blizzard chat before trying again. This is not a recipient delivery/read receipt.
Disabling/reapplying the module ends pending waits and keeps unconfirmed drafts.

Incoming messages do not take keyboard focus or replace a conversation you are
currently viewing. Optional auto-open selects an incoming conversation only while
the window is hidden and outside combat. When reading older messages, incoming
messages keep your scroll position and unread count until you reach the bottom
or use **Mark read**. Count-only unread notices contain no message preview; an
extra built-in whisper sound is optional and off by default. Native sounds remain
under the game's own settings.

The header is draggable unless locked. Size, message font, percentage position,
panel-aware bounds, timestamps and combat hiding use the current profile scope.
The default hides the window/notice in combat; capture continues only if the
game exposes accessible whisper data. With combat hiding off, drafts can be
edited, but send through Blizzard chat during combat. Escape closes the window.
Standard item/spell/quest/achievement/currency links open through native controls;
addon-defined or unsupported link actions are not executed. Inline texture/atlas
markup is omitted from NemUI's rendered history.

### Saved history and privacy

**History and drafts are session-only by default.** Saving history and additionally
saving drafts are separate opt-ins. Preferences follow profile scopes; message
history belongs to the current character and is never included in profile exports.
The separate `NemUIChatDB` saved variable shares NemUI's normal WoW SavedVariables
file; it contains ordinary Lua data, not encrypted storage. WoW writes saved data
through its normal reload/logout process.

Retention is 1–90 days, with 20–200 messages per contact. The store is bounded to
50 conversations and 256 KiB of message text per character. Old messages are
removed first; conversations with drafts are protected from contact eviction
where possible. Incoming bodies over 2 KiB or unavailable/unsupported identities
remain in native chat without being captured by NemUI.

Turning saved history off removes this character's saved copy, even with the
module disabled, while keeping existing session conversations in memory.
Retention/draft privacy is applied on login/profile changes and saves. **Clear
chat** removes one conversation and its draft after review; the settings clear
control removes all NemUI messages/drafts for this character. New arrivals require
reviewing again. Other characters, Blizzard chat, other addons' history, and
external/backed-up files are not cleared. Invalid/newer history formats are
retained and block only Messenger, leaving the core and native chat available.

### Native chat and restrictions

Blizzard whisper handling, reply bindings and chat windows remain active; NemUI
does not install a filter to suppress them. **Blizzard reply** opens the native
composer without copying or sending a draft. In restricted contexts, use native
chat/reply controls. NemUI skips restricted/secret payloads, known ignored players
and censored incoming lines; it does not buffer, inspect native history for gaps,
or replay inaccessible messages when restrictions end. Future accessible whispers
resume normally. Custom third-party chat filters are not rerun by NemUI.

Native echoes are deduplicated by line ID, not by message text, so deliberately
repeated messages remain separate. Current Battle.net IDs are resolved again at
send time rather than restored from history. API failures produce generic feedback
without putting message contents, drafts or sender payloads into NemUI diagnostics.
No live whispers were sent during automated development checks.

## Phase 0.5: fishing and convenience tools

All seven new modules start **disabled**. Selling, repair, quest automation,
acceptance and interface overrides also require their individual opt-ins.
Restart WoW after adding runtime files, open `/nemui tools`, choose
your profile scope, configure the features you want and enable their modules.
Use one addon for each vendor, quest or fishing workflow during live testing.
NemUI never changes another addon's settings or enabled state.

### Fishing

Enable Fishing, optionally enter a session key such as `F8`, `ALT-F` or `BUTTON5`,
then use **Start / end fishing session** or `/nemui fish`. Sessions start manually
and do not persist through reload/profile reapplication. The key temporarily
overrides its existing action only for the session. Clearing the key leaves your
normal bindings intact; no permanent key bindings are saved by NemUI.

Press the key to cast Fishing. During a detected fishing channel it becomes
Blizzard's Interact action; press it again when the bobber bites. Face the bobber
and keep it within the client's interaction range. The optional soft-targeting
settings apply only during the channel. If targeting is unavailable, use the
normal bobber click or native Interact controls. There is no bite detector,
timer-driven cast or unattended fishing loop.

The visible cast button supports one click or an optional double-click with a
configurable gap. **Double-click applies to NemUI's button**, not the whole game
world. Holding the configured modifier pauses mouse casting; right-clicking the
button ends the session. The key itself uses the exact configured key/modifiers.
Button position uses percentage controls. Disabling its display still permits
your session key or normal Fishing action. The module blocks activation when
BetterFishing is loaded so both do not compete for controls.

Enhanced sound optionally sets effects volume and quiets ambience/music only
while channeling. It does not enable muted sound channels, change the master
volume or affect system volume. Prior game settings restore at channel end,
session end or disable, unless a later external edit superseded them. Combat
ends the session: a secure state handler clears owned bindings/hides the cast
button; ordinary protected cleanup waits until combat ends. World entry ends an
active session too. Secure input and bobber interaction still need live acceptance.

### Vendor tools

Enable selling and/or repair independently. Selling considers poor-quality
items with loaded positive vendor prices. It always skips locked, quest,
equipment-set, refundable and explicitly excluded items; **Keep equippable junk**
is on by default. Enter up to 100 excluded numeric item IDs, separated by commas
or spaces, and save them in the current profile scope. Missing item/price data
is skipped rather than guessed.

Sales process one stack at a time and wait for observable bag/money changes.
The per-visit limit is 1–12 stacks, default 12. Remaining items stay in the bags;
reopening the vendor starts another visit. Receipts count confirmed stack/item
changes and their loaded vendor value. Failed or unconfirmed sales are not
reported as successful. Closing the vendor, the override key, a held cursor item
or combat prevents further sale actions. Buyback contents are not preserved
beyond the game's normal buyback rules; review exclusions before enabling sales.

Repair can prefer guild funds, checking permission, balance and withdrawal
allowance. Personal fallback is a separate switch. Verification waits for updated
repair costs before reporting success or trying the fallback. Closing the vendor
or pausing stops further repair actions. Failed/unconfirmed repairs get no success
receipt. All receipts can be disabled. Hold the configured modifier while opening
a vendor to skip its automatic tools for that visit.

### Quest helpers and fast looting

Quest acceptance, turn-in and gossip are separate switches. Completed quests are
selected by native quest ID; trivial available gossip quests are optional.
Turn-in proceeds only when completable. **All selectable reward choices remain
manual**, including a single choice, with feedback in chat. Duplicate event
actions are suppressed. The override modifier or combat pauses these helpers.

Gossip uses an explicit numeric option-ID allow list. Only one matching available,
unflagged option without a spell action is selected. Ambiguous choices, code
entry and confirmation dialogs remain manual; NemUI never confirms payment or
confirmation prompts. Both ID lists retain sparse false overrides so inherited
entries can be removed; they allow 100 enabled IDs and 500 stored on/off entries.
Reset that module's current scope if the stored list exceeds its limit.

Fast looting runs on an opened loot window only when the native event requests
auto-loot. It follows your native auto-loot/modifier behavior and an additional
NemUI override. It does not hide the loot window, confirm binding prompts, delete
items, or participate in loot rolls. Full-bag/failed loot remains with Blizzard.

### Other tools

- **Resurrection / summons:** independent opt-ins, group-only by default, with an
  override modifier. Checks run outside combat and battlegrounds/arenas, respect
  resurrection timers and expired/changed summons, and stop on module disable.
  Unavailable cases keep the normal game confirmation flow.
- **Interface conveniences:** optional talking-head hiding, native auto-loot,
  loot-at-mouse and keeping AFK status while moving. CVar changes restore on
  disable when still owned. Hiding a talking head dismisses that presentation;
  disabling the option permits later presentations without replaying old ones.
- **Crafting-order reagents:** color the native All/Some/None column and add
  available reagent quantities and reported sources to its tooltip. The native
  sort/layout stays in place. Missing details say unavailable; no reagent cost
  valuation, order placement or automatic crafting is performed. Visible cells
  update after professions loads and pooled rows change, and labels restore on
  disable unless changed externally.

## Phase 0.4: objectives and world quests

Both quest modules start **disabled**. Restart WoW after adding the new runtime
files, open `/nemui`, choose **Quests**, and enable either module independently.
Native tracking is shared with Blizzard's quest log/map and other quest addons;
NemUI does not save a separate watched-quest list or change other addon settings.

### Objective tracker

The tracker shows tracked quests and world quests by default. It also supports
all accepted quests, optional nearby untracked world quests, campaign/daily/weekly
groups, zone grouping, distance/title/log sorting, completed-quest rules and
collapsible groups. Objectives include numeric progress when available. Selected
quests come first when sorting by distance; unavailable distances sort last.

Configure size, font, percentage position, panel-aware bounds, combat/instance
visibility and mouseover fading in **Tracker layout / Tracker behavior**. Unlock
the header to drag it; the top -/+ button collapses the list. Collapsed groups
and the folded state last for this session. Layout and behavior save per scope.

**Replace supported Blizzard objectives** is on by default when Tracker is
enabled. NemUI owns covered quest objectives outside instances. Active additional
objective types, quest-item buttons, instances, unknown coverage and known tracker
managers keep the native tracker in charge and hide NemUI's tracker. Achievement,
recipe and scenario/Delve/Mythic+ features remain native. Layout suspension and
disable restore native visibility; protected restoration waits for combat to end.
Turn replacement off for a standalone tracker. Verify these transitions in game.

### World-quest list

Use `/nemui quests` or **Open / close list**. The window has 20 quests per page,
search, scope/reward/elite/zone/faction filters, tracked-only mode and sorting by
time, title, zone or reward. Click toolbar buttons to cycle choices. Zone and
faction choices come from discovered quests. Reward sorting groups the same
reward type/ID before comparing amounts; it does not assign a shared value to
different currencies or items. Reward summaries cover available item, currency,
gold and XP data. Item choices and detailed reward valuation are future work.

**This zone** and **This continent** follow the player. **Map area** follows the
open world map, falling back to the local zone when closed. **World (available)**
uses the current world's map hierarchy; it is not a complete cross-expansion
catalogue. Locked/unavailable maps can return no data. Scans process four maps
per batch, capped at 256 maps. Refresh requests are debounced, missing metadata
requests are throttled, and delayed rewards show a loading placeholder.

Saved filters use the active profile scope. Search, page and open/closed state
last for the session. Escape closes the browser. Closing reduces its requested
scan area to the local zone. Quest events refresh data and a 30-second fallback
poll updates it; browser countdowns refresh every five seconds while open.

Both views use the same controls:

| Input | Action |
|---|---|
| Left-click | Track and select/super-track the quest. |
| Shift-left-click | Toggle native tracking. |
| Right-click | Open quest details or its map. |
| Shift-right-click | Set and super-track a native waypoint when coordinates/map support it. |

Tracking, map and waypoint actions are unavailable during combat; objective data
can still update. Expired quests disappear from the views without removing a
native watch automatically. Neither module changes another addon's enabled state.

## Phase 0.3: layout modules

The new modules start **disabled**. Restart WoW after adding the new files, open
`/nemui`, and enable panels and minimap layout on their dedicated pages.

### Viewport panels

Select Top/Bottom/Left/Right and choose thickness, opacity, color and a texture
path. Thickness is a percentage of screen height for top/bottom or screen width
for left/right, with a 30% maximum per edge. Side panels fit between top/bottom
panels. The initial configuration has a plain 12% bottom band.

Enter a six-digit RGB color such as `101522`, then Apply color. Blank or missing
texture assets use a plain fill. Paths refer to local game/addon files; no artwork
packs are bundled or imported. Unlock resize handles to drag a panel's thickness;
its label previews the percentage and releasing saves it. A zero-sized panel can
be restored through settings even though it has no visible handle.

**Resize game view to fit panels** is separate and off by default. It changes
WorldFrame anchors outside combat. Check the actual camera view and nameplates
before accepting this option; disabling it restores captured anchors.

### Minimap

Choose round/square, map size and position. Use percentage controls or the unlocked
drag bar. Position spans the available area; **Keep clear of viewport panels**
uses the panel insets as its bounds. Round uses the native mask/border; square
uses a plain square mask and configurable accent border. Size uses logical UI
pixels, while widget text retains its normal UI scale.

The native cluster is moved/scaled, preserving calendar, tracking, mail, queue
and other game controls. Owned decorations follow the native map's visibility.
Coordinates display `Coords --` when unavailable. Local/server clock, FPS/world
latency and available instance/keystone information can be shown independently.
Mouse-wheel zoom is configurable; reset delay 0 disables automatic zoom-out.
A pending reset waits for combat to end.

**Collect addon buttons** enables the optional drawer, which requires NemUI's
minimap layout. Click `Addons (n)` below the map to expand/collapse it. It collects
only visible, unprotected buttons with the standard `LibDBIcon10_` names. Native,
custom-named, hidden and protected buttons are left alone. Original scripts remain
intact. Disabling restores parents, anchors, sizes and scales; buttons hidden later
by their owner stay hidden.

### Ownership and restoration

Known loaded UI managers block takeover. Disable SunnArt for viewport takeover,
and HorizonSuite, SexyMap, Chinchilla, ElvUI or GW2 UI for minimap takeover, then
reload. This initial check uses loaded managers, without inspecting every suite's
individual module preferences. Active Leatrix minimap settings also block takeover.
NemUI never changes another addon's settings or enabled state.

Layout customization pauses while the UI is hidden, in cinematics and in Blizzard
Edit Mode. Geometry changes and error restoration wait during combat. Resolution,
UI-scale and world-entry events refresh the layout. After Edit Mode, the current
native minimap layout becomes the new restoration baseline.

Minimap cleanup restores cluster geometry, wheel behavior, zoom, decoration alpha
and the shape-provider function. The native map has no documented mask getter;
NemUI observes later external mask writes and restores that asset, or the standard
mask for an otherwise uncustomized map. An untracked custom shape blocks takeover.
Live rendering and compatibility remain to be checked.

## Profiles and scopes

Each character chooses a named base profile and a scope. The scope controls both
which overrides are active and which layer receives edits:

| Scope | Effective settings | Edits change |
|---|---|---|
| Account | Built-in defaults + named base profile | The shared named profile |
| Character | Account settings + this character's overrides | Character overrides |
| Specialization | Character settings + current spec's overrides | This character/spec's overrides |

Overriding one setting does not copy the entire base. For example, a character
can override the accent while still inheriting the base window scale. Switching
to Account temporarily stops using that character's overrides; switching back
restores them. Overrides are separate for each named profile.

**Create default** makes a new profile using built-in defaults. **Copy active**
makes a new named profile from the currently effective settings. Use the arrows
next to the profile name to switch between existing profiles.

**Export active** produces a settings snapshot beginning with `NEMUI1:`. Import
requires a new, unused name and never evaluates Lua. These snapshots include
effective module settings, not character assignments, message history or the
entire database. Unknown module settings are retained for future modules.

**Reset this scope** clears only the selected layer after confirmation. A module
reset clears only that module in the selected layer. Lower layers or built-in
defaults then apply. Resetting the Account layer leaves stored character/spec
overrides intact.

Profile/module edits are unavailable during combat. Automatic specialization
changes are applied after combat; the existing module configuration remains in
place until then. The database is stored in the account-wide `NemUIDB` saved
variable and is written by WoW through its normal save process.

## Status and validation

Implemented: core/profile foundation, settings, launcher, viewport panels, optional
world-view resizing, minimap layout/widgets/zoom, button drawer, quest objective
tracker and world-quest browser with shared native tracking/map actions, fishing
sessions, vendor/quest/loot helpers, acceptance and interface conveniences, and
the native crafting-order reagent enhancement, whisper messenger and character
stats/gear panel with raw item comparisons/manual sets, plus carried bags with
scoped rules and guarded native item actions.

Not yet implemented: bank/alt inventory, stat optimization/DR calculations,
broader non-quest tracker categories and later convenience extensions. Existing addon
settings and enabled states have not been changed.

**173 Lua 5.1 checks pass.** They cover data and mocked API behavior, not actual
rendering, protected actions, taint or live client restrictions. Follow the
[in-game checklist](Docs/VALIDATION.md) before treating the build as validated.

## Development and history

See [ROADMAP.md](ROADMAP.md) for scope and [DEVELOPMENT.md](Docs/DEVELOPMENT.md)
for module/profile APIs and how to run checks. The addon has no external runtime
library dependency; Python/lupa is used only for development checks.

Commit meaningful changes as separate local milestones after relevant checks.
Preserve existing commits and unrelated work. Push only when explicitly requested.
