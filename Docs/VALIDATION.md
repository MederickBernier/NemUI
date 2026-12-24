# Phase 0.7 validation (including core/layout/quest/tool/messenger regressions)

## Automated results

141 Lua 5.1 checks pass for phase 0.7. All runtime files were loaded from
the manifest by the harness. Profile input fuzz checks use 200 deterministic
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
visibility and read-only updates, scoped/exported settings, optional native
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

Announcement coverage includes class/spellbook/current-override capability,
strict literal/bounded templates, unavailable verified effects, separate start/
success/channel events, intended-target correlation, cast failure/cancellation,
secret fields and expired targets. Routing checks cover local, automatic instance/
home-raid/home-party ordering, solo and context opt-outs, unknown group state,
redacted group API failures and optional local fallback. Duplicate/rate suppression,
restriction transitions with no replay, bounded runtime maps, disabled/conflicting
modules and redacted handler errors are checked. Editor tests cover explicit Save,
unsaved local preview, invalid forms, custom disabled defaults, immediate scope
refresh, profile export excluding observed targets/GUIDs and local status output.
All group sends use mocks; no real announcement was transmitted by development tools.

These are behavioral checks using a WoW API mock. No in-game validation has been
performed by the development harness.

## Live acceptance: repeat on Neiwa, Elunarÿa and Maranzya

- [ ] Restart the client if new files were added while it was running. Confirm
  NemUI is available and enabled in the AddOns list.
- [ ] Log in and run `/nemui status`. Verify readiness, the character/spec label,
  current profile and one active launcher module without new Lua errors.
- [ ] Open `/nemui`, navigate all nine pages and the Quests, Tools, Messenger and Announcements sections, move the window and close with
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
- [ ] Test optional native suppression only after reviewing its settings warning.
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

## Live announcement acceptance

Start with local output and deliberate casts. Public group checks must be manual
and understood by the group; automated checks continue to use mocks only.

- [ ] Restart WoW for runtime additions. `/nemui announce` should open settings
  without enabling the module, any spell, or public output. Default destination is LOCAL.
- [ ] Check the RSA-loaded blocked reason without changing another addon's
  settings. After manually releasing ownership/reloading, enable NemUI announcements.
- [ ] Check Routing / contexts, Spell editor and Capabilities at the actual
  resolution/UI scale. Catalogue search/paging, readonly combat controls and scoped
  checkboxes should show the current saved/form state correctly.
- [ ] On Neiwa, inspect learned warrior entries, including Pummel, Taunt, Rallying
  Cry, Spell Reflection and relevant defensives. On Elunarÿa check Rebirth/Revive,
  Innervate, Roar, Skull Bash, dispel casts and Tranquility. On Maranzya check
  resurrection, Power Infusion, utility/defensives, dispels and healing channels.
  Entries not learned in that specialization should be unavailable.
- [ ] Preview an unsaved template, including localized names/link and sample
  target/player tokens. It must be labeled no-cast-observed, stay local and leave
  actual counters unchanged even when a group destination is configured.
- [ ] Set a rule enabled in the form but do not Save. Verify actual casts still
  use saved rules. Save all fields, then check that Restore defaults also requires
  Save and returns the saved rule to disabled when applied.
- [ ] Cast a spell configured for success. Compare the actual native success
  event and local output. Do not treat a Pummel/dispel/reflection success line as
  proof of the corresponding combat outcome.
- [ ] Test a cast-time resurrection/start rule, then cancel/fail it. Only the
  start observation should be announced; a cancelled cast must not produce a
  completion/effect claim. No accepted resurrection/alive-recipient claim is supported.
- [ ] Test a channel-start rule. A success/channel-start event must not be
  described as channel completion. Selecting verified effect must show unavailable
  and produce no actual announcement.
- [ ] Test a matching accessible sent target, a different current target after
  cast submission, mouseover/self-target cases, missing/secret target data and an
  expired correlation. Never substitute the current target for missing evidence.
- [ ] Test missing placeholders, long localized links/names and expansion over
  255 bytes. Suppression/feedback should occur without truncated/partial public output.
- [ ] Check actual spell overrides/variants and a learned custom ID. An explicit
  actual-ID rule should win over an alias without duplicate output; unavailable
  or passive/non-emitting IDs must not be described as verified event support.
- [ ] Verify global and per-spell intervals, duplicate cast/stage suppression,
  repeated legitimate casts and cancellation markers. Dropped output must never
  appear later from a send queue or automatic retry.
- [ ] After local acceptance, deliberately verify home-party, home-raid and
  instance-group routes. AUTO should prefer the instance group. Solo AUTO is
  local; explicit missing groups use only the configured local fallback or suppression.
- [ ] Check solo/party/raid opt-outs, inside-instance preference and battleground/
  arena preference. Context opt-outs must mute fallback too. Unknown group state
  should suppress output rather than assume a solo context.
- [ ] Enter/leave relevant encounter, challenge-mode, PvP and chat restriction
  contexts. Activating transitions must discard old targets before protected
  payload handling; no secret-value errors, hidden replay or restricted send attempts.
- [ ] After restrictions end, cast again and confirm fresh accessible events
  resume under current settings. Do not reconstruct or replay blocked events.
- [ ] Test a rejected/failed group submission with fallback on/off. Feedback and
  local output must not claim group delivery; no public retry should occur.
- [ ] Change groups, zones, specs and profile scopes during suitable cast states.
  Old intended targets must not carry into a new context, and deferred profile
  changes must not cause output from the wrong specialization preferences.
- [ ] Export/import settings. Per-spell rules/templates should transfer, while
  observed names, cast GUIDs, rendered messages and counters should not.
- [ ] Run `/nemui announce status`. Check that diagnostics contain only fixed
  status/counters rather than raw targets, templates or native API exceptions.
- [ ] Disable the module, reload and check event/timer cleanup. Existing addons'
  enabled states and settings must remain untouched. Review BugSack/taint and
  actual client performance on all three characters before retiring RSA.

Verified interrupt/dispel/reflection/resurrection outcome adapters remain future
capability-dependent work. This build implements cast observations and does not
claim full RSA parity. WorldFrame rendering/protected-frame acceptance also
remains pending in the earlier live checks.
