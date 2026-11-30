# FEAT-006: A living, more interactive maya

Created: 2026-11-29T20:40:00+08:00
Updated: 2026-11-29T20:26:00+08:00
Revision: 1
Status: Approved - Len, decision card "Approve as written", 2026-11-29 20:27 (Asia/Manila)

## Purpose and success

Len asked on 2026-11-29 to add more interactivity to the maya, pointing to the open-source Kabi mascot (https://github.com/bryllim/kabi-mascot) as inspiration.
Actual chat reference: 2026-11-29 20:21 (Asia/Manila), project thread: "i kind of want to add more interactivity to it. Can we use something like this".
Success: the maya feels alive at rest (it breathes, blinks, and looks around), it reacts differently depending on where it is touched, and it notices what the user is doing on its screen, while every FEAT-003 kindness, placement, and accessibility rule still holds.

## Relationship to existing documents

This feature extends FEAT-003 "The maya" (M1 to M6) and replaces only M1 (artwork) and the M3 gesture table.
M2 (where the maya appears), M4 (context poses), M5 (kindness rules), and M6 (accessibility) stand unchanged.
FEAT-003 D-2 (layered artwork from Len or an illustrator) is still open; this feature proposes a way to close it from code.
FEAT-003 D-3 ("No Rive") stands: Len chose option A in Q-1.

## What exists today (observed facts)

- The maya has no proper name.
  It calls itself "the maya" ("Hello! I'm the maya.") and screen readers hear "Maya, the Warang mascot".
- `lib/features/maya/maya_companion.dart` draws the whole maya as one flat image, `assets/maya/body.png` (360 by 293).
  Poses are whole-image moves: hop, wobble, scale, and a small clay badge for props (bag, postcard, binoculars).
- Gestures today: tap hops and shows a line, three taps make it dizzy, long press puffs it, drag moves it up to 24 and springs back.
- It appears on first run, the Trips shelf and trip detail, Search, News, Settings, About, the place picker, and the milestone toast.
- `test/maya_test.dart` covers gestures, poses, placement, and milestones; "never on the map..." already fails on master (known, see the testing notes).

## What Kabi is

| Question | Answer |
| --- | --- |
| What it is | A bull mascot for workout apps as one Rive file: 29 poses, 8 moods, 8 colours, eyes that follow the pointer, a head-only avatar mode, and one-shot triggers (`poke`, `hi`, `jump`). |
| How it is built | No Rive editor. `tools/trace.mjs` splits a reference image by colour and vectorises each part with potrace. `rig.js` builds 41 bones and skins the limbs. `animations.js` defines poses in JavaScript. `src/riv/` writes Rive's binary format directly. A web viewer and a browser editor sit on top. |
| How an app uses it | Load `kabi.riv` in any Rive runtime and set state machine inputs (`pose`, `mood`, `lookX`, `lookY`) or fire triggers. |
| Licence | CC BY 4.0 for the art, the code, and the generated files. Commercial use is allowed with credit, for example "Kabi mascot by Bryl Lim, CC BY 4.0". |
| Flutter fit | The README says the file "should" load in the Flutter runtime but "hasn't been tested on devices yet". The current Flutter `rive` package (0.14.x) runs on a native C++ runtime (`rive_native`). |
| Can Warang use Kabi itself? | No. Kabi is a bull with workout poses. What carries over is the method: trace the existing art into parts, define the rig and the poses in code, and drive everything from a few inputs. |

## The ideas Warang takes from Kabi

1. **Art from code, traced from the existing maya.** Trace the maya into separate vector parts instead of waiting for hand-drawn layers. This is the route to closing D-2.
2. **Independent layers that run at the same time.** Body pose, blink, face, gaze, and ambient motion (tail flick, feather ruffle) each run on their own, so a hop can happen while the maya blinks and looks at your finger.
3. **Gaze inputs.** Two numbers, look X and look Y, from -1 to 1, eased toward a target.
4. **Follow-through and crossfades.** Head and wings lag the body slightly, and every pose change blends instead of snapping.
5. **Head-only mode.** The avatar bubble (40, head only) uses the same rig instead of a crop.

## Interactions

All of these keep FEAT-003 M5: the maya is never sad or waiting, never blocks a control, never notifies, and every action works without touching it.

### I1. Alive at rest

| Behaviour | Detail |
| --- | --- |
| Breathing | The body rises and falls by about 1.5 percent every 3 s. Replaces the 2 px float. |
| Blinking | A blink every 2 to 6 s at random, sometimes a double blink. |
| Glancing | Every 6 to 12 s it looks somewhere else for a moment, then back. |
| Tail flick and ruffle | A small tail flick or feather ruffle every 8 to 15 s. |
| Preening | After 45 s with no touch on its screen, it preens under a wing once, then rests. It does not repeat until the next touch. |

### I2. It notices you

| Trigger | Reaction |
| --- | --- |
| A finger down anywhere on its screen | Its eyes follow the finger while it is down, then ease back to centre. |
| Typing your name on first run | Its eyes follow the text caret as you type (replaces the fixed head tilt). After Start it says "Nice to meet you, {name}!". |
| Typing in Search | It sweeps its binoculars left and right while you type, and lowers them when results appear. |
| Scrolling the Trips shelf | While perched on the first trip card it leans and flaps once to keep its balance, then settles. |
| A new trip card appears | It looks at the new card and nods. |

### I3. Touch by zone (replaces M3)

| Gesture | Reaction | Haptic |
| --- | --- | --- |
| Tap the head | Happy squint and a hop, then a short line for that place (today's tap). | `lightImpact` |
| Tap the belly | Giggle wiggle, eyes squeezed shut. | `lightImpact` |
| Tap a wing | Waves that wing. | `lightImpact` |
| Tap the camera | Raises the camera, a small white flash over the maya only, "Got you!". | `mediumImpact` |
| Three or more taps within 2 s | Dizzy, eyes swirl, shakes it off (today, with eyes). | `lightImpact` on the last tap |
| Slow stroke along its back | Eyes close, feathers fluff, content little bounce. | `selectionClick` ticks, at most 3 |
| Long press | Puffs up its feathers and settles on release (today). | `selectionClick` |
| Drag | Moves up to 24 with resistance, wings flap while held, springs back with a little landing squash. | none |
| Fast flick | Flutters a short loop inside its own box, then lands back on its spot. | none |

Below size 56, only the whole-body tap reaction plays, because zones are too small to aim at.
The calmer version after five repeats in a minute (FEAT-003 M3) stays.
Under reduced motion, every reaction is a single pose change with a fade, and gaze and idle motion are off.

### I4. Small moments of delight

| Situation | Reaction |
| --- | --- |
| Morning (05:00 to 09:00), first view of the day | A stretch with both wings, once. |
| About screen, tap the wordmark | The maya reads it aloud in its bubble: "Warang! Let's go!". |
| Milestone toast | Cheer with flapping wings (today's cheer, now animated). |

## Technical approach

### Option A (chosen): a Flutter-native rig, made the Kabi way

- A build tool (Dart or Node, kept under `tool/maya/`) traces the maya art into parts: body, belly, head, eyes in each state, beak, two wings, tail, two feet, camera, and props.
  Hidden areas (under the wings and the head) are painted in by hand once.
  The tool writes a generated Dart file of `Path` data, marked as generated.
- A `MayaRig` widget paints the parts with `CustomPainter` in a hierarchy (body, then head, then eyes and beak; body, then wings, tail, and feet), each with its own pivot, angle, offset, and scale.
  A bird is mostly rigid parts, so it does not need Kabi's skinned, bendy limbs.
- A small `MayaStateMachine` in Dart runs the layers from I1 to I3 (pose, blink, face, gaze, ambient) on one `Ticker`, with crossfades, follow-through, and the existing spring tokens.
  It pauses when the maya is off screen or the app is in the background.
- `MayaCompanion` keeps its constructor, so the eleven call sites need no change in this feature, except first run (caret gaze) and Search (binocular sweep), which pass one new optional listenable.
- No new package and no native code, so app size grows only by the path data (expected to be well under 100 KB).
- Every pose and reaction stays testable with the existing widget tests and the `tool/ux_screenshots_test.dart` goldens.
- Kabi's code is not copied.
  If any Kabi code is adapted (for example the tracing script), Warang credits it in About and in a NOTICE file, as CC BY 4.0 requires.

### Option B: Rive, using Kabi's code-to-Rive pipeline

- Adapt Kabi's tracer, rig, and `.riv` compiler to a bird, compile `maya.riv`, and play it with the Flutter `rive` package.
- Gains: real bone skinning, Rive's state machine and blend states, and Kabi's browser editor for tweaking poses.
- Costs: reverses FEAT-003 D-3; adds a native runtime (`rive_native`) whose app-size cost must be measured first, and Len chose online directions specifically to keep the app small; Kabi's file has not been tested in Flutter on a device; the compiler writes Rive's binary format by hand, so a future runtime change could break it with nobody upstream to fix it; and Rive rendering inside `flutter test` goldens needs its own spike.
- Requires CC BY 4.0 credit for Kabi in About and in a NOTICE file.

### Option C: hand-animated Rive file

An illustrator builds the maya in the Rive editor.
Highest polish, but it needs an illustrator and the same runtime costs as B.

## Requirements and acceptance criteria

| ID | Requirement | Acceptance |
| --- | --- | --- |
| REQ-001 | The maya is drawn from separate parts, each with its own pivot. | Golden test of the rest pose matches today's maya within a reviewed visual diff; a widget test moves a wing without moving the body. |
| REQ-002 | It breathes, blinks, glances, and flicks its tail at rest (I1). | With a fake clock, a test sees at least one blink in 6 s and a breath cycle every 3 s. |
| REQ-003 | Its eyes follow a finger on its screen and the name caret on first run (I2). | Widget tests drag a finger left and right and read the gaze value; typing moves the gaze. |
| REQ-004 | Each touch zone plays its own reaction (I3). | Widget tests tap head, belly, wing, and camera and find the matching reaction. |
| REQ-005 | Below 56, only the whole-body tap plays. | Widget test at size 40. |
| REQ-006 | Reduced motion turns off idle motion and gaze, and reactions become fades. | Widget test with `disableAnimations`. |
| REQ-007 | The maya's ticker stops when it is off screen or the app is paused. | Widget test with `TickerMode` off finds no scheduled frames. |
| REQ-008 | All FEAT-003 M2, M4, M5, and M6 rules still hold. | The existing `test/maya_test.dart` cases pass unchanged. |
| REQ-009 | A screen with the maya keeps 60 fps on Len's phone. | Profile-mode run on Len's device, recorded in the evidence log. |

## Conflicts with work in flight

- AUDIT-001 remediation Phase 6 (work in progress, commit `def87bc`) touches tests and core code; this feature starts on its own branch from `master` after Phase 6 lands.
- FEAT-005 directions changes `travel_mode_screen.dart` and the map; this feature does not touch those files (the two maya call sites there keep the same constructor).
- The known failing "never on the map..." maya test should be fixed first, inside this feature's first phase, since this feature owns that file.

## Decisions and open questions

| ID | Question | Recommendation |
| --- | --- | --- |
| Q-1 | Flutter-native rig (A), Rive via Kabi's pipeline (B), or a hand-animated Rive file (C)? | Decided: A. Len picked "Flutter rig, Kabi-style" on a decision card, 2026-11-29 20:25 (Asia/Manila). FEAT-003 D-3 stands. |
| Q-2 | Source art for tracing. `body.png` is only 360 by 293. | Len shares the original high-resolution maya file if one exists; otherwise the trace starts from an upscaled `body.png` and gets cleaned by hand. |
| Q-3 | Should the maya get a proper name? | Decided: Gala ("Gala, the Warang maya"). Len picked it on a decision card, 2026-11-29 20:27 (Asia/Manila), after the council in `research/COUNCIL-maya-name.md`. Lines and the semantic label change in Phase 6. |
| Q-4 | Chirp sounds? | Not now. Sound needs an audio package, and the app is often used in quiet places. |
| Q-5 | Which interactions from I1 to I4 to cut or add. | Keep all; they are small and share one rig. |

## Readiness

Ready for Len's review.
On approval, the next step is `docs/plans/FEAT-006-implementation.md` with phases, for example: 1 fix the known maya test and trace the parts; 2 `MayaRig` rest pose with golden parity; 3 idle layers; 4 gaze; 5 zone reactions; 6 screen hooks (first run, Search, shelf); 7 performance and device evidence.
