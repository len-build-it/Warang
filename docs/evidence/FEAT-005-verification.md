# Verification: FEAT-005 Directions to a place

Created: 2026-11-29T21:05:00+08:00
Updated: 2026-11-29T21:11:00+08:00

Starting commit on `master`: `36b8612` (`refactor(core): AUDIT-001 phase 6 - clean extractions, deterministic tests, and tooling`).
Target branch: `feat/directions-to-a-place`.

| Requirement / phase | Check or scenario | Environment and conditions | Actual result | When run | Evidence / limitations |
| --- | --- | --- | --- | --- | --- |
| Phase 0 / Baseline | `dart format --output=none --set-exit-if-changed lib test tool` | Windows, Dart 3.12.2 | Exit 1 on untouched baseline (10 pre-existing files on `master`, including `place_book.dart` which is out of scope for FEAT-005) | 2026-11-29T21:05:15+08:00 | All files touched by FEAT-005 will be checked with `dart format`. |
| Phase 0 / Baseline | `flutter analyze` | Windows, Flutter 3.44.7 | Passed under stated conditions: `No issues found!` | 2026-11-29T21:07:20+08:00 | Static analysis only. |
| Phase 0 / Baseline | `flutter test --no-pub --timeout 120s` | Windows, Flutter 3.44.7 | Passed under stated conditions: 347 passed, 0 failed (58s at `36b8612`) | 2026-11-29T21:01:41+08:00 | Baseline from `36b8612` on `master`. |
| Phase 0 / Baseline | `flutter build apk --debug` | Windows, Flutter 3.44.7 | Passed under stated conditions: `Built build\app\outputs\flutter-apk\app-debug.apk` (exit 0) | 2026-11-29T21:10:30+08:00 | Debug APK build only. |
| Phase 0 / Baseline | `check_claims.py` on FEAT-005 spec, plan, evidence, `SPEC_INDEX.md`, `HANDOFF.md` | Windows, Python | Passed under stated conditions: `0 problems` | 2026-11-29T21:05:12+08:00 | - |
| Phase 1 / D-1 probe | Kalibo Cathedral to Kalibo Airport (`routed-foot`) | Windows `curl.exe`, `User-Agent: Warang/1.0.0 (ph.warang.app)` | Passed: HTTP 200, `code=Ok`, `5008.2 m`, `4010.6 s`, 111 polyline6 points (`11.710897, 122.365207` to `11.679349, 122.376243`) | 2026-11-29T21:11:30+08:00 | Saved at `docs/evidence/FEAT-005/phase-1/kalibo_cathedral_to_airport_foot.json`. |
| Phase 1 / D-1 probe | Kalibo Cathedral to Kalibo Airport (`routed-car`) | Windows `curl.exe`, `User-Agent: Warang/1.0.0 (ph.warang.app)` | Passed: HTTP 200, `code=Ok`, `5081.4 m`, `449.3 s`, 112 polyline6 points | 2026-11-29T21:11:32+08:00 | Saved at `docs/evidence/FEAT-005/phase-1/kalibo_cathedral_to_airport_car.json`. |
| Phase 1 / D-1 probe | Intramuros to SM Mall of Asia (`routed-car`) | Windows `curl.exe`, `User-Agent: Warang/1.0.0 (ph.warang.app)` | Passed: HTTP 200, `code=Ok`, `8630.5 m`, `769.8 s`, 207 polyline6 points (`14.589481, 120.974815` to `14.53527, 120.980958`) | 2026-11-29T21:11:34+08:00 | Saved at `docs/evidence/FEAT-005/phase-1/intramuros_to_moa_car.json`. |
| Phase 1 / D-1 probe | Kalibo to White Beach, Boracay (`routed-car`) | Windows `curl.exe`, `User-Agent: Warang/1.0.0 (ph.warang.app)` | Passed: HTTP 400, `code=NoRoute`, `Impossible route between points` | 2026-11-29T21:11:36+08:00 | Saved at `docs/evidence/FEAT-005/phase-1/kalibo_to_boracay_car.json`. Confirms `NoRoute` arrives with HTTP 400. |
| Phase 2 / Core | `dart format`, `flutter analyze --no-pub`, `flutter test --no-pub --timeout 120s`, `flutter build apk --debug --no-pub` | Windows, Flutter 3.44.7, Dart 3.12.2 | Passed under stated conditions: format 0 changed, `No issues found!`, 357 passed / 0 failed (10 new unit tests in `test/directions_core_test.dart` against local `HttpServer`), debug APK built | 2026-11-29T21:17:24+08:00 | Zero real network calls in tests. |
| Phase 3 / State | `dart format`, `flutter analyze --no-pub`, `flutter test --no-pub --timeout 120s`, `flutter build apk --debug --no-pub` | Windows, Flutter 3.44.7, Dart 3.12.2 | Passed under stated conditions: format 0 changed, `No issues found!`, 364 passed / 0 failed (7 new tests in `test/directions_controller_test.dart` covering REQ-002, REQ-007, REQ-008, REQ-009, REQ-010, REQ-011), debug APK built | 2026-11-29T21:22:06+08:00 | Zero real network calls in tests. |
| Phase 4 / UI & Visual | `dart format`, `flutter analyze --no-pub`, `flutter test --no-pub --timeout 120s`, `flutter build apk --debug --no-pub` | Windows, Flutter 3.44.7, Dart 3.12.2 | Passed under stated conditions: format 0 changed, `No issues found!`, 369 passed / 0 failed (5 new widget tests in `test/directions_widget_test.dart` covering REQ-001, REQ-004, REQ-005, REQ-007, REQ-008, REQ-012), debug APK built | 2026-11-29T21:41:41+08:00 | Reused `WarangGlyphs.explore` on `_placeMarker` since the icon font has no `directions` glyph. |
| Phase 4 / Visual gate | `tool/ux_screenshots_test.dart` (`UX_LABEL=feat-005-phase-4`, `feat-005-phase-4-v2`, `feat-005-phase-4-v2-text-2x`) | Windows, 390x844 @ 2x DPR, light & dark, text scale 1.0 and 2.0 | Passed under stated conditions: road, fallback, and no-location screens rendered cleanly in both themes at 1.0x and 2.0x with zero clipped or overlapping text in `DirectionsCard` | 2026-11-29T21:36:41+08:00 | Planned stop open for Len's visual review before Phase 5. |
| Phase 5 / Device | Physical Android phone directions (Walk, Drive, airplane mode) and network host log | Physical Android phone | Not run | Pending (Len) | Owned by Len. |

External names: `NoRoute`
