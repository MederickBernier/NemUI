# Phase 0.2 validation

## Automated results

21 Lua 5.1 checks passed on 24 December 2026. All runtime files were loaded from
the manifest by the harness. Profile input fuzz checks use 200 deterministic
malformed strings. Git whitespace checks passed.

Covered: initialization and schema migration, retained invalid/newer data,
profile inheritance/isolation/persistence, finite and bounded profile sharing,
module dependency order, partial failure cleanup, error quarantine, stale timers,
combat transitions and combat startup, settings actions, launcher toggling,
transfer/reset dialogs, absent specialization and fitting a low-resolution UI.

These are behavioral checks using a WoW API mock. No in-game validation has been
performed by the development harness.

## Live acceptance: repeat on Neiwa, Elunarÿa and Maranzya

- [ ] Restart the client if new files were added while it was running. Confirm
  NemUI is available and enabled in the AddOns list.
- [ ] Log in and run `/nemui status`. Verify readiness, the character/spec label,
  current profile and one active launcher module without new Lua errors.
- [ ] Open `/nemui`, navigate all three pages, move the window and close with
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

## Remaining phase 0.2 feasibility work

- [ ] Verify viewport resizing/restoration in this client before implementing the
  SunnArt-style module.
- [ ] Verify which RSA-style spell events, substitutions and chat channels are
  actually supported in relevant content before implementing announcements.

The current build deliberately does not exercise either behavior. They require
focused follow-up work and live validation, independent of the core checks above.
