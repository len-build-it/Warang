# Implementation Plan: FEAT-009 Warang snap and share-out

Created: 2026-12-05T16:25:00+08:00
Updated: 2026-12-05T16:33:00+08:00
Revision: 2
Status: Approved (revision 2)
Feature spec and revision: [docs/features/FEAT-009-warang-snap-and-share.md](../features/FEAT-009-warang-snap-and-share.md) revision 2
Research: [docs/research/RES-006-snap-format-and-growth.md](../research/RES-006-snap-format-and-growth.md) revision 1
Approved baseline and architecture revisions: FEAT-008 revision 2 (merged on `master` at `a828c5b` with viewfinder fix `63a07c6`), FEAT-003 revision 2, FEAT-004 revision 1, FEAT-006 revision 1
Len's chat approval: 2026-12-05T16:31:17+08:00 chat: "Approved: FEAT-009 spec r1 and plan r1. Start Phase 0." with revision 2 amendments (1. `CameraxCaptureCamera` to `ResolutionPreset.max` + Phase 2 `PhotoStore` subsampled decode for >30 MP captures with hard memory guard and synthetic >30 MP JPEG test; 2. export cards always warm off-white `#FBFAF5` in both themes, Story background photo-tinted, `ShareSnapSheet` chrome follows theme, export goldens rendered once in light and `ShareSnapSheet` in light and dark).
Target branch: `feat/warang-snap`, created from `master` (`a828c5b`) in sibling worktree `C:\Users\User\Desktop\PersonalProjects\04-FUN-STUFF\WARANG\Warang-feat-009`

## Scope

This plan implements REQ-001 through REQ-018 of [FEAT-009](../features/FEAT-009-warang-snap-and-share.md) in two ordered parts: Part A (Warang snap format, Phases 1 to 3) followed by a mandatory physical-device stop, and Part B (on-device share-out, Phases 4 to 5) followed by a mandatory look stop, ending with Independent verification.

Hard rules enforced in every phase:

- One database schema change only: version `3` to `4` adding `cropOffset` (`crop_offset`) on `Photos`; existing `thumbRelPath` is reused for the 600 px square thumbnail.
- One new dependency only: `share_plus` (justified in Phase 5 and recorded in `HANDOFF.md` before adding) so rendered temporary export files open cleanly in the Android share sheet without hand-rolling a `FileProvider` and share intent bridge.
  Explicit "Save image" uses a small native Android `MediaStore` channel in `MainActivity.kt` instead of adding a gallery-saver package.
- No network calls, no analytics, no microphone, no gallery import, and no gallery writes except explicit "Save image".
- Keep `image_picker` as the camera fallback and for the profile avatar; fallback photos receive the same 1:1 square frame and drag-to-reframe.
- Never edit `lib/features/tour/`, `lib/features/maya/`, or `lib/app/shell/`.
- Never touch `Warang/` or its uncommitted files; inside `Warang-feat-009/`, preserve untracked folders (`.agents/`, `.claude/`, `releases/`, `scripts/`) and stage files only by exact path (never `git add -A` or `git add .`).
- Never skip, disable, or loosen a test; compare every test result against the pre-existing failure list recorded in `Warang-master/HANDOFF.md` (baseline on `master` at `a828c5b` has 0 failing tests across 391+ tests unless a known list item appears; verify exact count in Phase 0).
- Never hand-edit `CHANGELOG.md` or generated files (`*.g.dart`, `lib/app/theme/warang_icons.dart`).
- Never use `"Polaroid"`, `"Instax"`, or `"passport"` in UI copy; use plain hyphens (never em dashes) and one full sentence per line in Markdown; never add an AI co-author line to commits.

New names: `cropOffset`, `crop_offset`, `snap_crop`, `snapAlignment`, `applyReframeDrag`, `computeSquareCropRect`, `squareThumbnailEdge`, `_hardMaxImagePixels`, `byOsmRef`, `nearestLocality`, `maxRadiusMetres`, `ShareSnapSheet`, `showShareSnapSheet`, `SnapExportFormat`, `SnapExportOptions`, `SnapExportInput`, `SnapExportResult`, `SnapExportCard`, `SnapExportRenderer`, `SnapLocalityResolver`, `SnapSharer`, `SharePlusSnapSharer`, `snapSharerProvider`, `FakeSnapSharer`, `SnapGallerySaver`, `MethodChannelSnapGallerySaver`, `snapGallerySaverProvider`, `FakeSnapGallerySaver`, `warang_share`, `photoOnly`, `save`
External names: `share_plus`, `SharePlus`, `ShareParams`, `FileProvider`, `MediaStore`, `ResolutionPreset`, `veryHigh`, `RepaintBoundary`, `MethodChannel`, `EXTERNAL_CONTENT_URI`, `fantasticon`, `build_runner`, `RECORD_AUDIO`, `WRITE_EXTERNAL_STORAGE`, `READ_EXTERNAL_STORAGE`, `check_claims`, `instantiateImageCodec`, `targetWidth`, `targetHeight`, `_CoverPreview`, `_maxImagePixels`

### Execution mode and mandatory stops

1. **Approval stop (complete 2026-12-05T16:31:17+08:00):** Len approved FEAT-009 with revision 2 updates.
2. **Part A continuous execution (Phases 0 to 3):** run Phases 0, 1, 2, and 3 continuously with all gates passing and one atomic commit per phase.
3. **Part A device stop (mandatory after Phase 3):** build `app-debug.apk`, record real host evidence, and stop for Len's real-phone verification (viewfinder square matches saved crop in portrait and landscape, front and back cameras, reframe drag feel, old moments open unchanged at centre crop, photo and thumbnail file sizes, and real captured dimensions plus shutter time under `ResolutionPreset.max`).
4. **Part B continuous execution (Phases 4 to 5):** after Len approves the Part A device stop, run Phases 4 and 5 continuously with all gates passing and one atomic commit per phase.
5. **Part B look stop (mandatory after Phase 5):** present goldens of all four warm off-white `#FBFAF5` exports (`feed`, `story`, `photoOnly`, `sticker`, rendered once in light) plus `ShareSnapSheet` in light and dark, and the Part B `app-debug.apk` for Len's real-phone test in Messenger, Instagram Stories (via share sheet), and Facebook feed with a GPS-free metadata check.
6. **Independent verification:** after Len signs off the Part B look stop, a separate fresh session executes the Independent verification phase.

### Gates that every phase must pass

Run from `C:\Users\User\Desktop\PersonalProjects\04-FUN-STUFF\WARANG\Warang-feat-009`, in order, before each checkpoint commit:

1. `dart format --output=none --set-exit-if-changed lib test tool` -> exit 0.
2. `flutter analyze` -> `No issues found!`.
3. `flutter test --timeout 120s` -> all tests pass (compare any failure against Phase 0 baseline and `Warang-master/HANDOFF.md`; never hide new failures; test count may only grow).
4. `flutter build apk --debug` -> exit 0 (from Phase 1 onward, plus merged manifest permission check in Phase 5).
5. Claim check: `python .agents/skills/implementation-plan/scripts/check_claims.py <each Markdown file this phase created or changed>` -> `0 problems`.
6. Visual / golden gate (Phase 3 for Part A screens in light and dark; Phase 4 for all four warm off-white export cards rendered once in light; Phase 5 for `ShareSnapSheet` in light and dark).

Record actual command output, timestamps (`+08:00`), file sizes, and limitations in `docs/evidence/FEAT-009-verification.md`, created in Phase 0.
Tests drive time deterministically with `tester.pump` and `clockProvider`, never real waits.

## Phase 0: Documents and baseline

Requirements: FEAT-009 baseline setup
State: Complete

### Tasks

- [x] Confirm `Warang-feat-009` is on `feat/warang-snap` at `a828c5b` with `docs/research/RES-006-snap-format-and-growth.md`, `docs/features/FEAT-009-warang-snap-and-share.md`, and `docs/plans/FEAT-009-implementation.md` in place.
- [x] Add `RES-006` and `FEAT-009` rows to `docs/SPEC_INDEX.md` and record Len's exact chat approval text in `HANDOFF.md`.
- [x] Create `docs/evidence/FEAT-009-verification.md` and record baseline `dart format`, `flutter analyze`, and `flutter test --timeout 120s` output on `feat/warang-snap`.

### Verification

- [x] `flutter analyze` prints `No issues found!`.
- [x] `flutter test --timeout 120s` baseline count and any pre-existing failures recorded verbatim in `docs/evidence/FEAT-009-verification.md`.
- [x] Claim check: `python .agents/skills/implementation-plan/scripts/check_claims.py docs/features/FEAT-009-warang-snap-and-share.md docs/plans/FEAT-009-implementation.md docs/evidence/FEAT-009-verification.md HANDOFF.md` prints `0 problems`.

### Review and checkpoint

- [x] Review scope, links, timestamps, plain hyphens, and one-sentence-per-line Markdown formatting.
- [x] Stage only `docs/research/RES-006-snap-format-and-growth.md`, `docs/features/FEAT-009-warang-snap-and-share.md`, `docs/plans/FEAT-009-implementation.md`, `docs/evidence/FEAT-009-verification.md`, `docs/SPEC_INDEX.md`, and `HANDOFF.md`.
- [x] Commit and verify hash from Git.

Checkpoint message: `docs(plan): FEAT-009 phase 0 - documents and baseline`

## Phase 1: Crop math, schema v4 migration, and 600 px square thumbnails

Requirements: FEAT-009/REQ-003 (math), FEAT-009/REQ-005, FEAT-009/REQ-006
State: Complete

### Tasks

- [x] Add `lib/core/snap_crop.dart` with pure, deterministic crop-offset helpers: `computeSquareCropRect`, `snapAlignment`, and `applyReframeDrag` (portrait, landscape, square, clamping to `[-1.0, 1.0]`).
- [x] Update `lib/data/db/tables.dart` (`Photos.cropOffset` real column defaulting to `0.0`), bump `WarangDatabase.schemaVersion` from `3` to `4` in `lib/data/db/database.dart`, add transactional `if (from < 4)` `m.addColumn(photos, photos.cropOffset)` migration, and update `PhotosDao._photoFromRow` in `lib/data/db/daos.dart`.
- [x] Run `dart run build_runner build --delete-conflicting-outputs` to regenerate `lib/data/db/database.g.dart` and `lib/data/db/daos.g.dart`.
- [x] Thread `cropOffset` through `Moment` (`lib/core/models.dart`), `StoredPhoto` and `PhotoStore` (`lib/data/files/photo_store.dart`), and `WarangRepository.captureMoment` / `addMoment` / `_momentFromRow` / `_remapMomentPlaces` (`lib/data/repository.dart`).
- [x] Update `PhotoStore` (`lib/data/files/photo_store.dart`) to keep full orientation-baked originals up to `maxLongEdge = 2000` (JPEG quality 85) and crop-and-resize thumbnails to `squareThumbnailEdge = 600` using `computeSquareCropRect` at `cropOffset`.
- [x] Add unit tests in `test/snap_crop_test.dart` covering crop rectangles, `snapAlignment`, and 1:1 drag deltas for portrait, landscape, square, and clamped edges.
- [x] Extend `test/migration_test.dart` with schema 3 -> 4 (plus v1 -> v4 and v2 -> v4) live SQLite migration tests confirming existing moments and photos open unchanged with `cropOffset == 0.0`.
- [x] Update and extend `test/photo_store_test.dart` to verify full 3:4/4:3 original preservation, 600x600 square thumbnail dimensions, and pixel-level crop accuracy at `cropOffset = -1.0`, `0.0`, and `+1.0`.

### Verification

- [x] Gates 1 to 5 pass (`dart format`, `flutter analyze`, `flutter test --timeout 120s`, `flutter build apk --debug`, `check_claims.py`).
- [x] `docs/evidence/FEAT-009-verification.md` records Phase 1 actual command outputs and test counts.

### Review and checkpoint

- [x] Verify zero unrequested dependencies and zero edits to forbidden directories.
- [x] Stage only Phase 1 files by name and verify `git diff --cached --stat`.
- [x] Commit and verify hash from Git.

Checkpoint message: `feat(snap): FEAT-009 phase 1 - crop math, schema v4, square thumbnails`

## Phase 2: Square 1:1 viewfinder window, 3:4 CameraX capture, and >30 MP subsampled decode

Requirements: FEAT-009/REQ-001, FEAT-009/REQ-002
State: Complete

### Tasks

- [x] Update `CameraxCaptureCamera` (`lib/app/camera/camerax_capture_camera.dart`) to use `ResolutionPreset.max` (native 4:3 sensor output instead of 16:9 `veryHigh`), keeping `enableAudio: false`, `ImageFormatGroup.jpeg`, and `kFlipFrontCameraStillsHorizontally`.
- [x] Update `PhotoStore` (`lib/data/files/photo_store.dart`) so captures above `_maxImagePixels` (30 MP) up to a hard memory guard (`_hardMaxImagePixels = 200 * 1000 * 1000`) downscale via subsampled decode (`ui.instantiateImageCodec` with `targetWidth` or `targetHeight` capped to `maxLongEdge = 2000`) instead of throwing `Image dimensions are too large`, while still rejecting headers above the hard memory guard before full decode.
- [x] Update `test/photo_store_test.dart` to test the hard memory guard (>200 MP rejected from header before decode) and add a test with a synthetic >30 MP JPEG confirming clean downscale to 2000 px long edge and 600 px square thumbnail.
- [x] Update `Viewfinder` (`lib/features/capture/viewfinder.dart`) to replace `_CoverPreview` with a fit-to-short-side preview sized to match the sensor ratio exactly (`(S, S * ratio)` in portrait, `(S * ratio, S)` in landscape) behind a centred `S x S` square window, with dark masks dimming the out-of-square bands and a subtle 1 px square frame hairline.
- [x] Update tap-to-focus in `Viewfinder` so taps map relative to the fitted preview rect into `[0, 1] x [0, 1]` sensor coordinates and shutter flash covers the square window only.
- [x] Update `FakeCaptureCamera` (`test/support/fake_capture_camera.dart`) default `previewAspectRatio` to `4 / 3` and fixture JPEG to 3:4 (`120x160` portrait) so tests and goldens exercise real 3:4-to-1:1 framing.
- [x] Update and add tests in `test/in_app_camera_test.dart` asserting fit-to-width portrait and fit-to-height landscape geometry, centred 1:1 window bounds, focus-tap mapping, and non-4:3 sensor ratio resilience.

### Verification

- [x] Gates 1 to 5 pass (`dart format`, `flutter analyze`, `flutter test --timeout 120s`, `flutter build apk --debug`, `check_claims.py`).
- [x] `docs/evidence/FEAT-009-verification.md` records Phase 2 actual command outputs.

### Review and checkpoint

- [x] Verify FEAT-003 REQ-008 (`capture_button_test.dart`) and all existing camera lifecycle/permission tests still pass unchanged.
- [x] Stage only Phase 2 files by name and verify `git diff --cached --stat`.
- [x] Commit and verify hash from Git.

Checkpoint message: `feat(capture): FEAT-009 phase 2 - square viewfinder and 3:4 capture`

## Phase 3: Review drag-to-reframe and square display across the app

Requirements: FEAT-009/REQ-003, FEAT-009/REQ-004, FEAT-009/REQ-007, FEAT-009/REQ-014 (Part A), FEAT-009/REQ-016 (Part A)
State: Complete - stopped at Part A Device Stop

### Tasks

- [x] Update `CaptureScreen._buildReviewScaffold` (`lib/features/capture/capture_screen.dart`) to display the captured photo in a framed 1:1 square (`WarangPolaroid`-style clay frame) with vertical drag-to-reframe on portrait photos and horizontal drag-to-reframe on landscape photos (no zoom), the subtle Taglish hint `"I-drag para ayusin ang kuha"`, clean non-overlapping Retake/Close controls, `cropOffset` reset to `0.0` on Retake, and `cropOffset` passed to `repository.captureMoment` for both in-app and `image_picker` fallback photos.
- [x] Update `MomentPolaroid` (`lib/features/travel_mode/moment_polaroid.dart`) from `photoAspectRatio: 4 / 3` to `photoAspectRatio: 1` with `alignment: snapAlignment(moment.width, moment.height, moment.cropOffset)`.
- [x] Update `MomentPhoto` (`lib/features/home_tab/trip_photo.dart`) and `WarangPhotoPin` (`lib/app/theme/components.dart`, plus callers in `lib/features/map/warang_map.dart` and `lib/features/travel_mode/travel_mode_screen.dart`) to pass `snapAlignment` when displaying full-file fallbacks so every photo surface matches `cropOffset` and stays 1:1 square.
- [x] Add widget tests in `test/snap_reframe_test.dart` covering drag-to-reframe (portrait vertical, landscape horizontal, Retake reset, `image_picker` fallback reframe), square rendering across moment card, trips shelf, trip detail, search, and pins, and legacy `cropOffset == 0.0` moments.
- [x] Run visual gate `flutter test tool/ux_screenshots_test.dart --update-goldens --dart-define=UX_LABEL=feat-009-part-a` and inspect viewfinder, review, moment card, trips shelf, trip detail, and search PNGs in light and dark.
- [x] Build final Part A `app-debug.apk` and write Len's Part A physical-device checklist into `docs/evidence/FEAT-009-verification.md` and `HANDOFF.md`.

### Verification

- [x] Gates 1 to 6 pass (`dart format`, `flutter analyze`, `flutter test --timeout 120s`, `flutter build apk --debug`, `check_claims.py`, and Part A visual golden check).
- [x] `docs/evidence/FEAT-009-verification.md` records Phase 3 outputs, Part A APK path, and the device-stop checklist.

### Review and checkpoint

- [x] Verify zero edits to `lib/features/tour/`, `lib/features/maya/`, and `lib/app/shell/`.
- [x] Stage only Phase 3 files by name (do not commit generated screenshots under `docs/evidence/FEAT-001/`).
- [x] Commit and verify hash from Git.
- [ ] **MANDATORY STOP - Part A Device Stop:** report to Len with the Part A APK path and wait for real-phone verification (viewfinder square vs saved crop in portrait/landscape and front/back camera, reframe drag feel, legacy moments opening unchanged, and photo + thumbnail file sizes) before starting Phase 4.

Checkpoint message: `feat(snap): FEAT-009 phase 3 - reframe review and square display`

## Phase 4: Export cards, locality resolver, EXIF-free renderer, and goldens

Requirements: FEAT-009/REQ-008, FEAT-009/REQ-009, FEAT-009/REQ-010, FEAT-009/REQ-011, FEAT-009/REQ-014, FEAT-009/REQ-017 (export goldens)
State: Approved (after Part A device stop)

### Tasks

- [ ] Add `share` and `save` clay glyphs to `design/icons/build_icons.py`, rebuild `assets/fonts/WarangIcons.ttf` and `lib/app/theme/warang_icons.dart` using `build_icons.py` + `fantasticon`, and confirm zero stock `Icons.` usage.
- [ ] Add `byOsmRef(String osmRef)` and `nearestLocality(LatLng point, {double maxRadiusMetres = 25000})` to `PlaceBook` (`lib/data/places/place_book.dart`) with unit tests in `test/place_book_test.dart`.
- [ ] Add `lib/features/share/snap_export_models.dart` (`SnapExportFormat`, `SnapExportOptions`, `SnapExportInput`, `SnapExportResult`) and `lib/features/share/snap_locality_resolver.dart` (`SnapLocalityResolver`, locality resolution never returning coordinates, plus same-day check and chronological ordinal computation `"Unang tatak"` / `"Ika-N na tatak"`).
- [ ] Add `lib/features/share/snap_export_cards.dart` rendering the exact RES-006 geometry on warm off-white `#FBFAF5` clay cards in both themes (S-9) for `feed` (`1080x1350`: 60 px border, 960 px square photo, 330 px bottom margin), `story` (`1080x1920`: photo-tinted clay background over warm off-white ground, 4:5 framed snap, brag line, optional `"Bawat lakad, may tatak."` toggle, optional subtle `MayaHead` peek in background corner), `photoOnly` (`1080x1080`: square photo + optional small tilted place stamp), and `sticker` (`640x800`: transparent PNG of framed snap + stamp), with WCAG AA contrast.
- [ ] Add `lib/features/share/snap_export_renderer.dart` (`SnapExportRenderer`) rendering via `RepaintBoundary` -> `ui.Image` -> `Isolate.run` JPEG (q=90) / PNG encoding into `<temp>/warang_share/` with prior temp sweep and zero EXIF/GPS output.
- [ ] Add `test/snap_export_test.dart` verifying exact pixel sizes (`1080x1350`, `1080x1920`, `1080x1080`, `640x800`), transparent sticker corners (`alpha == 0`), EXIF and GPS stripping from a GPS-tagged fixture JPEG (asserting empty `exif`, no `0xFFE1` marker, and no `GPS` bytes), locality resolution (never coordinates), toggle combinations, and zero forbidden brand strings (`"Polaroid"`, `"Instax"`, `"passport"`).
- [ ] Add golden test `test/snap_export_goldens_test.dart` generating and verifying all four warm off-white `#FBFAF5` export cards (`feed`, `story`, `photoOnly`, `sticker`) rendered once (light, 4 export goldens).

### Verification

- [ ] Gates 1 to 6 pass (`dart format`, `flutter analyze`, `flutter test --timeout 120s`, `flutter build apk --debug`, `check_claims.py`, and all 8 export card goldens).
- [ ] `docs/evidence/FEAT-009-verification.md` records Phase 4 actual outputs, decoded pixel sizes, and EXIF-stripping proof.

### Review and checkpoint

- [ ] Review contrast, exact 60/960/330 geometry, and zero edits to forbidden folders.
- [ ] Stage only Phase 4 files by name and verify `git diff --cached --stat`.
- [ ] Commit and verify hash from Git.

Checkpoint message: `feat(share): FEAT-009 phase 4 - export cards, renderer, and goldens`

## Phase 5: Share sheet UI, share_plus, and native Save image

Requirements: FEAT-009/REQ-010, FEAT-009/REQ-012, FEAT-009/REQ-013, FEAT-009/REQ-015, FEAT-009/REQ-016, FEAT-009/REQ-017, FEAT-009/REQ-018
State: Approved (after Part A device stop)

### Tasks

- [ ] Document the justification for adding `share_plus` in `HANDOFF.md`, add `share_plus` (latest stable compatible with Dart `^3.12.2`) to `pubspec.yaml`, run `flutter pub get`, and confirm no other dependency is added.
- [ ] Add `lib/app/share/snap_sharer.dart` (`SnapSharer`, `SharePlusSnapSharer`, `snapSharerProvider`) and `test/support/fake_snap_sharer.dart` (`FakeSnapSharer`).
- [ ] Add `lib/app/share/snap_gallery_saver.dart` (`SnapGallerySaver`, `MethodChannelSnapGallerySaver`, `snapGallerySaverProvider`), `test/support/fake_snap_gallery_saver.dart` (`FakeSnapGallerySaver`), and the native Android `MediaStore` `MethodChannel('ph.warang.app/gallery_saver')` handler in `android/app/src/main/kotlin/ph/warang/app/MainActivity.kt` (API 29+ writes to `Pictures/Warang` with zero storage permission; API < 29 returns unsupported gracefully).
- [ ] Add `lib/features/share/share_snap_sheet.dart` (`ShareSnapSheet`, `showShareSnapSheet`): C9 clay sheet with live preview, four format chips, same-day `"I-share pag-uwi?"` note, free toggle chips (`Lugar`, `Petsa`, `Warang mark`, `"Bawat lakad, may tatak."`), primary `I-share`, and secondary `Save image`.
- [ ] Add the primary `I-share` button (`WarangGlyphs.share`) above `Edit` and `Delete` on the moment card in `lib/features/travel_mode/travel_mode_screen.dart` (disabled if moment has no photo).
- [ ] Add widget tests in `test/share_snap_sheet_test.dart` covering all four formats, all toggles, same-day vs past-day `"I-share pag-uwi?"` note, `I-share` calling `FakeSnapSharer` with a temp file (never original `relPath`) and never calling `FakeSnapGallerySaver`, `Save image` calling `FakeSnapGallerySaver`, API < 29 fallback message, error retry snackbar, >= 48 dp targets, semantic labels, reduced motion, and 200% text scale.
- [ ] Extend `tool/ux_screenshots_test.dart` with `ShareSnapSheet` in light and dark (and 200% text check), run the visual gate (`UX_LABEL=feat-009-part-b`), build `app-debug.apk`, and inspect the merged Android manifest to confirm `RECORD_AUDIO`, `WRITE_EXTERNAL_STORAGE`, and `READ_EXTERNAL_STORAGE` remain absent and no new dangerous permissions were added.
- [ ] Update `docs/evidence/FEAT-009-verification.md`, `docs/SPEC_INDEX.md`, and `HANDOFF.md` with Part B evidence and Len's Look Stop checklist.

### Verification

- [ ] Gates 1 to 6 pass (`dart format`, `flutter analyze`, `flutter test --timeout 120s`, `flutter build apk --debug`, `check_claims.py`, merged manifest inspection, and all light/dark goldens).
- [ ] `docs/evidence/FEAT-009-verification.md` records Phase 5 outputs, manifest check, golden paths, and Part B APK path.

### Review and checkpoint

- [ ] Verify `git diff` confirms zero edits in `lib/features/tour/`, `lib/features/maya/`, and `lib/app/shell/`.
- [ ] Stage only Phase 5 files by name and verify `git diff --cached --stat`.
- [ ] Commit and verify hash from Git.
- [ ] **MANDATORY STOP - Part B Look Stop:** present goldens of all four warm off-white `#FBFAF5` export cards (`feed`, `story`, `photoOnly`, `sticker`, rendered once in light) and `ShareSnapSheet` in light and dark, plus the Part B APK for Len's real-phone verification in Messenger, Instagram Stories (via Android share sheet), and Facebook feed with a GPS-free check.

Checkpoint message: `feat(share): FEAT-009 phase 5 - share sheet, share_plus, and save image`

## Independent verification

Executed by: A separate agent or fresh session that did not implement Phases 0 to 5
State: Awaiting implementation

- [ ] Reread approved `docs/features/FEAT-009-warang-snap-and-share.md`, `docs/plans/FEAT-009-implementation.md`, `docs/evidence/FEAT-009-verification.md`, `HANDOFF.md`, and the shipped code on `feat/warang-snap`.
- [ ] Try to disprove each claim in the plan, evidence, and handoff, recording each claim as Confirmed, Corrected, or Withdrawn with its proof in `docs/evidence/FEAT-009-verification.md`.
- [ ] Correct documents only; send any needed product change back to Len as new work.
- [ ] Run `python .agents/skills/implementation-plan/scripts/check_claims.py` on every corrected document and require `0 problems`.
- [ ] Stage only the corrected documents and commit with `docs(verify): FEAT-009 independent verification`.

The implementing agent stops before this phase and sets it as the next action in `HANDOFF.md` after Len approves the Part B Look Stop.
The plan is complete only when this phase is committed.

## Recovery

- Follow project `AGENTS.md` for the three-attempt limit on the same unresolved failure and stop immediately for a required user decision, missing device access, or scope/architecture change.
- If `ResolutionPreset.max` triggers `_maxImagePixels` (30 MP) or unacceptable shutter latency on Len's phone at the Part A device stop, stop and report actual dimensions and timings before altering `PhotoStore` caps or camera settings.
- If a phase breaks capture, the `image_picker` fallback path must remain functional at every checkpoint.
- Interrupted or failing work stays uncommitted; record actual attempts and next step in `HANDOFF.md`.
