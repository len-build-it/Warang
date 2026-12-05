# FEAT-009: Warang snap and share-out

Created: 2026-12-05T16:25:00+08:00
Updated: 2026-12-05T16:33:00+08:00
Revision: 2
Status: Approved (revision 2)
Research: [docs/research/RES-006-snap-format-and-growth.md](../research/RES-006-snap-format-and-growth.md)

## Purpose and success

Warang adopts a signature 1:1 square "Warang snap" everywhere inside the app while keeping the full 3:4 original photograph non-destructively on disk, paired with an offline, on-device share-out flow so snaps can leave the phone as clean keepsake cards without leaking metadata.
This feature delivers RES-006 priorities 1 and 2 in two parts: Part A updates the FEAT-008 capture and display pipeline to the Warang snap format, and Part B adds private-by-default on-device export and sharing.

Success means:

- The in-app viewfinder frames a centred 1:1 square window across a fit-to-width 3:4 preview so what the user frames matches the saved square crop pixel-for-pixel in portrait and landscape, front and back cameras.
- On the review screen, the user can drag along the photograph's long axis to reframe inside the square without zoom, and both in-app shots and phone-camera fallback shots receive the same square treatment.
- Every moment photo is stored as the full orientation-baked original (up to 2000 px long edge) plus a normalised `cropOffset` and a cropped 600 px square thumbnail, and every existing pre-FEAT-009 moment opens unchanged with a centre crop (`0.0`).
- Every moment photo renders square across the app: map pins, moment card, trips shelf, trip detail, and search results.
- From the moment card, the user can render and share four privacy-safe exports on device through the Android share sheet: a 1080x1350 framed feed card, a 1080x1920 Story card, a 1080x1080 photo-only square, and a 640x800 transparent sticker PNG.
- Every export carries zero EXIF or GPS metadata, the original photo file is never shared, no network call or analytics is added, and nothing is written to the phone gallery unless the user explicitly taps "Save image".

## Relationship to existing documents

- [RES-006](../research/RES-006-snap-format-and-growth.md): source of the snap format geometry, export set, and decisions S-1 through S-7.
- [FEAT-008](FEAT-008-in-app-camera.md) revision 2: Part A amends the viewfinder scaling from edge-to-edge `BoxFit.cover` to a fit-to-width 3:4 preview with a centred 1:1 square window, adds drag-to-reframe on the review card, and adds one database column for `cropOffset`.
  All FEAT-008 core rules remain in force: C-1 review after the shot, C-2 front selfies saved as seen, C-3 no gallery import, C-4 no gallery copy unless the user taps "Save image", C-5 no Gala on the capture route, no microphone, and `image_picker` retained as the camera fallback and for the profile avatar.
- [FEAT-003](FEAT-003-clay-keepsake-redesign.md) revision 2: colours (`WarangColors`, `WarangNeutrals`, `WarangKeepsake`), typography (`Bagel Fat One`, `Atkinson Hyperlegible Next`, `Shantell Sans`), clay depth (`ClaySurface`), motion (`WarangMotion`), haptics (`WarangHaptic`), and custom clay icons (`WarangGlyphs`, REQ-005 zero stock `Icons.`) govern all new UI and exported cards.
  S4 (Moment card) gains a primary Share action above Edit and Delete, and C8 (`WarangPolaroid`) renders at 1:1 in `MomentPolaroid` (`lib/features/travel_mode/moment_polaroid.dart:89`).
  FEAT-003's "sharing" out-of-scope note is superseded by this feature once approved; no streaks, scores, or network calls are added.
- [FEAT-004](FEAT-004-places-search-stamps.md) revision 1: offline `PlaceBook` (`lib/data/places/place_book.dart`) supplies locality-level place names (`town`, `province`) and category colours (`PlaceCategories`) for export stamps without network geocoding.
- [FEAT-006](FEAT-006-living-maya.md) revision 1: `lib/features/maya/` is not modified; the Story card may reuse existing `MayaHead` read-only in its background margin (never over the photo or on capture).

## Decisions already made by Len

| ID | Decision | Status and source |
| --- | --- | --- |
| S-1 | Store the full 3:4 original plus a normalised crop offset (Option A). | Confirmed by Len, 2026-12-04. |
| S-2 | Show every snap 1:1 square everywhere inside Warang in v1 (Option A). | Confirmed by Len, 2026-12-04. |
| S-3 | Allow drag-to-reframe along the photo's long axis on review, with no zoom or other editing (Option A). | Confirmed by Len, 2026-12-05. |
| S-4 | Show a small "warang" wordmark in the export bottom margin, on by default, removable for free (Option A). | Confirmed by Len, 2026-12-05. |
| S-5 | Show locality-level place and date on exports by default, with a gentle "I-share pag-uwi?" note for same-day snaps (Option A). | Confirmed by Len, 2026-12-05. |
| S-6 | Ship on-device share-out straight after the snap format change (Option A). | Confirmed by Len, 2026-12-05. |
| S-7 | Story card includes `"Bawat lakad, may tatak."` as a free toggle, on by default (Option A). | Confirmed by Len, 2026-12-05. |
| FEAT-008 C-3 / C-4 / C-5 | No gallery import, no gallery copy except explicit "Save image", no microphone, Gala never on the capture route. | Confirmed by Len, 2026-11-30 and 2026-12-05. |
| S-8 (r2) | Switch `CameraxCaptureCamera` to `ResolutionPreset.max`, and downscale >30 MP captures via subsampled decode to 2000 px long edge instead of rejecting, keeping a hard memory guard. | Confirmed by Len, 2026-12-05 chat approval. |
| S-9 (r2) | Export cards always use warm off-white `#FBFAF5` in both themes (the frame is the brand mark); Story background stays photo-tinted; only `ShareSnapSheet` chrome follows light/dark theme. | Confirmed by Len, 2026-12-05 chat approval. |

## Scope and non-goals

In scope, Part A (Warang snap):

- Square 1:1 viewfinder window across a fit-to-width 3:4 camera preview (portrait) and fit-to-height 4:3 preview (landscape), with dark masks framing the 1:1 window.
- Native 4:3 sensor capture in `CameraxCaptureCamera` (`ResolutionPreset.max`) plus subsampled downscaling in `PhotoStore` for oversized (>30 MP, e.g. 50 MP phone sensors) captures up to a hard memory guard, while handling any actual image ratio cleanly.
- Drag-to-reframe along the long axis on the review screen (no zoom, no rotation, no filters), working identically for in-app captures and `image_picker` fallback photos.
- One database schema migration (version 3 to 4) adding `cropOffset` to `Photos`, defaulting existing rows to `0.0` (centre).
- Storing the full orientation-baked original (capped at 2000 px long edge, JPEG quality 85) plus a cropped 600 px square thumbnail at `thumbRelPath`.
- Rendering every moment photo 1:1 square across the app (map pins, moment view, trips shelf, trip detail, search results).

In scope, Part B (Share-out):

- Share button on the moment card opening a Warang share sheet (`ShareSnapSheet`).
- On-device pixel rendering (`RepaintBoundary` to `ui.Image` to JPEG or PNG in an isolate) for four formats: Feed card (`1080x1350` JPEG), Story card (`1080x1920` JPEG), Photo only (`1080x1080` JPEG), and transparent Sticker (`640x800` PNG).
- Per-export free toggles for place, date, wordmark, and Story tagline, plus the same-day `"I-share pag-uwi?"` note.
- Offline locality-level place lookup via `PlaceBook` (never raw coordinates).
- Sharing rendered temporary files through the Android share sheet via `share_plus` behind a testable seam (`SnapSharer`).
- Explicit opt-in "Save image" action writing the rendered EXIF-free export to the phone's Pictures/Warang gallery via native Android `MediaStore` (`SnapGallerySaver`), with zero extra pub dependencies and zero storage permission on Android 10+.
- Zero EXIF or GPS metadata in every exported and saved file; original stored photo is never shared.
- Two new clay glyphs (`share` and `save`) generated through `design/icons/build_icons.py`.

Out of scope:

- Instagram Stories direct intent button (`com.instagram.share.ADD_TO_STORY`, requires Meta App ID registration by Len first).
- Yearly or trip recaps ("Taon ng Lakad").
- Android home-screen widgets and local notifications ("Noong araw na ito").
- Paid or seasonal frame packs and printed card ordering.
- Gallery photo import, photo filters, zoom/pinch reframing, or cropping saved moments after creation.
- Any network call, analytics, cloud upload, or edits to `lib/features/tour/`, `lib/features/maya/`, or `lib/app/shell/`.

## User flows

### F1. Shoot a Warang snap

1. The user releases the capture button and `CaptureScreen` opens the black viewfinder immediately (preserving FEAT-003 REQ-008).
2. Once ready, the live camera preview fades in fitted to the square window's width in portrait (showing the full 3:4 frame width with top and bottom bands dimmed under dark masks) or fitted to the square window's height in landscape (with left and right bands dimmed).
3. A subtle 1 px light hairline marks the exact 1:1 square crop window in the centre of the preview.
4. Close, flash, zoom chips, shutter, and flip pills sit in the dimmed areas outside the square window and never shift when the camera becomes ready.
5. Tap-to-focus maps taps inside the preview rect directly into normalized `[0, 1] x [0, 1]` sensor coordinates; pinch-to-zoom and zoom chips behave as in FEAT-008.
6. Releasing the shutter plays `lightImpact`, flashes the square window only (skipped under reduced motion), captures the full 3:4 still, and stops the camera immediately.

### F2. Reframe on review and save

1. The frozen square develops into the framed 1:1 Warang snap on the review screen with `WarangMotion.slide` (cut under reduced motion), starting at `cropOffset = 0.0` (matching the viewfinder window).
2. For non-square photos (such as 3:4 portrait or 4:3 landscape, from either the in-app camera or the `image_picker` fallback), a subtle Taglish hint below the frame tells the user they can drag to reframe.
3. Dragging vertically on a portrait photo (or horizontally on a landscape photo) moves the image 1:1 with the finger inside the 1:1 frame, clamped strictly to the photo edges (`cropOffset` in `[-1.0, 1.0]`), with no zoom and no gesture fight against the surrounding scroll view.
4. Tapping Retake resets `cropOffset` to `0.0`, deletes the temp file, and returns to the live viewfinder (or reopens `image_picker` when on the fallback path).
5. Tapping Save stores the full orientation-baked original (up to 2000 px long edge), writes a cropped 600x600 square thumbnail for `cropOffset`, persists `cropOffset` on the `Photos` row, deletes the temp capture file, plays `mediumImpact`, shrinks the snap into its map pin, and returns to the map.

### F3. View Warang snaps everywhere in the app

1. Every moment photo displays as a 1:1 square matching its stored `cropOffset`:
   - Moment card (`MomentPolaroid`): 1:1 square frame using the full original aligned by `cropOffset`.
   - Map pins (`WarangPhotoPin` in `WarangMap` and `_PlacementPin`): circular crop of the 600x600 square thumbnail (or full image aligned by `cropOffset` if thumbnail is absent).
   - Trips shelf (`_Fan` and `TripShelfCard`), Trip detail (header cover and two-column `_MomentPrint` grid), and Search (`_ResultRow`): 1:1 square frames using `MomentPhoto` with the 600x600 square thumbnail and `cropOffset` alignment fallback.
   - Stamp book (`YouSheet` stamps strip and `StampPageSheet`): does not render moment photos today; tapping a visited place row opens the map focused on that place's square pins and square moment cards.
2. Existing moments saved before FEAT-009 have `cropOffset = 0.0` and open unchanged as centre-cropped squares.

### F4. Share a Warang snap

1. The user opens a moment card on the map and taps the primary `I-share` button.
2. `ShareSnapSheet` rises as a C9 clay sheet showing:
   - A live scaled preview of the currently selected export format.
   - Four format chips (`Feed 4:5`, `Story 9:16`, `Photo lang 1:1`, `Sticker PNG`), defaulting to `Feed 4:5`.
   - If the moment was captured today (same local calendar date as `clockProvider`), a calm, non-blocking clay note: `"I-share pag-uwi?"` with guidance to post when home or turn off the place stamp.
   - Free toggle chips (`WarangChip` with checkmark and `WarangHaptic.selection`): `Lugar` (on by default when a locality is resolved; disabled with helper note when unavailable), `Petsa` (on by default for framed formats), `Warang mark` (on by default for framed formats), and `"Bawat lakad, may tatak."` (shown and on by default when `Story 9:16` is selected).
   - Primary button `I-share` and secondary button `Save image`.
3. Tapping `I-share` renders the selected card off-screen at its exact target pixel size, encodes it in a background isolate with zero EXIF/GPS into the app temp folder (`<temp>/warang_share/`), and hands only that temp file to the Android share sheet via `SnapSharer`.
4. The original stored file in `warang/photos/` is never passed to the share sheet.

### F5. Explicit "Save image"

1. Inside `ShareSnapSheet`, tapping `Save image` renders the exact same EXIF-free export bytes and writes them to the phone's gallery (`Pictures/Warang/`) through `SnapGallerySaver`.
2. On Android 10+ (API 29+), `MediaStore` saves the file without requesting any storage permission.
3. On success, a Warang snackbar confirms `"Na-save na sa gallery."` (and `WarangHaptic.medium` plays).
4. On Android 9 or lower (API 24-28, where `WRITE_EXTERNAL_STORAGE` is stripped from the manifest), `Save image` does not crash or ask for removed permissions; it shows a clear fallback message inviting the user to use `I-share` instead.

### F6. Error, empty, offline, reduced motion, and accessibility states

- Missing or unreadable photo file: Share button is disabled on moments without a photo; if rendering fails mid-export, the sheet stays open and shows a retryable error snackbar without leaving partial files behind.
- Moment without a place or coordinates: `Lugar` toggle is inactive and no place stamp is drawn; raw coordinates are never rendered on any export.
- Offline operation: all locality lookups use the bundled `PlaceBook` SQLite file; no network call is ever attempted.
- Reduced motion (`MediaQuery.disableAnimations`): no viewfinder flash, cut instead of develop transition, sheet fades cleanly, no spring bounce on format preview switch.
- Accessibility: every control has a >= 48 dp touch target, explicit semantic label, WCAG 2.2 AA contrast in light and dark themes, and reflows without clipping at 200% text scale.

## Screen design and export geometry

### Viewfinder (Part A)

- Black backdrop in both themes.
- Portrait (`width <= height`): square window side `S = min(width, height)` centred in the safe area; live preview sized `(S, S * sensorRatio)` centred behind the square window (`fit: BoxFit.contain` / exact sized box, never `BoxFit.cover`).
- Landscape (`width > height`): square window side `S = min(width, height)` centred vertically (shifted away from the side control strip only if space allows, or centred on the preview); live preview sized `(S * sensorRatio, S)` centred behind the square window.
- Outside the 1:1 square window: semi-opaque black mask (`62%` black over the out-of-square preview bands, solid black beyond the preview) plus a subtle 1 px white (`45%` alpha) square frame border so the user sees both the exact square crop and surrounding context.
- Controls keep FEAT-008's layout, clay pills, 76 dp amber shutter, zoom chips, and TalkBack order (`Close`, `Flash`, `Zoom`, `Shutter`, `Flip`).

### Review card (Part A)

- Displays the captured photo inside a 1:1 `AspectRatio(aspectRatio: 1)` clay print frame (`WarangPolaroid`-style `surfaceRaised` border, `WarangRadius.photo` inner corners, no text or filter over the photo).
- Retake and Close `ViewfinderPill` controls sit cleanly above the frame (not covering the photo, or in the top bar) so dragging near the top of the square never collides with buttons.
- Below the square frame: subtle hint `"I-drag para ayusin"` (only when the photo is non-square and reframable), followed by the existing place stamp, trip chip, nearby place suggestion, caption field, and Save button.

### Export cards (Part B)

All four formats share one frame-geometry helper so the proportions are identical everywhere, and every exported card always uses the warm off-white `#FBFAF5` (`WarangColors.lightSurface`) clay frame and light-mode ink/keepsake tokens regardless of app theme, because the warm off-white frame is Warang's brand mark (S-9).
Only `ShareSnapSheet` chrome adapts to the active light or dark theme; the Story card background stays softly photo-tinted over warm off-white `WarangColors.lightGround` (`#F1EFE7`) so dark ink always meets WCAG 2.2 AA contrast.
No word `"Polaroid"`, `"Instax"`, or `"passport"` ever appears in UI copy or on any exported card.

| Format | Pixel size | File type | Exact layout geometry |
| --- | --- | --- | --- |
| Feed card (`feed`) | `1080 x 1350` (4:5) | JPEG (q=90, no EXIF) | `60 px` top, left, and right border; `960 x 960 px` square photo (`18 px` rounded corners, flat, cropped with `cropOffset`); `330 px` bottom margin with handwritten caption (`Shantell Sans`, up to 2 lines), optional date (`Atkinson Hyperlegible Next`, sentence case), and optional small `"warang"` wordmark (`Bagel Fat One`) at bottom right; optional tilted clay place stamp (category colour or `dagat`, locality text only, never coordinates) overlapping the photo's lower-right corner and the top edge of the bottom margin. |
| Story card (`story`) | `1080 x 1920` (9:16) | JPEG (q=90, no EXIF) | Full-bleed clay background softly tinted from the photo's average colour blended into theme `ground` (preserving >= 4.5:1 text contrast); framed snap at exact 4:5 proportions (`864 x 1080 px`: `48 px` border, `768 px` square photo, `264 px` bottom margin) positioned in the upper-middle safe area (`top >= 220 px`); below the card: brag line (`"Ika-N na tatak"` or `"Unang tatak"`), optional `"Bawat lakad, may tatak."` tagline toggle (`Shantell Sans`), and subtle `"warang"` mark in the bottom safe area (`bottom >= 220 px`); optional small Gala head peeking quietly from the background corner outside the card (never over the photo). |
| Photo only (`photoOnly`) | `1080 x 1080` (1:1) | JPEG (q=90, no EXIF) | Full-bleed `1080 x 1080 px` square photo cropped with `cropOffset`, flat with no filter or border; optional small tilted clay place stamp in the lower-right safe corner when `showPlace` is on and a locality exists. |
| Transparent sticker (`sticker`) | `640 x 800` (4:5) | PNG (RGBA, transparent background, no EXIF) | Transparent canvas (`alpha = 0` corners) containing the framed snap scaled to exact 4:5 proportions (`576 x 720 px` card with `32 px` border, `512 px` photo, `176 px` bottom margin, inside `640 x 800` so the soft clay drop shadow and tilted place stamp overhang never clip at canvas edges). |

### Copy table (Taglish matching Warang's tone)

Every user-visible string avoids `"Polaroid"`, `"Instax"`, and `"passport"`.

| Where | Copy | Semantic label / notes |
| --- | --- | --- |
| Review reframe hint | `I-drag para ayusin ang kuha` | Shown only when photo is non-square (`width != height`). |
| Moment card share button | `I-share` | `Share this snap` |
| Share sheet title | `I-share ang Warang snap` | Heading (`titleS`). |
| Format chip: Feed | `Feed 4:5` | `Feed card, 4 by 5 framed snap` |
| Format chip: Story | `Story 9:16` | `Story card, 9 by 16 vertical` |
| Format chip: Photo only | `Photo lang` | `Photo only, 1 by 1 square` |
| Format chip: Sticker | `Sticker` | `Transparent sticker PNG` |
| Same-day privacy note title | `I-share pag-uwi?` | Shown only when `capturedAt` is today (local calendar day). |
| Same-day privacy note body | `Kuha ito ngayon. Mas ligtas mag-post pag nakauwi ka na, o i-off muna ang lugar.` | Calm reminder, never blocks sharing. |
| Toggle chip: Place | `Lugar` | `Show locality stamp on export` |
| Toggle chip: Date | `Petsa` | `Show date on export` |
| Toggle chip: Wordmark | `Warang mark` | `Show warang wordmark on export` |
| Toggle chip: Story tagline | `Bawat lakad, may tatak.` | `Show tagline on Story card` (Story format only). |
| No-locality helper note | `Walang lugar para sa snap na ito.` | Shown when moment has no resolved locality. |
| Primary action | `I-share` (`Inihahanda...` while rendering) | `Share exported image` |
| Secondary action | `Save image` (`Sine-save...` while saving) | `Save exported image to gallery` |
| Save success snackbar | `Na-save na sa gallery.` | Shown after explicit `Save image` succeeds. |
| Save unsupported (API < 29) | `Gamitin ang I-share para ma-save sa phone na ito.` | Graceful fallback on Android 9 and below. |
| Export error snackbar | `Hindi ma-export ang snap. Subukan ulit.` | Retryable error, sheet stays open. |
| Story brag line (1st moment) | `Unang tatak` | Shown on Story card when moment ordinal is 1. |
| Story brag line (Nth moment) | `Ika-{n} na tatak` | Chronological 1-based ordinal of the moment. |
| Story tagline | `Bawat lakad, may tatak.` | Optional toggle, on by default (S-7). |

## Requirements and acceptance criteria

| ID | Required behavior | Observable pass/fail criterion |
| --- | --- | --- |
| REQ-001 | Square viewfinder window over fit-to-width 3:4 preview. | Widget test on `Viewfinder` in portrait (`390x844`) and landscape (`844x390`) asserts the preview is fitted to the square window short side (not `BoxFit.cover` filling the tall viewport), the centred 1:1 window spans full width in portrait and full height in landscape, and dark masks cover areas outside the square. |
| REQ-002 | CameraX captures native 4:3 sensor frames and `PhotoStore` safely downscales >30 MP shots. | `CameraxCaptureCamera` uses `ResolutionPreset.max`; `PhotoStore` downscales oversized >30 MP captures via subsampled decode (`ui.instantiateImageCodec` with `targetWidth`/`targetHeight`, or equivalent) to 2000 px long edge instead of rejecting while enforcing a hard memory guard (`200 MP`); unit test verifies a synthetic >30 MP JPEG downscales cleanly and an over-guard image is rejected; device check reports real dimensions, shutter time, and viewfinder-to-crop match. |
| REQ-003 | Drag-to-reframe on review with no zoom. | Unit tests on `snap_crop.dart` verify `cropOffset` math (`[-1.0, 1.0]`), pixel crop rects, and 1:1 drag deltas for portrait, landscape, and square images; widget test drags the review frame vertically on a portrait shot and horizontally on a landscape shot and verifies persisted `cropOffset` changes and Retake resets it to `0.0`. |
| REQ-004 | Fallback `image_picker` photos get identical square framing and reframe. | Widget test using `cameraPickerProvider` fallback lands on the 1:1 square review, allows drag-to-reframe, and saves the adjusted `cropOffset` and 600 px square thumbnail. |
| REQ-005 | Single database migration from schema 3 to 4. | `WarangDatabase.schemaVersion == 4`; `Photos` gains only `cropOffset` (`crop_offset REAL NOT NULL DEFAULT 0.0`); migration tests upgrading schema 1, 2, and 3 databases to 4 pass with all existing moments intact and `cropOffset == 0.0`. |
| REQ-006 | Full original plus ~600 px square thumbnail stored on disk. | `PhotoStore` tests confirm `importPhotoAsset(..., cropOffset: ...)` saves the full orientation-baked original (<= 2000 px long edge, JPEG quality 85) at `relPath` and a `600x600` (or `min(w, h)` when smaller) cropped square JPEG matching `cropOffset` at `thumbRelPath`. |
| REQ-007 | Square display everywhere in Warang. | `MomentPolaroid` uses `photoAspectRatio: 1` and `snapAlignment(...)`; `MomentPhoto` and `WarangPhotoPin` apply `snapAlignment(...)`; widget tests and goldens confirm square rendering on moment view, trips shelf, trip detail, search, and pins, and legacy `cropOffset == 0.0` moments open unchanged. |
| REQ-008 | Exact pixel dimensions for all four exports. | Renderer tests produce and decode actual image bytes asserting: `feed` is `1080x1350` JPEG, `story` is `1080x1920` JPEG, `photoOnly` is `1080x1080` JPEG, and `sticker` is `640x800` PNG with transparent corner pixels (`alpha == 0`). |
| REQ-009 | Exact 4:5 frame geometry from RES-006. | Layout/golden test verifies `feed` at `1080x1350` places the photo at `(60, 60, 960, 960)` with `330 px` bottom margin, and `story` and `sticker` preserve the exact `60:960:330` ratio. |
| REQ-010 | Zero EXIF or GPS metadata on every export, and original never shared. | Export tests take a source JPEG containing real EXIF + GPS APP1 bytes, render all four formats, and assert decoded `exif.isEmpty`, no JPEG `0xFFE1` marker or `GPS` ASCII bytes exist in output, and `FakeSnapSharer` receives only a temp file under `warang_share/`, never `moment.relPath`. |
| REQ-011 | Locality-level place stamp, never coordinates. | Unit tests on `SnapLocalityResolver` verify book places return `town, province`, GPS-only moments resolve nearest `PlaceBook` locality offline, and moments with no locality return `null` (never coordinate strings like `11.969°N`). |
| REQ-012 | Per-export free toggles and same-day `"I-share pag-uwi?"` note. | Widget tests verify `Lugar`, `Petsa`, `Warang mark`, and Story `"Bawat lakad, may tatak."` toggle freely and update the exported card; same-day moments show `"I-share pag-uwi?"` and older moments do not. |
| REQ-013 | Android share sheet and explicit-only `"Save image"`. | Widget tests verify tapping `I-share` calls `SnapSharer.shareFile` and never calls `SnapGallerySaver`; tapping `Save image` calls `SnapGallerySaver.saveImage` with EXIF-free export bytes; capture flow never writes to gallery. |
| REQ-014 | Forbidden brand copy absent from UI. | Test or grep over `lib/` user-facing strings verifies zero occurrences of `"Polaroid"`, `"Instax"`, or `"passport"` in UI copy, and zero `Icons.` stock Material icons (FEAT-003 REQ-005). |
| REQ-015 | No network, no analytics, minimal permissions and dependencies. | Only `share_plus` is added to `pubspec.yaml` (documented in `HANDOFF.md`); merged Android manifest keeps `RECORD_AUDIO`, `WRITE_EXTERNAL_STORAGE`, and `READ_EXTERNAL_STORAGE` removed and adds no new dangerous permissions. |
| REQ-016 | Accessibility, 200% text scale, and reduced motion. | Widget tests verify >= 48 dp tap targets, semantic labels, WCAG AA contrast on warm off-white export cards and light/dark share sheet chrome, no overflow at 200% text scale, and reduced-motion compliance. |
| REQ-017 | Visual goldens for Part A, export cards, and share sheet. | Goldens exist and are visually reviewed for updated viewfinder/review/moment views in light and dark (Part A), all four warm off-white `#FBFAF5` export cards (`feed`, `story`, `photoOnly`, `sticker`) rendered once (light), and `ShareSnapSheet` in both light and dark themes (Part B). |
| REQ-018 | Scoped edits only. | `git diff` confirms zero edits in `lib/features/tour/`, `lib/features/maya/`, and `lib/app/shell/`. |

## Data, schema migration, and interfaces

### Database schema change (v3 to v4)

Observed current schema: `WarangDatabase.schemaVersion` is `3` (`lib/data/db/database.dart:36`), and `Photos` (`lib/data/db/tables.dart:80-96`) already stores `relPath` (`lib/data/db/tables.dart:83`) and `thumbRelPath` (`lib/data/db/tables.dart:84`).

Change:

- Increment `WarangDatabase.schemaVersion` from `3` to `4`.
- Add one column to `Photos`:
  `RealColumn get cropOffset => real().withDefault(const Constant(0.0))();`
- Add migration step in `WarangDatabase.migration.onUpgrade`:
  `if (from < 4) { await transaction(() async { await m.addColumn(photos, photos.cropOffset); }); }`
- Update `PhotosDao._photoFromRow` (`lib/data/db/daos.dart:285-298`), `Moment` (`lib/core/models.dart:87-135`), and `WarangRepository` (`lib/data/repository.dart:103-245`, `lib/data/repository.dart:763-835`) to read and write `cropOffset` (clamped to `[-1.0, 1.0]`, defaulting to `0.0`).
- Regenerate `lib/data/db/database.g.dart` and `lib/data/db/daos.g.dart` via `dart run build_runner build --delete-conflicting-outputs` (never hand-edited).

### Crop-offset mathematics (`lib/core/snap_crop.dart`)

- `cropOffset` is a finite `double` clamped to `[-1.0, 1.0]` along the image's longer axis (`0.0` = centre, `-1.0` = top edge in portrait / left edge in landscape, `+1.0` = bottom edge in portrait / right edge in landscape).
- For an orientation-baked image of pixel size `(width, height)`:
  - Square side `side = min(width, height)`.
  - Portrait (`height > width`): `left = 0`, `top = ((cropOffset + 1.0) * 0.5 * (height - side)).round().clamp(0, height - side)`.
  - Landscape (`width > height`): `top = 0`, `left = ((cropOffset + 1.0) * 0.5 * (width - side)).round().clamp(0, width - side)`.
  - Square (`width == height`): `left = 0`, `top = 0`.
- Flutter display alignment (`snapAlignment(width, height, cropOffset)`):
  - Portrait (`height > width`): `Alignment(0.0, cropOffset.clamp(-1.0, 1.0))`.
  - Landscape (`width > height`): `Alignment(cropOffset.clamp(-1.0, 1.0), 0.0)`.
  - Square or unknown (`width <= 0 || height <= 0`): `Alignment.center`.
- Drag-to-reframe delta (`applyReframeDrag`):
  - For a square viewport of side `S` displaying an image of `(width, height)`:
    - `slack = height > width ? S * (height / width - 1.0) : (width > height ? S * (width / height - 1.0) : 0.0)`.
    - When `slack > 0`, finger displacement `deltaPx` along the long axis updates `cropOffset` by `(-2.0 * deltaPx / slack)`, clamped to `[-1.0, 1.0]`.

### PhotoStore update (`lib/data/files/photo_store.dart`)

- `importPhotoAsset(File source, {double cropOffset = 0.0, DateTime? now})` and `storeBytesAsset(Uint8List bytes, {double cropOffset = 0.0, DateTime? now})` keep the full orientation-baked original capped at `maxLongEdge = 2000` (JPEG quality 85).
- Oversized valid captures above `_maxImagePixels` (30 MP, common on 50 MP PH Android sensors) up to a hard memory guard (`_hardMaxImagePixels = 200 * 1000 * 1000`, 200 MP) are decoded via subsampled native decode (`ui.instantiateImageCodec` with `targetWidth` or `targetHeight` capped to `maxLongEdge = 2000`, or equivalent) instead of being rejected, keeping decoded memory small while rejecting corrupt or >200 MP headers before full decode.
- Thumbnail generation crops the normalized image with `computeSquareCropRect(width, height, cropOffset)` and resizes the square to `squareThumbnailEdge = 600` (or keeps `side` if `side < 600`), encoded at JPEG quality 85 to `thumbRelPath`.

### Locality lookup (`lib/data/places/place_book.dart` and `lib/features/share/snap_locality_resolver.dart`)

- Add `PlaceBook.byOsmRef(String osmRef)` and `PlaceBook.nearestLocality(LatLng point, {double maxRadiusMetres = 25000})` using the existing read-only `places` table (`town`, `province`, `category`, `lat`, `lon`).
- Resolution priority:
  1. Linked book place (`place.source == 'book'`, `sourceRef != null`) -> `bookPlace.locationSubtitle` (or `"${bookPlace.name}, ${bookPlace.province}"` for `category == 'town'`).
  2. Moment coordinates (`latitude`, `longitude`) -> nearest `PlaceBook` entry within 25 km with non-empty `locationSubtitle`.
  3. Trip broad place (`trip.place`) if non-empty.
  4. User-typed place name (`place.source == 'user'`) only if non-empty and not matching a coordinate pattern.
  5. Otherwise `null` (omit place stamp; never show coordinates).

### Export renderer, share seam, and gallery saver

- `SnapExportRenderer` (`lib/features/share/snap_export_renderer.dart`): mounts the target export widget at its exact logical/pixel size inside an off-screen `RepaintBoundary` (or `PipelineOwner` render pipeline so it never flickers on screen), captures `ui.Image`, reads raw RGBA bytes, and encodes JPEG (`quality: 90`) or PNG inside `Isolate.run` so zero EXIF/GPS bytes can exist.
- `SnapSharer` (`lib/app/share/snap_sharer.dart`, provider `snapSharerProvider`): wraps `share_plus` (`SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: mimeType)]))`); overridden by `FakeSnapSharer` in tests.
- `SnapGallerySaver` (`lib/app/share/snap_gallery_saver.dart`, provider `snapGallerySaverProvider`): invokes `MethodChannel('ph.warang.app/gallery_saver')` implemented in `android/app/src/main/kotlin/ph/warang/app/MainActivity.kt` using `MediaStore.Images.Media.EXTERNAL_CONTENT_URI` on API 29+ (`Pictures/Warang`); returns unsupported on API < 29 without requesting storage permissions.

## Quality constraints

- Offline-first: zero network calls, zero analytics, zero telemetry.
- Privacy: EXIF and GPS stripped on every export and gallery save; original stored file never leaves the app's private directory; temp export files under `<temp>/warang_share/` are swept before each new export.
- Performance: image encoding and average-colour sampling run off the UI isolate (`Isolate.run`); square thumbnails (`600x600`) keep shelf, trip detail, search, and pin grids fast and crisp.
- Accessibility and themes: full light and dark theme support, WCAG 2.2 AA contrast on every card and control, >= 48 dp touch targets, TalkBack labels, 200% text scaling, and reduced motion.
- Clay icon hygiene: `share` and `save` glyphs are built via `design/icons/build_icons.py` + `fantasticon`; zero stock Material `Icons.`.

## Observed facts, assumptions, and notes for Len

Observed facts from the current `master` (`a828c5b`) codebase and SDK:

- `WarangDatabase.schemaVersion` is `3` (`lib/data/db/database.dart:36`) and `Photos` already has `thumbRelPath` (`lib/data/db/tables.dart:84`).
- `PhotoStore.thumbnailLongEdge` is currently `320` (`lib/data/files/photo_store.dart:45`), and `_maxImagePixels` is `30 * 1000 * 1000` (`lib/data/files/photo_store.dart:12`).
- `MomentPolaroid` currently passes `photoAspectRatio: 4 / 3` (`lib/features/travel_mode/moment_polaroid.dart:89`), while `WarangPolaroid` already defaults `photoAspectRatio` to `1` (`lib/app/theme/clay_components.dart:982`).
- `CameraxCaptureCamera` currently uses `ResolutionPreset.veryHigh` (`lib/app/camera/camerax_capture_camera.dart:150`).
  In the installed plugin source `camera_android_camerax-0.7.6+2/lib/src/android_camera_camerax.dart:1655-1668`, `ResolutionPreset.veryHigh` explicitly requests `1920x1080` at `AspectRatio.ratio16To9`, whereas `ResolutionPreset.max` uses `ResolutionStrategy.highestAvailableStrategy` without forcing 16:9 so CameraX selects the sensor's native 4:3 (3:4 portrait) frame.
- `YouSheet` (`lib/app/shell/you_sheet.dart`) and `StampPageSheet` (`lib/features/stamps/stamp_page_sheet.dart`) do not display moment photos today.
- `AndroidManifest.xml` (`android/app/src/main/AndroidManifest.xml:7-9`) explicitly strips `RECORD_AUDIO`, `WRITE_EXTERNAL_STORAGE`, and `READ_EXTERNAL_STORAGE` via `tools:node="remove"`.

Assumptions to verify at the Part A device stop:

- Real captured dimensions, shutter-to-review time, and memory stability under `ResolutionPreset.max` on Len's Android phone.
- Preview-to-capture framing and EXIF orientation match the 1:1 square window in portrait and landscape for both front and back cameras.

## Readiness

Approved by Len on 2026-12-05 (Asia/Manila) with revision 2 updates (S-8 `ResolutionPreset.max` + >30 MP subsampled decode with hard memory guard; S-9 warm off-white `#FBFAF5` export cards in both themes, light/dark `ShareSnapSheet` chrome).
The build plan is [docs/plans/FEAT-009-implementation.md](../plans/FEAT-009-implementation.md) revision 2.

New names: `cropOffset`, `crop_offset`, `snap_crop`, `snapAlignment`, `applyReframeDrag`, `computeSquareCropRect`, `deltaPx`, `squareThumbnailEdge`, `_hardMaxImagePixels`, `byOsmRef`, `nearestLocality`, `maxRadiusMetres`, `ShareSnapSheet`, `SnapExportFormat`, `SnapExportOptions`, `SnapExportInput`, `SnapExportResult`, `SnapExportRenderer`, `SnapLocalityResolver`, `SnapSharer`, `shareFile`, `snapSharerProvider`, `FakeSnapSharer`, `SnapGallerySaver`, `saveImage`, `snapGallerySaverProvider`, `warang_share`, `photoOnly`
External names: `share_plus`, `SharePlus`, `ShareParams`, `MediaStore`, `ResolutionPreset`, `AspectRatio`, `ResolutionStrategy`, `highestAvailableStrategy`, `ratio16To9`, `RepaintBoundary`, `PipelineOwner`, `MethodChannel`, `EXTERNAL_CONTENT_URI`, `ADD_TO_STORY`, `fantasticon`, `build_runner`, `RECORD_AUDIO`, `WRITE_EXTERNAL_STORAGE`, `READ_EXTERNAL_STORAGE`, `instantiateImageCodec`, `targetWidth`, `targetHeight`
