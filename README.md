# NemUI

Your interface. Your way.

NemUI is a modular Retail WoW interface suite named for Neiwa, Elunarÿa and
Maranzya. Version **0.3.0-dev** provides the core, profiles, settings, viewport
panels, minimap layout and an optional addon-button drawer.

## Open settings

Restart WoW if the addon or its new files were added while the client was open.
Check NemUI in the AddOns list and enter `/nemui`. You can also use the minimap
button or **Options > AddOns > NemUI > Open NemUI**.

| Command | Behavior |
|---|---|
| `/nemui` or `/nemui settings` | Open/close the settings window. |
| `/nemui status` | Print readiness, current profile/scope and module/error counts. |
| `/nemui version` | Print the development version. |
| `/nemui help` | List commands. |

The minimap button opens settings on left-click, reports status on right-click,
and can be dragged around the minimap. Disable it on the Modules page if desired;
the slash command and native settings entry remain available.

## Settings

- **Overview:** active profile and module summary, accent colors and window scale.
- **Modules:** enable/disable implemented modules and reset their current scope.
- **Profiles:** switch named profiles, choose scope, create/copy, import/export
  and reset. Changes save immediately.
- **Viewport:** configure four edge panels, textures/colors and optional game-view resizing.
- **Minimap:** configure map layout, information widgets, zoom and button collection.

The window is draggable by its header and closes with Escape. It scales down to
fit the screen when necessary. Its position is session-only in this build.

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
world-view resizing, minimap layout/widgets/zoom and the button drawer.

Not yet implemented: objective tracker, world-quest browser, fishing controls,
messenger, spell announcements and larger convenience
modules. Existing addon settings and enabled states have not been changed.

**41 Lua 5.1 checks pass.** They cover data and mocked API behavior, not actual
rendering, protected actions, taint or live client restrictions. Follow the
[in-game checklist](Docs/VALIDATION.md) before treating the build as validated.

## Development and history

See [ROADMAP.md](ROADMAP.md) for scope and [DEVELOPMENT.md](Docs/DEVELOPMENT.md)
for module/profile APIs and how to run checks. The addon has no external runtime
library dependency; Python/lupa is used only for development checks.

Commit meaningful changes as separate local milestones after relevant checks.
Preserve existing commits and unrelated work. Push only when explicitly requested.
