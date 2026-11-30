# Verification: FEAT-008

Created: 2026-11-30T15:59:00+08:00
Updated: 2026-11-30T15:59:00+08:00

All automated checks below ran on Len's Windows host in the `Warang-feat-008` worktree on branch `feat/in-app-camera` branched from `master` (`36b8612`).
Physical-device checks on Len's phone are tracked separately and remain pending until run on real hardware.

| Requirement / phase | Check or scenario | Environment and conditions | Actual result | When run | Evidence / limitations |
| --- | --- | --- | --- | --- | --- |
| Phase 0 (Branch and docs) | Create `feat/in-app-camera` from `master` (`36b8612`) in worktree `Warang-feat-008`; stage spec, research, plan, `SPEC_INDEX.md`, `HANDOFF.md` | Windows host, Git worktree preserving dirty `Warang/` checkout on `fix/place-search-nearest-first` | Passed under stated conditions | 2026-11-30T15:55:33+08:00 | Preserved `Warang/` uncommitted edits and untracked folders. |
| Phase 0 (Gate 1 - format) | `dart format --output=none --set-exit-if-changed lib test tool` | Windows host, untouched `master` (`36b8612`) Dart files | Exited 1: 10 pre-existing unformatted files out of 89 (`lib/data/db/database.dart`, `lib/data/places/place_book.dart`, `lib/data/repository.dart`, `lib/features/capture/capture_screen.dart`, `test/android_hardening_test.dart`, `test/core_rules_test.dart`, `test/map_tile_store_test.dart`, `test/migration_test.dart`, `test/phase4_regression_test.dart`, `test/place_book_test.dart`) | 2026-11-30T15:56:10+08:00 | Baseline debt on `master`; `lib/data/repository.dart` is in the FEAT-008 do-not-edit list, so pre-existing files are left untouched and all FEAT-008 files are formatted cleanly. |
| Phase 0 (Gate 2 - analyze) | `flutter analyze` | Windows host | Passed: `No issues found! (ran in 20.9s)` (exit 0) | 2026-11-30T15:56:34+08:00 | Zero lint or analyzer issues. |
| Phase 0 (Gate 3 - tests) | `flutter test --timeout 120s` | Windows host | Passed: `+347: All tests passed!` in 64s (exit 0, 0 failures) | 2026-11-30T15:58:12+08:00 | Baseline count is 347 passing tests with 0 failures; the three previously noted failures are already resolved on `master` `36b8612`. |
| Phase 0 (Gate 4 - debug APK) | `flutter build apk --debug` | Windows host, Gradle `assembleDebug` | Passed: `Built build\app\outputs\flutter-apk\app-debug.apk` in 56.4s (exit 0) | 2026-11-30T15:59:09+08:00 | Clean baseline debug build before adding `camera: ^0.12.2`. |

## Phase 1 device spike measurements (pending - Len's phone)

| Measurement | Condition | Result | Notes |
| --- | --- | --- | --- |
| Route push to first preview frame (cold start) | First open after app launch | Pending | Target: under ~700 ms |
| Route push to first preview frame (warm start) | Second open or return from review | Pending | - |
| Shutter press to file ready | Back camera, `ResolutionPreset.veryHigh`, JPEG | Pending | - |
| Photo pixel size and file size | Back and front cameras | Pending | Confirm near 1920 long edge |
| Back camera orientation | Portrait and landscape | Pending | Confirm upright in viewer and after `PhotoStore` |
| Front camera orientation and mirroring | Portrait and landscape, holding text up | Pending | Confirm whether raw output is unmirrored (C-2 flip check) |
| `CameraException` codes | First deny, second deny ("don't ask again"), settings-revoked | Pending | Confirms whether `permission_handler` is needed |
| Daylight and indoor comparison | In-app spike vs phone's own camera app | Pending | Side-by-side photos for Len |
