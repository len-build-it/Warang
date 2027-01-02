# FEAT-008: In-app camera

Created: 2026-11-30T15:55:00+08:00
Updated: 2026-11-30T17:09:00+08:00
Revision: 2
Status: Implemented - physical-device checks pending
Research: `research/RES-004-in-app-camera-instants.md`

## Purpose and success

Len asked on 2026-11-30 for capture to stay inside Warang instead of jumping to the phone's camera app.
Actual chat reference: 2026-11-30 15:28 (Asia/Manila), project thread: "when the user is taking a picture then it redirects into the camera app. It kinds of breaks the user flow inside the app. Let's implement something like instagram's instants."

Success means:

- Pressing the capture button opens a Warang viewfinder in the same frame, with Warang's look, and never leaves the app on a normal day.
- A moment takes one tap to shoot and one tap to save, down from shutter, tick, and Save today.
- The shot settles into the existing polaroid review on the same screen, so "photo becomes pin" plays as one unbroken story.
- Nothing leaves the phone, no microphone is used, and the camera is never live when the viewfinder is not on screen.
- If the in-app camera is denied or fails, the user can still take the photo with the phone's camera app, as today.

## Relationship to existing documents

- FEAT-003 revision 2: colours, type, clay components, motion tokens, and haptics come from it.
  C2 and REQ-008 (capture opens with no added delay) still hold: the viewfinder route opens on release, and the live picture fades in when ready.
  S3 (capture and save) keeps its layout and wording; this feature only replaces where the photo comes from.
  M2 (Gala never on the capture screen) holds unless Len picks otherwise in C-5.
- FEAT-006 and FEAT-007: unchanged; the tour still never opens the camera (FEAT-007 T-5), and its fake camera test switches to the new fake.
- FEAT-004: the nearby place suggestion on the review keeps working; it now has more time to load because location starts when the viewfinder opens.
- `DESIGN_SPEC.md` first-run copy already says "Warang asks for your camera to take photos", so no copy change is needed there.

## Scope and non-goals

In scope:

- A full screen viewfinder with shutter, front and back switch, flash (off, auto, on), pinch to zoom, and tap to focus.
- The polaroid review on the same route, reached by a short "develop" transition from the frozen frame.
- Camera permission explainer, denied state, and the phone camera fallback.
- App lifecycle handling, reduced motion, screen readers, 200% text, both themes, landscape.

Out of scope:

- Filters, editing, stickers, video, burst, timers, or Live Photos.
- Importing moments from the gallery (C-3 decides whether to plan it separately).
- Volume buttons as a shutter, home screen shortcuts, widgets, or a lock screen camera.
- Any network call, analytics, or cloud processing.
- Disappearing photos, audiences, or sharing of any kind.

## User flows

### F1. Take and save a moment (happy path)

1. The user presses and releases the capture button (C2) on any dock tab.
2. The capture route opens at once: a dark viewfinder surface with the controls drawn, and a soft "lens cap" shimmer where the picture will be.
   Location lookup starts now, in parallel, as `_getPosition` does today.
3. Within about half a second the live picture fades in with `fade`.
4. The user frames the shot; pinch zooms, tap sets focus and exposure with a small clay ring, the flip pill swaps cameras, the flash pill cycles off, auto, on.
5. The user presses the shutter: `lightImpact` on press, the camera captures on release, a quick white flash covers the viewfinder only (none under reduced motion), and the camera stops.
6. The frozen frame shrinks and tilts into the polaroid with `slide` while the review controls rise beneath it: place stamp, trip chip, place suggestion, caption, Save.
7. The user taps Save. The moment is written first, then the polaroid shrinks into its pin and the app returns to the map, exactly as S3 today.

### F2. Retake

1. On the review, the user taps Retake.
2. The polaroid slides back up and widens into the viewfinder, and the camera starts again with the same lens, zoom reset, and flash setting.
3. The previous photo file is deleted from the temp folder.

### F3. First use, camera permission

1. On Android, the first press of capture finds no camera permission.
2. The viewfinder route opens and shows a clay card over the dark surface: "Warang uses your camera to take photos here, without leaving the app. Photos stay on this phone." Buttons: "Allow camera" (primary) and "Use my phone's camera" (quiet).
3. "Allow camera" shows the system prompt. Granted: the camera starts (F1 step 3). Denied: the card stays, with copy for the denied state (F4).
4. On iOS the existing `NSCameraUsageDescription` prompt appears directly, because iOS already asked for camera access before this feature for the system picker.
   **Assumption:** the card is shown on iOS only after a denial; confirm on device if iOS is ever built.

### F4. Camera denied, restricted, or broken

Each card shows a still Gala: glad when it asks, asleep when the camera is off, and dizzy when the camera did not start.
The card stays below the Close button at every text size.

- Denied once: card says "Warang can't use the camera yet." with "Allow camera" (asks again) and "Use my phone's camera".
- Permanently denied or restricted: "Camera is off for Warang in your phone settings." with "Open settings" and "Use my phone's camera".
- The camera fails to start or errors mid-use (no camera, busy in another app, CameraX error): "The camera didn't start." with "Try again" and "Use my phone's camera".
- "Use my phone's camera" runs today's `image_picker` path and lands on the same review.
  The user's choice is not remembered; the next capture tries the in-app camera again.

### F5. Leaving and coming back

- The app goes to the background, a call comes in, or the screen locks while the viewfinder is live: the camera is released at once.
- On return, the viewfinder starts again with the same lens and flash, and the "lens cap" shimmer shows until the picture is back.
- On the review, nothing restarts; the photo is already a file.
- Close or system back on the viewfinder pops the route with no moment, as a cancelled system camera does today.
  System back on the review goes back to the viewfinder only if the user came from it; otherwise it closes, as today.

## Screen design

Layout, portrait (landscape rotates the control cluster to the side opposite the notch, the viewfinder fills the rest):

- Viewfinder: edge to edge, flat, no clay, `fit: cover` inside the safe area height.
  Background behind it is black in both themes, because light chrome around a live picture changes how the photo looks.
- Top row (over a 20% black top scrim): Close pill (left), flash pill (right), both `surface` clay pills with icon and label, 48 dp tall.
- Bottom cluster (over a 30% black bottom scrim): zoom chip (".5x" when available, "1x", "2x") centred above the shutter; shutter centred; flip pill to its right; a blank slot to its left keeps the shutter centred (reserved for C-3 if gallery import is ever added).
- Shutter: 76 dp amber clay disc with a 4 dp `surface` ring, the only amber thing on screen. Press plays `press` and `lightImpact`; release captures and plays `release`.
- Focus ring: 64 dp clay ring that pops in at the tap point with `pop`, then fades after 1 second.
- Lens cap shimmer: a dark clay disc that breathes slowly (static under reduced motion), with "Opening camera..." in `meta` for screen readers only.
- Status: none of the controls move or resize when the camera becomes ready, so nothing jumps under the thumb.

Review: today's S3 layout, unchanged, with the polaroid arriving from the frozen frame.

Copy, all new strings:

| Where | Text |
| --- | --- |
| Shutter label | "Take photo" |
| Flip label | "Switch to front camera" / "Switch to back camera" |
| Flash label | "Flash off" / "Flash auto" / "Flash on" |
| Close label | "Close camera" |
| Permission card | see F3 and F4 |

## Requirements and acceptance criteria

| ID | Requirement | Acceptance |
| --- | --- | --- |
| R-1 | Capture opens Warang's viewfinder, not another app. | Widget test with the fake camera: releasing C2 pushes `CaptureScreen` and the fake `CaptureCamera.start` is called; `image_picker` is never called. |
| R-2 | The route starts in the release frame (FEAT-003 REQ-008). | Existing REQ-008 test passes with the new screen. |
| R-3 | One tap shoots, one tap saves. | Widget test: shutter then Save writes one moment with the fake photo, caption empty, and the location fix. |
| R-4 | Retake returns to the live viewfinder and deletes the old temp file. | Widget test checks the fake restarted and the old temp path no longer exists. |
| R-5 | Permission states follow F3 and F4, and each offers the phone camera fallback. | Widget tests for granted, denied, permanently denied, restricted, and start failure. |
| R-6 | The fallback lands on the same review. | Widget test: "Use my phone's camera" calls `cameraPickerProvider` and shows the review. |
| R-7 | The camera is live only while the viewfinder is on screen. | Widget test: lifecycle `inactive` calls `stop`, `resumed` calls `start`; shutter and Close both call `stop`. Device check: the green indicator turns off within 1 second of the shutter. |
| R-8 | No microphone, no network. | `enableAudio: false`; no new `INTERNET` use; Android manifest gains only `CAMERA` (and the plugin's storage entry is removed with `tools:node="remove"` if not needed). |
| R-9 | Photos save through `PhotoStore` unchanged. | Existing photo store tests pass; a device photo saves at no more than 2000 px long edge with correct orientation, front and back, portrait and landscape. |
| R-10 | Front camera photos save as the preview showed them (C-2). | Device check with text held up to the front camera. |
| R-11 | Accessibility. | Every control has the labels above, 48 dp targets, works with TalkBack; 200% text does not overlap the shutter; reduced motion removes the flash, shimmer and develop transition (cut instead). |
| R-12 | Looks right. | Golden screenshots of viewfinder (camera fake draws a test card), permission card, denied card, failure card, in light and dark, phone and wide layouts. |

## Data and interfaces

### D-1. Camera seam

- New `lib/app/camera/capture_camera.dart` defines a small interface the screen talks to: `start({lens, flash})`, `stop()`, `takePhoto() -> XFile`, `setZoom`, `setFocusPoint`, `availableLenses`, plus a `preview` widget and a `status` stream (`starting`, `ready`, `denied`, `permanentlyDenied`, `restricted`, `failed`).
- `captureCameraProvider` returns the real implementation on top of `camera`'s `CameraController`; tests override it with a fake that draws a test card and returns a fixture photo.
- `cameraPickerProvider` stays, as the fallback.

### D-2. Plugin settings

- Add `camera: ^0.12.2` (pulls `camera_android_camerax` automatically) and `permission_handler` (latest stable, for camera permission status and settings link only).
- `ResolutionPreset.veryHigh` (1920 long edge, just under PhotoStore's 2000 cap), `enableAudio: false`, `imageFormatGroup: ImageFormatGroup.jpeg`.
- Permission checks use `permission_handler` for the camera permission only, so `denied`, `permanentlyDenied`, and `restricted` are told apart reliably on Android without a prior device test, and "Open settings" opens the app's system settings page.
  Approved by Len on 2026-11-30 16:20 (Asia/Manila).
- Front-lens stills are flipped horizontally before saving so the saved photo matches the preview (C-2), gated behind one clearly named constant so it can be switched after Len's final APK test.
- No schema change, no new table, no migration.

### D-3. Files

- New: `lib/app/camera/capture_camera.dart`, `lib/app/camera/camerax_capture_camera.dart`, `lib/features/capture/viewfinder.dart`, `lib/features/capture/camera_permission_card.dart`, tests and fakes.
- Changed: `capture_screen.dart` (viewfinder then review states instead of calling the picker in `initState`), `device_providers.dart` (comment only), `AndroidManifest.xml` (`CAMERA`), the tour and capture tests that use the fake picker.

## Decisions

### Confirmed by Len

| ID | Decision | Source |
| --- | --- | --- |
| L-1 | Capture should stay inside the app, in the spirit of Instagram's Instants. | 2026-11-30 15:28 thread message |

### Approved by Len as recommended (decision card, 2026-11-30 15:49 Asia/Manila, "Approve as recommended")

| ID | Question | Recommended | Why |
| --- | --- | --- | --- |
| C-1 | After the shutter, show the polaroid review, or save instantly like Instants? | Show the review on the same screen (Save is one tap). | Caption, trip chip, and place suggestion are what make a moment a keepsake; Instants skips them because it has none. Instant save with an Undo toast is the alternative. |
| C-2 | Front camera photos: save mirrored as seen, or flipped the true way? | Save as seen in the preview. | Matches what people expect from Instagram and Snapchat selfies. |
| C-3 | Gallery import of old photos into moments? | Not in FEAT-008; Instants also refuses it. | A moment is "taken here, now"; import needs its own design for EXIF location and dates. |
| C-4 | Also save a copy to the phone's gallery? | No, keep photos private to Warang as today. | Today's flow does not save to the gallery either; a Settings toggle can come later. |
| C-5 | Can Gala appear on the camera screen? | No, keep FEAT-003 M2. | Nothing should sit over a live photo; Gala can cheer on the map after the pin lands. |

### Observed facts

- Today's capture uses `image_picker` with `ImageSource.camera` (`device_providers.dart` line 51).
- The Android manifest has no `CAMERA` permission; iOS has `NSCameraUsageDescription`.
- `PhotoStore` caps the long edge at 2000 px at JPEG quality 85 and bakes orientation.
- Android `minSdk` comes from `flutter.minSdkVersion`; the `camera` plugin needs SDK 24 or higher.

### Assumptions to check in phase 1

- CameraX cold start on Len's phone is under about 700 ms.
- CameraX still quality at `veryHigh` is close enough to Len's camera app in daylight; night may be worse (fallback remains).
- Front camera capture from CameraX is not mirrored by default, so C-2 "as seen" needs an explicit horizontal flip before saving.

## Suggested phases (for the plan, after approval)

1. Spike on Len's phone: add `camera`, a bare viewfinder, measure start time, check photo quality, rotation and front camera output. Stop and report.
2. `CaptureCamera` seam, fake, permission and failure states, fallback.
3. Viewfinder design (FEAT-003 clay controls, scrims, focus ring, zoom chips, flash) and lifecycle.
4. Develop transition into the review, Retake, reduced motion, accessibility.
5. Tests, goldens, full suite against the known failures list, device pass in light and dark.

## Readiness

Approved with C-1 to C-5 as recommended.
The build plan is `plans/FEAT-008-implementation.md`, written to hand to Gemini like FEAT-005 and FEAT-006.
