# Implementation Plan: FEAT-008 In-app camera

Created: 2026-11-30T15:55:00+08:00
Updated: 2026-11-30T16:21:00+08:00
Revision: 2
Status: Approved
Feature spec and revision: [features/FEAT-008-in-app-camera.md](../features/FEAT-008-in-app-camera.md) revision 2
Research: [research/RES-004-in-app-camera-instants.md](../research/RES-004-in-app-camera-instants.md)
Approved baseline: FEAT-003 revision 2 (C2, REQ-008, S3 and M2 unchanged)
Len's chat approval: decision card 2026-11-30 15:49 (Asia/Manila), "Approve as recommended" (C-1 review after the shot, C-2 selfies saved as seen, C-3 no gallery import, C-4 no gallery copy, C-5 no Gala on the camera); plan revision 2 approved 2026-11-30 16:20 (Asia/Manila) removing the Phase 1 device stop and Phase 4 look stop, moving all on-device checks to Len's single test of the final APK in Phase 5, approving `permission_handler` (latest stable) for camera permission only, and flipping front-lens stills horizontally behind one clearly named constant.
Target branch: `feat/in-app-camera`, created from `master` (verify with `git log` and `git status` before Phase 0; do not branch from `fix/place-search-nearest-first` unless it is merged)

## Scope

This plan implements R-1 to R-12 of FEAT-008.

Two packages are added: `camera: ^0.12.2` and `permission_handler` (latest stable, for the camera permission only).
`image_picker` stays as the fallback and for the avatar.
No network call, no microphone, no schema change, no gallery write, no Gala on the capture route.
If a task seems to need any of those, record it in `HANDOFF.md` and leave it undone.

Do not edit files other work owns: `lib/app/shell/app_shell.dart`, `lib/app/shell/dock.dart`, `lib/features/tour/`, `lib/features/map/`, `lib/features/maya/`, `lib/features/travel_mode/travel_mode_screen.dart`, `lib/data/repository.dart`, `lib/data/files/photo_store.dart`.
The capture button keeps pushing `CaptureScreen()` with no arguments, so `app_shell.dart` needs no change.
Preserve untracked work (`.agents/`, `.claude/`, `CLAUDE.md`, `releases/`, `scripts/`); never use `git add -A` or `git add .`.

New names: `CaptureCamera`, `CaptureCameraStatus`, `CameraLens`, `CaptureFlash`, `captureCameraProvider`, `CameraxCaptureCamera`, `FakeCaptureCamera`, `Viewfinder`, `CameraPermissionCard`.
New files: `lib/app/camera/capture_camera.dart`, `lib/app/camera/camerax_capture_camera.dart`, `lib/features/capture/viewfinder.dart`, `lib/features/capture/camera_permission_card.dart`, `test/support/fake_capture_camera.dart`, `test/in_app_camera_test.dart`.

### Execution mode

Phases 1 to 5 run continuously with no intermediate device or look stops (plan revision 2, approved 2026-11-30 16:20 Asia/Manila).
All on-device checks are deferred to Len's single test of the final APK at the end of Phase 5.
Stop early only for a real blocker.

### Gates that every phase must pass

Run from the repository root, in order, before the checkpoint commit:

1. `dart format --output=none --set-exit-if-changed lib test tool` -> exit 0.
2. `flutter analyze` -> `No issues found!`.
3. `flutter test --timeout 120s` -> all pass except the known pre-existing failures listed in project memory (`trips_shelf_test` "pins wear their trip colour", `maya_test` "never on the map...", `utility_screens_test` "SettingsScreen provides back navigation"), unless another thread has fixed them; the test count may only grow.
4. `flutter build apk --debug` -> exit 0.
5. Visual gate (from Phase 3): `flutter test tool/ux_screenshots_test.dart --update-goldens --dart-define=UX_LABEL=feat-008-phase-N`; list every difference against the previous phase in the evidence log.

Record actual output in `docs/evidence/FEAT-008-verification.md`, created in Phase 0.
Tests drive time with `tester.pump`, never real waits.

## Phase 0: Documents and baseline

- [x] Create the branch; the spec, research, and this plan are already in `docs/features/`, `docs/research/`, `docs/plans/` as untracked files, so stage them by name; add `docs/SPEC_INDEX.md` rows and a `HANDOFF.md` approval row quoting the decision card.
- [x] Run the full suite and record the baseline count and failures.

Checkpoint: `docs(plan): FEAT-008 phase 0 - documents and baseline`

## Phase 1: Device spike

Requirements: assumptions in FEAT-008 "Assumptions to check in phase 1"

- [x] Add `camera: ^0.12.2` and `permission_handler` (latest stable, for camera permission only); add `<uses-permission android:name="android.permission.CAMERA" />` to `android/app/src/main/AndroidManifest.xml`; remove the plugin's legacy storage and microphone permissions with `tools:node="remove"` if the merged manifest shows them.
- [x] Behind a debug-only route (not reachable in release), show a bare `CameraPreview` with a shutter, using `ResolutionPreset.veryHigh`, `enableAudio: false`, `ImageFormatGroup.jpeg`.
- [x] Record in `docs/evidence/FEAT-008-verification.md` that Phase 1 on-device measurements are deferred to Len's final APK test (revision 2).

Checkpoint: `feat(capture): FEAT-008 phase 1 - camera plugin spike`

## Phase 2: Camera seam, permission, fallback

Requirements: R-1, R-5, R-6, R-7, R-8, R-9, R-10

- [x] `capture_camera.dart`: the abstract `CaptureCamera` (spec D-1), `CaptureCameraStatus` (`starting`, `ready`, `denied`, `permanentlyDenied`, `restricted`, `failed`), `CameraLens` (`back`, `front`), `CaptureFlash` (`off`, `auto`, `on`), and `captureCameraProvider`.
- [x] `camerax_capture_camera.dart`: the real implementation on `CameraController`; maps exceptions to statuses; `takePhoto` stops the camera after capture; front lens photos are flipped horizontally before returning behind `kFlipFrontCameraStillsHorizontally` (C-2 "as seen"); temp files go in the app temp directory.
- [x] `test/support/fake_capture_camera.dart`: records calls, lets a test set the next status, draws a test-card preview, returns a fixture JPEG.
- [x] `capture_screen.dart`: replace the `initState` picker call with a viewfinder state; keep `initialPhoto` working; add the review state after the shutter; "Use my phone's camera" calls `cameraPickerProvider` and enters review.
- [x] Lifecycle: a `WidgetsBindingObserver` stops the camera on `inactive` or `paused` and starts it again on `resumed`, only while in the viewfinder state.
- [x] `camera_permission_card.dart` with the F3 and F4 copy, exactly as written in the spec.
- [x] Update `test/capture_flow_test.dart` and `test/user_journey_test.dart` to override `captureCameraProvider` with the fake; keep one test on the picker fallback.
- [x] New tests in `test/in_app_camera_test.dart` for R-1, R-3, R-5, R-6, R-7.

Checkpoint: `feat(capture): FEAT-008 phase 2 - camera seam, permission states, fallback`

## Phase 3: Viewfinder design

Requirements: R-11 (part), R-12

- [x] `viewfinder.dart`: black backdrop in both themes, edge-to-edge preview with `cover`, top and bottom scrims, Close and flash `surface` clay pills, 76 dp amber clay shutter with `surface` ring, flip pill, zoom chips from `minZoom`/`maxZoom`, pinch zoom, tap to focus with the clay focus ring.
- [x] Lens cap shimmer while `starting`; controls never move or resize when the status changes.
- [x] Haptics and motion from FEAT-003 tokens: shutter `press` plus `lightImpact`, release captures; white flash over the viewfinder only.
- [x] Landscape layout: control cluster on the side away from the notch.
- [x] Add viewfinder, permission, denied, and failure screens to `tool/ux_screenshots_test.dart` in light and dark, phone and wide.

Checkpoint: `feat(capture): FEAT-008 phase 3 - viewfinder design`

## Phase 4: Develop transition, retake, accessibility

Requirements: R-2, R-4, R-11

- [ ] The frozen frame shrinks and tilts into the review polaroid with `slide`; Retake reverses it and restarts the camera with the same lens and flash, zoom reset; the old temp file is deleted.
- [ ] System back: viewfinder closes the route; review goes back to the viewfinder if it came from there, otherwise closes.
- [ ] Reduced motion: no flash, static lens cap, cut instead of develop.
- [ ] Semantics labels from the spec copy table; 48 dp targets; TalkBack order Close, flash, zoom, shutter, flip; 200% text check.
- [ ] Confirm FEAT-003 REQ-008 test still passes unchanged.
- [ ] Run Phase 4 golden visual gate (`UX_LABEL=feat-008-phase-4`) and inspect every state in light and dark, phone and wide (look stop removed in revision 2).

Checkpoint: `feat(capture): FEAT-008 phase 4 - develop, retake, accessibility`

## Phase 5: Device pass and handoff

Requirements: R-7, R-8, R-9, R-10, all

- [ ] Remove the Phase 1 debug route.
- [ ] Run full gates and build the final APK for Len's single on-phone test.
- [ ] Update the evidence log (including Len's final on-phone checklist for all deferred Phase 1 and Phase 5 device checks), `HANDOFF.md`, and `docs/SPEC_INDEX.md` status.

Checkpoint: `feat(capture): FEAT-008 phase 5 - device pass`

## Recovery

- If CameraX fails on Len's phone in Phase 1 in a way the plugin cannot fix, stop and report; Option D (own CameraX code) in RES-004 becomes a new decision for Len, not a silent switch.
- If a phase breaks the capture flow, the fallback path must still work at every checkpoint, so a user can always take a photo.
- Never skip, disable, or loosen a test to get green.
