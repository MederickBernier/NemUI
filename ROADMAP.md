# NemUI roadmap

Your interface. Your way.

NemUI brings selected interface, quest, fishing, messaging, character and inventory
features into one coordinated addon. Spell announcements are outside the active
release plan. It is named
for **N**eiwa, **E**lunarÿa and **M**aranzya.

## Current build: 0.9.1-dev

### Suite behavior

Enabled replacement modules should use the game's existing entry points or native
surfaces by default. Provide a standalone opt-out, reversible ownership and native
access for unfinished features. Keep one visible owner for the covered workflow.
Apply this rule to future bank, resource, cooldown and talent work as its supported
scope permits. A narrower browser must not take over a broader workflow: the
world-quest list supplements the full quest journal. Existing module choices and
other addons' enabled states remain user preferences.

### Revised priorities

RSA replacement is no longer a release goal. Its module, settings and commands
have been removed from this build. The phase 0.7 work remains recorded in Git;
its implementation history below does not make it an active milestone.
Character stats and gear, bags, bank/alt inventory, and previously deferred tools
now take priority. Character stats/gear and carried bags have implementations
and mocked coverage in 0.8/0.9; bank/alt inventory and later tools remain planned. See the
[settings review and revised scope](Docs/CHARACTER-INVENTORY-PLAN.md) for evidence,
boundaries and acceptance checks.

1. Character sheet, useful stats and equipment condition.
2. Searchable bags, categories, item details and deliberate item actions.
3. Bank/Warband views and explicitly dated alt-inventory snapshots.
4. Resource bars, native cooldown-manager presentation, talent conveniences,
   Great Vault access and the remaining tracker/presentation gaps.

The installed client and live acceptance still determine which capabilities can
ship. Reopening a deferred area does not commit to replacing every feature of
its specialist addons.

- [x] Create the NemUI addon folder and Retail manifest.
- [x] Add a Lua entry point and private addon namespace for future modules.
- [x] Initialize the account-wide NemUIDB after NemUI's ADDON_LOADED event.
- [x] Add /nemui, /nemui status, /nemui version and /nemui help.
- [x] Record the intended feature scope and build order here.
- [x] Add the module lifecycle and account/character/specialization profiles.
- [x] Add the settings window, appearance controls and optional minimap launcher.
- [x] Add profile copying, data-only export/import and scoped resets.
- [x] Add four viewport panels with independent styles and optional game-view resizing.
- [x] Add native minimap layout, widgets, zoom and an optional LibDBIcon drawer.
- [x] Add dedicated Viewport and Minimap settings pages.
- [x] Add one shared quest model and native tracking, selection, map and waypoint actions.
- [x] Add quest objectives, progress, grouping, sorting, collapsing and visibility controls.
- [x] Add a paginated world-quest browser with filters, search and delayed reward data.
- [x] Add Quests settings and /nemui quests / tracker commands.
- [x] Add manual fishing sessions, secure cast/interact controls and temporary sound settings.
- [x] Add vendor, quest, loot, acceptance, interface and crafting-order conveniences.
- [x] Add Tools settings and /nemui fish / tools commands.
- [x] Add player/Battle.net conversations, draft composer, contact/history search and unread indicators.
- [x] Add opt-in per-character history/draft storage, retention and reviewed clearing outside profile exports.
- [x] Add native-echo send tracking, redacted failures and restricted-chat fallback without suppression/retries.
- [x] Add Messenger settings and /nemui messages / messenger commands.
- [x] Remove the announcement runtime/settings/commands while preserving phase 0.7 in Git history.
- [x] Retain older announcement profile data as inert preferences; check load/import compatibility.
- [x] Add optional current-player stats/gear views with native averages, durability and reported enhancement details.
- [x] Add explicit raw item comparisons, reviewed manual native equipment sets and bounded item-data requests.
- [x] Add scoped Character settings and /nemui character / stats / gear commands.
- [x] Add a unified carried-bags window with literal search, filters, scoped favorites/categories and available item indicators.
- [x] Delegate guarded native item actions, protect delayed splits and review manual native sorting.
- [x] Route native bag controls to enabled Bags by default, with reversible ownership and fallback.
- [x] Add Bags settings and /nemui bags / settings / native commands.
- [x] Route character key/micro-menu controls to enabled Character, preserving native unsupported views.
- [x] Replace covered native objectives by default, retaining native quest-item and additional-objective workflows.
- [x] Migrate existing profiles and legacy imports once without changing module enable choices.
- [x] Execute 173 Lua 5.1 behavioral checks; chat, equipment and bag actions remain mocked.
- [ ] Verify the current build loads and renders correctly in the actual game on all three characters.

The core, profiles, layout, quests, fishing, conveniences, messenger, character
stats/gear panel and carried bags are implemented.
New modules start disabled. Original addon profiles have not been imported.
Bank/alt inventory is planned next. DR calculations/optimization remain deferred.
Broader non-quest tracker categories remain with Blizzard or existing addons.
The manifest targets the local client's saved interface version, 120107.

Phases 0.2 through 0.6 and phases 0.8/0.9 are in the active build with automated coverage.
The phase 0.7 announcement implementation is archived at `3915bff`; removal is
recorded at `7b0bc88`. In-game layout, quest, fishing, convenience, messaging,
character and bags acceptance remains pending, including item actions/routing,
secure input and actual WorldFrame resizing.
See [README.md](README.md), [development notes](Docs/DEVELOPMENT.md) and
[validation checklist](Docs/VALIDATION.md).

### Starter files

| File | Purpose |
|---|---|
| NemUI.toc | Addon identity, client interface version, persistent database and Lua load order. |
| NemUI.lua | Startup, combat deferral, profile application and slash commands. |
| Core/ | Data utilities, bounded profile codec, profile storage and module lifecycle. |
| Options/Window.lua | Settings window, native settings entry and profile controls. |
| Modules/Launcher.lua | Optional minimap button demonstrating a working module lifecycle. |
| Core/Layout.lua | Shared content bounds, suspension, snapshots and deferred restoration. |
| Modules/Viewport.lua | Four edge panels and optional game-view resizing. |
| Modules/Minimap.lua | Native minimap layout, widgets and zoom. |
| Modules/ButtonDrawer.lua | Conservative, reversible LibDBIcon collection. |
| Options/Layout.lua | Dedicated panel and minimap controls. |
| Core/Quests.lua | Shared quest model, native watches and bounded map scanning. |
| Core/QuestActions.lua | Native quest selection, tracking, map and waypoint actions. |
| Core/QuestViews.lua / QuestUI.lua | Filtering, sorting, grouping and reusable quest UI. |
| Modules/Tracker.lua | Quest objectives, native coverage checks and single-owner fallback. |
| Modules/WorldQuests.lua | Paginated world-quest browser with live filters. |
| Options/Quests.lua | Quest layout and behavior controls. |
| Core/Tools.lua | Plain-value helpers, modifier guards and reversible CVar leases. |
| Modules/Fishing.lua | Explicit fishing sessions, secure controls and temporary sound. |
| Modules/Vendor.lua | Bounded junk sales, exclusions, repair fallback and receipts. |
| Modules/QuestTools.lua / Loot.lua | Quest/gossip helpers and native-auto-loot acceleration. |
| Modules/Acceptance.lua / InterfaceTools.lua | Resurrection/summon and interface options. |
| Modules/CraftingOrders.lua | Native reagent column colors and detail tooltip. |
| Options/Tools.lua | Fishing and convenience settings. |
| Core/Messages.lua | Bounded per-character conversation model and separate history storage. |
| Core/Whispers.lua | Player/Battle.net identities, native event capture and manual send tracking. |
| Modules/Messenger.lua / MessengerUI.lua | Redacted lifecycle, conversation window and unread notifications. |
| Options/Messenger.lua | Messenger layout, history privacy and reviewed clearing. |
| Core/Character.lua | Plain-value current-player stats, equipped items, comparisons and set signatures. |
| Modules/Character.lua / CharacterUI.lua | Scoped lifecycle, replacement window, bounded refresh and manual equipment actions. |
| Modules/CharacterRouting.lua | Native character controls, original-view escape and reversible ownership. |
| Options/Character.lua | Character layout, stat groups/order and available gear details. |
| Core/Bags.lua | Bounded carried-slot reads, identity matching, categories/filtering and shared vendor protection. |
| Modules/Bags.lua / BagsUI.lua | Native item-button window, fresh action guards, reviewed sorts and transient state. |
| Modules/BagsRouting.lua | Default native-control leases, whole-call fallback and later-writer preservation. |
| Options/Bags.lua | Bag layout/ownership, indicators and category-order controls. |
| Tests/ | Lua 5.1 behavioral checks with an explicit WoW API mock. |
| ROADMAP.md | Feature inventory, implementation phases and acceptance criteria. |

For the first in-game check, restart WoW if it was already open when the folder
was created, check NemUI in the AddOns list, log in and type `/nemui`. The expected
response opens the settings window. `/nemui status` reports version 0.9.1-dev,
active profile and module status. There is no automatic startup message.
Reload and run `/nemui status` again;
check for errors with the existing BugGrabber/BugSack tools.

## Design commitments

- One installation, one settings window and a shared visual language.
- Account defaults with character and specialization overrides. Preserve the
  different setups of Neiwa, Elunarÿa and Maranzya during migration.
- Independent module switches and a reset for each module.
- One owner for each modified element: minimap, tracker, viewport, talking head,
  whisper routing and notifications.
- Start from the user's current appearance and behavior. Offer theme changes
  through settings instead of silently replacing the layout.
- Validate a replacement before retiring its existing addon. Keep source
  profiles and original addon files available during the transition.
- Use supported game APIs and hardware-triggered actions where required.
- Use original implementation work or properly attributed components whose
  licenses permit the intended use. Check asset rights separately from code.

## Planned capabilities

Checked items have an implementation; unchecked items are planned. Live game
validation is tracked separately. Optional and compatibility-dependent features
are called out explicitly.

### Core, settings and profiles

- [x] Central module registry with dependency ordering, enable/disable, error isolation and cleanup.
- [x] Settings window with Overview, Modules, Profiles, Viewport, Minimap, Quests, Tools, Messenger, Character and Bags pages.
- [ ] Searchable settings as the number of options grows.
- [x] Named base profiles with account, character and specialization scopes.
- [x] Copy, export, import and reset profiles; reset individual modules by scope.
- [x] Versioned v1-to-v2 database migration preserving unknown fields; reject newer/invalid data without replacing it.
- [x] Shared accent colors and settings-window scaling.
- [ ] Shared fonts, colors, textures, class tint, scaling and spacing.
- [ ] Move, resize and lock UI elements; preview layouts without live actions.
- [ ] Detect overlapping addons and explain which features need a single owner.
- [x] Bounded recent error list and standard Lua error-handler integration; no event payload logging.
- [ ] User-facing diagnostics page and optional diagnostic controls.
- [ ] Localization-ready labels and user-facing messages.

### Interface and objectives: HorizonSuite-style features

- [x] Configurable objective tracker for quests, world quests, dailies and weeklies.
- [x] Zone/distance relevance, grouping, sorting, collapsing and completed-item rules.
- [ ] Achievement, recipe/reagent, appearance and housing objective tracking where
  the current APIs provide the required information.
- [ ] Delve, scenario, dungeon and Mythic+ objectives and available timers.
- [ ] Relevant Prey and zone-event objectives where supported.
- [x] Click behavior shared with the world-quest browser and game map.
- [x] Combat/instance visibility and mouseover fading settings.
- [ ] Queueable zone, achievement, level-up and quest notifications, with per-type
  switches and suppression during selected activities.
- [ ] Optional styled loot, currency and reputation notifications.
- [ ] Optional self-highlight and achievement-tracker enhancements.
- [ ] Tooltips with class styling, item level, inspect-cache details, mount
  identification and collection status where supported.
- [x] Character/gear/stat presentation is implemented as an independent panel; see the
  dedicated section below rather than treating the unused Essence profile as its specification.

### Minimap and quick information

- [x] Configurable square/round native minimap, position and size; accent borders for square mode.
- [x] Coordinates, native zone-name visibility, local/server clock, instance/keystone metadata and FPS/latency widgets.
- [x] Optional NemUI minimap launcher, with profile-aware positioning and cleanup.
- [x] Reversible collector for visible, unprotected LibDBIcon buttons.
- [ ] Extend collection to specifically supported non-LibDBIcon buttons if needed.
- [x] Preserve native calendar, tracking, mail, queue and other minimap controls.
- [x] Configurable wheel zoom and automatic zoom-out.
- [ ] Great Vault launcher.
- [x] Position the minimap within available viewport content bounds.
- [x] Connect the objective tracker and world-quest list to shared bounds.

### Artwork and viewport: SunnArt-style features

- [x] Independent top, bottom, left and right panels.
- [x] Per-panel size, opacity, local texture path, color and visibility settings.
- [x] Optional WorldFrame resizing implementation; live acceptance pending.
- [x] Anchor minimap and objectives consistently around reserved areas.
- [ ] Add chat layout controls around reserved areas.
- [x] Combat deferral, cutscene/Edit Mode/UI-hide suspension, and scale/resolution refresh.
- [x] Restore captured viewport/minimap state on disable or deferred error cleanup.
- [ ] Validate vehicles, full-screen panels and all live restoration cases in the client.
- [x] User-selected local texture paths with plain-fill fallback.
- [ ] Curated artwork presets after assets are selected.

The saved SunnArt profile refers to a missing SunnArtPackDjidiouf theme. Existing
settings can inform dimensions, but the missing artwork cannot be imported from
that setting alone. Plain colors and local texture paths are available; artwork
preset packs remain future work.

### World-quest browser: WorldQuestsList-style features

- [x] Browse available world quests across relevant zones and continents.
- [x] Filter by reward category, elite/non-elite, faction, zone and tracking state; search text.
- [x] Sort by reward type/ID and amount, time remaining, zone or title.
- [x] Show reward summaries, quest tooltips and expiration information.
- [x] Select, track and super-track through one shared native objective-tracking state.
- [x] Map navigation and supported native waypoint integration.
- [x] Handle delayed quest/reward data, quest expiration and unavailable zones.
- [x] Preserve useful filter choices per profile.
- [ ] Add finer profession/PvP/pet-battle type filters and reward-choice detail.
- [ ] Consider explicitly selected expansion/world roots beyond the current world hierarchy.

### Fishing: BetterFishing-style features

- [x] User-triggered secure cast key and native Interact binding during a fishing channel.
- [x] Optional double-click on the NemUI cast button, gap controls and combat safeguards.
- [x] Fishing-specific sound enhancement and restoration of still-owned prior settings.
- [x] Explicit session controls and feedback for unknown Fishing, missing APIs or competing ownership.
- [x] Restore temporary changes when fishing ends or the module is disabled.
- [ ] Consider a secure whole-world double-click gesture after live input validation.

Fishing remains an interaction tool: no unattended casting, looting or repeated
input generation. Test supported interactions on the installed client before
promising identical behavior to the original addon.

### Messenger: WhisperMessenger-style features

- [x] Conversation window, paged contacts, literal contact/history search and unread badges.
- [x] Incoming/outgoing player and Battle.net events with current identity resolution.
- [x] Per-contact drafts, timestamps, opt-in saved history/drafts and bounded retention.
- [x] Reviewed per-conversation/current-character clearing and a persistent-history off switch.
- [x] Count-only notifications and an optional existing game whisper sound.
- [x] Optional incoming auto-open, header/layout controls and combat visibility.
- [x] Native standard-link opening and native composer integration without sending a draft.
- [x] Preserve native whisper handling during restrictions; skip inaccessible data without replay.
- [x] Mock normal resumption and duplicate-line prevention; native handling remains active.
- [ ] Verify player/Battle.net send/receive, restriction transitions and links in the client.
- [ ] Later optional pins, nicknames, notes, mutes and message-request filtering.
- [ ] Later typing indicators, receipts and reactions only after explicitly
  designing and checking interoperability with other addon clients.

Do not send messages as part of automated development checks. Use deliberate
in-game checks for transport behavior. Ordinary Lua error logs must exclude
message contents.

### Archived scope: announcements

RSA replacement and spell announcements are outside the active release plan.
Their core, runtime, settings, commands and development fixtures were removed in
`7b0bc88`. The previous implementation, guide, 141-check baseline and live checklist
remain available at commit `3915bff`. No announcement-specific acceptance or
outcome adapters are required for the revised release.

### Convenience tools: selected additions from the settings audit

- [x] Bounded junk sales with ID exclusions, protected categories and observed sale receipts.
- [x] Auto-repair with guild-funds preference, explicit personal fallback and verified receipt.
- [x] Faster native-auto-loot, preserving confirmation/failed-item handling.
- [x] Configurable quest acceptance, turn-in and allow-listed gossip with an override key.
- [x] Explicitly leave all selectable quest reward choices manual with feedback.
- [x] Optional resurrection/summon acceptance, group/context/timer checks and override.
- [x] Talking-head hiding, with inert hooks while the module is disabled.
- [x] Reversible native auto-loot, loot-at-mouse and AFK settings.
- [x] Native crafting-order reagent column colors and available quantity/source tooltip detail.

### Deferred tools reopened for phase 0.11

- [ ] Sensei-style class-resource bars with per-class/spec behavior.
- [ ] CooldownManagerCentered-style layout and styling of the native manager.
- [ ] Selected talent-window conveniences and additional talent loadouts.
- [ ] Preserve loadout exports, names, icons and specialization associations.
- [ ] Small world-content/Delves summary widgets if the tracker/browser leave
  useful gaps after the core modules are finished.

### Character stats and equipment: implemented with live acceptance pending

- [x] Optional character panel with equipped items and available item-level data.
- [x] Primary/secondary stats with rating and percentage shown distinctly.
- [x] Useful defense/general stats with role/spec-aware display preferences.
- [x] Per-slot durability, native tooltips, reported gem names/enchant IDs and explicit unknown states.
- [x] Reviewed manual native equipment-set actions and raw item comparisons without upgrade rankings.
- [ ] Diminishing-return explanations only after current rules and displayed values are verified.
- [x] Shared layout/theme/profile controls and default native character entry-point routing with original-view access.
- [ ] Validate current stats, forms, gear changes, tooltip/input behavior and equipment sets on all three characters.

Stat optimization, simulated upgrade rankings and a photo/transmog studio remain
separate specialist tasks; a displayed stat difference is not a DPS prediction.

### Carried bags implemented; bank and alt inventory planned

- [x] One optional bags window with native item actions, literal search and observed free-space counts.
- [x] Quality/type-category/bag filters, favorites and configurable display categories.
- [x] Available item-level, quality, binding, equipment-set, reagent and exact transmog-source indicators.
- [x] Reviewed manual native sorting; logical categories remain independent of physical slot movement.
- [x] Fresh identity/lock/cursor guards, delayed split invalidation, native confirmation delegation and shared Vendor exclusions/favorite protection.
- [ ] Character-bank and Warband views gated by actual API visibility/access.
- [ ] Own dated character/location snapshots for offline searches and item counts.
- [ ] Shared Warband counts recorded once, with explicit stale/unseen states.
- [ ] Snapshot storage separate from profile exports, bounded retention and reviewed clearing.
- [x] Single-owner checks, default native routing and conditional restoration on disable/error.
- [ ] Complete live item/confirmation/input/taint acceptance on all three characters.

Auction, guide, encounter-database, appearance-studio and route-planning systems
remain outside the first release. Keep specialist addons available until each
chosen replacement has passed live acceptance.

## Delivery phases

Versions below are milestones, not calendar promises. Mark a phase complete only
after its stated behavior is implemented and the relevant game checks have passed.

| Phase | Work | Exit condition |
|---|---|---|
| 0.1: Starter | Current manifest, bootstrap and slash commands. | Addon appears in the list and loads without errors on all three characters. |
| 0.2: Foundation and feasibility | Module lifecycle, settings, profiles, shared layout; early announcement and viewport proofs of concept. | Profile separation and cleanup work; compatibility limits are recorded before dependent work expands. |
| 0.3: Layout | Viewport panels, minimap/widgets/zoom, drawer and dedicated settings implemented; 41 checks pass. | Live move/resize/disable/restore acceptance across combat, UI scaling and loading screens remains pending. |
| 0.4: Objectives and world quests | Shared quest model, quest tracker, world-quest browser, map actions and settings implemented; 66 checks pass overall. | Live selection/tracking stays consistent as zones, quest state and rewards change; native content/restoration is verified. |
| 0.5: Fishing and conveniences | Fishing, vendor/quest/loot, acceptance, interface and reagent tools plus settings implemented; 90 checks pass overall. | Live secure input, transactions, exclusions, modifier behavior and restoration are verified before existing addons are retired. |
| 0.6: Messenger | Conversation window, player/Battle.net transport, privacy/retention, drafts, notifications and settings implemented; 120 checks pass overall with mocked sends only. | Deliberate live send/receive, privacy/reload, links and restriction transitions pass; native handling remains intact. |
| 0.7: Announcements (archived) | Original cast-observation implementation and 141-check baseline retained in Git history. | No longer a release requirement; no further RSA parity work planned. |
| 0.8: Character and stats | Separate player panel, guarded stats/gear, comparisons, manual sets and scoped settings implemented; 141 checks pass overall with mocked actions. | Values match native data on the three characters; unavailable data stays explicit and native controls remain usable. |
| 0.9: Bags | Carried-bags window, scoped rules/indicators, guarded native actions/splits, reviewed sorting and reversible routing implemented; 163 checks pass overall with mocked operations. | No item loss or stale slot actions; native cursor, locks, confirmations, combat and disable behavior pass live checks. |
| 0.9.1: Suite integration | Default bag/character controls and supported objective replacement, native fallback and one-time profile migration; 173 checks pass overall. | Native keys/buttons, fallback, ownership, combat and taint checks pass on all three characters. |
| 0.10: Bank and alt inventory | Character/Warband views and bounded dated snapshots/search. | Access gates work; offline data is labeled, locations are not double-counted and snapshots stay outside profile exports. |
| 0.11: Deferred gameplay tools | Resource bars, native cooldown layout, selected talent conveniences, Vault and tracker gaps. | Each capability has a scoped implementation and independent current-client/live acceptance. |
| 0.12: Presentation | Notifications, optional tooltips/loot styling, polish, searchable settings and migration tooling. | A consistent visual system and repeatable imports work without overwriting original settings. |
| 0.13: Character validation | Neiwa, Elunarÿa and Maranzya comparisons, compatibility checks and cleanup. | Required workflows match the revised scope and no unresolved blocking errors remain. |
| 1.0: First complete release | Package, instructions, notices and final acceptance. | Only features verified in game are described as supported; retired addon features have working replacements. |
| Later | Stat optimization, advanced bag rules and other separately requested extensions. | Each extension has its own scope and acceptance checks. |

## Planned structure as modules are added

Core, Options, Modules, Tests and Docs now contain implementation or documentation.
Add further directories when needed; list runtime files explicitly in NemUI.toc
in dependency order.

```text
NemUI/
  NemUI.toc
  NemUI.lua
  ROADMAP.md
  README.md
  Core/          # Modules, profiles, events, migrations and shared media
  Options/       # Unified settings and layout controls
  Tests/         # Development checks; not loaded by WoW
  Docs/          # Architecture and in-game acceptance checks
  Modules/       # Objectives, Minimap, Viewport, WorldQuests, Fishing,
                 # Messenger, Character, Bags, Inventory, Notifications and Convenience
  Locales/       # User-facing labels
  Media/         # Original or appropriately licensed visual assets
```

## Migration and game-validation checklist

- [ ] Back up relevant source settings before migration work.
- [ ] Build explicit import mappings; preserve character and spec differences.
- [ ] Never infer active use solely from an old saved profile or checked child
  component whose parent addon is disabled.
- [ ] Validate a feature on one character before expanding to all three.
- [x] Check login, simulated reload persistence, combat transitions and spec changes in the Lua harness.
- [ ] Repeat those checks in the actual game on all three characters.
- [ ] Test druid form changes, vehicles and relevant special UI states.
- [ ] Test world maps, travel, dungeons, raids and chat-restricted contexts.
- [ ] Test resolution/UI-scale changes and viewport restoration.
- [ ] Disable each module independently and check that its hooks, frames and
  temporary changes stop affecting the game.
- [ ] Compare memory/CPU behavior in game before making performance claims.
- [ ] Retain existing BugGrabber/BugSack diagnostics while developing the suite.
- [ ] Change existing addon enabled states only as part of an agreed transition.

## Implementation references

- [ADDON_LOADED and saved-variable availability](https://warcraft.wiki.gg/wiki/ADDON_LOADED)
- [Slash command registration](https://warcraft.wiki.gg/wiki/SlashCmdList)
- [Chat API](https://warcraft.wiki.gg/wiki/API_C_ChatInfo.SendChatMessage)
- [Secret values and restriction conditions](https://warcraft.wiki.gg/wiki/Secret_Values)
