# Build 0.9.1 validation (including native suite integration and earlier regressions)

## Automated results

173 Lua 5.1 checks pass: the phase 0.9 baseline of 163 plus ten suite-integration
checks. The baseline includes 20 character and 22 bag checks. All runtime
files were loaded from the manifest by the harness. Profile input fuzz checks use 200 deterministic
malformed strings. Git whitespace checks passed.

Covered: initialization and schema migration, retained invalid/newer data,
profile inheritance/isolation/persistence, finite and bounded profile sharing,
module dependency order, partial failure cleanup, error quarantine, stale timers,
combat transitions and combat startup, settings actions, launcher toggling,
transfer/reset dialogs, absent specialization and fitting a low-resolution UI.

Layout coverage includes panel dimensions, sparse nested profile edits, invalid
colors/sizes, missing-texture fallback, native WorldFrame anchor restoration and
scale conversion, cinematic/Edit Mode/UI-hide suspension, resize events, native
minimap shape/geometry/wheel restoration, unavailable coordinates, instance
metadata, zoom resets, competing manager checks, square launcher dragging, drawer
candidate filtering/restoration, late buttons in combat and native visibility.

Quest coverage includes native regular/world watches, shared selection, watch
limits, delayed title/reward loads and request throttling, deduplication, quest
completion and repeatable reacceptance, expired rows, literal search, reward
categories, faction/elite/zone filters, grouping/collapsing, objective progress,
map scopes, waypoint validation, bounded/no-map scans and reference-count cleanup.
Views exercise shared row actions, 20-row pagination, narrow toolbar scaling,
live filters without unrelated module restarts, Escape/layout resumption, combat
visibility and read-only updates, scoped/exported settings, native
suppression/restoration, competing tracker ownership, deferred error restoration,
tooltip cleanup, mouseover cleanup and restricted/unavailable objective values.
Completed scans report idle to views; stopping the last consumer during a batch
does not schedule more work.

Tools coverage includes reversible CVar leases and external-edit yielding,
protected cleanup deferral, eligible/excluded/locked/quest/set/equippable/refundable
items, unavailable prices, sale limits and failures, delayed sale observation,
closed/stale merchants, held cursor and modifier/combat guards. Repair checks
cover guild allowance, delayed success, explicit personal fallback and failure.
Quest tests preserve selectable rewards, suppress repeated actions and constrain
gossip choices. Loot/acceptance tests cover native-auto-loot, manual confirmations,
sender/context/timer/expiry guards and cancellation after disable. Fishing tests
exercise manual sessions, cast/Interact switching, secure combat snippets,
double-click debounce, CVar restoration, current spellbook APIs, missing skills,
invalid keys and conflicting ownership. Settings/scoped-ID replacement, profile
inheritance/export without live session data, late professions loading, pooled
reagent cells, external labels and restoration are covered.

Messenger coverage includes separate per-character data, realm/BattleTag identity,
retention/contact/message/byte limits, literal history search, unread state,
opt-in draft saving, privacy changes while inactive, invalid/newer data retention,
profile export exclusion and simulated reload. Native transport uses mocked APIs
only: line-ID deduplication, repeated real messages, current BN IDs, synchronous
echoes, unchanged/new draft handling, unconfirmed timeouts, no retries, failed
sends, redacted exceptions, restriction/secret/ignored/censored skips, normal
resumption, missing APIs and conflicting managers. UI checks include draft
switching, Enter submission, notification/badge/sound opt-in, focus preservation,
auto-open, scrolled unread history, native composer opening, standard-link allow
list, texture stripping, combat/layout suspension, reviewed clearing and partial
window failure cleanup. No live whispers were sent by the harness.

Announcement removal coverage loads an old enabled rule, opens all ten
settings pages and transfers the older profile while preserving its inert data.
No announcement module/page exists, cast events produce no chat output and the
retired commands receive the normal unknown-command response. The original 21
announcement checks are preserved in Git with the removed implementation.

Character coverage includes separate ratings/effect percentages and native item-
level averages, spec/role changes, secret/erroring/nonfinite data, empty/loading/
unknown gear, modern item links and observed gem/enchant details. Raw comparison
checks reject unavailable modifiers and invalidate stale results. Manual native
set checks cover ID zero, changed names/contents/ignored slots, missing items,
cursor/lock/combat/profile/swap gates, native spec changes, rejection/redaction
and no retries. Window/commands/settings checks cover opt-in behavior, bounded
refresh/data requests, layout scaling/scrolling, tooltip/cursor/native controls,
scoped preferences, export isolation and partial/disabled cleanup. All equipment
calls are mocked; no actual game equipment or existing addon settings were changed.

Bag coverage includes carried/reagent capacity, independent empty-slot identity,
unknown/secret/error fields, GUID/link/count signatures, literal filters, favorite/
category preferences and pending item data. Native item-button contracts exercise
clicks, guarded cursor drops, native confirmation delegation, locks and stale
splits/rows. Sort checks require current reviewed contents and no cursor/locks/
vendor work. Ownership tests cover loaded competitors, optional native routes,
nested combat/bank/non-carried fallback, external writes and deferred restoration.
Commands/scopes/export isolation, settings, hidden refresh/request bounds, profile
reapply, UI permission boundaries and redacted failures are checked. Every bag
item/split/sort handler is mocked; the harness performed no live inventory action.

These are behavioral checks using a WoW API mock. No in-game validation has been
performed by the development harness.

## Live acceptance: repeat on Neiwa, Elunarÿa and Maranzya

- [ ] Restart the client if new files were added while it was running. Confirm
  NemUI is available and enabled in the AddOns list.
- [ ] Log in and run `/nemui status`. Verify readiness, the character/spec label,
  current profile and one active launcher module without new Lua errors.
- [ ] Open `/nemui`, navigate all ten pages and the Quests, Tools, Messenger, Character and Bags sections, move the window and close with
  Escape. Check that text and controls fit at the actual display/UI scale.
- [ ] Change accent and scale; verify the launcher and settings styling update.
- [ ] Open NemUI through the native AddOns settings entry.
- [ ] Drag the launcher, right-click for status, disable/re-enable it on Modules,
  then use `/nemui` while it is disabled.
- [ ] Create a new named profile, copy active settings and switch between profiles.
  Check that the character selects its own base profile.
- [ ] In Character scope, override a value. In Specialization scope, override
  another. Switch specs and verify the expected layers apply.
- [ ] Return to Account scope and verify character/spec overrides are inactive;
  switch back and verify the stored overrides return.
- [ ] Reset a module, then a scope, reviewing the confirmation. Check that lower
  layers reappear and other profiles/scopes remain intact.
- [ ] Export settings, copy the text, import under a new name and compare results.
  Confirm an existing profile name is rejected without replacing it.
- [ ] Enter combat while settings are open. Controls should become read-only.
  After combat, confirm controls re-enable and deferred changes apply.
- [ ] Check a reload during combat only in a suitable game situation. Settings
  should remain readable; the launcher activates after combat ends.
- [ ] Reload/log out and back in; verify profile selection, scope, overrides and
  launcher position persist.
- [ ] With the existing Horizon/minimap setup enabled, check launcher visibility
  and any button-collector interaction. Do not disable other addons automatically.
- [ ] Review BugGrabber/BugSack for errors after these actions.

## Live suite-integration acceptance

Run on Neiwa, Elunarÿa and Maranzya after restarting WoW. Automated checks use
fixtures; actual rendering, taint/protected behavior and other-addon compatibility
remain unverified until these checks pass.

- [ ] Confirm version 0.9.1-dev. Existing module enable choices must remain intact.
  On the first upgrade, Bags/Character routing and Tracker replacement should be
  on across named, character and specialization layers. Other addons remain unchanged.
- [ ] Turn a replacement preference off, reload and export/import into a new
  profile. The new choice should persist. A legacy export should receive the new
  defaults once; invalid/newer replacement metadata must not overwrite profiles.
- [ ] With Bags enabled and competing ownership manually released, use normal bag
  keys, backpack/all-bag buttons and automatic bag openings/closings. Confirm one
  visible owner, native escape, standalone opt-out and whole-call native fallback.
- [ ] With Character enabled, use the existing character key and micro-menu button.
  NemUI Gear should open and toggle closed; onlyShow should leave it open. Check
  pressed-button state, Escape and repeated native/NemUI transitions.
- [ ] Open Reputation, Currencies and Native character from NemUI and invoke native
  unsupported tabs. Check the original view opens without recursively routing back.
  The native window should own equipment-set creation/editing/deletion.
- [ ] Verify combat, hidden UI, permissions, late-loaded native controls, later
  function writers and disable/error cleanup. Restore only owned writes; confirm
  protected cleanup after combat and no duplicate visible windows.
- [ ] With Tracker enabled, covered quests should use NemUI. Quest-item buttons,
  achievements/recipes, scenario/Delve/Mythic+, unknown coverage, instances and
  competing tracker ownership should keep native controls reachable and hide
  NemUI's tracker. Check resumption as coverage changes and after combat.
- [ ] Confirm the full quest journal still opens regular quests normally. The
  world-quest browser remains an additional view. Check existing minimap/viewport
  native-surface integration and review BugSack/taint/performance on all characters.

## Live layout acceptance

- [ ] Start with new modules off. Confirm their pages show editable defaults but
  no layout takeover until enabled.
- [ ] Enable panels: check the initial 12% bottom band, then each edge separately.
  Check visibility, thickness, alpha and color without covering other UI controls.
- [ ] Apply a valid local texture, a blank texture and an unavailable texture.
  Confirm plain-fill fallback and independent per-edge settings.
- [ ] Unlock resize handles, drag an existing edge, and verify the value saves
  only on release. Restore zero-size edges through settings.
- [ ] Enable Resize game view outside combat. Verify the actual 3D camera view,
  aspect ratio and nameplates; do not infer successful rendering from panels alone.
- [ ] Disable game-view resizing, then the module; confirm native world bounds
  return and panel frames/handles disappear.
- [ ] Test a cutscene/movie, Alt+Z, Blizzard Edit Mode and return to the normal UI.
  Confirm world bounds and map layout suspend and resume without cumulative drift.
- [ ] Repeat suitable transitions in combat. Geometry should remain unchanged
  until combat ends, then the correct state should apply.
- [ ] Enable minimap layout after other managers release ownership. Check native
  calendar, tracking, mail, queue and other available buttons still work.
- [ ] Test round and square shapes, size and square border. Check launcher
  position during dragging and after release.
- [ ] Unlock and drag the minimap; test percentage positioning and panel-aware
  bounds at the real resolution/UI scale.
- [ ] Toggle coordinates, clock/time source, FPS/latency and instance information.
  Check unavailable position data in instances shows a placeholder, not an error.
- [ ] Test wheel zoom, delay 0 and delayed auto-reset. Check deferred reset after
  combat and original wheel behavior after disabling the module.
- [ ] Enable the drawer. Check normal LibDBIcon buttons collect, original click
  behavior remains, and protected/native/custom-named/hidden buttons are excluded.
- [ ] Disable the drawer and verify original icon parents/positions/sizes/scales.
  Confirm a button hidden later by its owner remains hidden.
- [ ] Enter vehicle/special UI states that hide the native minimap. Owned widgets
  and drawer controls should disappear with it rather than float independently.
- [ ] Change UI scale/resolution and enter/leave loading screens. Check fitting,
  readable widget scale and restoration after module toggles.
- [ ] With a known competing manager loaded, confirm the module reports blocked
  without changing that addon's settings or reporting a Lua failure.
- [ ] Review Lua errors and actual in-game behavior on all three characters.

## Live quest acceptance

- [ ] Begin with tracker and world-quest list disabled. `/nemui tracker` opens
  layout settings; `/nemui quests` opens list settings without enabling it.
- [ ] Enable only the tracker. Check watched regular quests and world quests
  against the native quest log. Blizzard's tracker should remain available.
- [ ] Test campaign, daily, weekly and bonus quest objectives where available.
  Complete an objective and check text/progress without manually refreshing.
- [ ] Toggle tracked-only, local world quests, current-zone and completed rules.
  Compare groups, sorting, collapsed groups and the top -/+ fold control.
- [ ] Unlock/drag the header, change width/height/font, and check panel-aware
  bounds at the actual UI scale. Hover both the background and clickable rows
  while fading is enabled; the whole tracker should return to full opacity.
- [ ] Check hide-in-combat and hide-in-instances independently. With combat
  hiding off, objectives may update but quest actions must not change tracking.
- [ ] Enable the list independently, then alongside the tracker. Verify data,
  title/reward loading placeholders and completed scan status.
- [ ] Use `/nemui quests`, close/X, Escape and the settings toggle. Hidden list
  state should survive ordinary layout refreshes; reopening should refresh data.
- [ ] Check zone, continent, map-area and current-world scopes. Change the open
  world map with map scope active; close it and verify the local-zone fallback.
- [ ] Check reward/elite/zone/faction/tracked filters, literal search and every
  sort. Compare reward amounts to Blizzard's tooltips. Unavailable areas/data
  should show an honest empty/loading result rather than fabricated quests.
- [ ] Use a scope with over 20 quests and page both directions. Check that row
  actions target the displayed quest and narrow-width toolbar controls fit.
- [ ] Select a quest in either view. Confirm both views, the native map and
  native super-tracking agree. Shift-left toggles the correct native watch and
  does not clear a different selected quest. Check native watch-limit failure.
- [ ] Right-click a regular quest for details and an unaccepted world quest for
  its map. Shift-right should set a native waypoint only when supported; missing
  coordinates and unsupported maps should give feedback without moving it.
- [ ] Track/untrack through Blizzard's UI and existing addons. NemUI should
  follow native watches without maintaining a competing saved list.
- [ ] Complete/turn in a quest, finish a world quest, cross an expiration time,
  change zones and reaccept a repeatable. Check removed and new objectives.
- [ ] Change list filters and tracker options in Character/Spec scopes. Switch
  specs/profiles and reload to confirm saved choices and inherited defaults.
- [ ] Test Alt+Z, a cutscene and Blizzard Edit Mode with both windows enabled.
  They should resume in the correct positions, preserving an intentionally closed list.
- [ ] Test default native replacement and the standalone opt-out.
  Check normal outside-instance restoration on disable and instance entry. Verify
  achievements, scenario/Delve/Mythic+ and quest-item controls remain available
  through the native tracker when required; NemUI has no replacement for them yet.
- [ ] With a known competing tracker manager loaded, check suppression is
  unavailable and NemUI reports why without changing its settings.
- [ ] Disable each quest module, then both. Owned windows, tooltips, events and
  timers should stop; native watch state should remain as deliberately set.
- [ ] Review Lua errors, protected-action/taint reports and client CPU/memory on
  all three characters before retiring existing quest addons.

## Live fishing and convenience acceptance

- [ ] Begin with all new modules disabled. `/nemui tools` opens settings and
  `/nemui fish` opens Fishing settings without silently enabling it or starting a cast.
- [ ] Check all Tools controls at the actual resolution/UI scale. Enable each
  module independently and confirm its unused switches do not perform actions.
- [ ] With BetterFishing loaded, check Fishing reports blocked. After it releases
  controls and a reload, check NemUI can activate. Do not change other addons automatically.
- [ ] Start a fishing session deliberately. Test a known Fishing character and a
  character without the profession; the latter should receive feedback.
- [ ] Choose a session key with an existing binding. It should cast Fishing while
  ready, become Interact during the channel, and restore its normal action on
  session end, disable, world entry and reload. Check keyboard and extra mouse keys.
- [ ] Face a bobber, wait for the bite and press the key. Verify actual targeting,
  camera/range behavior and manual bobber fallback. Confirm no cast or hook occurs
  just from waiting, unrelated spell channels, timers or loot events.
- [ ] Test the cast button, position and visibility settings; its optional double
  click must require two clicks within the chosen gap and debounce a third click.
  Check the override modifier and right-click ending the session.
- [ ] Test effects-volume enhancement and quiet ambience/music separately. Compare
  exact prior game CVars after channel/session end and disable. Sound channel mute,
  master volume and system volume must remain unchanged. Change a volume manually
  mid-channel; later channel updates/cleanup should preserve that edit.
- [ ] Enter combat during a session. The secure handler must clear the fishing
  binding and hide the button without blocked actions/taint. The session must stay
  stopped after combat; check deferred native/CVar cleanup.
- [ ] Check druid form, mounted and moving states. Native cast failures should
  remain native feedback; NemUI must not automate form/movement changes.
- [ ] Configure item exclusions before enabling selling. At a vendor, compare
  eligible poor-quality items against locked, quest, equipment-set, equippable,
  refundable, excluded and zero/unavailable-price items. Only eligible items sell.
- [ ] Check the 1–12 stack limit and confirmed receipt values. Close the vendor,
  hold the override key, enter combat or hold an item on the cursor; no subsequent
  sale should fire. Check slow/failing sales without duplicate attempts or false receipts.
- [ ] Test guild repair with permission/allowance, insufficient guild funds,
  disabled personal fallback and insufficient personal funds. Confirm actual gold
  use and receipt source; delayed guild responses must not immediately spend personal funds.
- [ ] Test direct quest acceptance, complete/incomplete progress, gossip quests,
  trivial filtering and repeatable quests. Check modifiers, combat and repeated events.
- [ ] Test zero, one and multiple selectable quest rewards. Only zero-choice
  rewards should auto-complete; every choice must remain visible and manual.
- [ ] Test one allowed unflagged gossip option, ambiguous matches, disallowed IDs,
  spell/flagged options and confirmation/code/payment dialogs. Prompts remain manual.
- [ ] Test native auto-loot on/off and its modifier, ordinary loot, full bags,
  bind confirmations, currency and loot rolls. Check native feedback and UI remain available.
- [ ] Test each resurrection/summon opt-in with group-only on/off, unknown sender,
  modifier held, resurrection delay, expired/changed summon, combat and PvP context.
  Disable the module during a pending request; nothing should accept afterward.
- [ ] Toggle talking-head hiding. Future presentations should resume when off;
  dismissed presentations need not replay. Check no visibility enforcement while disabled.
- [ ] Test native auto-loot, loot-at-mouse and AFK options individually. On disable
  restore still-owned settings while preserving subsequent user/addon edits.
- [ ] Open professions before and after enabling reagent enhancement. Check
  All/Some/None colors, available quantity/source tooltips, paging/row reuse and
  missing data. Native sort, size and clicks should remain intact. Disable and
  verify label restoration, tooltip cleanup and no automated order/crafting actions.
- [ ] Check Character/Spec overrides, named profile changes, export/import and
  reload across all tool settings. Sessions must not export or restart automatically.
- [ ] Review BugSack, blocked-action/taint messages and client performance on Neiwa,
  Elunarÿa and Maranzya before retiring the corresponding existing addons.

## Live messenger acceptance

Use deliberate manual messages with a willing recipient. Automated checks must
continue using fixtures/mocks; do not send test whispers through tools.

- [ ] Restart WoW for the new runtime/SavedVariables entries. With Messenger off,
  `/nemui messages` should open settings without sending or enabling anything.
- [ ] With WhisperMessenger or WIM loaded, check the blocked reason without
  changing that addon's settings. After manually releasing ownership/reloading,
  enable NemUI Messenger and confirm its window starts closed.
- [ ] Test `/nemui messages`, `/nemui messenger`, Shift-left launcher, the unread
  notice and settings opener. Escape/X should preserve an intentionally closed
  window across ordinary layout refreshes.
- [ ] Check real rendering at your resolution/UI scale: header dragging/lock,
  width/height/font, contact pages, search, compose line, status and footer.
  Check panel-aware bounds, Alt+Z, cinematics and Blizzard Edit Mode.
- [ ] Test player whispers both directions, including native chat-originated
  outgoing messages. Compare exact native events with NemUI history; the native
  chat/reply bindings/windows must continue to work.
- [ ] Test Name and Name-Realm, including same-named characters on two realms.
  Verify the displayed and actual recipient before sending.
- [ ] Test current BN friend selection and exact BattleTag entry, receive/send
  and native composer opening. Reconnect/relog/change friend game presence to
  verify no saved session ID is used to send to a different contact.
- [ ] Switch conversations while drafting. New messages and optional auto-open
  must not take editor focus or replace an already open conversation/draft.
- [ ] Click Send and press Enter separately. Check empty, multiline and over-limit
  input, native throttling/failures/offline feedback, and the pending-send control.
  No history entry should claim success solely from API submission.
- [ ] Confirm a matching native inform adds one outgoing line and clears only
  the unchanged submitted draft. Edit the draft while waiting and confirm the
  new draft survives. No automatic retry should occur after eight seconds.
- [ ] Reapply a profile or disable the module during an unconfirmed send. The
  draft should remain with native-chat feedback and no repeated submission.
- [ ] Send the same text twice deliberately and compare with a repeated native
  line/event. Different line IDs should remain distinct; a duplicate ID should
  not add a second NemUI line/unread count.
- [ ] Test contact-name and captured-text search literally, contact paging and
  unread ordering. Scroll into old history, receive a whisper, and verify the
  reading position/unread count survives until bottom/Mark read.
- [ ] Check count-only notice and minimap badge with the window hidden, notice
  opt-out and optional existing game sound. No message preview should appear in
  the notice, and native game sound preferences must remain unchanged.
- [ ] Check timestamps and supported native links; unsupported addon/URL actions
  must not execute through NemUI. Test item links with modifiers and long text
  against actual native widget behavior.
- [ ] Check combat hiding on/off. Draft editing may remain available with hiding
  off, but sending must fall back to native chat. Geometry updates should defer
  until combat ends without blocked actions or taint.
- [ ] In relevant restricted contexts, compare native whisper handling and the
  NemUI status. NemUI must skip inaccessible payloads without a secret-value
  error, hidden queue, replay or attempted recovery from native message history.
  Future accessible messages should resume after restrictions end.
- [ ] Verify native ignored-player/censored-message behavior. Check any custom
  chat-filter interactions explicitly; NemUI does not rerun third-party filters.
- [ ] With default history/draft saving off, reload and confirm session text is
  not restored. Opt into saved history, then saved drafts separately, and verify
  normal reload/logout persistence and per-character separation.
- [ ] Change retention/count settings, turn saved history off while the module
  is on/off, and verify the current saved copy is removed while session text can
  remain. Inspect only your own data when checking file write timing/backups.
- [ ] Export/import profiles and verify settings transfer without message text,
  drafts, saved account IDs or Real ID account names.
- [ ] Review and confirm Clear chat, then whole-character clearing from settings.
  New arrivals should require review again; pending sends must be checked first.
  Other characters, profiles and native chat should remain unchanged.
- [ ] Disable Messenger and confirm owned windows, notices, badge, events and
  timers stop. Do not disable native chat or other addons as part of cleanup.
- [ ] Review BugSack/taint reports without placing message bodies, drafts or raw
  chat/API error payloads into diagnostic output. Repeat acceptance on Neiwa,
  Elunarÿa and Maranzya before retiring the existing messenger.

## Announcement removal acceptance

- [ ] Restart WoW so an already-loaded copy of the old module is unloaded.
- [ ] Open `/nemui`: ten pages, no Announcements page/module and no new Lua errors.
- [ ] Check a profile created by build 0.7.0, including a previously enabled spell.
  Other modules/settings should load normally; casting must not trigger a NemUI
  spell announcement. Do not delete the profile to handle its retired preferences.
- [ ] Confirm `/nemui help` omits announcements and the old commands do not open a
  removed page or invoke an output path.
- [ ] Verify existing RSA settings/enabled state remain unchanged.

Character/stats and carried bags are implemented with live acceptance pending;
bank/alt inventory remains planned in [the revised plan](CHARACTER-INVENTORY-PLAN.md).
WorldFrame rendering/protected-frame acceptance remains pending above.

## Live character stats and gear acceptance

Repeat on Neiwa, Elunarÿa and Maranzya. Equipment actions here must be deliberate
in-game checks by the user, with chosen sets whose intended contents are known.
Automated development checks continue to use mocks only.

- [ ] Restart WoW for the new files. Run `/nemui version` (0.9.1-dev). New Character
  modules start off and the window stays closed on enable/login. Saved key bindings
  and existing addon settings should remain unchanged; enabled Character routes
  the normal character controls to NemUI Gear by default.
- [ ] `/nemui character` opens settings while disabled; enable, then use it to
  toggle the panel. `/nemui stats` and `/nemui gear` open those views.
  `/nemui character settings` opens settings without toggling the panel.
- [ ] Visit all four panel views and both Character settings sections. Verify
  text, tabs, scrolling, pagination and footer controls at actual UI scales,
  including minimum/maximum dimensions/fonts and localized long item names.
- [ ] Compare raw effective primary stats, maximum health, rating columns and
  separately labeled secondary effects against native sources. Check equipped,
  overall and PvP averages separately, including native display rounding/clamps.
- [ ] On warrior specs check primary/defense display. On the druid switch all
  relevant specs/forms and repeat health/armor/crit/haste/general observations.
  On the priest check caster crit/haste, healing/Shadow specs and mastery effect.
  Turn auto-role selection off to inspect all primary/defense rows.
- [ ] Reorder/toggle stat groups; adjust class/accent tint, font, width/height,
  position/lock and viewport clearance. Verify fitting and dragging with nonzero
  panels and scaled/resized displays. Empty content bounds should suspend the panel.
- [ ] Compare each equipped slot with native item data. Test empty off-hand,
  shirt/tabard, alternate weapon layouts, scaled/upgraded items and delayed data.
  Failed/secret data must not appear as an empty slot or last-good stat.
- [ ] Compare durability with the native item tooltip; nondurable/unavailable items
  should not show a fabricated 0%/100%. Verify valid gem names/enchant IDs against
  item links/tooltips without eligibility or missing-upgrade warnings.
- [ ] Hover and modified-click gear, then change/unequip that slot while the
  panel is open. Old tooltips must close; clicks must use the current slot and
  never equip an item merely because it was selected in the gear grid.
- [ ] Paste/drop accessible item links into Compare. The drop clears the cursor
  without moving gear. Check known raw stat/level deltas, unavailable fields,
  invalid/non-item markup, delayed items and invalidation after gear/spec/form/
  restriction changes. No upgrade or equip-compatibility claim should appear.
- [ ] Select a known native set. Check counts, current equipped marker, selection
  feedback and that selection alone makes no gear change. Equip deliberately
  once, checking native result and observed equipment; verify set ID zero if present.
- [ ] Modify/delete the selected set or its ignored slots before clicking Equip;
  review must be required again. Check missing items, locks, occupied cursor,
  pending swaps, unavailable permissions and spec/profile transitions. No stored
  old target set may be submitted automatically after these boundaries.
- [ ] Check rejection/failure feedback and native swap events. A failure must not
  retry, queue or claim a confirmed result from a success-looking UI line.
- [ ] Enter/leave combat with combat hiding on/off. Settings and equip actions
  must respect combat/pending-profile rules. Current restricted values must clear
  rather than remain as current measurements, then resume from fresh accessible data.
- [ ] Change specs during combat; verify pending settings suppress the panel until
  the change can apply. A reviewed set from the old specialization must not equip.
- [ ] Hide the UI, enter/leave cinematics/Edit Mode and change resolution/scale.
  Check suspension/resumption without touching native character frame layout.
- [ ] Use Refresh for delayed/failed item data. Close the panel and check no idle
  gear scans or repeated item-data request loop using normal in-game diagnostics.
- [ ] Save different character/spec preferences; copy/export/import/reset them.
  Observed gear, measurements, comparison links and reviewed sets must not become
  profile data. Reload should restore preferences without opening/equipping a set.
- [ ] Disable the module while a tooltip/data timer exists. Its panel, tooltip,
  events and timers must stop; the native character window/key and other addons
  must remain usable. Check repeated enable/disable and BugSack/taint reports.
- [ ] Check the Native character escape button manually. Creating/editing/deleting sets
  remains native work; no new NemUI equipment action runs from opening settings.

DR math, stat-weight/upgrade optimization, inspect databases and appearance-studio
replacement are outside this build. Keep existing specialist addons available
until the chosen stats/gear workflows pass these live checks on all three characters.

## Live carried-bags acceptance

Repeat on Neiwa, Elunarÿa and Maranzya. Start with harmless known items and manual
moves. Keep the existing bag addon installed until acceptance passes, but only
one bag UI should own the carried-bag workflow during a replacement test. Automated
development uses fixtures/mocks; tools must not perform live item transactions.

- [ ] Restart for the added runtime files. `/nemui version` should show 0.9.1-dev.
  Bags starts disabled and closed. `/nemui bags` opens settings while disabled;
  `/nemui bags settings` always opens settings and `/nemui bags native` offers
  the original/current bag controls.
- [ ] Verify the loaded-owner blocked reason without altering another addon's
  saved profiles. Manually release the selected competing bag UI and reload,
  then enable NemUI. It must not open/use/sell/equip/split/sort an item on enable.
- [ ] Open/close via command/settings/Escape. Turn routing off to check standalone
  mode: normal native keys
  stay native, and opening native bags should close NemUI rather than leave two
  held-bag windows. Native frames/positions/filters must remain unchanged.
- [ ] Check actual backpack, ordinary bags and reagent bag counts and identity.
  Compare occupied/empty/free slots against native data. Include unused bag
  sockets, full bags, specialty restrictions and bag replacement/size changes.
- [ ] Test delayed/missing item details with a known native ID, missing/secret ID,
  lock transitions and failed data reads. No incomplete read may become a false
  empty drop target or a confident free-space count.
- [ ] Check long/localized item/bag names, literal punctuation searches, ID/type
  searches and combined category/quality/bag filters. Verify grouped name/slot
  ordering, paging/scrolling, empty-slot visibility and no physical movement.
- [ ] Resize/font/UI-scale and viewport-bound changes; test minimum/maximum icon
  and window sizes, fitting, dragging/locking, every settings tab and category
  order. All pooled item buttons must retain the actual bag/slot they represent.
- [ ] Hover and middle-click for details without using an item. Verify binding,
  equipment-set, reagent, quality/item-level and transmog-source indicators against
  current native data. Unknown does not mean uncollected or unbound. Check source
  variants; no appearance-wide/pet/toy/mount ownership claim should appear.
- [ ] Test native item links/previews, left pickup/drop, swaps, right item use and
  manual equip on chosen harmless items outside combat. Confirm that the native
  client remains responsible for allowed item actions and confirmation dialogs.
- [ ] Test native bind/refund/tradeability/unique-equip and specialty-bag failure
  cases deliberately, cancelling where appropriate. Neither a cancelled dialog
  nor an unavailable native API should produce retries or bypass confirmations.
- [ ] Open a split on a known stack; test valid/invalid quantities and cancellation.
  Change contents/page/filter, reuse its button, hide/disable or enter combat
  before confirmation. The old split must close/refuse; it must never split the
  item that later occupies that button.
- [ ] Change a slot's ID, exact link, GUID or count while displayed. Old controls
  and tooltips must become unavailable until refresh; a stale click must not use
  the replacement stack. Unknown identity/cursor/native locks must refuse actions.
- [ ] Favorite and lock item IDs in the current profile scope. Confirm carried
  copies/rule badges, cursor-item lock protection and explicit unlock behavior.
  A display category named Favorites must not silently become a protected ID.
- [ ] With existing Vendor tools deliberately configured, confirm favorites/locks
  and Vendor exclusions protect future automatic junk checks, including with the
  bags UI off. Protection cannot reverse an already-requested native sale.
  Other addons/native manual rules must remain unchanged.
- [ ] Review Sort bags... before confirming. It must be inert before confirmation,
  reject stale contents/spec/profile/cursor/locks/vendor work and submit at most
  once. Verify the actual native sort obeys native bag rules; logical categories
  must not be represented as a physical sorting policy.
- [ ] Restore the default native routing after standalone acceptance. Verify native
  backpack/all-bag/individual-held-bag open/toggle/close calls and existing keys,
  automatic frame-origin openings/closings and unrelated frame closes. No saved
  key binding should be rewritten.
- [ ] Verify combat, bank, non-carried bag and UI/game-rule fallback. Nested native
  calls must stay native, including open/close after a bank session. A native
  fallback should not cause NemUI to reappear over the native bags after combat.
- [ ] Check a later function writer/known competitor and disable/error cleanup.
  NemUI must yield, preserve later writes, leave old wrappers inert and defer
  protected restoration in combat. Repeated enable/disable must not accumulate
  active observers, old reviews, item timers or lost native controls.
- [ ] Check hidden UI/cinematics/Edit Mode, loading screens, scale/resolution,
  display permissions and combat/profile transitions. Hidden windows must not
  scan/poll; Fresh data should resume only in an allowed context.
- [ ] Use Refresh for delayed/failed item metadata. Verify bounded requests and
  no repeated load loop while idle/hidden with normal in-game diagnostics.
- [ ] Copy/export/import/reset account/character/spec preferences. Favorite/rule
  IDs and layout should transfer; observed inventory/GUIDs/counts, selections,
  search/filter state and action reviews should not become profile data.
- [ ] Reapply/change profiles while the panel is open. It may close, but must not
  open native bags merely due to a reapply while Bags remains enabled. Explicit
  disable/error must release its controls and restore native access.
- [ ] Review actual performance, BugSack and taint reports on all three characters
  before retiring the original bag UI. Native template/handler compatibility and
  gamepad/other-addon behaviors are not proven by the desktop Lua mocks.

Character/Warband bank views, dated alt snapshots, advanced physical sorting,
mail/guild-bank/auction inventory sources and general collection tracking remain
outside phase 0.9. Earlier live acceptance remains required for existing modules.
