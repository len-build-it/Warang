# RES-004: In-app camera, learning from Instagram Instants

Created: 2026-11-30T15:45:00+08:00
Revision: 1
Status: Draft for Len's review
Feeds: `features/FEAT-008-in-app-camera.md`

## Summary

Today, pressing Warang's capture button hands the user to the phone's own camera app through `image_picker`, and the user comes back to Warang only after pressing the system camera's tick.
That round trip is the flow break Len described on 2026-11-30.
Instagram's Instants (launched mid-May 2026) shows the opposite pattern: the camera opens inside the app, there is nothing to edit, the shutter is the main action, and the photo is out the door in seconds.
The official Flutter `camera` plugin (CameraX on Android) can give Warang its own viewfinder with no network use, no new paid dependency, and full control of the look.
Recommendation: build a Warang viewfinder on the official `camera` plugin, keep the existing polaroid review on the same screen, and keep the phone's camera app only as a fallback.

How to read this report: sentences with a link are sourced.
Bullets marked **Inference** are this report's own reasoning and have not been tested on a device.

## 1. How Warang captures today

Observed in `Warang/` on branch `fix/place-search-nearest-first` (commit d5740e4), 2026-11-30.

- `lib/app/device_providers.dart` defines `cameraPickerProvider`, which calls `ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2000, imageQuality: 85)`.
- `lib/features/capture/capture_screen.dart` pushes as a full page from the dock's capture button (`app_shell.dart` `_capture`), calls the picker in `initState`, and pops if the user cancels the system camera.
- After the photo returns, the same screen shows the polaroid review: photo, Retake and Close pills, the place stamp, the "Saving to ..." trip chip, the nearby place suggestion, the handwritten caption, and Save.
- Location is fetched in parallel while the user is still in the system camera, so the place stamp is often ready when they return.
- `lib/data/files/photo_store.dart` decodes the photo, bakes EXIF orientation, resizes to its long edge limit, and re-encodes as JPEG, so any source of JPEG bytes fits the save path unchanged.
- The Android manifest declares no `CAMERA` permission, because the system camera app owns the camera.
  The iOS `Info.plist` already has `NSCameraUsageDescription`.
- The gallery picker is used only for the profile avatar in the You sheet, not for moments.
- Tests (`capture_flow_test.dart`, `user_journey_test.dart`) override `cameraPickerProvider` with a fake, so the capture flow is already behind a seam.

What breaks the flow, concretely:

- The screen changes to a different app with a different look, different buttons, and often a different camera mode left over from last use (video, portrait, a filter).
- The user must press shutter, then a confirm tick, then land back in Warang: two extra taps and two app transitions.
- On some Android phones the system camera app kills or restarts Warang's activity under memory pressure, which can lose the capture screen state.
  **Inference** from known Android behaviour with camera intents; not reproduced on Len's phone yet.
- FEAT-003's capture promise ("the camera opens on release ... with no wait", REQ-008) is technically met, but what opens is not Warang.

## 2. What Instants does

Facts from launch coverage, May to October 2026:

- Instants rolled out globally inside Instagram on 2026-05-13, plus a standalone Instants app in select countries that "opens immediately to the camera interface" ([PetaPixel](https://petapixel.com/2026/05/13/instagrams-instants-lets-you-share-photos-that-disappear-after-theyre-seen/)).
- Inside Instagram it opens from a small photo stack in the DM inbox, not from the Stories camera ([CreatorFlow](https://creatorflow.so/blog/instagram-instants/)).
- The camera has a shutter, a front and back switch, an optional short caption, and an audience picker ([iGeeksBlog](https://www.igeeksblog.com/instagram-instants-how-it-works/)).
- There are no filters and no editing ([PetaPixel](https://petapixel.com/2026/05/13/instagrams-instants-lets-you-share-photos-that-disappear-after-theyre-seen/), [CreatorFlow](https://creatorflow.so/blog/instagram-instants/)).
- Photos cannot come from the camera roll; they must be taken live ([PetaPixel](https://petapixel.com/2026/05/13/instagrams-instants-lets-you-share-photos-that-disappear-after-theyre-seen/)).
- The caption is written before the shot, not after ([CreatorFlow](https://creatorflow.so/blog/instagram-instants/)).
- A short Undo appears after sending ([CreatorFlow](https://creatorflow.so/blog/instagram-instants/)).
- Coverage describes the intent as fast, unedited sharing with close friends ([PetaPixel](https://petapixel.com/2026/05/13/instagrams-instants-lets-you-share-photos-that-disappear-after-theyre-seen/)); this is the journalist's paraphrase of Instagram, not a direct quote.

What Warang should take, and what it should not:

| Instants trait | Take it? | Why |
| --- | --- | --- |
| Camera opens inside the app, straight to a live viewfinder | Yes | This is the whole ask. |
| Shutter is the one big action; flip, flash and close are small | Yes | Matches FEAT-003: amber is the action colour, one primary per screen. |
| No filters or editing | Yes | Warang keeps the photo honest, and RES-001 keeps photos the "flat content" layer. |
| No camera roll import | Yes for this feature | A moment is "a photo taken here"; GPS and time come from the shot. Import is a separate idea (see FEAT-008 C-3). |
| Caption before the shot | No | Warang's caption sits on the polaroid after the shot; asking first adds a step for most people who never caption. |
| Undo after a send | Partly | Warang already has Undo on delete; an instant-save mode could use the same toast (FEAT-008 C-1). |
| Disappearing photos, audience, screenshots blocked | No | Warang is a private keepsake; nothing is sent anywhere. |
| Separate app or widget that opens to the camera | Later | An Android home screen shortcut ("Capture a moment") is a cheap cousin; out of scope for FEAT-008. |

## 3. Flutter options

### Option A. Keep `image_picker` (status quo)

- Zero work, and the phone's camera has its best processing (HDR, night mode).
- Does not solve the ask.

### Option B. Official `camera` plugin with Warang's own viewfinder (recommended)

- `camera` is the Flutter team's plugin; latest is 0.12.2 ([pub.dev](https://pub.dev/packages/camera/install)).
- On Android it uses `camera_android_camerax`, the endorsed CameraX implementation, included automatically ([pub.dev](https://pub.dev/packages/camera_android_camerax)).
- Supports Android SDK 24+ and iOS 13+ ([pub.dev](https://pub.dev/packages/camera)).
- Gives a preview widget, still capture to a file, flash off/auto/always/torch, zoom, tap to focus and expose, resolution presets, and JPEG quality ([camera_android_camerax changelog](https://pub.dev/packages/camera_android_camerax/versions/0.7.4/changelog)).
- The app must handle lifecycle itself: dispose the controller when the app goes inactive and re-create it on resume ([pub.dev](https://pub.dev/packages/camera)).
- Audio can be turned off (`enableAudio: false`), so no microphone prompt is needed for stills.
- Costs: Warang now asks for the camera permission itself on Android, CameraX processing is a little plainer than some OEM camera apps (no night mode), and the viewfinder, permission, lifecycle and failure states are ours to build and test.

### Option C. A community camera kit (for example CamerAwesome)

- Ships a ready UI and extras (filters, sensors), but filters are the opposite of what we want and its look would need heavy overriding to fit FEAT-003.
- Adds a third-party dependency on the most sensitive device permission, with its own release pace.
- **Inference:** more code to fight than to write, for Warang's small control set.

### Option D. Own platform code (CameraX in Kotlin, AVFoundation in Swift)

- Most control (OEM extensions such as night mode through CameraX Extensions), but two native codebases for a solo project that hands work to Gemini.
- Worth revisiting only if Option B's photo quality disappoints on Len's phone.

## 4. Offline, privacy, and kindness

- All four options work fully offline; none sends a byte.
- Option B adds one runtime permission prompt (Android `CAMERA`) that today never appears, because the system camera owned it.
  First run already says "Warang asks for your camera to take photos" (`onboarding_screen.dart`), so the copy is honest already.
- A denied camera must never be a dead end: offer "Open settings" and "Use my phone's camera instead" (the old path).
- The phone shows its own green camera indicator while the viewfinder is live; the camera must stop the moment the shutter is pressed or the screen closes, never run in the background.
- Photos stay in Warang's private storage, as today; nothing is copied to the phone gallery unless Len decides otherwise (FEAT-008 C-4).

## 5. Fit with FEAT-003 and Gala

- FEAT-003 M2: "The maya never appears on the map, over a photo, or on the capture screen."
  A live viewfinder is "over a photo", so Gala stays off it; FEAT-008 C-5 asks whether to make one small exception.
- FEAT-003 C2 and REQ-008: the capture flow must start in the same frame the button is released.
  With Option B the route opens at once with the viewfinder chrome drawn, and the live picture fades in when the camera is ready.
  **Inference:** CameraX cold start is typically a few hundred milliseconds; measure on Len's phone in phase 1.
- RES-001's signature interaction is "photo becomes pin".
  An in-app camera lets the story continue unbroken: the frozen frame settles into the polaroid, and Save shrinks the polaroid into the pin.
- Clay goes on controls only (FEAT-003 decision 1): clay shutter, flip, flash, and close pills; the viewfinder itself stays flat and edge to edge.

## 6. Risks to check early

- Photo quality versus the phone's own camera app, especially at night. Mitigation: fallback path stays, and test on Len's phone in phase 1.
- Some phones report odd preview sizes or rotations through CameraX. Mitigation: phase 1 device check in portrait and landscape, front and back.
- Decoding very large stills in Dart is slow. Mitigation: ask for a preset near PhotoStore's long edge instead of the sensor maximum (FEAT-008 D-2).
- Widget tests cannot open a real camera. Mitigation: hide the controller behind a `CaptureCamera` provider with a fake, as `cameraPickerProvider` does today.
- A camera left open drains battery and alarms users. Mitigation: lifecycle rules in FEAT-008 R-7.

## Sources

- [PetaPixel, "Instagram's Instants lets you share photos that disappear after they're seen", 2026-05-13](https://petapixel.com/2026/05/13/instagrams-instants-lets-you-share-photos-that-disappear-after-theyre-seen/)
- [iGeeksBlog, "I tried Instagram Instants", 2026-05-15](https://www.igeeksblog.com/instagram-instants-how-it-works/)
- [CreatorFlow, "Instagram Instants: how the disappearing photo feature works", 2026-06-03](https://creatorflow.so/blog/instagram-instants/)
- [pub.dev, camera](https://pub.dev/packages/camera) and [install page](https://pub.dev/packages/camera/install)
- [pub.dev, camera_android_camerax](https://pub.dev/packages/camera_android_camerax) and [changelog](https://pub.dev/packages/camera_android_camerax/versions/0.7.4/changelog)
