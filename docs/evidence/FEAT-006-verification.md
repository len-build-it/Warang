# Verification: FEAT-006 A living, more interactive maya

Created: 2026-11-29T21:43:00+08:00
Updated: 2026-11-29T21:43:00+08:00

Starting commit on `master`: `36b8612` (`refactor(core): AUDIT-001 phase 6 - clean extractions, deterministic tests, and tooling`).
Target branch: `feat/living-maya`.

| Requirement / phase | Check or scenario | Environment and conditions | Actual result | When run | Evidence / limitations |
| --- | --- | --- | --- | --- | --- |
| Phase 0 / Baseline | Full `flutter test --no-pub --timeout 120s` at `36b8612` | Windows, Flutter 3.44.7, Dart 3.12.2 | Passed under stated conditions: 347 passed, 0 failed (58s) | 2026-11-29T21:01:41+08:00 | Baseline from `36b8612` on `master`. |
| Phase 0 / Maya test | `flutter test --no-pub test/maya_test.dart` (including "never on the map...") | Windows, Flutter 3.44.7, Dart 3.12.2 | Passed under stated conditions: 19 passed, 0 failed (12s) | 2026-11-29T21:43:22+08:00 | The previously failing "never on the map, the moment card, or capture" test already passes on `master` at `36b8612`. |
| Phase 1 / Traced parts | `dart run tool/maya/trace.dart` (run twice), `flutter analyze --no-pub`, `flutter test --no-pub test/maya_test.dart`, `render_parts_sheet_test.dart` | Windows, Flutter 3.44.7, Dart 3.12.2 | Passed under stated conditions: deterministic output (identical SHA-256 across runs), `lib/features/maya/rig/maya_paths.g.dart` is 19.6 KB (22 parts, <100 KB budget), `No issues found!`, 19/19 `maya_test` passed | 2026-11-29T21:47:32+08:00 | Parts sheet rendered at `docs/evidence/FEAT-006/phase-1/gala_parts_sheet.png`. Pure Dart (no Kabi code copied, no new dependency). Art stop open for Len. |
| Phase 7 / Device | Profile-mode 60 fps run on Trips shelf and first run (REQ-009) | Physical Android phone | Not run | Pending (Len) | Owned by Len. |
