# NemUI

Your interface. Your way.

NemUI is a modular Retail WoW interface suite named for Neiwa, Elunarÿa and
Maranzya. Version **0.2.0-dev** provides the core, profiles, settings and an
optional minimap launcher. The larger feature modules are still on the roadmap.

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

The window is draggable by its header and closes with Escape. It scales down to
fit the screen when necessary. Its position is session-only in this build.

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

Implemented: module lifecycle, dependency handling, cleanup, profile inheritance,
migration from the starter schema, safe profile sharing, settings and launcher.

Not yet implemented: tracker/minimap replacement, viewport panels, world-quest
browser, fishing controls, messenger, spell announcements and larger convenience
modules. Existing addon settings and enabled states have not been changed.

**21 Lua 5.1 checks pass.** They cover data and mocked API behavior, not actual
rendering, protected actions, taint or live client restrictions. Follow the
[in-game checklist](Docs/VALIDATION.md) before treating the build as validated.

## Development and history

See [ROADMAP.md](ROADMAP.md) for scope and [DEVELOPMENT.md](Docs/DEVELOPMENT.md)
for module/profile APIs and how to run checks. The addon has no external runtime
library dependency; Python/lupa is used only for development checks.

Commit meaningful changes as separate local milestones after relevant checks.
Preserve existing commits and unrelated work. Push only when explicitly requested.
