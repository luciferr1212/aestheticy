# ADR: Parallel `lib/ui_v2` Build Strategy

- **Status:** Accepted
- **Date:** 2026-12-30

## Context

`docs/UI_V2_AUDIT.md` identified 81 widget test files coupled to `lib/ui/` views, 33 direct `ScaffoldMessenger.showSnackBar` callsites, widget-type coupling in `GlobalPlaybackKeysHandler`, and business logic embedded across stateful views. Rewriting `lib/ui/` in place risks destabilizing the working `v0.9.0` UI and losing regression coverage mid-redesign.

## Decision

1. **Parallel folder (`lib/ui_v2/`):** Build the new design system, shell, and screens under `lib/ui_v2/` alongside `lib/ui/`. Design tokens come from `docs/design/aestheticy-tokens.json`. No business logic lives in `lib/ui_v2/`; shared controllers, audio, storage, and services stay under `lib/features/`, `lib/audio/`, and `lib/library/`. Guard tests (`ui_layer_boundaries_test.dart`, `no_direct_queue_mutation_in_ui_test.dart`, `no_hardcoded_strings_test.dart`, `rtl_guard_test.dart`) scan both `lib/ui/` and `lib/ui_v2/`.
2. **Single entry-point switch:** Keep `AestheticyApp` pointing at `lib/ui/` until all `ui_v2` screens and shell flows are ready. Flip the app over in one explicit switch commit/task (`AppShell`/`MiniPlayerView`/`buildAppTheme` -> `V2Shell`/`MiniPlayerV2Screen`/`buildV2Theme` and `AppNotifierScope` backend swap).
3. **Named-list cleanup:** Delete legacy `lib/ui/` view files only after the switch, strictly following the explicit named list in `docs/UI_V2_AUDIT.md` section S7.2 while retaining shared non-view infrastructure (l10n, settings store/shortcuts, controllers, `AppNavigator`, `VolumeHud`, `GlassScope`/`GlassBlurBudget`, `IntroOverlay`, `init_error_apps.dart`).
4. **Test parity ledger:** Track all 81 old UI-coupled widget tests in `docs/UI_V2_TEST_PARITY.md`. An old test may be removed only when its row names a replacement `ui_v2` test and has status `DONE`.

## Consequences

- Existing `lib/ui/` remains untouched and releasable throughout the redesign.
- Shared abstractions added in P0a (`AppNotifier`, `ShortcutSensitiveControl`) let `ui_v2` plug into error presentation and global keyboard guards without importing old `lib/ui/` widgets.
- Cleanup is auditable and reversible with no silent loss of test coverage.
