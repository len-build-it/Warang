# Implementation Plan: FEAT-006 A living, more interactive maya

Created: 2026-11-29T20:35:00+08:00
Updated: 2026-11-29T20:35:00+08:00
Revision: 1
Status: Approved
Feature spec and revision: [docs/features/FEAT-006-living-maya.md](../features/FEAT-006-living-maya.md) revision 1
Approved baseline: FEAT-003 revision 2 (M2, M4, M5, M6 unchanged; D-3 "No Rive" stands)
Len's chat approval: Q-1 option A, decision card 2026-11-29 20:25 (Asia/Manila), "Flutter rig, Kabi-style"; spec and plan approved on a decision card, 2026-11-29 20:27 (Asia/Manila), "Approve as written"
Target branch: `feat/living-maya`, created from `master` after AUDIT-001 remediation Phase 6 is committed (verify with `git log` before Phase 0)

## Scope

This plan implements REQ-001 to REQ-009 of FEAT-006 with option A: traced vector parts, a `CustomPainter` rig, and a Dart layered state machine.

No package may be added to `pubspec.yaml`.
The tracing tool is a developer tool under `tool/maya/` and never ships in the app; if it uses Node and `potrace`, those stay in `tool/maya/package.json`.
If a task seems to need an app dependency, sound, a network call, or a change to FEAT-003 M2, M4, M5, or M6, record it in `HANDOFF.md` and leave it undone.

Do not edit files that other work owns: `lib/features/travel_mode/travel_mode_screen.dart`, `lib/features/map/` (FEAT-005 directions), and the FEAT-007 first-time tour files: everything under `lib/features/tour/`, `test/tour_test.dart`, `lib/app/shell/app_shell.dart`, `lib/app/shell/dock.dart`, `lib/features/map/warang_map.dart`, `lib/data/repository.dart`, and the tour row in `lib/features/settings/settings_screen.dart`.
FEAT-007 adds one line to `onboarding_screen.dart` `start()`; whichever feature lands second rebases and keeps both changes.
The two `MayaCompanion` call sites in `travel_mode_screen.dart` must keep compiling unchanged.
Preserve untracked work (`.agents/`, `.claude/`, `CLAUDE.md`, `releases/`, `scripts/`); never use `git add -A` or `git add .`.

New names: `MayaRig`, `MayaPart`, `MayaPainter`, `MayaStateMachine`, `MayaLayer`, `MayaGaze`, `MayaZone`, `lib/features/maya/rig/`, `lib/features/maya/rig/maya_paths.g.dart`, `tool/maya/`.
Len named the mascot Gala (spec Q-3); the name changes only `assets/data/maya_lines.json` and the semantic label; class names stay `Maya*`.

### Execution mode

Phases run continuously, with three planned stops:

1. **Art stop (after Phase 1):** send Len the traced parts sheet; if Q-2 brings a high-resolution source, trace from it.
2. **Parity stop (after Phase 2):** send the rest-pose golden next to today's maya in both themes; wait for approval.
3. **Feel stop (after Phase 5):** send a short screen recording of the idle, gaze, and touch reactions; wait for approval before the screen hooks.

### Gates that every phase must pass

Run from the repository root, in order, before the checkpoint commit:

1. `dart format --output=none --set-exit-if-changed lib test tool` -> exit 0.
2. `flutter analyze` -> `No issues found!`.
3. `flutter test --timeout 120s` -> `All tests passed!`, count recorded; the count may only grow.
4. `flutter build apk --debug` -> exit 0.
5. Visual gate: `flutter test tool/ux_screenshots_test.dart --update-goldens --dart-define=UX_LABEL=feat-006-phase-N`; list every difference against the previous phase in the evidence log.

Record actual output in `docs/evidence/FEAT-006-verification.md`, created in Phase 0.
Tests drive time with a fake clock and `tester.pump`, never real waits.

## Phase 0: Documents, baseline, and the known failing test

- [x] Create the branch; commit the spec, this plan, `docs/SPEC_INDEX.md` rows, and `HANDOFF.md` approval rows quoting Len's words.
- [x] Run the full suite and record the baseline.
- [x] Fix the known failing "never on the map..." case in `test/maya_test.dart` (find the real cause first; never skip it).

Checkpoint: `docs(plan): FEAT-006 phase 0 - documents and baseline`

## Phase 1: Trace the parts

Requirements: REQ-001 (art)

- [x] Build `tool/maya/trace` that splits the source art into parts by colour and region and vectorises each part.
- [x] Parts: body, belly with "W", head, eyes (open, closed, happy, swirl), cheeks, beak (closed, open), left wing, right wing, tail, two feet, camera, and props (bag, postcard, binoculars, nightcap, party hat).
- [x] Paint the hidden areas under the wings and head once, by hand, in the source parts sheet.
- [x] Generate `lib/features/maya/rig/maya_paths.g.dart` with each part's paths, colours, and pivot; mark it generated.
- [x] Render a parts sheet PNG for the art stop.
- [x] If any Kabi code is adapted, add the CC BY 4.0 credit to a `NOTICE` file and the About screen. (None adapted; pure Dart tracer.)

Verification: the generated file is deterministic (running the tool twice gives no diff); app size grows by less than 100 KB.
Checkpoint: `feat(maya): FEAT-006 phase 1 - traced parts`

## Phase 2: The rig at rest

Requirements: REQ-001, REQ-008

- [x] `MayaPainter` draws the parts in a hierarchy with per-part pivot, angle, offset, scale, and opacity.
- [x] `MayaFigure` switches from `body.png` to the rig, keeping its constructor; props become held parts instead of clay badges.
- [x] Head-only mode for the 40 avatar bubble.
- [x] Keep `body.png` for the app icon only.

Verification: rest-pose goldens at 40, 56, 120, and 160 in both themes; all existing `maya_test.dart` cases pass unchanged.
Stop: parity review with Len.
Checkpoint: `feat(maya): FEAT-006 phase 2 - layered rig`

## Phase 3: Alive at rest

Requirements: REQ-002, REQ-006, REQ-007

- [x] `MayaStateMachine` on one `Ticker` with layers: body pose, blink, face, gaze, ambient; crossfades and follow-through use the FEAT-003 spring tokens.
- [x] I1 behaviours: breathing, blinking, glancing, tail flick and ruffle, preening after 45 s.
- [x] Pause when `TickerMode` is off or the app is paused; reduced motion turns idle motion off.

Verification: fake-clock tests for blink and breath timing, ticker pause, and reduced motion.
Checkpoint: `feat(maya): FEAT-006 phase 3 - idle life`

## Phase 4: Gaze

Requirements: REQ-003

- [x] `MayaGaze` eases look X and Y toward a target from a pointer anywhere on the maya's screen (a `Listener` at the route level that never absorbs events).
- [x] Optional `gazeTarget` (`ValueListenable<Offset?>`, a global position; `null` means no target) on `MayaCompanion`, used for the name caret on first run and by the FEAT-007 tour for the highlighted control's centre.
- [x] For FEAT-007: add `MayaPlace.tour` and a `"tour"` key in `assets/data/maya_lines.json` with short tap lines; keep the constructor otherwise unchanged.

Verification: widget tests read the gaze while a finger moves and while text is typed; tests prove taps on other controls still reach them.
Checkpoint: `feat(maya): FEAT-006 phase 4 - gaze`

## Phase 5: Touch by zone

Requirements: REQ-004, REQ-005

- [x] `MayaZone` hit regions from the part paths: head, belly, wing, camera.
- [x] I3 reactions, the slow stroke, the fast flick inside its own box, and the dizzy eyes; keep the five-in-a-minute calm rule.
- [x] Below 56, a single whole-body tap.

Verification: widget tests per zone and gesture, plus the existing gesture tests.
Stop: feel review with Len (screen recording).
Checkpoint: `feat(maya): FEAT-006 phase 5 - touch zones`

## Phase 6: Screen hooks

Requirements: REQ-003, I2, I4

- [x] First run: caret gaze and "Nice to meet you, {name}!" after Start.
- [x] Search: binocular sweep while typing, lowered when results appear.
- [x] Trips shelf: balance lean on scroll; a nod toward a new trip card.
- [x] Morning stretch once per day; About wordmark tap; animated milestone cheer.
- [x] New lines in `assets/data/maya_lines.json` that use the name Gala, and the semantic label "Gala, the Warang maya".

Verification: widget tests for each hook; placement tests from FEAT-003 M2 still pass.
Checkpoint: `feat(maya): FEAT-006 phase 6 - screen hooks`

## Phase 7: Performance, device check, and handoff

Requirements: REQ-009

- [x] Profile-mode run on Len's phone on the Trips shelf and first run; record frame times. (Len tested `app-profile.apk` from `5580ff0` on 2026-11-30 and approved: "Allright its good, proceed to the next phase"; numeric ms readings were not captured.)
- [x] Update `HANDOFF.md`, `docs/SPEC_INDEX.md`, and the evidence log; open the pull request. (Docs updated and committed; pushing `feat/living-maya` and opening the PR awaits Len's explicit push authorization.)

Checkpoint: `docs(evidence): FEAT-006 phase 7 - device evidence and handoff`

## Recovery

Each phase is one commit; revert a phase with `git revert` of its checkpoint.
If the rig misses parity at the Phase 2 stop, `MayaFigure` keeps `body.png` behind the same constructor and later phases wait.
