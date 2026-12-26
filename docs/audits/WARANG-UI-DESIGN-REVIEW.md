Method: Impeccable native design review using Flutter source, project specifications, UI fixtures, and live Android emulator checks. The web detector does not apply.

# Warang whole-app UI design review

Reviewed: 2026-12-06T13:05:03+08:00 (Asia/Manila).
Updated: 2026-12-06T13:20:00+08:00 (Asia/Manila) - Revision 2 (code-verified triage, spec-authority boundaries, severity recalibration, and prioritized brief fixes).

## Executive verdict

Warang's strongest design decision is to make the map a record of the user's own photographs.
Photo pins, the polaroid frame, trip colours, and Gala make that record feel like a Philippine travel keepsake.
The core constraint is legibility in use: people have to tell whether a photo was saved, whether it has a pin, what kind of search they opened, and how to get back to the collection they were browsing.
Those signals should be as deliberate as the clay treatment.

Keep the warm light and dark palettes, amber shutter, photo-led map, named trip colours, and the restrained use of handwriting.
Prioritize an always understandable dock, visible exits from photo detail, truthful location and offline states, and a recoverable photo review before reworking decorative details.
For the next design pass, use three journeys as the first acceptance gates: **take and save a photo without location**, **find and return from a saved moment**, and **complete both flows at maximum supported text size with a screen reader**.

## Scope and evidence

| Checkout | Role in this review | Evidence of scope |
| --- | --- | --- |
| `Warang-master` at `a828c5b` | Integrated UI baseline for the score and F01-F54 | [Handoff](../../HANDOFF.md), [spec index](../SPEC_INDEX.md), [README](../../README.md), [FEAT-003 visual system](../features/FEAT-003-clay-keepsake-redesign.md), [FEAT-004 places](../features/FEAT-004-places-search-stamps.md), [FEAT-006 Gala](../features/FEAT-006-living-maya.md), [FEAT-008 camera](../features/FEAT-008-in-app-camera.md) |
| `Warang-feat-009` at `ec08abd` | Current Snap Part A prototype on top of `master`, including updated framing, review and square images | [Part A handoff](../../../Warang-feat-009/HANDOFF.md), [Snap specification](../../../Warang-feat-009/docs/features/FEAT-009-warang-snap-and-share.md), [Part A captures](../../../Warang-feat-009/docs/evidence/FEAT-001/feat-009-part-a/) |
| `Warang-feat-005` at `127ca92` | Separate Directions implementation | [Directions specification](../../../Warang-feat-005/docs/features/FEAT-005-directions-to-a-place.md), [Directions captures](../../../Warang-feat-005/docs/evidence/FEAT-001/feat-005-phase-4/) |
| `Warang` at `d5740e4` and supporting worktrees | Older working checkout and historical evidence | [Working checkout handoff](../../../Warang/HANDOFF.md), [first-time tour proposal](../../../Warang/docs/features/FEAT-007-first-time-tour.md), [camera phase evidence](../../../Warang-feat-008/docs/evidence/FEAT-008-verification.md) |

FEAT-007 first-time tour and FEAT-009 Part B sharing are reviewed as design proposals.
Backup, restore and travelbook import/export are future flows in the integrated app's README.
The report covers every implemented route family and the shared components it uses.
Platform-owned dialogs are evaluated at the handoff and return points.
Map, capture, retrieval and settings are Operate surfaces, where task clarity comes first.
News, About and Licences are Read surfaces, where hierarchy, legibility and accurate copy carry the experience.

**Evidence key.** **Source** means the reported layout, copy or branch is present in the Flutter source at the stated revision. **Render** means an existing fixture visually demonstrates it. **Live** means observed on the Snap build in the Android emulator. **Check** means the impact or rendering needs targeted runtime verification. **Spec** means forward-looking feedback on a documented design.

The main visual pass used light and dark captures for onboarding, empty and filled map, markers, photo detail, edit and placement, You, stamps, Trips, Search, News, Settings, About, the place picker and the camera.
The 200% text review used the [FEAT-004 fixture set](../evidence/FEAT-001/feat-004-phase-8-text-2x/).
The camera comparison used the [post-merge light and dark phone and wide fixtures](../evidence/FEAT-001/feat-008-viewfinder-fix/) and the [FEAT-008 verification record](../evidence/FEAT-008-verification.md).
The Snap branch adds a later set of captures at the same baseline plus its crop changes.
Where source and a historical fixture differ, the source establishes the behavior and the image illustrates the layout only.
The flat map and gradient photographs in most fixtures are controlled test content.
The `20_categories` image is a test-only icon catalogue, so clipped text there motivates checks in real category controls and is not logged as a shipped category screen defect.
The PNG fixtures do not establish control hit boxes, focus order, animation timing, actual photo fidelity or map tile legibility.

### Live verification on 2026-12-06

Live observations used the existing FEAT-009 debug APK from the Part A checkout on Android's `sdk_gphone16k_x86_64` emulator at 1080 × 2400 px and 420 dpi, about 411 × 914 logical pixels.
The integrated release APK could not be installed alongside the emulator's existing app signature.
A dedicated temporary Android profile provided fresh data for the debug run.

| Scenario | Observed result |
| --- | --- |
| First run and Map | Entered a test name and reached Map. The first-run map initially showed its plain backing, attribution and capture prompt. Real map tiles rendered later in the session. |
| Recenter with location services off | Tapped Recenter. The map remained in the same state and no recovery text appeared in the sampled UI. |
| Loaded News | Opened all three bundled postcards. The layout presented category, headline, body, date and stamp, and the third card made the travelbook sharing claim in F41. |
| Camera and Save without location | Opened Capture, allowed camera access, took an emulator camera photo and saw a square review with “No location yet” and “Saving to Everyday.” Save returned to Map with “Your first moment! Saved to Everyday.” and no new pin. |
| Reopen the photo | Trips reported one moment and zero places. Everyday opened the saved photo, whose moment card showed Add location. Android Back closed the card onto Map. |
| Large-text dark Map | Set Android font scaling to 2.0 and enabled night mode. The dock kept accessibility node names but dropped all four visual labels. At the sampled zoom, sepia map tiles remained visibly brighter than the dark dock. |

The live run inspected screenshots and UI Automator labels and bounds.
TalkBack, VoiceOver, focus traversal, switch access, physical camera quality and lens behavior, measured performance, offline tile retention, routing requests and every viewport were outside live verification.
The emulator was shut down after the review.

**Priorities.** P0 blocks an essential task entirely, P1 creates significant task difficulty or risk of lost work, P2 causes friction with a practical workaround, and P3 is polish.
The report records **63 findings** across the baseline, feature branches and proposals, with **21 P1**, **41 P2** and **1 P3** (recalibrated in Revision 2 after separating runtime verification gates and low-frequency hardening from established task-blocking defects).
No P0 was established in the evidence reviewed.

**Authority key.** **Bug / copy** marks a defect or inaccurate copy fixable within existing approved specifications.
**Spec amendment** marks a change to behavior or visual tokens explicitly approved in `FEAT-003`, `FEAT-004`, `FEAT-005`, `FEAT-008`, or `FEAT-009`, requiring Len's approval before implementation.
**Verification gate** marks a runtime or physical-device check (`Check`) not yet established as a shipped defect.

## Design health score

This is an Impeccable/Nielsen heuristic judgment for the integrated baseline.
The next-point column identifies the changes that would most improve each score.

| # | Heuristic | Score / 4 | What earns the next point |
| --- | --- | ---: | --- |
| 1 | Visibility of system status | 2 | Show save, map availability, and location recovery distinctly (F12-F13, F23). |
| 2 | Match with the real world | 2 | Name the two search jobs and explain trip assignment in terms of the user's next action (F16, F31, F36). |
| 3 | User control and freedom | 2 | Restore the opening context and make dismissal and destructive controls predictable (F03, F18-F21). |
| 4 | Consistency and standards | 3 | Align visual labels, touch targets, focus and close affordances across custom controls and modal surfaces (F03, F05-F07, F18). |
| 5 | Error prevention | 2 | Protect unique captures and dirty edits, and clarify what Save or Confirm commits (F19, F22, F27, F35). |
| 6 | Recognition rather than recall | 2 | Keep destination labels and expose accountless profile, photo navigation and map search scope (F02, F04, F17, F20). |
| 7 | Flexibility and efficiency | 2 | Keep shortcuts for manual placement and optional trip fields while making frequent creation and trip editing easier (F17, F33-F35). |
| 8 | Aesthetic and minimalist design | 3 | Preserve the visual identity while making the map status and photo the strongest elements in their respective views (F10-F11, F24-F25, F44). |
| 9 | Error recognition and recovery | 2 | Separate loading, empty, denied and failed states and preserve the user's work through retries (F01, F12-F13, F38, F42). |
| 10 | Help and documentation | 2 | Offer short, contextual help for map caching, permissions and getting an unplaced moment onto the map (F11-F14, F29, F48, F54). |
| | **Total** | **22 / 40** | **Acceptable** in the Impeccable bands. Prioritize status, recovery and accessibility before visual polish. |

## What already works

- **A recognizable photographic object.** The warm frame, restrained handwritten caption, and small place mark make a single moment feel like a print.
  A zoomed-out photo cluster acts as a memory cue and trip colours add identity.
  The camera stays visually focused on the image.
- **A recognizable capture affordance.** The raised amber shutter is the largest repeated control and sits within reach on the phone dock.
  The viewfinder has explicit Close and Flip controls, with permission, settings and system camera fallback designs.
  The review offers an optional caption and preserves the current photo on save failure.
- **Coherent, humane foundations.** Atkinson Hyperlegible Next handles utilitarian reading, Bagel Fat One carries short display copy, and Shantell Sans gives the photo its handwritten caption.
  Selected chips have a checkmark, deletion of a trip rehomes its moments, and Gala has reduced-motion handling and no punitive streak language.

## Detailed findings and design recommendations

### Launch and first run

#### F01 · P2 · Error recovery · Startup

**Source, check. Defensive hardening.** The first Flutter frame waits for local repository initialization.
Local SQLite initialization failure is a low-frequency edge case rather than an everyday task blocker.
An initialization failure has no in-app recovery UI on the path from `main` to `runApp`.
For a local-only photo library, a prolonged splash or failed launch offers no explanation of whether the collection is safe.
Show a branded, bounded opening state and a recovery message that preserves the library, with a safe retry path.
Also compare the Android launch resource with the white background in the iOS launch storyboard on a cold dark-mode launch.
[Startup](../../lib/main.dart), [iOS storyboard](../../ios/Runner/Base.lproj/LaunchScreen.storyboard)

#### F02 · P2 · Recognition · Onboarding form

**Source, render, live.** The screen has a personable illustration, one name field and one action.
The field uses “What should we call you?” as its placeholder, then loses that visual cue once filled.
At large text the illustration, wordmark and wrapping subtitle push the permission explanation beneath the initial viewport.
Keep the one-field flow, add a persistent short field name, and put one high-value privacy line beside Start.
Let the decorative vertical space shrink first on short or keyboard-constrained viewports.
[Onboarding](../../lib/features/onboarding/onboarding_screen.dart), [200% screenshot](../evidence/FEAT-001/feat-004-phase-8-text-2x/01_onboarding_light.png)

#### F03 · P1 · User control · Phone dock and wide rail

**Source, render, live. Spec amendment (FEAT-003 C1).** The phone dock hides its labels above a 1.6 text scale.
At that exact point, a visual low-vision user must learn the four symbols and distinguish the centre shutter from tab selection.
The dock also disappears with the keyboard and map overlays, while the rail remains in the wide layout branch.
In addition, `WarangRail` in `lib/app/shell/dock.dart` (lines 299-329) fixes each tab to `height: 72` with an unclamped single-line `Text(item.label)`, which risks vertical clipping or overflow at 200% text scale on wide screens.
Keep the destination names available at larger sizes with an adaptive layout and give the selected destination a cue that survives monochrome.
Verify whether the rail should remain available during pin placement and which navigation should take focus when a sheet closes.
[Dock and rail](../../lib/app/shell/dock.dart), [shell](../../lib/app/shell/app_shell.dart), [200% map](../evidence/FEAT-001/feat-004-phase-8-text-2x/02_travel_empty_dark.png)

#### F04 · P2 · Recognition · You entry

**Source, render.** The map avatar opens profile, stamps, settings and About.
The profile face has a useful accessible label, while its visual treatment can read as a decorative map marker or a mascot.
Trips, Search and News have no equivalent entry in the shell.
Label the avatar visibly in the map where space permits and use a consistent, discoverable path to Settings and the stamp collection from core screens.
[You sheet and avatar](../../lib/app/shell/you_sheet.dart), [shell](../../lib/app/shell/app_shell.dart)

### Shared visual system and interaction states

#### F05 · P1 · Consistency · Tap targets

**Source. Spec amendment (FEAT-003 C7).** Interactive `WarangChip` controls have a 36 logical-pixel minimum height as specified in FEAT-003 C7 and go straight into the pressable surface.
Expanding the interactive hit area to 48 dp on Android or 44 pt on iOS while preserving the 36 px visual surface keeps the approved aesthetic.
At a 320 logical-pixel width the fixed dock margins, capture gap and slot insets produce a 47-pixel tab slot.
Large primary buttons, the recenter button and the main map pins already have more comfortable target geometry.
Preserve the compact visible chip and extend its active area to 48 dp on Android or 44 pt on iOS with adequate separation.
Measure filter chips, category and trip selectors, crop controls, the dock and adjacent targets in the actual accessibility tree.
[Chips](../../lib/app/theme/clay_components.dart#L886), [dock geometry](../../lib/app/shell/dock.dart#L72), [Flutter tap target guidance](https://docs.flutter.dev/ui/accessibility/ui-design-and-styling)

#### F06 · P1 · Consistency · Field focus contrast

**Source, measured. Spec amendment (FEAT-003 C5).** FEAT-003 C5 specifies the 2 px amber focus outline, and the light `#E8A020` field focus outline against `#FBFAF5` calculates to **2.12:1** (and **1.92:1** against `lightGround` `#F1EFE7`), below the 3:1 WCAG 2.2 non-text contrast benchmark for a required visual boundary.
The same pair with dark `#221F19` is **7.42:1**.
The neutral boundary on its light and dark surfaces is **3.69:1** and **3.21:1** respectively.
Use a darker amber or a second high-contrast focus edge in light mode and verify the actual adjacent fill and ground in normal, focus, error, disabled and pressed states.
Keep amber itself for prominent actions, where `#231F0E` on `#E8A020` calculates to **7.44:1**.
[Fields](../../lib/app/theme/clay_components.dart#L282), [tokens](../../lib/app/theme/tokens.dart), [W3C non-text contrast](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html)

#### F07 · P1 · Consistency · Accessible field names and errors

**Source, check.** Shared fields place their label and error in sibling Text widgets.
The nested TextField gets hint text but no explicit association with those siblings.
An empty trip name or an edited caption must retain its name and report the relevant error when focus returns.
Give each active field a persistent accessible name and validation announcement, then check initial focus, reading order, clearing, selection and composition with TalkBack and VoiceOver.
[Shared field](../../lib/app/theme/clay_components.dart#L282)

#### F08 · P2 · Aesthetic hierarchy · Clay and typography

**Render, source.** Display, button, body and handwriting roles are coherent, but shadow depth sometimes gives passive cards, search pills and secondary controls similar apparent weight.
Light and dark surface-to-ground token contrast is **1.10:1** and **1.13:1** respectively, so clay depth is a weak cue by itself.
Reserve deeper relief for the primary control and the top layer of an overlay.
Give actionable rows shape, explicit labels or borders, and keep status copy in the body face.
The main ink-to-ground pairs are **14.80:1** light and **15.54:1** dark, with muted ink on surfaces above **5.3:1** in both themes.
These figures are nominal sRGB token ratios, without compositing, antialiasing, photographs or shadow sampling.
[Clay](../../lib/app/theme/clay.dart), [typography](../../lib/app/theme/typography.dart), [palette](../../lib/app/theme/palette.dart), [W3C contrast minimum](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html)

#### F09 · P2 · Platform conventions · Language and formatting

**Source, check.** Map, Trip and Search use predominantly English UI, with Filipino and Aklanon identity in the product and occasional task copy.
The app uses explicit date and 12-hour time patterns for several displays.
Keep the local voice in expressive material and choose a consistent task vocabulary for action, status and error labels.
Test accented place names, mixed-script user captions and long municipality names, and verify time and date conventions against the intended locale and device preferences.
[App](../../lib/app/app.dart), [formatting](../../lib/core/formatting.dart), [About](../../lib/features/settings/about_screen.dart)

### Map, pins, location and place search

#### F10 · P2 · Aesthetic hierarchy · Map overlays

**Source, render, live, check.** The map presents avatar, find-place field, optional filter strip, credit, recenter, dock and shutter around the map.
On the first-use fixture the credits and first-pin speech bubble compete for the same lower zone, especially at 200%.
On the live dark map the overlays adopted the warm black theme and the tiles remained a bright sepia, so the map can dominate a dark screen even with calm chrome.
Keep attribution legible and compliant while reserving the highest-contrast space for the current task or state.
Check labels and photo pins on actual street, shoreline and rural tiles, including daylight and dark appearance.
[Map screen](../../lib/features/travel_mode/travel_mode_screen.dart), [map styling](../../lib/features/map/warang_map.dart), [200% map](../evidence/FEAT-001/feat-004-phase-8-text-2x/02_travel_empty_light.png)

#### F11 · P1 · System status · Empty map versus uncached area

**Source, render, live.** With no tile the general map background is a plain land colour.
“Map not saved here yet” is scoped to the marked-place UI.
A blank area can mean uncached tiles, initial loading, or a genuinely empty memory map.
Keep the image pins accessible and give the base map a small persistent status for unavailable tiles, with the actionable distinction between cached-map availability and the separate offline place index.
Use separate first-photo and no-mapped-moments messages.
[Tile surface and marker status](../../lib/features/map/warang_map.dart#L236), [filled map fixture](../evidence/FEAT-001/feat-006-phase-6/03_travel_filled_light.png)

#### F12 · P1 · Error recovery · Recenter

**Source, live.** Recenter can return silently after disabled or denied access, and the exception path also has no visible feedback.
The rationale “Place moments on your map” describes capture more directly than the requested recenter action.
Provide an immediate locating state, concrete denied and unavailable outcomes, and the appropriate settings or retry action.
Any retained last-known marker should communicate its status where that affects what the user sees.
[Recenter and location](../../lib/features/map/warang_map.dart#L434)

#### F13 · P1 · System status · Captured moment without coordinates

**Source, live.** The post-save shell always selects Map, but a moment without coordinates cannot be centered and lands without a pin.
The save toast names the trip while the map's first-pin prompt is gated on the total moment count.
State explicitly that the photo was saved without a map location and expose a durable “Open moment” or “Place on map” route to the saved photo.
Confirm that existing filters never make a newly captured, pinned photo appear lost.
[Capture return](../../lib/app/shell/app_shell.dart#L47), [save feedback and focus](../../lib/features/travel_mode/travel_mode_screen.dart#L80)

#### F14 · P2 · Recognition · Clusters, overlapping pins and current position

**Source, render.** Count clusters and photo pins have distinct silhouettes and semantic labels.
At maximum zoom a cluster opens its newest moment although the semantic label describes zooming, and close overlaps reduce direct access to other photos.
Label the action according to its actual state and expose the cluster's moments through a visible list or carousel with an item count.
Keep the current-location symbol, the selected pin and the place-search marker distinguishable without hue.
[Cluster handling](../../lib/features/map/warang_map.dart#L345), [pins fixture](../evidence/FEAT-001/feat-006-phase-6/16_map_pins_dark.png)

#### F15 · P2 · System status · Category filters

**Source, render.** The horizontal filter strip only becomes available once enough categories are represented in saved moments.
The check and All options work, while weak scroll affordance and context-dependent appearance make filters easy to overlook or forget.
Keep the active scope visible, make overflow discoverable, show an undoable “Reset filter” in empty outcomes and verify placement, type scaling and newly saved moments under an active filter.
[Map filter](../../lib/features/travel_mode/travel_mode_screen.dart#L766), [filter fixture](../evidence/FEAT-001/feat-006-phase-6/26_map_filter_light.png)

#### F16 · P1 · Match with real world · Two kinds of search

**Source, render.** “Find a place” searches a bundled Philippine place index, while the Search tab returns the user's saved photos.
The map pill and dock Search sit on the same view, both with magnifiers.
Name the tab or its heading “Search moments” and the map action “Find a place.”
Show the scope near the field, especially as the hint disappears, and make the selected place marker's temporary status legible.
[Search tab](../../lib/features/search/search_tab_screen.dart#L67), [map place picker](../../lib/features/travel_mode/travel_mode_screen.dart#L222)

#### F17 · P2 · Recognition · Place picker, custom place and selection

**Source, render.** Nearby, Your places, and Places are sensible groups, and the picker has preparation and failure feedback.
Rows can still be hard to tell apart when names and municipality lines truncate, and “No place” sits at the bottom of results when allowed.
Show full locality for same-name choices, preserve the typed query while retrying, and put optional “Remove place” in a stable position where clearing an existing assignment makes sense.
Use a two-line row at large text and communicate whether a result is a saved custom place or a catalogue place.
[Place picker](../../lib/features/places/place_picker_sheet.dart#L212), [picker at 200%](../evidence/FEAT-001/feat-004-phase-8-text-2x/22_place_picker_typing_light.png)

### Moment, edit, delete and placement

#### F18 · P1 · User control · Close moment

**Source, render, live.** The moment sheet's handle supplies an accessibility tap action and a physical downward drag.
The physical gesture detector on the handle has no tap handler, and the visual header has no explicit close button.
Some users will tap the short line as though it is a close control and see no change.
Add a visible, consistently positioned Close action, preserve the drag and Back gestures, and return focus to the originating pin or list row.
[Moment handle](../../lib/features/travel_mode/travel_mode_screen.dart#L957), [open moment](../evidence/FEAT-001/feat-006-phase-6/04_moment_open_light.png)

#### F19 · P2 · Error prevention · Delete moment

**Source. Spec amendment (FEAT-003 S4, C12).** The moment card gives Delete a prominent coral button.
Side-by-side Edit and Delete buttons with an Undo toast follow an approved FEAT-003 pattern, where the map handler immediately removes the record from view and offers a six-second Undo toast.
A brief toast is a fragile recovery surface for a unique photo when the user is distracted, reading slowly or using a screen reader.
Prefer extending Undo accessibility, duration, and button spacing before introducing a modal confirmation dialog, and verify recoverability after long reading, backgrounding and repeated deletion.
A failed delete or restore should preserve the current view and surface a retry.
[Delete action](../../lib/features/travel_mode/travel_mode_screen.dart#L137), [card buttons](../../lib/features/travel_mode/travel_mode_screen.dart#L1070)

#### F20 · P2 · Recognition · Browse adjacent moments

**Source.** Horizontal swipe advances chronologically across pinned moments; the gesture requires a velocity threshold and has no visible directional controls or position indicator.
Browsing from a specific trip can encounter a photo from another trip.
Expose previous and next actions with descriptive labels, name the current browsing scope, indicate the end of a collection, and keep the original swipe as an accelerator.
[Moment swipe](../../lib/features/travel_mode/travel_mode_screen.dart#L155)

#### F21 · P1 · User control · Return to the originating collection

**Source, live.** Trip photo and Search result actions pop routes to the first route, switch to Map and open the photo.
That clears the trip detail route from the Back stack and makes resuming the original list less obvious.
In the emulator, the captionless photo in Everyday also had “show on map” in its accessibility label despite having no pin.
Define an explicit “Back to trip” or “Back to results” behavior, retaining the query, selected item and scroll position when the user dismisses a moment opened elsewhere.
Keep plain Map dismissal for a moment opened from a pin.
[Shared open-on-map navigation](../../lib/app/app_state.dart#L99), [trip detail](../../lib/features/home_tab/trip_detail_screen.dart#L42), [search results](../../lib/features/search/search_tab_screen.dart#L123)

#### F22 · P1 · Error prevention · Edit and pin placement handoff

**Source, render.** “Move pin on map” saves the edit sheet's caption, trip and place fields before entering placement.
“Cancel” in placement only cancels the location change, which makes the commit boundary easy to misread.
Make the action explicit (“Save changes and move pin” or equivalent), and distinguish ordinary sheet dismissal, save, discard and cancel placement.
Before confirming the crosshair, name the selected place when present and explain which part panning changes.
Check that a user who cannot drag can pick and confirm a destination through search.
[Edit save and placement outcome](../../lib/features/travel_mode/moment_edit_sheet.dart#L98), [placement](../../lib/features/travel_mode/travel_mode_screen.dart#L175), [placement fixture](../evidence/FEAT-001/feat-006-phase-6/14_placement_light.png)

#### F23 · P2 · System status · Edit categories and trip assignment

**Source, render. Spec amendment (FEAT-003 C5).** Long category and trip choices live in separate horizontal rows as specified in FEAT-003 C5.
A selection can be outside the initially visible segment, and some labels clip or leave the edge at 200%.
Expose the current value visibly, then open a wrapping or searchable choice list with the full label and selected state.
Show clear controls for clearing a category or place and use durable inline validation when a save fails.
[Moment edit sheet](../../lib/features/travel_mode/moment_edit_sheet.dart#L225), [200% edit sheet](../evidence/FEAT-001/feat-004-phase-8-text-2x/13_edit_sheet_light.png)

#### F24 · P2 · Aesthetic hierarchy · Photo metadata

**Source, render.** The place stamp, separate place row and date can be attractive as a print but can repeat the same information.
Raw coordinates on a tilted stamp are hard to scan and the single-line place treatment cuts names at large text.
Reserve the stamp for a short contextual label, let the plain-text place and date wrap, and keep coordinates available as secondary detail.
Retain a visible “Add location” action when coordinates are absent.
[Moment print](../../lib/features/travel_mode/moment_polaroid.dart), [200% moment](../evidence/FEAT-001/feat-004-phase-8-text-2x/04_moment_open_dark.png)

#### F25 · P2 · Error recovery · Missing photo presentation

**Source.** Trip thumbnail rendering shares a flat placeholder for absent files, decode failures and frames still loading.
On a personal photo archive those are meaningfully different states.
Keep a stable tile during load, show “Photo unavailable” in detail for an unreadable or missing file, and keep caption, place and time available.
Use an empty-trip placeholder only where there is genuinely no cover photo.
[Trip photo](../../lib/features/home_tab/trip_photo.dart#L63), [moment print](../../lib/features/travel_mode/moment_polaroid.dart)

### In-app camera and capture review

#### F26 · P1 · Error recovery · Shutter and camera fallback

**Source, check.** The permission card gives a clear Allow camera action and a system camera fallback.
When the in-app shutter returns no photo, the screen clears its busy state and returns without a message in that branch.
Distinguish an explicit cancellation, a camera failure and a temporary busy state.
Keep a live, actionable error near the shutter and use the fallback only with a clear description of the handoff.
[Capture state handling](../../lib/features/capture/capture_screen.dart#L120), [permission card](../../lib/features/capture/camera_permission_card.dart#L55)

#### F27 · P1 · Error prevention · Back, Retake and Close

**Source. Spec amendment (FEAT-008 F5).** In-app review Back invokes Retake and removes the temporary in-app shot, which is explicitly specified in FEAT-008 F5.
Close exits review, while the system camera path has different Back behavior.
All three routes affect an unsaved original, but their visible framing does not explain what is being discarded.
Use a consistent dismissal model, with “Keep reviewing” and “Discard photo” when leaving a unique unsaved capture, and an intentional Retake label that says what will happen.
Design and test this with an unsaved caption, app interruption, and an external camera handoff.
[Retake](../../lib/features/capture/capture_screen.dart#L158), [review Back and Close](../../lib/features/capture/capture_screen.dart#L460)

#### F28 · P2 · Recognition · Live camera controls

**Source, render, check.** The shutter dominates, orientation has a distinct landscape control layout, and concise Close, Flip and zoom controls keep the subject visible.
In the bright preview the flash control's visible “Off” needs its icon to convey what is off, and theme-aware dark and light pills sit over unpredictable scenery.
Existing WCAG 2.2 measurements in [Handoff](../../HANDOFF.md) already show that `lightSurface` (`#FBFAF5`) pills drop to **1.54:1** under the 20% black top scrim and **2.01:1** under the 30% black bottom scrim over bright `#FFFFFF` scenes.
Where controls remain compact, make the flash read as one control with a current mode and give selected zoom a clear non-colour cue.
Verify focus-tap feedback, treatment over white, patterned and dark scenes, and whether any large-text controls collide at the edges.
[Viewfinder](../../lib/features/capture/viewfinder.dart), [phone viewfinder](../evidence/FEAT-001/feat-008-viewfinder-fix/30_camera_viewfinder_phone_light.png), [wide viewfinder](../evidence/FEAT-001/feat-008-viewfinder-fix/30_camera_viewfinder_wide_dark.png)

#### F29 · P1 · System status · Location and place in capture review

**Source, render, live.** The review puts location progress, coordinates or missing location into a small stamp.
With location disabled, the observed “No location yet” label reads like an ongoing wait even though the user can save immediately.
Place suggestion is a separate question chip, and “Other place” is inside the suggestion branch.
When no suggestion exists, that immediate place choice is absent.
State the location outcome in plain text, distinguish placing the photo from naming its place, and keep a visible manual path if the user wants it.
Retain the existing ability to save before location completes.
[Capture review metadata](../../lib/features/capture/capture_screen.dart#L339), [suggestion area](../../lib/features/capture/capture_screen.dart#L619)

#### F30 · P1 · Aesthetic hierarchy · Save in short and keyboard-constrained review

**Source, render, check.** Photo, Retake, Close, stamp, trip, suggestion, caption and Save form a vertical stack.
The keyboard capture shows the scrolled caption area with no Save in the visible frame, and a place suggestion adds another row before the action.
Keep the large photo readable while putting one stable Save destination within reach, especially on a short phone.
Make the caption field optional, and ensure keyboard dismissal and the Save state do not require guessing or scrolling through hidden chrome.
[Review layout](../../lib/features/capture/capture_screen.dart#L457), [keyboard fixture](../evidence/FEAT-001/keyboard-fix/33_keyboard_caption_light.png)

#### F31 · P2 · Match with real world · Trip destination in review

**Source, render. Spec amendment (FEAT-003 S3).** “Saving to Everyday” or a trip title is a read-only status chip as specified in FEAT-003 S3, with styling similar to the tappable place suggestion and no direct action to change destination.
A traveler needs to distinguish a current automatic assignment, a default destination, and a chosen value.
Visually mark it as read-only status and explain how to change it after saving, or add an explicit destination selector if the product approves assignment during review.
Keep long trip names recoverable at large text.
[Capture trip chip](../../lib/features/capture/capture_screen.dart#L611)

### Trips, trip details and trip form

#### F32 · P2 · Aesthetic hierarchy · Shelf and Everyday

**Source, render.** The Trips title, three stamp counters, Everyday card, and first coloured trip create a scrapbook composition.
Everyday is a useful default destination but its name is not self-explanatory when seen for the first time.
Explain it once where users first choose or encounter it, e.g. “Photos outside dated trips.”
Keep enough text space on coloured cards for a title and place to remain readable over a long date and moment count.
[Trips shelf](../../lib/features/home_tab/home_tab_screen.dart#L85), [shelf at 200%](../evidence/FEAT-001/feat-004-phase-8-text-2x/07_home_light.png)

#### F33 · P2 · Efficiency · New trip

**Source, render.** New trip appears after the complete shelf and may be below the first viewport even with a small collection at 200%.
This works as a closing action while browsing and becomes inefficient once the shelf is long.
Give the Trips header a reachable create action and preserve a direct create action in the empty shelf.
Verify that the fixed dock never makes the last actionable card inaccessible.
[Trip creation and shelf order](../../lib/features/home_tab/home_tab_screen.dart#L96)

#### F34 · P2 · Efficiency · Trip detail layout, empty state and actions

**Source, render.** The cover and information band work as an album title page.
The cover holds a fixed 128-pixel width, and the photo grid stays two columns with caption truncation at larger text.
The empty dated and undated views have an explanatory sentence but no immediate action in the empty panel.
Use responsive cover placement and a one-column text-friendly layout where the names need room.
Offer the relevant next action for empty trips, such as adding dates or opening capture, and retain the native Back and options menu conventions.
[Trip detail](../../lib/features/home_tab/trip_detail_screen.dart#L135), [detail at 200%](../evidence/FEAT-001/feat-004-phase-8-text-2x/09_trip_detail_light.png)

#### F35 · P2 · Error prevention · Create and edit trip wizard

**Source, render. Spec amendment.** The four-step wizard gives one question per screen and inline validation for a blank name.
Reusing the four-step wizard for edits is primarily an efficiency issue, while adding a dirty-form Close guard addresses the data-loss risk.
The same flow is used for editing, so a single change such as trip colour still requires working through the steps to Save.
The visible Close action can leave with unsaved field changes.
Keep the paced first-time create path where it helps, make optional fields quick to skip, and give edit a compact summary with direct access to each field.
Retain a draft or offer a discard choice when leaving a dirty form.
[Trip form](../../lib/features/home_tab/trip_form_screen.dart#L156), [form fixture](../evidence/FEAT-001/feat-006-phase-6/15_trip_form_light.png)

#### F36 · P2 · Match with real world · Trip dates and automatic assignment

**Source.** The date step uses a system date-range picker, with an accessible clear affordance and copy about automatic capture assignment.
Its brief promise leaves questions about date boundaries, competing date ranges and whether edits affect past moments.
Keep the date picker, clarify the behavior next to the dates and demonstrate the actual case when two trips overlap.
For a date-free trip, say how to assign a photo manually in the same flow.
[Date step](../../lib/features/home_tab/trip_form_screen.dart#L284), [trip rules](../../lib/core/trip_rules.dart)

#### F37 · P2 · Error prevention · Trip options and deletion

**Source.** The options sheet correctly separates Edit trip and Delete trip, and deletion asks for confirmation and says the moments move to Everyday.
The destructive branch has no explicit UI error handling in the trip detail handler.
After deletion, give explicit success feedback and a clear route to the moved photos.
For failure, keep the original detail pane and give a recovery action.
Verify that options and alerts keep their title, button names and focus return in large text.
[Trip options and delete](../../lib/features/home_tab/trip_detail_screen.dart#L71)

### Search and News

#### F38 · P1 · Error recovery · Saved-moment search states

**Source.** The results future uses an empty list when there is no result data.
Loading, no matches, empty library and a failed query have no fully distinct set of user outcomes.
The generic “Nothing here yet, try another word” can imply the user typed the wrong query after a failure.
Keep the query and distinguish no moments, no matches, and “Search couldn't finish” with Retry.
Show useful examples or a first-capture action where appropriate.
[Search states](../../lib/features/search/search_tab_screen.dart#L184)

#### F39 · P2 · Efficiency · Search field and results

**Source, render, check.** Opening the tab requests focus immediately, which hides the phone dock while the keyboard is up.
Results emphasize the photo and caption, but a match from a trip title may offer no clear clue why it matched.
Keep immediate typing available, provide a predictable exit from the keyboard, and offer enough secondary context to distinguish close results.
Announce result count or completion in a way that avoids interrupting every keystroke.
[Search field and results](../../lib/features/search/search_tab_screen.dart#L68), [search at 200%](../evidence/FEAT-001/feat-004-phase-8-text-2x/06_search_light.png)

#### F40 · P2 · Match with real world · News naming and refresh

**Source.** News is bundled editorial content and pull to refresh rereads the same local file.
The tab label and familiar refresh gesture together imply ongoing new content or a network feed.
Use “Travel notes” or an “Included with this version” description, and make the loaded view honest about cadence.
Preserve the postcards as a reading surface, with clear title, category, date and text.
[News loader and refresh](../../lib/features/news_tab/news_tab_screen.dart#L63)

#### F41 · P1 · Match with real world · News product claims

**Source, live.** The bundled “Your book stays with you” card says the user can share a travelbook now.
The integrated UI does not expose that feature, and the README lists travelbook sharing as future work.
Remove the premature availability claim from the card or turn it into a plain description of local storage.
Future Snap photo export and library backup should each be described in their own terms.
[Bundled notes](../../assets/data/news_items.json), [product scope](../../README.md)

#### F42 · P2 · Error recovery · News loading, empty and failed

**Source, render, live, check.** The loading postcard has warm copy and mascot art, but the builder uses the empty state when its input future errors.
A widget fixture pictures the loading state and cannot establish the loaded layout or actual time to content.
The live loaded state showed three readable cards with a clear category, headline, body and date hierarchy at the emulator's default text size.
Keep the visual continuity while giving a read failure a recoverable state.
Verify real article card line length, reading order, date and decorative stamp on a small phone at large text.
[News rendering](../../lib/features/news_tab/news_tab_screen.dart#L91), [loading fixture](../evidence/FEAT-001/feat-006-phase-6/10_news_light.png)

### You, stamps, Settings, About and Gala

#### F43 · P2 · Recognition · Profile edit actions

**Source, render.** The You sheet uses the avatar to change the profile photo and the name to edit text.
Those tap zones have labels for assistive technology, but visually they sit like static identity content.
The Settings row uses a visible edit glyph for the name.
Expose “Edit name” and “Change photo” as recognizable actions in the sheet, and preserve the current avatar when the system picker is cancelled or fails.
[Profile sheet and dialogs](../../lib/app/shell/you_sheet.dart#L115), [You fixture](../evidence/FEAT-001/feat-006-phase-6/05_you_sheet_light.png)

#### F44 · P2 · Aesthetic hierarchy · Summary stamps and earned stamps

**Source, render.** A summary counter, an earned category stamp and decorative postage all share stamp styling.
An earned stamp opens a page, while summary counters report a number.
The stamp's visual label sits inside a small fixed circle.
Give tappable earned stamps a consistent open affordance, let the full text live beside or below the illustration at large scale, and keep count summaries visibly passive.
[You stamps](../../lib/app/shell/you_sheet.dart#L174), [stamp component](../../lib/app/theme/clay_components.dart#L407), [earned stamps fixture](../evidence/FEAT-001/feat-006-phase-6/28_you_stamps_light.png)

#### F45 · P2 · User control · Stamp page place rows

**Source, render, check.** Stamp pages give earned title, visit count, first visit and a place list.
“Show on map” in the row's accessible name is helpful.
A custom saved place can have moments without coordinates and no separate fallback is presented by the map jump handler.
Give the destination row a visible “On map” or “View moments” hint as appropriate, preserve the stamp browsing context, and verify the first and last row can be reached when the title wraps.
[Stamp page](../../lib/features/stamps/stamp_page_sheet.dart), [map focus](../../lib/features/travel_mode/travel_mode_screen.dart#L114), [200% stamp page](../evidence/FEAT-001/feat-004-phase-8-text-2x/29_stamp_page_dark.png)

#### F46 · P2 · Aesthetic hierarchy · Settings row layout

**Source, render.** The Settings cards are restrained and the theme has a clear system-following policy.
At 200%, “Saved map areas” wraps into multiple short lines alongside byte count and Clear.
Allow the value and action to move below the title when needed, clarify that Theme is informational, and keep grouped labels and version discoverable without excessively narrow text columns.
[Settings rows](../../lib/features/settings/settings_screen.dart#L75), [200% settings](../evidence/FEAT-001/feat-004-phase-8-text-2x/11_settings_light.png)

#### F47 · P2 · Error recovery · Map cache and storage feedback

**Source.** Byte reads show a dash for pending data and an error alike, and the clear action remains present at zero bytes.
The confirmation explains the connectivity consequence well, but the operation offers no specific error state in the clear handler.
Use “Calculating,” “Unavailable” and a real zero as distinct states.
Give Clear a busy and retry state, and explicitly name the affected data as downloaded maps.
[Storage and cache interaction](../../lib/features/settings/settings_screen.dart#L137)

#### F48 · P2 · Help · Privacy and local data language

**Source, render. Copy fix.** Settings ends with “Everything stays on this phone,” while onboarding and the README describe downloaded map tiles.
Tightening the Settings footer wording is a trust and accuracy improvement rather than a task blocker or data-loss defect.
Photos and profile data are local, but online map requests are a distinct behavior.
Use a specific, durable line such as “Your photos and profile stay on this phone. Maps download when needed.”
Explain the local-library implications where it helps, such as storage and migration, and keep any future sharing or routing disclosure connected to the action that makes the request.
[Settings footer](../../lib/features/settings/settings_screen.dart#L110), [onboarding](../../lib/features/onboarding/onboarding_screen.dart#L185), [README privacy](../../README.md#privacy)

#### F49 · P3 · Aesthetic hierarchy · About and Licences

**Source, render.** The mascot, wordmark, version and Aklanon meaning give About a clear identity, with source credits and a native licence view below.
The centred copy invites a short read, but the detailed credits need room and a reliable navigation target when scaled.
Keep the identity lockup, let the legal block wrap independently, and check that the attribution URL and Licences action remain easy to reach and read.
[About](../../lib/features/settings/about_screen.dart), [About fixture](../evidence/FEAT-001/feat-006-phase-6/19_about_light.png)

#### F50 · P2 · Flexibility · Gala and motion

**Source, check.** Gala adds gentle identity through poses, gaze, reactions and earned stamp celebrations.
The main companion node is exposed as an image and its gesture subtree is excluded from semantics.
That works for decoration, but a touch-only greeting or meaningful speech should have an accessible equivalent wherever the mascot's action matters.
Preserve no-motion behavior and keep functional feedback separate from decorative speech and haptics.
Validate bubble placement near the top edge and on the first Trip card at large text.
[Gala semantics](../../lib/features/maya/maya_companion.dart#L631), [motion tokens](../../lib/app/theme/motion.dart)

### Cross-surface behavior

#### F51 · P2 · Accessibility · Reading order and screen-reader announcements

**Source, check. Verification gate.** Several custom surfaces supply labels and selected states, and the camera defines a dedicated traversal order.
This is a runtime assistive-technology test gate rather than an established shipped defect.
Default labels cannot confirm correct runtime order for stacked map controls, filtered pins, overlays, and transient milestones.
Verify that opening a picker or moment places focus in it, closing it returns focus to the source, map changes announce concise outcomes, and hidden tabs do not remain in traversal.
Treat keyboard, TalkBack, VoiceOver and switch access as distinct passes.
[Pressable semantics](../../lib/app/theme/clay.dart#L731), [camera semantics](../../lib/features/capture/viewfinder.dart#L390), [Flutter accessibility testing](https://docs.flutter.dev/ui/accessibility/accessibility-testing)

#### F52 · P2 · Adaptation · Large text, short height and wide layout

**Source, render, check.** The shell switches to rail at 900 logical pixels, while the wide screenshot fixture is 844 logical pixels wide at its specified device pixel ratio and is primarily evidence for the camera layout.
The main app is heavily optimized around the tall phone composition.
Test 320-390 logical pixels wide, short-height landscape, keyboard open and 900+ logical pixels independently.
At large text, prioritize persistent labels, primary action reachability, single-column alternatives for long titles, and stable Android gesture-bar/iOS home-indicator spacing.
[Layout tokens](../../lib/app/theme/tokens.dart#L160), [screenshot viewport setup](../../../Warang-feat-009/tool/ux_screenshots_test.dart#L266)

#### F53 · P2 · System status · Performance and motion under load

**Source, check.** Map pan can update marker grouping repeatedly, first-photo and stamp events can queue multiple messages, and the app uses photo decoding, shadows, and motion across several visible surfaces.
Existing fixtures establish layout, while perceived latency needs measurement on release or profile builds.
Prioritize the shutter, the post-save transition, and first use of offline place search.
Preserve immediate interactive feedback, render one durable success summary, and check sustained pan, slow image decode, a large shelf and a large map library with reduced motion enabled and disabled.
[Map update loop](../../lib/features/map/warang_map.dart#L237), [save announcements](../../lib/features/travel_mode/travel_mode_screen.dart#L82), [Trip photo decoding](../../lib/features/home_tab/trip_photo.dart)

#### F54 · P2 · Help · Task-level guidance

**Source.** The app offers an appropriate first-pin prompt, permission rationale, and occasional inline help.
The user still needs to discover the difference between a moment and a map pin, how to rehome a photo, what a cache clear does, and what a category stamp counts.
Use brief explanations at those steps, with a single optional Help entry in You or About if those explanations need to be revisited.
Keep the main capture path quick and the language task focused.
[Map first-run hint](../../lib/features/travel_mode/travel_mode_screen.dart), [About](../../lib/features/settings/about_screen.dart)

### Directions branch, FEAT-005

The separate branch adds an icon to the selected place marker, an inset route card, Walk and Drive switches, distance and estimated duration, plus retry, close, missing-location, timeout and already-there states.
The captured road state has a solid line and the straight-line fallback is dashed.
The large distance and plain-language duration are appropriate for a route preview.
[Route card](../../../Warang-feat-005/lib/features/directions/directions_card.dart), [route and fallback fixtures](../../../Warang-feat-005/docs/evidence/FEAT-001/feat-005-phase-4/)

#### F55 · P1 · Recognition · Directions entry and exit

**Source, render.** Entry lives in a small icon on the place marker next to Close and a truncated destination.
Once active, the directions card adds another close action at the bottom.
A traveler looking up a destination may miss Directions or confuse closing the route with clearing the place.
Provide a recognizably named Directions action, and make closing the route return to the selected place with focus restored.
Verify both controls at large text and with a screen reader.
[Place marker](../../../Warang-feat-005/lib/features/map/warang_map.dart), [route card](../../../Warang-feat-005/lib/features/directions/directions_card.dart#L55)

#### F56 · P1 · System status · Route fallback and location recovery

**Source, render.** In fallback, the distance has priority and the small qualifier explains that the line is direct.
The card still shows the online route attribution even when it has only calculated a straight line.
Put “Straight-line distance” beside the number, use a distinct route style plus text, and attribute actual data sources for each state.
When location has timed out or is disabled, keep the destination on screen and make Retry versus Open location settings easy to distinguish.
Test weak signal, no road connection, already-here, switching mode during loading and returning from settings.
[Route states](../../../Warang-feat-005/lib/features/directions/directions_card.dart#L89), [fallback fixture](../../../Warang-feat-005/docs/evidence/FEAT-001/feat-005-phase-4/31_directions_fallback_light.png)

#### F57 · P2 · Help · Online directions in an offline-first app

**Source, check.** Offline place selection and online road routing share a surface.
An online route request uses starting and destination coordinates and a routing service.
Explain the connection requirement and service use at the Directions action, retain the offline place result, and check that a routed map with actual street tiles still keeps its route, destination and card readable.
[Routing source](../../../Warang-feat-005/lib/features/directions/osrm_route_source.dart), [feature specification](../../../Warang-feat-005/docs/features/FEAT-005-directions-to-a-place.md)

### Warang Snap Part A, FEAT-009

Part A gives capture and review a square visual language that carries into the moment print, trip album and search results.
The phone and wide viewfinder fixtures show a square with dimmed outside context.
The branch's handoff records Part A complete through Phase 3 and waiting for Len's device review before Part B.
[Part A handoff](../../../Warang-feat-009/HANDOFF.md), [Snap phone viewfinder](../../../Warang-feat-009/docs/evidence/FEAT-001/feat-009-part-a/30_camera_viewfinder_phone_light.png), [Snap review](../../../Warang-feat-009/docs/evidence/FEAT-001/feat-009-part-a/12_capture_light.png)

#### F58 · P1 · Flexibility · Drag-only reframe

**Source, render, live.** The reframe gesture accepts a vertical drag for portrait photos and horizontal drag for landscape photos.
The visual hint tells the user to drag but does not identify the available axis or expose a non-drag alternative.
Offer accessible incremental movement or a dedicated crop adjustment mode, plus a “Reset to centre” action.
Keep a short axis-aware instruction and make the crop and page scrolling work predictably when a portrait reframe gesture uses the same direction as page scroll.
[Snap review gesture surface](../../../Warang-feat-009/lib/features/capture/capture_screen.dart#L470)

#### F59 · P2 · Error prevention · Framing fidelity

**Render, check. Verification gate.** The outside mask makes the square intent clearer, but the stylized fixture cannot establish alignment between what the user framed and what is saved.
This is a physical-device camera framing verification gate rather than an established shipped defect.
Make the mask boundary distinguishable against near-black and near-white scenes and keep the shutter and zoom controls off the primary subject zone where possible.
On physical devices, compare live frame, review, saved square and circular pin using a subject near each edge.
Repeat with front and rear cameras, lens switching, rotation, flash, reframe at both limits, and the system camera fallback.
[Snap viewfinder](../../../Warang-feat-009/lib/features/capture/viewfinder.dart), [capture and crop expectations](../../../Warang-feat-009/docs/features/FEAT-009-warang-snap-and-share.md)

#### F60 · P2 · User control · Existing library square presentation

**Source, spec, check.** Existing moments use a centered default crop in the Snap branch.
The square format makes the collection visually consistent and can hide important content in an older wide or tall photograph.
Evaluate a small sample of old landscape and portrait photos, including captions and subjects near edges.
Where the square omits information, decide how viewers can see the original and whether older photos need a later reframe path.
[Moment print](../../../Warang-feat-009/lib/features/travel_mode/moment_polaroid.dart), [Trip photo](../../../Warang-feat-009/lib/features/home_tab/trip_photo.dart), [Snap display rules](../../../Warang-feat-009/docs/features/FEAT-009-warang-snap-and-share.md)

### Proposed flows

#### F61 · P2 · Help · First-time Gala tour, FEAT-007

**Spec.** The welcome choice, Skip, Back and Settings replay support user control.
Up to six stops teach both core actions and controls that may only appear later.
The first lesson promises the photo lands where it was taken, and the finish repeats “Everything stays on this phone.”
Use the capture lesson to explain that the photo saves even without a location, shorten the essential tour to capture, the map and finding moments, and let categories and stamps become contextual lessons when available.
Make the substitute for an absent target intelligible at large text and verify the transition to the location explainer after skipping or finishing.
[Tour specification](../../../Warang/docs/features/FEAT-007-first-time-tour.md)

#### F62 · P1 · Error prevention · Sharing and locality, Snap Part B

**Spec.** The proposal includes an opt-in system share sheet, EXIF-free image rendering, export preview and a same-day note.
The place stamp defaults on when a locality resolves, and the date and brand defaults increase the amount shown.
Make the exact outgoing locality/date visible before sending or saving and keep the off state available in one action.
Distinguish metadata removal from text visibly printed into the image, especially for a photo whose capture location is still sensitive.
Test the preview and actual bytes for unresolved or stale locality, today and past dates, and both gallery and share outputs.
[Share flows and export options](../../../Warang-feat-009/docs/features/FEAT-009-warang-snap-and-share.md)

#### F63 · P2 · Cognitive load · Share sheet format and actions, Snap Part B

**Spec.** The proposed first view combines a preview, four format chips, up to four switches, a privacy message and two export actions.
Use the proportions and terminology to help people choose a destination.
Lead with familiar intended uses and dimensions as secondary labels, then show disclosure choices where the preview can make the effect visible.
Keep Share and Save image reliably reachable during rendering and error, and show a clear state when the native share sheet is dismissed.
At 200% text, verify that the preview, privacy note and final actions remain reachable in both appearances.
[Share sheet specification](../../../Warang-feat-009/docs/features/FEAT-009-warang-snap-and-share.md)

## Cognitive load and emotional journey

The rubric uses eight prompts: single focus, chunking, grouping, hierarchy, one decision at a time, minimal choices, working memory and progressive disclosure.
An option count is approximate and applies to the stated screen state.

| Journey and decision point | Visible demand | Impeccable assessment |
| --- | --- | --- |
| Enter the name and start | One field and one action | Low. First-run purpose is clear. At large text, improve the grouping of the privacy line with the button. |
| Choose what to do on Map | Four destinations, the shutter, find-place field, avatar and two utility controls before chips | Moderate. The shutter sets hierarchy. The two search choices and multiple peripheral controls fail recognition, minimal choices and single focus for a newcomer. |
| Save a captured photo with a place suggestion | Retake, Close, destination status, place confirmation, alternative place, caption and Save | Moderate. Each element has a purpose, but status and controls look similar. Improve grouping, one decision at a time and the prominence of Save. |
| Edit a moment and then move the pin | Caption and place plus category and trip strips, Save and a second screen with Search, Cancel and Confirm | High. The long choice strips, the two save boundaries and the hidden consequence of Cancel increase working memory, choice count, progressive disclosure and error risk. |
| Create or edit a trip | One required name, optional place and date, six named colour choices on the last step | Low for guided creation. Moderate for repeat editing because the user revisits unchanged steps before saving. |
| Choose a proposed Snap export | Four formats and up to four properties, then Share or Save image | High unless progressive disclosure makes the current choice, its visible output and the privacy implication clear. |

**First-time user.** The sparrow, name field and big shutter invite a first capture.
The first disappointment can occur just after a successful save when Map reappears without a new pin.
A persistent saved-photo action would turn that edge case into a successful first visit.

**One-handed traveler.** The shutter and native permission recovery are within a familiar camera flow.
The traveler needs to see Save and know whether Back preserves the photo while switching between apps or finishing a caption.
On a trip abroad or in an uncached area, a clear offline explanation is more reassuring than a silent map.

**Person using large text or a screen reader.** The app uses a legible body font and explicit labels on many custom controls.
At high scale the dock loses visual text, long names truncate, and gesture-only moment browsing and Snap reframing can exclude users from a core part of the experience.
The goal is independent capture, recovery and retrieval with a predictable focus return.

**Traveler revisiting a collection.** Photo pins, trip colours and stamps make the remembered place easy to recognize.
Switching to Map from a trip loses the trip detail route, and the swipe scope can extend outside the intended collection.
Returning to the starting photo list would preserve the momentum of reviewing a trip.

The emotional high point is the transition from shutter to a personal print and then a pin.
The main valley is uncertainty over whether the photo, location or edit survived an interruption.
Protect the peak with explicit success and preserve a useful next step through the end of the flow.

## Prioritized improvement brief

| Order | Design work | Ready for verification when |
| --- | --- | --- |
| 1 | **Capture and moment safety** (F12-F13, F18-F20, F22, F26-F27, F29-F31) | Save, no-location, failed capture and failure-to-save each have distinct outcomes. The user can reopen an unpinned photo, and Back or Close makes any impending loss clear. |
| 2 | **Accessible interaction foundations** (F03, F05-F07, F17, F23, F34, F46, F51-F52) | Every destination keeps a readable name, actionable controls meet native target sizes, focus is legible, and common workflows finish at 200% without clipped essential copy or gesture-only steps. |
| 3 | **Navigation, startup, and recovery** (F01, F11, F14-F16, F21, F33, F35-F42, F45, F47-F48, F54) | Startup errors preserve library reassurance, each kind of search names its scope, list and map transitions preserve context, and action-specific failure states provide a way back or a retry. |
| 4 | **Feature branch and proposal checks** (F55-F63) | Routes distinguish road and straight-line distance, Snap crop has accessible adjustment and preserves framing from shot to display, and share preview represents exactly what will leave the phone. |
| 5 | **Polish the keepsake system** (F02, F04, F08-F10, F24-F25, F28, F32, F43-F44, F49-F50, F53) | The photo and the main action draw attention first in both themes, actionable clay is distinguishable from decoration, and motion makes feedback easier to read. |

### Execution triage and anti-bloat guard

Split execution into three tracks so approved keepsake minimalism is protected and specification boundaries stay clear.

- **Track 1 - Immediate bug and copy fixes (high ROI, minimal spec friction):** `F06` (light focus contrast), `F07`, `F12`, `F14`, `F18`, `F26`, `F38`, `F41`, `F48`, `F56`.
- **Track 2 - Targeted spec amendments (require Len's explicit approval before coding):** `F03`, `F05`, `F13`, `F16`, `F21`, `F22`, `F27`, `F30`, `F58`, plus the four decisions in `Design decisions for the next spec revision`.
- **Track 3 - Verification gates and selective polish:** Move `F51-F53` and `F59-F60` to runtime and physical-device checklists.
  Adopt remaining chrome and microcopy suggestions (`F01-F02`, `F04`, `F08-F11`, `F15`, `F17`, `F19-F20`, `F23-F25`, `F28-F29`, `F31-F37`, `F39-F40`, `F42-F47`, `F49-F50`, `F54-F55`, `F57`, `F61-F63`) selectively so Warang's calm keepsake aesthetic is preserved without chrome bloat.

### Verification matrix for the improvement pass

| Area | Representative cases and acceptance checks |
| --- | --- |
| Onboarding and launch | Cold launch, returning profile, blank and long name, keyboard and app resume, storage unavailable, dark launch, and permission allow/deny later. Primary task, field name and privacy summary remain legible. |
| Navigation and overlays | Map, Trips, News, Search, Capture, You, Settings, About, Licences, picker and system dialogs. Back and explicit Close operate consistently, focus returns, the keyboard does not trap navigation, and dock/rail policy works across 900 logical pixels. |
| Camera and permissions | Allow, deny, permanently deny, restricted, failed open, shutter failure, external camera cancel, front/back, flash, zoom, app suspension, rotation and reduced motion. Verify shutter feedback and compare real scene to saved crop. |
| Save and edit | Good fix, slow fix, no fix, no suggestion, accepted and changed place, long caption, file/DB failure, immediate retry, save during interruption, pin placement Cancel versus Confirm, delete and restore. The current photo and edits stay available until an intentional commit or discard. |
| Hunting for a memory | Empty map, unpinned library, sparse and dense pins, cluster at maximum zoom, cached and uncached tiles offline, filter empty, duplicate place names, accented input, search no match and unavailable index. Verify complete labels, recoverable state and a route back to results. |
| Trips and stamps | Zero, one and many trips, very long titles, no dates, overlapping dates, place and colour selection, empty detail, rehome on delete, earned stamp progress and an unlocated visited place. Each card and row has an unambiguous title, action and selected state. |
| Editorial, profile and settings | Loaded, empty and failed travel notes, avatar pick/cancel/failure, name edit, zero and unknown storage, cache clear success/failure, source attribution and licences. Distinguish data ownership, local content and network actions. |
| Accessibility and platform | Android TalkBack and Switch Access, iOS VoiceOver, external keyboard, 48 dp Android and 44 pt iOS targets, 200% and largest platform text where supported, Bold Text, reduce motion, high contrast, grayscale, narrow and short screens, portrait and landscape, 900+ dp rail, safe areas and daylight contrast. Verify with real content and platform tools. |
| Directions and future sharing | Routing online, offline, no road route, location disabled and timeouts. For export, check each format, metadata and visible disclosure, disabled reason, gallery success and failure, system cancel and exact preview-to-output match. |

## Design decisions for the next spec revision

1. Should a moment without coordinates open its photo immediately after Save, or should the shell keep the map visible with a durable route to that photo?
2. Should moment browsing stay inside the trip, search or stamp collection that opened it, with a separate way to browse all pinned photos?
3. Where should larger-text navigation trade decoration or layout density for destination labels: a taller dock, adaptive stacking, or a rail at a different width?
4. For legacy and very wide photos, should the square be the default print with an original view available from moment detail?

Gate before implementation: Track 1 scope approval and the Track 2 design decisions are required before drafting a remediation plan and editing product code.
