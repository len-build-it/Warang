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
| Phase 5 / Device | Physical Android phone directions (Walk, Drive, airplane mode) and network host log | Physical Android phone | Not run | Pending (Len) | Owned by Len. |
