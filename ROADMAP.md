# NemUI roadmap

Your interface. Your way.

NemUI brings the selected features of HorizonSuite, SunnArt, WorldQuestsList,
BetterFishing, WhisperMessenger and RSA into one coordinated addon. It is named
for **N**eiwa, **E**lunarÿa and **M**aranzya.

## Current build: 0.7.0-dev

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
- [x] Add warrior/druid/priest spell catalogue, custom learned IDs, templates and capability checks.
- [x] Add distinct player start/success/channel observations, target correlation and cancellation handling.
- [x] Add local/group routing, context opt-outs, duplicate/rate suppression and restriction discard behavior.
- [x] Add Announcements settings, local-only preview and /nemui announce / status controls.
- [x] Execute 141 Lua 5.1 behavioral checks; public/whisper sends remain mocked.
- [ ] Verify the current build loads and renders correctly in the actual game on all three characters.

The core, profiles, layout, quests, fishing, conveniences, messenger and cast announcements are implemented.
New modules start disabled. Original addon profiles have not been imported.
Verified interrupt/dispel/resurrection outcomes are not implemented. Broader
non-quest tracker categories remain with Blizzard or existing addons.
The manifest targets the local client's saved interface version, 120107.

Phases 0.2 through 0.7 have implementation and automated coverage. In-game layout,
quest, fishing, convenience, messaging and announcement acceptance remain pending,
including secure input, actual WorldFrame resizing and real spell/channel behavior.
The current announcement capability boundary is documented; full RSA parity is not claimed.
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
| Modules/Tracker.lua | Quest objectives and optional native tracker suppression. |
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
| Core/Announcements.lua | Catalogue, safe templates and class/spellbook capability checks. |
| Modules/Announcements.lua | Player cast observations, target correlation, routing and rate policy. |
| Options/Announcements.lua | Scoped spell editor, local preview and capability/status controls. |
| Tests/ | Lua 5.1 behavioral checks with an explicit WoW API mock. |
| ROADMAP.md | Feature inventory, implementation phases and acceptance criteria. |

For the first in-game check, restart WoW if it was already open when the folder
was created, check NemUI in the AddOns list, log in and type `/nemui`. The expected
response opens the settings window. `/nemui status` reports version 0.7.0-dev,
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
- [x] Settings window with Overview, Modules, Profiles, Viewport, Minimap, Quests, Tools, Messenger and Announcements pages.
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
- [ ] Later optional character/gear/stat presentation, reflecting Horizon's
  currently unused Essence-style feature area rather than making it mandatory.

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

### Announcements: RSA-style features

- [x] Class/spellbook and channel capability checks for warrior, druid and priest.
- [x] Per-spell opt-ins, templates, substitutions, custom learned IDs and local-only preview.
- [x] Account/character/spec rules and solo/party/raid/instance/PvP context gates.
- [x] Local, automatic group, home party/raid and instance-group destinations; duplicate/rate suppression.
- [x] Observable start/success/channel events for configured utility and resurrection casts.
- [ ] Support interrupt, dispel and outcome details only when the game exposes
  the necessary non-restricted information.
- [x] Distinguish cast start, cast success and channel start; explicitly mark verified effects unavailable.
- [x] Report unavailable data/capabilities; discard restricted events and stale targets without replay.
- [ ] Complete live acceptance for selected warrior/druid/priest spells, targets and channels.

Announcements are compatibility-dependent. Do not declare full RSA parity until
the selected spells, substitutions and channels have been checked in the current
client, including group content. A manual announcement control, if added, must
be presented as a manual action rather than a confirmed spell outcome.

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

### Later extensions

- [ ] Sensei-style class-resource bars with per-class/spec behavior.
- [ ] CooldownManagerCentered-style layout and styling of the native manager.
- [ ] Selected talent-window conveniences and additional talent loadouts.
- [ ] Preserve loadout exports, names, icons and specialization associations.
- [ ] Small world-content/Delves summary widgets if the tracker/browser leave
  useful gaps after the core modules are finished.

Large bag, auction, guide, encounter-database, appearance-studio and route-planning
systems remain outside the first release. Keep those specialist addons available.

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
| 0.7: Announcements | Catalogue, templates/editor, cast events, guarded group routing and capability display implemented; 141 checks pass overall with mocked sends. | Selected spells/targets/channels pass live checks; unsupported effects and restriction limits remain explicit. |
| 0.8: Presentation | Notifications, optional tooltips/loot styling, polish and migration tooling. | A consistent visual system and repeatable imports work without overwriting original settings. |
| 0.9: Character validation | Neiwa, Elunarÿa and Maranzya comparisons, compatibility checks and cleanup. | Required workflows match the agreed scope and no unresolved blocking errors remain. |
| 1.0: First complete release | Package, instructions, notices and final acceptance. | Only features verified in game are described as supported; retired addon features have working replacements. |
| Later | Resources, cooldown styling, talent conveniences and requested extensions. | Each extension has its own scope and acceptance checks. |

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
                 # Messenger, Announcements, Notifications and Convenience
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
