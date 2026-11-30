# Verification: FEAT-008

Created: 2026-11-30T15:59:00+08:00
Updated: 2026-11-30T16:06:00+08:00

All automated checks below ran on Len's Windows host in the `Warang-feat-008` worktree on branch `feat/in-app-camera` branched from `master` (`36b8612`).
Physical-device checks on Len's phone are tracked separately and remain pending until run on real hardware.

| Requirement / phase | Check or scenario | Environment and conditions | Actual result | When run | Evidence / limitations |
| --- | --- | --- | --- | --- | --- |
| Phase 0 (Branch and docs) | Create `feat/in-app-camera` from `master` (`36b8612`) in worktree `Warang-feat-008`; stage spec, research, plan, `SPEC_INDEX.md`, `HANDOFF.md` | Windows host, Git worktree preserving dirty `Warang/` checkout on `fix/place-search-nearest-first` | Passed under stated conditions | 2026-11-30T15:55:33+08:00 | Preserved `Warang/` uncommitted edits and untracked folders. |
| Phase 0 (Gate 1 - format) | `dart format --output=none --set-exit-if-changed lib test tool` | Windows host, untouched `master` (`36b8612`) Dart files | Exited 1: 10 pre-existing unformatted files out of 89 (`lib/data/db/database.dart`, `lib/data/places/place_book.dart`, `lib/data/repository.dart`, `lib/features/capture/capture_screen.dart`, `test/android_hardening_test.dart`, `test/core_rules_test.dart`, `test/map_tile_store_test.dart`, `test/migration_test.dart`, `test/phase4_regression_test.dart`, `test/place_book_test.dart`) | 2026-11-30T15:56:10+08:00 | Baseline debt on `master`; `lib/data/repository.dart` is in the FEAT-008 do-not-edit list, so pre-existing files are left untouched and all FEAT-008 files are formatted cleanly. |
| Phase 0 (Gate 2 - analyze) | `flutter analyze` | Windows host | Passed: `No issues found! (ran in 20.9s)` (exit 0) | 2026-11-30T15:56:34+08:00 | Zero lint or analyzer issues. |
| Phase 0 (Gate 3 - tests) | `flutter test --timeout 120s` | Windows host | Passed: `+347: All tests passed!` in 64s (exit 0, 0 failures) | 2026-11-30T15:58:12+08:00 | Baseline count is 347 passing tests with 0 failures; the three previously noted failures are already resolved on `master` `36b8612`. |
| Phase 0 (Gate 4 - debug APK) | `flutter build apk --debug` | Windows host, Gradle `assembleDebug` | Passed: `Built build\app\outputs\flutter-apk\app-debug.apk` in 56.4s (exit 0) | 2026-11-30T15:59:09+08:00 | Clean baseline debug build before adding `camera: ^0.12.2`. |
| Phase 1 (Dependency and manifest) | Add `camera: ^0.12.2` and `permission_handler: ^12.0.1` (`12.0.3`), add `CAMERA` permission, inspect merged debug manifest, strip plugin permissions with `tools:node="remove"` | Windows host, `camera 0.12.2` (`camera_android_camerax 0.7.6+2`), `permission_handler 12.0.3` (`permission_handler_android 13.0.1`; `13.0.2` requires `compileSdk 37` unsupported by AGP 9.0.1 / SDK 36) | Passed: initial merged manifest contained `RECORD_AUDIO`, `WRITE_EXTERNAL_STORAGE` (`maxSdkVersion="28"`), and `READ_EXTERNAL_STORAGE`; all three removed with `tools:node="remove"` and confirmed absent from merged manifest | 2026-11-30T16:24:56+08:00 | Final merged manifest permissions: `INTERNET`, `CAMERA`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`, `ACCESS_NETWORK_STATE`, plus `uses-feature android.hardware.camera.any`. |
| Phase 1 (Gate 1 - format) | `dart format --output=none --set-exit-if-changed lib/features/capture/camera_spike_screen.dart lib/app/app.dart lib/features/settings/settings_screen.dart` and full `lib test tool` | Windows host | Touched files: 0 changed (exit 0); full `lib test tool`: same 10 pre-existing unformatted files on `master` (exit 1) | 2026-11-30T16:03:40+08:00 | All Phase 1 Dart edits are cleanly formatted. |
| Phase 1 (Gate 2 - analyze) | `flutter analyze` | Windows host | Passed: `No issues found! (ran in 43.6s)` (exit 0) | 2026-11-30T16:04:25+08:00 | Zero warnings or errors. |
| Phase 1 (Gate 3 - tests) | `flutter test --timeout 120s` | Windows host | Passed: `+347: All tests passed!` in 56s (exit 0, 0 failures) | 2026-11-30T16:05:25+08:00 | Matches baseline count of 347 passing tests with 0 regressions. |
| Phase 1 (Gate 4 - debug APK) | `flutter build apk --debug` | Windows host, Gradle `assembleDebug` | Passed: `Built build\app\outputs\flutter-apk\app-debug.apk` (252,814,516 bytes) in 22.1s (exit 0) | 2026-11-30T16:06:01+08:00 | Ready for install on Len's phone; `adb devices -l` reported 0 attached Android devices on this host. |
| Phase 2 (Gates 1-4 - R-1, R-3, R-5, R-6, R-7, R-8, R-9, R-10) | `dart format` (touched files), `flutter analyze`, `flutter test --timeout 120s`, `flutter build apk --debug` | Windows host | Passed: 9 touched files 0 changed, `No issues found!`, `+356: All tests passed!` (+9 over baseline), debug APK built in 13.7s (exit 0) | 2026-11-30T16:35:30+08:00 | Implemented `CaptureCamera`, `CameraxCaptureCamera` (`kFlipFrontCameraStillsHorizontally = true` off-isolate flip, `permission_handler` camera-only checks, immediate `stop()` after `takePicture`), `CameraPermissionCard` (F3/F4 copy), `FakeCaptureCamera`, `CaptureScreen` viewfinder/review/lifecycle, and `test/in_app_camera_test.dart`. |

## Phase 1 device spike measurements (deferred to Len's final APK test)

Per plan revision 2 (approved 2026-11-30T16:20:23+08:00), no physical Android phone is attached to this host, so all Phase 1 on-device measurements are deferred to Len's single test of the final APK at the end of Phase 5.

| Measurement | Condition | Result | Notes |
| --- | --- | --- | --- |
| Route push to first preview frame (cold start) | First open after app launch | Deferred to Len's final APK test | Target: under ~700 ms |
| Route push to first preview frame (warm start) | Second open or return from review | Deferred to Len's final APK test | - |
| Shutter press to file ready | Back camera, `ResolutionPreset.veryHigh`, JPEG | Deferred to Len's final APK test | - |
| Photo pixel size and file size | Back and front cameras | Deferred to Len's final APK test | Confirm near 1920 long edge |
| Back camera orientation | Portrait and landscape | Deferred to Len's final APK test | Confirm upright in viewer and after `PhotoStore` |
| Front camera orientation and mirroring | Portrait and landscape, holding text up | Deferred to Len's final APK test | Front stills flipped horizontally behind `kFlipFrontCameraStillsHorizontally` so saved photo matches preview |
| Permission status distinction | First deny, second deny ("don't ask again"), settings-revoked | Deferred to Len's final APK test | Handled via `permission_handler ^12.0.1` (`12.0.3`, latest SDK-36 compatible) for camera permission only |
| Daylight and indoor comparison | In-app camera vs phone's own camera app | Deferred to Len's final APK test | Side-by-side comparison on Len's phone |
