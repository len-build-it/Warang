# Verification: FEAT-009

Created: 2026-12-05T16:36:00+08:00
Updated: 2026-12-05T17:08:00+08:00

All automated checks below ran on Len's Windows host in the `Warang-feat-009` worktree on branch `feat/warang-snap` branched from `master` (`a828c5b`).
Physical-device checks on Len's Android phone are tracked separately and remain pending until run on real hardware.

| Requirement / phase | Check or scenario | Environment and conditions | Actual result | When run | Evidence / limitations |
| --- | --- | --- | --- | --- | --- |
| Phase 0 (Branch and docs) | Create `feat/warang-snap` from `master` (`a828c5b`) in worktree `Warang-feat-009`; copy `RES-006`, write FEAT-009 spec r2 and plan r2, update `SPEC_INDEX.md` and `HANDOFF.md` | Windows host, Git worktree preserving dirty `Warang/` checkout on `fix/place-search-nearest-first` | Passed under stated conditions | 2026-12-05T16:33:00+08:00 | Preserved `Warang/` uncommitted edits and untracked folders. |
| Phase 0 (Gate 1 - format) | `dart format --output=none --set-exit-if-changed lib test tool` | Windows host, untouched `master` (`a828c5b`) Dart files | Exited 1: 9 pre-existing unformatted files out of 109 (`lib/data/db/database.dart`, `lib/data/places/place_book.dart`, `lib/data/repository.dart`, `test/android_hardening_test.dart`, `test/core_rules_test.dart`, `test/map_tile_store_test.dart`, `test/migration_test.dart`, `test/phase4_regression_test.dart`, `test/place_book_test.dart`) | 2026-12-05T16:32:30+08:00 | Pre-existing formatting debt on `master`; every file touched in FEAT-009 will be formatted cleanly. |
| Phase 0 (Gate 2 - analyze) | `flutter analyze` | Windows host | Passed: `No issues found! (ran in 94.7s)` (exit 0) | 2026-12-05T16:34:30+08:00 | Zero lint or analyzer issues. |
| Phase 0 (Gate 3 - tests) | `flutter test --timeout 120s` | Windows host | Passed: `+415: All tests passed!` in 60s (exit 0, 0 failures) | 2026-12-05T16:35:39+08:00 | Baseline count is 415 passing tests with 0 failures. |
| Phase 1 (Gates 1-5 - REQ-003 math, REQ-005, REQ-006) | `dart format` (12 touched files), `flutter analyze`, `flutter test --timeout 120s`, `flutter build apk --debug`, `check_claims.py` | Windows host | Passed: 12 touched files 0 changed (exit 0), `No issues found!` in 3.0s (exit 0), `+426: All tests passed!` in 52s (exit 0, +11 tests over 415 baseline), `Built build\app\outputs\flutter-apk\app-debug.apk` in 128.4s (exit 0), `check_claims.py` `0 problems` | 2026-12-05T16:44:52+08:00 | Added `lib/core/snap_crop.dart`, schema v3 -> v4 idempotent `crop_offset` migration on `Photos` (regenerated `database.g.dart` and `daos.g.dart`), `PhotoStore` 600x600 cropped square thumbnails keeping full 2000 px originals, `test/snap_crop_test.dart`, v3 -> v4 migration test, and pixel-level crop thumbnail tests. |
| Phase 2 (Gates 1-5 - REQ-001, REQ-002) | `dart format` (6 touched files), `flutter analyze`, `flutter test --timeout 120s`, `flutter build apk --debug`, `check_claims.py` | Windows host | Passed: 6 touched files 0 changed (exit 0), `No issues found!` in 31.7s (exit 0), `+428: All tests passed!` in 51s (exit 0, +2 tests over Phase 1), `Built build\app\outputs\flutter-apk\app-debug.apk` in 51.0s (exit 0), `check_claims.py` `0 problems` | 2026-12-05T16:50:45+08:00 | Switched `CameraxCaptureCamera` to `ResolutionPreset.max`, added subsampled decode (`trySubsampledDecodeToRgba`) in `PhotoStore` for >30 MP captures up to 200 MP hard guard with synthetic 48 MP (`8000x6000`) JPEG test downscaling to `2000x1500` + `600x600` thumbnail, replaced `_CoverPreview` with fit-to-short-side preview + centred 1:1 square window + dark masks + preview-relative focus mapping in `Viewfinder`. |
| Phase 3 (Gates 1-6 - REQ-003, REQ-004, REQ-007, Part A visual + APK) | `dart format` (8 touched files), `flutter analyze`, `flutter test --timeout 120s`, `UX_LABEL=feat-009-part-a`, `flutter build apk --debug`, `check_claims.py` | Windows host | Passed: 8 touched files 0 changed (exit 0), `No issues found!` in 5.5s (exit 0), `+431: All tests passed!` in 50s (exit 0, +3 tests over Phase 2, +16 over 415 baseline), visual screenshots 22/22 passed (exit 0), `Built build\app\outputs\flutter-apk\app-debug.apk` (218,391,933 bytes) in 58.0s (exit 0), `check_claims.py` `0 problems` | 2026-12-05T17:06:44+08:00 | Implemented 1:1 framed Warang snap review with vertical/horizontal drag-to-reframe (`CaptureScreen` + `PhotoStore.readOrientedSizeSync`) for both in-app and `image_picker` fallback photos, switched `MomentPolaroid` to 1:1 with `snapAlignment`, threaded `snapAlignment` through `MomentPhoto` and `WarangPhotoPin`. Visually inspected `30_camera_viewfinder_phone_light`, `30_camera_viewfinder_wide_dark`, `12_capture_light`, `12_capture_dark`, `04_moment_open_light`, and `09_trip_detail_light` under `docs/evidence/FEAT-001/feat-009-part-a/`. Confirmed zero edits in `lib/features/tour/`, `lib/features/maya/`, and `lib/app/shell/`. |

## Part A device stop checklist (pending - Len, after Phase 3)

Part A APK path: `C:\Users\User\Desktop\PersonalProjects\04-FUN-STUFF\WARANG\Warang-feat-009\build\app\outputs\flutter-apk\app-debug.apk` (218,391,933 bytes, built from Phase 3).

| # | Check | Target | Status | Result and notes |
| --- | --- | --- | --- | --- |
| 1 | Portrait and landscape framing (back camera) | Viewfinder 1:1 square matches saved square crop pixel-for-pixel | Pending | - |
| 2 | Portrait and landscape framing (front camera) | Front camera preview and saved square crop match orientation and mirroring | Pending | - |
| 3 | Real captured dimensions and shutter time (`ResolutionPreset.max`) | Record original pixel size, thumbnail size, file sizes, and shutter-to-review feel | Pending | - |
| 4 | Reframe drag feel on review | Smooth 1:1 drag along long axis, no zoom, no fight with scroll view, Retake resets to centre | Pending | - |
| 5 | Phone-camera fallback (`image_picker`) | Fallback shot gets same square frame, reframe drag, and 600 px thumbnail | Pending | - |
| 6 | Legacy pre-FEAT-009 moments | Existing moments open unchanged at centre crop (`0.0`) across map pins, moment card, trips, and search | Pending | - |

## Part B look stop checklist (pending - Len, after Phase 5)

| # | Check | Target | Status | Result and notes |
| --- | --- | --- | --- | --- |
| 1 | Export card goldens (`feed`, `story`, `photoOnly`, `sticker`) | All four warm off-white `#FBFAF5` cards match exact RES-006 geometry and copy | Pending | - |
| 2 | `ShareSnapSheet` goldens (light and dark) | Sheet chrome follows theme while preview card stays warm off-white `#FBFAF5` | Pending | - |
| 3 | Open real exports in Messenger, Instagram Stories (via share sheet), and Facebook feed | Crisp rendering, no clipped stamps/captions, transparent sticker overlays cleanly | Pending | - |
| 4 | Zero GPS / EXIF check on shared and saved files | Exported and gallery-saved files carry no GPS or EXIF metadata; original file never shared | Pending | - |

New names: `ShareSnapSheet`, `photoOnly`
External names: `ResolutionPreset`, `check_claims`, `_CoverPreview`
