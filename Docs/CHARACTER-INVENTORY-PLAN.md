# Character, inventory and deferred-feature review

## Decision and evidence

The user has dropped RSA replacement as a release goal and asked to revisit
character stats, bags/inventory and deferred features. This is a scope review;
phase 0.8 now implements the character/stats panel with automated coverage and
live acceptance pending. Phase 0.9 implements carried bags with mocked coverage;
bank/alt inventory and later tools remain planned. The announcement module,
settings and commands have been removed in `7b0bc88`; the previous full build
remains available at commit `3915bff`. Existing addons and WTF settings are unchanged.

Build 0.9.1 makes supported native controls use enabled NemUI replacements by
default: bag keys/buttons, the character key/micro-menu and covered objectives.
Future phases follow this suite behavior, preserve native access to unfinished
features, and offer an opt-out. Module enable choices remain unchanged; 173 mocked
checks pass overall, with live integration acceptance still pending.

The review uses installed addon descriptions, the three characters' AddOns.txt
files, and selected character/stat/talent/interface SavedVariables. An enabled
flag is a saved preference, not proof of runtime loading or frequent use. Missing
entries are unknown. File modification times are snapshot dates, not playtime.
Same-name characters on different realms must not be merged.

| Character snapshot | Relevant saved state |
|---|---|
| Neiwa, Zul'jin, 2026-12-24 | Reviewed character/stat, bag, talent/resource and cooldown addons are disabled in this snapshot. |
| Neiwa, Talebound, 2026-12-03 | ChonkyCharacterSheet, StatForge, TrueStatValues, Pawn, Narcissus, bag/inventory addons, resource/cooldown tools and talent tools are enabled. This is a different realm snapshot. |
| Elunarÿa, Zul'jin, 2026-12-03 | Bag/inventory addons, Narcissus, TalentTreeTweaks, TalentLoadoutsEx, HorizonSuite and SenseiClassResourceBar are enabled. StatForge, TrueStatValues, Pawn and GreatVault are disabled. |
| Maranzya, Zul'jin, 2026-12-05 | Bag/inventory addons, Narcissus, TalentTreeTweaks and HorizonSuite are enabled. StatForge, TrueStatValues, Pawn, GreatVault, TalentLoadoutsEx and SenseiClassResourceBar are disabled. |

Older Lightbringer/Stormrage copies exist. They are historical context rather
than the specification for the current characters. ChonkyCharacterSheet and
CooldownManagerCentered have no entry in the reviewed Zul'jin druid/priest files;
their installed presence/account data does not establish character use.

## Candidate feature groups

| Area | Local evidence | Useful NemUI scope |
|---|---|---|
| Character and gear | ChonkyCharacterSheet installed; saved preferences show base/secondary/defense sections, item levels and durability. | A clear character/gear panel with selectable stat groups and factual equipment details. |
| Stat explanations | TrueStatValues installed; Chonky preferences enable diminishing-return display. | Distinct ratings/percentages; verified explanations when supported by current rules. |
| Optimization | Pawn and StatForge installed; the reviewed recent druid/priest flags are disabled. | Keep simulations/upgrade scoring separate from the first character panel. |
| Appearance | Narcissus enabled for the recent druid/priest snapshots. | Keep the appearance/photo studio available; stats/bags do not replace its whole workflow. |
| Bags and stored items | Baganator/Syndicator installed and enabled in the reviewed druid/priest snapshots. | Original bags UI and own inventory data model, specified below. Their repositories are not implementation references. |
| Resources | SenseiClassResourceBar enabled for the recent druid snapshot; disabled for the priest. | Independent class/spec bars with druid form changes and optional mana. |
| Cooldown layout | CooldownManagerCentered installed, with saved profile mappings for all three characters. | Style/position the native manager; verify actual use and current API behavior before migration. |
| Talents | TalentTreeTweaks enabled on the recent druid/priest; TalentLoadoutsEx enabled only on the druid. | Selected native-window conveniences and preservation of named spec-associated exports. |
| Weekly/world content | GreatVault and EverythingDelves installed; Vault disabled on the recent Zul'jin snapshots. | Optional Vault access and small weekly/Delve summaries if wanted. |

## Phase 0.8: character stats and equipment

Implemented in 0.8.0-dev with mocked API/action coverage; see README.md and
VALIDATION.md for setup and live acceptance. The following defines its scope.

Build an optional panel within NemUI's module/profile/theme system. Begin with
the current player's factual values rather than an inspect database or optimizer.

- Equipped slots, available per-slot item levels and native average/equipped
  item-level values with unambiguous labels.
- Primary attributes, health and relevant secondary stats. Keep raw rating,
  resulting percentage and any derived estimate visibly distinct.
- Role/spec-aware selection of armor, block/dodge/parry where meaningful,
  avoidance, leech, speed and durability. Unsupported values show unavailable.
- Item links/tooltips, durability, socket/gem and enchant details where native
  item data supports them. Missing data must not become a false missing-enchant
  warning; do not flag slots that cannot accept the relevant enhancement.
- Native equipment-set access and manual equip controls, subject to current
  protection/combat rules. Item comparisons report available differences rather
  than promise an upgrade or simulated performance gain.
- Configurable groups, order, size and class tint; account/character/spec choices.
  The owned panel uses native character entry points by default when enabled;
  original Reputation, Currencies and equipment-management access remain available.

Diminishing-return math requires its own current-client rules check. Leave an
explanation unavailable until its inputs, thresholds and applicability have been
verified. Gear/gem/enchant/consumable optimization, stat-weight recommendations,
inspection caches and Narcissus-style studio features are later work.

Acceptance: match the native character panel on Neiwa, Elunarÿa and Maranzya;
exercise gear/spec/form changes, delayed item data, combat, disable and reload.
Never retain a stale stat as a current measurement after its source is unavailable.

## Phase 0.9: bags

Implemented in 0.9.0-dev with 22 bag checks and 163 checks overall. Native item
operations/routing are mocked; live acceptance remains pending. See README.md
and VALIDATION.md for activation, behavior and boundaries.

Build the UI and data model from Blizzard interfaces. A single installation can
have several small modules; bundling does not justify a monolithic inventory engine.

- Backpack/equipped bags/reagent bag in one optional window, with free-space
  counts and bag identity available when needed.
- Literal search, type/quality filters, favorites and configurable display
  categories such as gear, consumables, reagents, quest items and junk.
- Available item-level, quality, binding, equipment-set, reagent and collection
  indicators, each independently switchable and able to show unknown.
- Native tooltips, links, click/drag, split stacks, item use and equipment actions.
  Revalidate item identity/location before an action; respect locks/cursor state.
- Deliberate native sort controls. Display grouping does not physically relocate
  items. Advanced custom physical sorting needs a separate transaction design.
- Shared existing vendor exclusions/favorites where appropriate; no second junk
  seller or new automatic destruction path. Locking a display slot must not
  silently imply protection from every other addon or the native sorter.
- Native ownership/restore checks, bag key/open/close behavior and profile layout.

Acceptance: verify delayed data, rapid bag changes, locked slots, cursor movement,
splits, equipment sets, confirmations, specialty bags, combat and disable/error
restoration. Only one bag UI owns the normal bag workflow during live replacement
tests. Do not retire the existing bags addon before those tests pass.

## Phase 0.10: bank, Warband and alt inventory

- Character-bank and Warband views only when native visibility/access permits.
  Purchases, deposits and withdrawals require a deliberate action and current
  permission checks; a cached view cannot perform an item action.
- Own observed snapshots keyed by stable character/realm and storage location,
  with last-observed timestamps. Offline searches use these snapshots, not live
  queries of another character. Never-seen locations are unknown, not empty.
- Count character bags/bank and shared Warband storage separately. Store shared
  storage once, not once per character; do not double-count equipped items.
- Freshness labels for every cached source; failed reads preserve the old snapshot
  as stale rather than replacing it with an empty inventory.
- Bounded data storage separate from profile exports, optional retention and
  reviewed character/account clearing. Layout/rule exports contain preferences,
  not the account's item holdings.
- Optional item-tooltip totals and cross-character search. Guild banks, mail and
  auctions need separate source/access designs and are not assumed coverage.

Acceptance: test closed banks, inaccessible tabs, delayed metadata, realm/character
separation, partial scans, stale data, shared totals, profile export and clearing.
Snapshots are a view of previously observed holdings, not proof of current stock.

## Reopened deferred areas

These items were already in ROADMAP.md; ordering them does not mark them done.

| Order | Area | Concrete next scope |
|---|---|---|
| 1 | Class resources | Warrior rage, druid forms/resources/combo points and priest mana/Insanity; native supported data and display paths. |
| 2 | Native cooldown manager | Layout, spacing, sizing and styling, with current-client protection/secret-value review. No inferred unavailable cooldown state. |
| 3 | Talent conveniences | Search/readability/export access and preserved named/spec-associated loadouts; native permitted activation. |
| 4 | Vault and small weekly summaries | Optional native Vault access, available weekly progress and concise Delve/world summaries. |
| 5 | Tracker gaps | Achievement and recipe/reagent objectives, then supported scenario/Delve/dungeon/Mythic+ and Prey/zone objectives. |
| 6 | Notifications and tooltips | Per-type notifications/suppression, loot/currency/reputation presentation, supported inspect/collection/mount details. |
| 7 | Layout/settings polish | Chat around viewport panels, searchable settings, shared media, move/lock preview, diagnostics/localization and ownership guidance. |
| 8 | Existing-module follow-ups | Finer world-quest filters/reward detail, selected world roots, messenger pins/notes/mutes and optional message requests. |
| 9 | Optional compatibility work | Specifically supported non-LibDBIcon buttons, artwork after assets exist, and whole-world fishing double-click only after secure live input validation. |

Messenger interoperability features (typing, receipts, reactions), appearance
studio, advanced optimization, auctions, guides, encounter databases and route
planning remain separately scoped specialist work. Existing live acceptance for
viewport, quests, fishing, conveniences and messaging is still required.

## API feasibility references

Current generated container documentation exposes item reads and native bag/bank
sort entry points. This supports an initial bag-view proof of concept; it does
not by itself validate every interactive frame or combat action.
[Container APIs](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua)

Bank documentation distinguishes viewing from using bank types and exposes
item-eligibility checks. Design cached browsing and live transactions separately.
[Bank APIs](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/BankDocumentation.lua)

Item and paper-doll documentation supply metadata/equipment building blocks;
verify individual stat and enhancement sources against the installed build when
implementing the panel. The moving live branch is a reference, not a guarantee
that every entry exists in the locally installed client.
[Item APIs](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua),
[Paper-doll APIs](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/PaperDollInfoDocumentation.lua)
