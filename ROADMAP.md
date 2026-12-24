# NemUI roadmap

Your interface. Your way.

NemUI brings the selected features of HorizonSuite, SunnArt, WorldQuestsList,
BetterFishing, WhisperMessenger and RSA into one coordinated addon. It is named
for **N**eiwa, **E**lunarÿa and **M**aranzya.

## Current build: 0.2.0-dev

- [x] Create the NemUI addon folder and Retail manifest.
- [x] Add a Lua entry point and private addon namespace for future modules.
- [x] Initialize the account-wide NemUIDB after NemUI's ADDON_LOADED event.
- [x] Add /nemui, /nemui status, /nemui version and /nemui help.
- [x] Record the intended feature scope and build order here.
- [x] Add the module lifecycle and account/character/specialization profiles.
- [x] Add the settings window, appearance controls and optional minimap launcher.
- [x] Add profile copying, data-only export/import and scoped resets.
- [x] Execute 21 Lua 5.1 behavioral checks, including reload persistence and combat transitions.
- [ ] Verify the current build loads and renders correctly in the actual game on all three characters.

The core, settings window, profile system and minimap launcher are implemented.
The original addons' profiles have not been imported. Tracker, viewport, world
quests, fishing, messenger and announcement replacements are not active yet.
The manifest targets the local client's saved interface version, 120107.

Phase 0.2's requested core systems are implemented and covered by automated checks.
In-game acceptance and the early RSA/viewport feasibility work remain pending.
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
| Tests/ | Lua 5.1 behavioral checks with an explicit WoW API mock. |
| ROADMAP.md | Feature inventory, implementation phases and acceptance criteria. |

For the first in-game check, restart WoW if it was already open when the folder
was created, check NemUI in the AddOns list, log in and type `/nemui`. The expected
response opens the settings window. `/nemui status` reports version 0.2.0-dev,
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
- [x] Unified settings window with Overview, Modules and Profiles pages.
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

- [ ] Configurable objective tracker for quests, world quests, dailies and weeklies.
- [ ] Zone/distance relevance, grouping, sorting, collapsing and completed-item rules.
- [ ] Achievement, recipe/reagent, appearance and housing objective tracking where
  the current APIs provide the required information.
- [ ] Delve, scenario, dungeon and Mythic+ objectives and available timers.
- [ ] Relevant Prey and zone-event objectives where supported.
- [ ] Click behavior shared with the world-quest browser and game map.
- [ ] Combat, instance and mouseover visibility settings.
- [ ] Queueable zone, achievement, level-up and quest notifications, with per-type
  switches and suppression during selected activities.
- [ ] Optional styled loot, currency and reputation notifications.
- [ ] Optional self-highlight and achievement-tracker enhancements.
- [ ] Tooltips with class styling, item level, inspect-cache details, mount
  identification and collection status where supported.
- [ ] Later optional character/gear/stat presentation, reflecting Horizon's
  currently unused Essence-style feature area rather than making it mandatory.

### Minimap and quick information

- [ ] One configurable square or round minimap with position, scale and borders.
- [ ] Coordinates, zone name, clock, instance difficulty and FPS/latency widgets.
- [x] Optional NemUI minimap launcher, with profile-aware positioning and cleanup.
- [ ] Addon-button collector covering the current MBB use case.
- [ ] Calendar, tracking, mail and queue indicators.
- [ ] Configurable wheel zoom and automatic zoom-out.
- [ ] Great Vault launcher.
- [ ] Integrate anchoring with viewport panels and the objective tracker.

### Artwork and viewport: SunnArt-style features

- [ ] Independent top, bottom, left and right panels.
- [ ] Per-panel size, opacity, texture, color and visibility settings.
- [ ] Optional real resizing of the rendered world viewport.
- [ ] Anchor chat, minimap and objectives consistently around reserved areas.
- [ ] Layout changes that respect combat, cutscenes, vehicles, full-screen panels,
  UI scale and resolution changes; restore the original viewport when disabled.
- [ ] Artwork presets and user-selected texture paths after assets are selected.

The saved SunnArt profile refers to a missing SunnArtPackDjidiouf theme. Existing
settings can inform dimensions, but the missing artwork cannot be imported from
that setting alone. Begin with plain color panels until artwork is chosen.

### World-quest browser: WorldQuestsList-style features

- [ ] Browse available world quests across relevant zones and continents.
- [ ] Filter by reward, quest type, faction/reputation and zone where available.
- [ ] Sort by reward, time remaining, zone and other supported fields.
- [ ] Show reward summaries, quest tooltips and expiration information.
- [ ] Select, track and super-track through one shared objective-tracking state.
- [ ] Map navigation and supported waypoint integration.
- [ ] Handle delayed quest/reward data, quest expiration and unavailable zones.
- [ ] Preserve useful filter choices per profile.

### Fishing: BetterFishing-style features

- [ ] User-triggered fishing keybind and bobber interaction where supported.
- [ ] Optional double-click controls with clear context and combat safeguards.
- [ ] Fishing-specific sound enhancement and restoration of the prior settings.
- [ ] Configurable fishing state and clear feedback for unavailable actions.
- [ ] Restore temporary changes when fishing ends or the module is disabled.

Fishing remains an interaction tool: no unattended casting, looting or repeated
input generation. Test supported interactions on the installed client before
promising identical behavior to the original addon.

### Messenger: WhisperMessenger-style features

- [ ] Conversation window with contacts, conversation search and unread badges.
- [ ] Incoming and outgoing player and Battle.net whispers where available.
- [ ] Saved history, drafts, timestamps and configurable retention.
- [ ] Clear-history controls and an option to disable persistent message history.
- [ ] Notifications and optional sound choices using available game/media assets.
- [ ] Configurable opening behavior and combat visibility.
- [ ] Clickable links and normal chat reply integration where permitted.
- [ ] Fall back to Blizzard chat when addon handling is restricted; verify that
  normal handling resumes afterward without lost or duplicate messages.
- [ ] Later optional pins, nicknames, notes, mutes and message-request filtering.
- [ ] Later typing indicators, receipts and reactions only after explicitly
  designing and checking interoperability with other addon clients.

Do not send messages as part of automated development checks. Use deliberate
in-game checks for transport behavior. Ordinary Lua error logs must exclude
message contents.

### Announcements: RSA-style features

- [ ] Early capability check for warrior, druid and priest spells and channels.
- [ ] Per-spell enable switches, message templates and available substitutions.
- [ ] Per-character/spec profiles and context preferences for solo, party and raid.
- [ ] Channel selection, local-only output and duplicate/rate suppression.
- [ ] Supported cast, utility and resurrection announcements.
- [ ] Support interrupt, dispel and outcome details only when the game exposes
  the necessary non-restricted information.
- [ ] Distinguish cast start, successful cast and verified effect on a target.
- [ ] Clearly identify unavailable announcements and avoid stale output after
  restrictions end.

Announcements are compatibility-dependent. Do not declare full RSA parity until
the selected spells, substitutions and channels have been checked in the current
client, including group content. A manual announcement control, if added, must
be presented as a manual action rather than a confirmed spell outcome.

### Convenience tools: selected additions from the settings audit

- [ ] Auto-sell junk with exclusions and a sale summary.
- [ ] Auto-repair with guild-funds preference, fallback and repair summary.
- [ ] Faster looting within supported game behavior.
- [ ] Configurable quest acceptance, turn-in and gossip with an override key.
- [ ] Handle reward choices explicitly instead of silently discarding a choice.
- [ ] Configurable resurrection/summon acceptance where supported and desired.
- [ ] Talking-head visibility controls, owned by one module.
- [ ] Selected supported interface/CVar controls.
- [ ] Crafting-order reagent column enhancement.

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
| 0.3: Layout | Viewport panels, minimap and information widgets. | Move/resize/disable/restore works across combat, UI scaling and loading screens. |
| 0.4: Objectives and world quests | One tracker, world-quest browser and map integration. | Selecting and tracking quests remains consistent as zones, quest state and reward data change. |
| 0.5: Fishing and conveniences | Fishing controls, vendor/quest tools, talking-head controls and quick tools. | Supported actions work, exclusions are honored and temporary changes restore correctly. |
| 0.6: Messenger | Conversations, player/Battle.net handling, history and notifications. | Deliberate message checks pass, privacy controls work and restricted-chat fallback avoids message loss/duplication. |
| 0.7: Announcements | Templates, contexts and supported class-specific announcements. | Selected spells/channels work in actual supported contexts; unavailable cases are clearly identified. |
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
