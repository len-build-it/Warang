# Current handoff

Created: 2026-10-16T22:55:00+08:00
Updated: 2026-12-01T07:36:00+08:00
State: FEAT-006 Phases 0-7 (PR #2) merged with `master` (including FEAT-008 portrait viewfinder fix and PR #1 keyboard field fix); AUDIT-001 remediation Phases 1-6 complete (awaiting Independent verification); FEAT-004 Phases 0-8 complete, physical-device checks pending; FEAT-003 Phases 1-10 complete, physical-device checks pending (D-2 closed in code by FEAT-006); FEAT-001 and FEAT-002 physical-device checks pending
Feature: FEAT-008 in-app camera (spec and plan revision 2, approved); FEAT-006 living Gala (spec and plan revision 1, approved); AUDIT-001 remediation (plan revision 2, Phases 1-6 complete); FEAT-005 directions (spec and plan revision 1, approved); AUDIT-001 code quality audit report (plan revision 1, complete; report revision 2); FEAT-004 places, place search, and category stamps (spec and plan revision 1, approved); FEAT-003 clay keepsake redesign (spec and plan revision 1)

## Read first

- [docs/features/FEAT-008-in-app-camera.md](docs/features/FEAT-008-in-app-camera.md), [docs/plans/FEAT-008-implementation.md](docs/plans/FEAT-008-implementation.md), and [docs/research/RES-004-in-app-camera-instants.md](docs/research/RES-004-in-app-camera-instants.md) (approved; merged on `master`)
- [docs/features/FEAT-006-living-maya.md](docs/features/FEAT-006-living-maya.md) and [docs/plans/FEAT-006-implementation.md](docs/plans/FEAT-006-implementation.md) (approved; merged via PR #2)
- [AGENTS.md](AGENTS.md), [GEMINI.md](GEMINI.md), and [CLAUDE.md](CLAUDE.md)
- [docs/SPEC_INDEX.md](docs/SPEC_INDEX.md)
- [docs/DESIGN_SPEC.md](docs/DESIGN_SPEC.md) and [docs/IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md) (architecture; T17 keeps the tile cache in `sqflite`)
- [docs/features/FEAT-003-clay-keepsake-redesign.md](docs/features/FEAT-003-clay-keepsake-redesign.md) (replaces `docs/DESIGN_SPEC.md` for appearance once implemented) and [docs/plans/FEAT-003-implementation.md](docs/plans/FEAT-003-implementation.md)
- [docs/features/FEAT-004-places-search-stamps.md](docs/features/FEAT-004-places-search-stamps.md) and [docs/plans/FEAT-004-implementation.md](docs/plans/FEAT-004-implementation.md) (approved; execute from Phase 0)
- [docs/research/RES-002-place-search-categories-progression.md](docs/research/RES-002-place-search-categories-progression.md) (background research, decided)
- [docs/research/RES-001-clay-motion-genz.md](docs/research/RES-001-clay-motion-genz.md) (background research, not a spec)
- [docs/features/FEAT-002-ponytail-cleanup.md](docs/features/FEAT-002-ponytail-cleanup.md)
- [docs/plans/FEAT-002-implementation.md](docs/plans/FEAT-002-implementation.md)
- [docs/audits/AUDIT-001-code-quality-report.md](docs/audits/AUDIT-001-code-quality-report.md) and [docs/plans/AUDIT-001-implementation.md](docs/plans/AUDIT-001-implementation.md) (verified code quality audit report; 51 findings grouped into 6 remediation batches)
- [docs/plans/AUDIT-001-remediation-implementation.md](docs/plans/AUDIT-001-remediation-implementation.md) (approved remediation plan revision 2; execute from Phase 1)

Reread these files and inspect actual Git status before acting; prior chat memory is not authoritative.

## Approval and allowed work

| Document | Approved revision or commit | Actual Len chat approval reference |
| --- | --- | --- |
| FEAT-001 feature spec | Revision 1 | 2026-10-16 chat: "approved, go ahead with all four decisions" |
| FEAT-001 plan | Revision 1 | 2026-10-16 chat: "approved, go ahead with all four decisions" |
| FEAT-002 feature spec (includes D-1, D-2) | Revision 1 | 2026-11-21 chat: "I, Len, approve FEAT-002 revision 1 (docs/features/FEAT-002-ponytail-cleanup.md) and its plan revision 1 (docs/plans/FEAT-002-implementation.md), including decisions D-1 and D-2." |
| FEAT-002 plan | Revision 1 | 2026-11-21 chat: "I, Len, approve FEAT-002 revision 1 (docs/features/FEAT-002-ponytail-cleanup.md) and its plan revision 1 (docs/plans/FEAT-002-implementation.md), including decisions D-1 and D-2." |
| FEAT-003 feature spec (includes D-1 to D-6 as recommended) | Revision 1 | 2026-11-21 20:37 project-thread decision card: "Approve as recommended" on "Approve FEAT-003 revision 1 with the recommended answers to D-1 to D-6?" |
| FEAT-003 plan (includes P-1 to P-3 as recommended) | Revision 1 | 2026-11-21 20:40 project-thread decision card: "Approve plan as written" on "Approve FEAT-003 plan revision 1 with P-1 to P-3 as recommended?" |
| FEAT-003 P-1 visual approval, T17.16 amendment, offline tile fix | Phase 6 at `c1f7163` | 2026-11-23 06:06 project thread: "1. i approve, 2. yes, update the plan 3. yes." |
| FEAT-003 map bug fixes (clustering, attribution) only; not P-1 | - | 2026-11-22 22:28 project thread: "okay you can proceed with fixing it", answering "Should I also fix two older map bugs?" |
| RES-002 recommendations and the rule overrides in FEAT-004 "Relationship to existing documents" | RES-002 draft of 2026-11-23 19:20 | 2026-11-23 19:29 project thread: "go with recommendation for all of your questions. use /council skill when youre having a hardtime. override the original doc rules in order to push this features. then come up with an implementation plan gemini can execute" |
| FEAT-004 feature spec | Revision 1 | 2026-11-23 19:37 (Asia/Manila), project thread decision card: "Approve as written" on "Approve FEAT-004 spec and plan revision 1 for Gemini to execute?" |
| FEAT-004 plan | Revision 1 | 2026-11-23 19:37 (Asia/Manila), project thread decision card: "Approve as written" on "Approve FEAT-004 spec and plan revision 1 for Gemini to execute?" |
| FEAT-004 Planned stop 2 visual approval & GitHub push | Phase 6 at `deb18a9` | 2026-11-24T06:09:23+08:00 chat: "push the changes to github, then proceed to phase 7" |
| AUDIT-001 plan | Revision 1 | 2026-11-24T07:09:41+08:00 and 2026-11-24T07:10:47+08:00 chat: "read and execute:  docs/audits/AUDIT-001-code-quality-report.md." clarified as "docs/plans/AUDIT-001-implementation.md" |
| AUDIT-001 report revision 2 corrections (editorial and severity corrections from the Claude Code review of `946b3d7`) | Report revision 2 | 2026-11-24 chat, answering the review: "Yes make the corrections, Ill have gemini re verify it" |
| AUDIT-001 remediation plan, continuous execution | Revision 2, committed as `docs(plan): AUDIT-001 remediation plan revision 2` | 2026-11-26T23:32:00+08:00 Claude Code decision card: "Approve, run without stops" on "Do you approve it (revision 2, with the fixes I'm about to make) for Gemini to run?" |
| AUDIT-001 remediation D-1 (delete `WarangToggle`, amend FEAT-003 C11 to revision 2, keep `MayaPose.footTap`) | Plan revision 2 | 2026-11-26T23:32:00+08:00 Claude Code decision card: "Delete it and amend FEAT-003" |
| AUDIT-001 remediation D-2 and D-3 as recommended | Plan revision 2 | 2026-11-26T23:32:00+08:00 Claude Code decision card: "Yes, as recommended" |
| AUDIT-001 remediation Phase 6 WIP commit and GitHub push | Phase 6 WIP on `master` | 2026-11-27T23:45:13+08:00 chat: "stop the tests, need you to commit the changes to the master branch and push it to github for now" |
| FEAT-005 L-1 online routing | Spec revision 1 | 2026-11-29T18:02:00+08:00 project thread: "road directions on the phone to save space can we only implement this as an online feature?" |
| FEAT-005 feature spec and plan (no Google Maps button) | Revision 1 | 2026-11-29T18:07:00+08:00 project-thread decision card: "Approve as written" |
| FEAT-006 Q-1 option A (Flutter rig, no Rive) | Spec revision 1 | 2026-11-29T20:25:00+08:00 project-thread decision card: "Flutter rig, Kabi-style" |
| FEAT-006 Q-3 mascot name Gala | Spec revision 1 | 2026-11-29T20:27:00+08:00 project-thread decision card: "Gala" |
| FEAT-006 feature spec and plan | Revision 1 | 2026-11-29T20:27:00+08:00 project-thread decision card: "Approve as written" on "Approve the FEAT-006 living Gala spec and build plan?" |
| FEAT-006 Phase 2 parity stop (amber feet and W, cheer wears party hat, props at every size, avatar on trip colour) | Phase 2 at `34d5a81` | 2026-11-30T13:11:00+08:00 project thread: "Okay im satisfied with those" (confirmed 2026-11-30 chat: "Parity is approved. Read docs/handoffs/GEMINI-HANDOFF-2026-11-30-FEAT-006-phases-3-7.md in Warang-feat-006 and follow it for Phases 3 to 7.") |
| FEAT-006 Phase 5 feel stop (idle, gaze, and touch zones) | Phase 5 at `f6dc3c2` | 2026-11-30T14:44:46+08:00 chat: "I approve, proceed to phase 6 -7" |
| FEAT-006 Phase 7 physical-device profile APK check | Phase 6 at `5580ff0` (`app-profile.apk`) | 2026-11-30T15:26:42+08:00 chat: "Allright its good, proceed to the next phase" |
| FEAT-007 feature spec and plan, decisions T-1 to T-5 and P-1, P-2 as recommended | Revision 1 | 2026-11-29T20:30:41+08:00 project-thread decision card: "Approve as recommended" on "Approve the Gala tour spec and plan with the recommended decisions?" |
| Gemini implements FEAT-005 and FEAT-006 | - | 2026-11-29T20:28:28+08:00 project chat: "Implementing those will be handled by gemini, can you create the handoff for it." |
| FEAT-008 feature spec and plan, decisions C-1 to C-5 as recommended | Revision 1 | 2026-11-30 15:49 (Asia/Manila) decision card: "Approve as recommended" (C-1 review after the shot, C-2 selfies saved as seen, C-3 no gallery import, C-4 no gallery copy, C-5 no Gala on the camera) |
| FEAT-008 spec and plan revision 2 (remove device/look stops, add `permission_handler`, horizontal front flip behind constant, continuous Phases 1-5) | Revision 2 | 2026-11-30T16:20:23+08:00 chat: Len approved plan revision 2 removing Phase 1 device stop and Phase 4 look stop, adding latest stable `permission_handler` for camera permission only, flipping front-lens stills horizontally behind one named constant, and running Phases 2-5 continuously to final APK |

Allowed phases (AUDIT-001 remediation): Phases 1-6 of plan revision 2 continuously without approval stops, with every gate passing in every phase, then stop before Independent verification; never push and never add a dependency.
This approval replaces directive 3 ("mandatory hard stops") in `AGENTS.md` for this plan only.

Allowed phases (AUDIT-001, complete): Phases 0-4 continuously without hard stops (plan revision 1), never editing product code and never pushing.

Allowed phases (FEAT-002, complete): Phases 1-4 continuously without hard stops (Len's instruction, 2026-11-21), with every gate passing in every phase.
Allowed phases (FEAT-003): Phases 1-10 continuously, with every gate passing, and one stop after Phase 6 for Len's visual review (plan P-1).
Allowed phases (FEAT-005): Phases 0-5 of plan revision 1 continuously, with every gate passing, stopping only at the Phase 1 service stop (if needed) and after Phase 4 for Len's visual review, then stop before Independent verification; never push and never add a dependency.
Allowed phases (FEAT-006): Phases 0-7 of plan revision 1 continuously, with every gate passing, stopping after Phase 1 (art), Phase 2 (parity), and Phase 5 (feel) for Len's review; never push and never add an app dependency.
Allowed phases (FEAT-007): all phases of plan revision 1 continuously, with every gate passing, stopping after Phase 5 for Len's visual review; never push, never add a dependency, permission, or database column.
These replace the per-phase hard stop in `GEMINI.md` for these three plans only.
Allowed phases (FEAT-004): Phases 0-8 continuously, with every gate passing, stopping only at the Phase 1 size budget (if exceeded after the P-1 reductions) and after Phase 6 for Len's visual review.
Allowed phases (FEAT-008): Phases 0-5 of plan revision 2 continuously on `feat/in-app-camera` (from `master`), with every gate and golden passing and no intermediate device or look stops; add `camera: ^0.12.2` and `permission_handler` (latest stable, camera permission only); never push.

## Progress and working tree

FEAT-001 is complete (`a85a915`).
FEAT-002 revision 1 approved at `cfeccc6`; visual baseline committed at `5d679f1`; Phase 1 complete at `c1602c5`; Phase 2 complete at `1ac6fe8`; Phase 3 complete at `549f571`; Phase 4 complete (clutter removed, completed design docs archived to `docs/archive/`, references and `docs/SPEC_INDEX.md` updated, final gates 1-6 passed with 97 tests, 13 direct dependencies, and 7650 hand-written `lib/` lines).
FEAT-003 spec, plan, and research committed at `9a5b3f7`; visual baseline committed at `0491ab7`.
FEAT-003 Phase 1 (contrast and neutral tokens) complete in the commit `docs(plan): FEAT-003 phase 1 - contrast and neutral tokens`.
FEAT-003 Phase 2 (keepsake typography) complete in the commit `docs(plan): FEAT-003 phase 2 - keepsake typography`.
FEAT-003 Phase 3 (clay icon set) complete in the commit `docs(plan): FEAT-003 phase 3 - clay icon set`.
FEAT-003 Phase 4 (clay foundation and components) complete in the commit `docs(plan): FEAT-003 phase 4 - clay foundation and components`.
FEAT-003 Phase 5 (dock and You sheet) complete in the commit `docs(plan): FEAT-003 phase 5 - dock and You sheet`.
FEAT-003 Phase 6 (map, capture, and moment card) complete in the commit `docs(plan): FEAT-003 phase 6 - map, capture, and moment card`; the P-1 visual review stop is open.
FEAT-003 Phase 6 visual review fixes (8 must-fix, 8 polish) complete in the commit `docs(plan): FEAT-003 phase 6 - visual review fixes`; the P-1 stop stays open for Len's approval of the re-render.
The two older map bugs (clustering, attribution) are fixed in the commit `docs(plan): FEAT-003 phase 6 - map bug fixes`.
P-1 approved; the full-zoom cluster tap and the offline tile fix are in the commit `docs(plan): FEAT-003 phase 6 - approval and last fixes`.
FEAT-003 Phase 7 complete in the commit `docs(plan): FEAT-003 phase 7 - trip colours and shelf`.
FEAT-003 Phase 8 complete in the commit `docs(plan): FEAT-003 phase 8 - search, news, and settings`.
FEAT-003 Phase 9 complete in the commit `docs(plan): FEAT-003 phase 9 - interactive maya`.
FEAT-003 Phase 10 complete in the commit `docs(plan): FEAT-003 phase 10 - polish and documents`.
FEAT-004 spec and plan committed at `e4539d6`; visual baseline committed at `c22ec04`; Phase 0 complete in `docs(plan): FEAT-004 phase 0 - documents and baseline` (`feabe48`); Phase 1 complete in `docs(plan): FEAT-004 phase 1 - place book builder` (`1dec458`); Phase 2 complete in `docs(plan): FEAT-004 phase 2 - place book in the app` (`6683783`); Phase 3 complete in `docs(plan): FEAT-004 phase 3 - places table and migration` (`899ccef`); Phase 4 complete in `docs(plan): FEAT-004 phase 4 - categories and glyphs` (`30d5d31`); Phase 5 complete in `docs(plan): FEAT-004 phase 5 - place picker and capture suggestion` (`7ab55a5`); Phase 6 complete in `docs(plan): FEAT-004 phase 6 - map search and category filter` (`deb18a9`, pushed to GitHub); Phase 7 complete in `docs(plan): FEAT-004 phase 7 - category stamps` (`175d80a`); Phase 8 complete in `docs(plan): FEAT-004 phase 8 - polish and documents` (`7d6703f`; 329 tests passing, 58 PNGs at 200% text in `docs/evidence/FEAT-001/feat-004-phase-8-text-2x/` with 0 overflows).
AUDIT-001 (audited commit `7d6703f`, Flutter 3.44.7 / Dart 3.12.2, zero product files changed): Phase 0 complete in `docs(audit): AUDIT-001 phase 0 - baseline and inventory` (`17dcddb`); Phase 1 complete in `docs(audit): AUDIT-001 phase 1 - automated scans` (`9448f82`); Phase 2 complete in `docs(audit): AUDIT-001 phase 2 - manual review` (`081d32d`); Phase 3 complete in `docs(audit): AUDIT-001 phase 3 - verified candidates` (`4437761`); Phase 4 complete in `docs(audit): AUDIT-001 phase 4 - quality report` (`946b3d7`; 50 findings, not pushed).
Report revision 2 in the commit `docs(audit): AUDIT-001 report revision 2 - review corrections` (`944beac`) applies the Claude Code review: 3 false sub-claims withdrawn (R8 in `AUD-042`, the Undo part of `AUD-009`, the trip form step 0 part of `AUD-005`), wrong names or code descriptions corrected in 9 findings, 7 severities lowered, `AUD-001` proof strengthened with `aapt2` on the built release APKs, and new `AUD-051` (archive scripts archive stale APKs); totals are 51 findings, 32 Confirmed and 19 Plausible, 259 removable lines, `check_report.py` `0 problems`, and `check_identifiers.py` leaves only external API, lint, and historical names.
Gemini re-verified revision 2 on 2026-11-24 against the code, local build outputs, Flutter SDK, and Drift pub cache, confirming all corrections and fixing one line-range typo in `AUD-017` (`database.dart:69-133`, not `69-73`).
Top five AUDIT-001 findings to fix first (revision 2): `AUD-001` (release APKs omit `android.permission.INTERNET`), `AUD-002` (fresh map tiles revalidate on every view with no HTTP timeout), `AUD-004` (photo processing on the UI isolate, with unbounded avatar picks), `AUD-005` (Back and Close mid-save on capture and the trip form), `AUD-006` (multi-step moment edits outside one transaction).
Preserve the existing untracked paths: `.agents/skills/*`, `.agents/templates/`, `.claude/`, `CLAUDE.md`, `docs/evidence/FEAT-001/claude-review/`, `releases/`, and `scripts/`.
AUDIT-001 remediation plan revision 1 was drafted on 2026-11-24 and reviewed by Claude Code on 2026-11-26; revision 2 fixes the review findings (tile database upgrade for the new last-access column, no chunked place book copy, FEAT-003 C11 amendment, toggle test range 289-326, About version test, probe-source step, sourced execution mode).
AUDIT-001 remediation Phase 1 complete in `fix(android): AUDIT-001 phase 1 - release manifest, gradle, and version` (`36138c8`); Phase 2 complete in `fix(map): AUDIT-001 phase 2 - tile cache, surface state, and location helper` (`1330e50`); Phase 3 complete in `perf(media): AUDIT-001 phase 3 - off-isolate media, place book, and image hygiene` (`4d5dfad`); Phase 4 complete in `fix(data): AUDIT-001 phase 4 - transactions, save guards, and state safety` (`db53772`); Phase 5 complete in `refactor(cleanup): AUDIT-001 phase 5 - dead code, yagni, and hygiene` (`1d733f4`; full `flutter test`: 347 passed, `flutter analyze` clean, FEAT-003 amended to revision 2 per D-1, `assets/Logo2.png` and `design/ui-update/baseline/` removed per D-2).
Remediation Phase 6 complete in `refactor(core): AUDIT-001 phase 6 - clean extractions, deterministic tests, and tooling` (fixed fake-clock/`runAsync` deadlock in `test/utility_screens_test.dart`, `flutter analyze` clean, Python syntax check exit 0, full `flutter test` passed 347 tests with 0 failures).
FEAT-006 Phases 0-1 complete on `feat/living-maya`; Phase 1 re-traced from Len's 1254x1254 original with `python -I tool/maya/trace_gala.py` (`lib/features/maya/rig/maya_paths.g.dart` 89,244 bytes, 22 parts, deterministic, formatter-clean); Len approved the re-trace and Phase 2 on 2026-11-30 12:14 (Asia/Manila), project thread: "Yes proceed" (feet and the W stay amber).
FEAT-006 Phase 2 complete in `feat(maya): FEAT-006 phase 2 - layered rig`: `MayaPainter` (`lib/features/maya/rig/maya_painter.dart`) paints the traced parts with per-part pivot transforms, `MayaFigure` uses it (props held or worn instead of clay badges), `MayaHead` replaces the cropped image in the avatar bubble, 358 tests pass.
FEAT-006 Parity stop approved by Len on 2026-11-30 13:11 (Asia/Manila), project thread: "Okay im satisfied with those" (covers amber feet and W, cheer wears the party hat, props at every size, avatar on the trip colour), for `docs/evidence/FEAT-006/phase-2/parity_sheet.png`.
FEAT-006 Phase 3 complete in `feat(maya): FEAT-006 phase 3 - idle life` (`3c781d0`): `MayaStateMachine` (`lib/features/maya/rig/maya_state_machine.dart`) and `MayaRig` (`lib/features/maya/rig/maya_rig.dart`) drive breathing, blinking, glancing, tail flick, feather ruffle, and 45 s preening on one `Ticker` using FEAT-003 spring tokens, pausing when `TickerMode` is off or the app is paused, and matching the exact Phase 2 rest golden under reduced motion (366 tests pass, debug APK built, 58 UX screenshots captured).
FEAT-006 Phase 4 complete in `feat(maya): FEAT-006 phase 4 - gaze` (`939cb96`): `MayaGaze` (`lib/features/maya/rig/maya_gaze.dart`) tracks pointers on Gala's active route without absorbing events and follows optional `gazeTarget` (`ValueListenable<Offset?>`), clamping eyes inside the head bounds; added `MayaPlace.tour` and `"tour"` lines in `assets/data/maya_lines.json` (372 tests pass, debug APK built, 58 UX screenshots captured).
FEAT-006 Phase 5 complete in `feat(maya): FEAT-006 phase 5 - touch zones` (`f6dc3c2`): `MayaZone` (`lib/features/maya/rig/maya_zone.dart`) hit-tests the traced `mayaPartSpecs` paths transformed by the current `MayaRigPose` (head hop + line, belly giggle, wing wave, camera lift + white flash over Gala only + "Got you!", 3-tap dizzy swirl + shake-off, slow stroke with <=3 `selectionClick` haptics + bounce, drag wing-flap + landing squash, fast flick loop inside Gala's box, 5-in-a-minute calm rule, whole-body tap below 56; 384 tests pass, debug APK built, 58 UX screenshots captured); Feel stop approved by Len on 2026-11-30T14:44:46+08:00 ("I approve, proceed to phase 6 -7").
FEAT-006 Phase 6 complete in `feat(maya): FEAT-006 phase 6 - screen hooks` (`5580ff0`): wired first-run caret gaze and `"Nice to meet you, {name}!"` greeting (`onboarding_screen.dart`), Search binocular sweep while typing and lower afterwards (`search_tab_screen.dart`), Trips shelf scroll balance lean and new-card nod (`home_tab_screen.dart`), once-per-day morning stretch between 05:00 and 09:00 (`maya_companion.dart`), About wordmark tap `"Warang! Let's go!"` (`about_screen.dart`), animated milestone cheer keeping party hat (`maya_state_machine.dart`), and Gala lines + `"Gala, the Warang maya"` semantic label (`assets/data/maya_lines.json`, `maya_companion.dart`); 391 tests pass, debug APK built, 58 UX screenshots captured.
FEAT-006 Phase 7 complete in `docs(evidence): FEAT-006 phase 7 - device evidence and handoff`: built fresh `app-profile.apk` (97.2 MB from `5580ff0`), Len verified on his physical Android phone on 2026-11-30T15:26:42+08:00 ("Allright its good, proceed to the next phase"; numeric ms readings not logged), updated `HANDOFF.md`, `docs/SPEC_INDEX.md`, `docs/plans/FEAT-006-implementation.md`, and `docs/evidence/FEAT-006-verification.md`; final format, analyze, and full 391-test suite green.
FEAT-008 Phase 0 complete in `docs(plan): FEAT-008 phase 0 - documents and baseline` on `feat/in-app-camera` from `master` (`36b8612`) in worktree `Warang-feat-008` (`flutter analyze` clean, `flutter test` 347 passed / 0 failed, `flutter build apk --debug` exit 0; 10 pre-existing unformatted files on `master` noted in `docs/evidence/FEAT-008-verification.md`).
FEAT-008 Phase 1 complete in `feat(capture): FEAT-008 phase 1 - camera plugin spike` (`camera: ^0.12.2`, `permission_handler: ^12.0.1` / `12.0.3`, `CAMERA` permission added, plugin-injected `RECORD_AUDIO`, `WRITE_EXTERNAL_STORAGE`, and `READ_EXTERNAL_STORAGE` stripped via `tools:node="remove"` and verified absent in merged manifest, debug-only `CameraSpikeScreen` at `/debug/camera-spike`, host gates passed; on-device measurements deferred to Len's final APK test per plan revision 2).
FEAT-008 Phase 2 complete in `feat(capture): FEAT-008 phase 2 - camera seam, permission states, fallback` (`CaptureCamera`, `CameraxCaptureCamera` with `kFlipFrontCameraStillsHorizontally`, `CameraPermissionCard`, `FakeCaptureCamera`, `CaptureScreen` viewfinder/review/lifecycle, 356 passing tests).
FEAT-008 Phase 3 complete in `feat(capture): FEAT-008 phase 3 - viewfinder design` (`Viewfinder` with black backdrop, cover preview, top/bottom scrims, clay pills, 76 dp amber shutter, zoom chips, pinch zoom, tap-to-focus ring, lens-cap shimmer, landscape away from notch; 359 passing tests and 16 new light/dark phone/wide goldens verified).
FEAT-008 Phase 4 complete in `feat(capture): FEAT-008 phase 4 - develop, retake, accessibility` (`WarangMotion.slide` develop/retake animation, temp-file cleanup on Retake, system back, reduced motion cut, >= 48 dp targets, TalkBack order, 200% text scale verified, FEAT-003 REQ-008 unchanged; 364 passing tests).
FEAT-008 Phase 5 complete in `feat(capture): FEAT-008 phase 5 - device pass` (Phase 1 debug route removed, all 5 final gates passed with 364 tests and 0 failures, merged manifest confirmed CAMERA-only addition, final APK built at `Warang-feat-008/build/app/outputs/flutter-apk/app-debug.apk`; on-phone checklist pending Len).
FEAT-008 post-merge viewfinder bugfix (2026-12-01 on `master` in `Warang-master`, `63a07c6`): documented `CaptureCamera.previewAspectRatio` as the landscape sensor ratio (`width / height > 1`), updated `FakeCaptureCamera` default from `3 / 4` to `16 / 9`, oriented `_CoverPreview` inner box to `(1000, 1000 * ratio)` in portrait and `(1000 * ratio, 1000)` in landscape under `FittedBox(fit: BoxFit.cover)` + `ClipRect`, added `WarangGlyphs.flash` and `WarangGlyphs.flashOff` (rebuilt `assets/fonts/WarangIcons.ttf` and `lib/app/theme/warang_icons.dart`), added portrait (`9/16`) and landscape (`16/9`) preview aspect-ratio regression test (`365` tests passing, 16 viewfinder goldens in `docs/evidence/FEAT-001/feat-008-viewfinder-fix/`).
FEAT-008 viewfinder pill colour and contrast note (2026-12-01): `ViewfinderPill` uses theme-aware `WarangNeutrals.of(context)` (`surface` and `ink`) per FEAT-003 V1/REQ-024 and FEAT-008's `surface` pill spec, so Close, flash, and Flip already render as light `#FBFAF5` clay pills with `#1A1D18` dark ink in Light theme and as dark `#221F19` clay pills with `#EDEBE3` ink in Dark theme (which is why they appeared dark during Len's dark-mode phone test).
Forcing light `#FBFAF5` pills in Dark theme was not done because a WCAG 2.2 contrast check over a bright `#FFFFFF` scene shows `lightSurface` (`#FBFAF5`) fails 3:1 non-text UI boundary contrast even under the scrims (`1.54:1` under the 20% black top scrim `#CCCCCC`, `2.01:1` under the 30% black bottom scrim `#B2B2B2`, `1.05:1` with no scrim; internal text `#1A1D18` on `#FBFAF5` is `16.30:1`), whereas `darkSurface` (`#221F19`) passes over bright scenes (`10.23:1` under 20% scrim, `7.84:1` under 30% scrim; internal text `#EDEBE3` on `#221F19` is `13.77:1`).
If Len wants light `#FBFAF5` pills forced in Dark theme anyway (for example with a dark outline so they remain visible over bright skies), that needs an explicit spec amendment.

## Checks and evidence

Baseline on 2026-11-24 at `7d6703f` (verified again at `081d32d` after deleting temporary V3 probes): `flutter analyze` reported `No issues found!`, `flutter test` passed 329 tests (0 failed), `python docs/audits/AUDIT-001/scripts/check_report.py` printed `0 problems`, and `git diff --stat 7d6703f -- lib test tool android ios assets design pubspec.yaml pubspec.lock analysis_options.yaml` printed nothing.
AUDIT-001 report and evidence: [docs/audits/AUDIT-001-code-quality-report.md](docs/audits/AUDIT-001-code-quality-report.md), [docs/evidence/AUDIT-001-verification.md](docs/evidence/AUDIT-001-verification.md), and scans `00` to `23` under `docs/audits/AUDIT-001/scans/`.
Baseline on 2026-11-21 at `a85a915`: `flutter test` passed 96 tests, and `flutter analyze` reported `No issues found!`.
FEAT-004 evidence: [docs/evidence/FEAT-004-verification.md](docs/evidence/FEAT-004-verification.md), with baseline screenshots under `docs/evidence/FEAT-001/feat-004-baseline/`.
FEAT-006 evidence: [docs/evidence/FEAT-006-verification.md](docs/evidence/FEAT-006-verification.md).
FEAT-008 evidence: [docs/evidence/FEAT-008-verification.md](docs/evidence/FEAT-008-verification.md).
FEAT-003 evidence: [docs/evidence/FEAT-003-verification.md](docs/evidence/FEAT-003-verification.md), with screenshots under `docs/evidence/FEAT-001/feat-003-*`.

FEAT-002 evidence: [docs/evidence/FEAT-002-verification.md](docs/evidence/FEAT-002-verification.md).
FEAT-001 evidence: [docs/evidence/FEAT-001-verification.md](docs/evidence/FEAT-001-verification.md).

## Blockers and attempts

| Problem | Fix-and-check attempts used (maximum 3) | Changes tried and observed result | Required decision or access |
| --- | --- | --- | --- |
| None blocking | - | - | - |

## Next action

000-feat008. **FEAT-008 (viewfinder bugfix complete - Len's on-phone APK re-test):** Install `C:\Users\User\Desktop\PersonalProjects\04-FUN-STUFF\WARANG\Warang-master\build\app\outputs\flutter-apk\app-debug.apk` on Len's Android phone, confirm the portrait viewfinder no longer looks stretched/wobbly and shows the new lightning-bolt flash glyph (`flashOff` when Off, `flash` when Auto/On), and run the 9-item on-phone checklist in [docs/evidence/FEAT-008-verification.md](docs/evidence/FEAT-008-verification.md); if front-camera text is mirrored relative to the preview, flip `kFlipFrontCameraStillsHorizontally` in `lib/app/camera/camerax_capture_camera.dart`.
000. **AUDIT-001 remediation (independent verification):** Execute the Independent verification phase of [docs/plans/AUDIT-001-remediation-implementation.md](docs/plans/AUDIT-001-remediation-implementation.md) revision 2 in a separate agent or fresh session.
001. **FEAT-005 (ready):** execute FEAT-005 plan revision 1 on `feat/directions-to-a-place` from `master`, in its own `git worktree`.
002. **FEAT-006 (complete, merged via PR #2):** all Phases 0-7 and Len's physical-device check complete and merged into `master`.
003. **Working tree note (2026-11-29):** the main `Warang/` checkout is on `fix/place-search-nearest-first` (`d5740e4`, not merged to `master`) with uncommitted formatting edits; do not discard, rebase, or merge it without Len.
004. **FEAT-007 (after FEAT-005 is merged; ask Len to merge FEAT-005):** execute FEAT-007 plan revision 1 on `feat/first-time-tour` from `master`, in its own `git worktree`; if FEAT-006 has not landed, use `MayaPlace.firstRun` and wire `MayaPlace.tour` and `gazeTarget` later.
00. **FEAT-004:** Phases 0-8 complete (`docs(plan): FEAT-004 phase 8 - polish and documents`). Waiting on Len for the 5-item physical-device checklist in [docs/evidence/FEAT-004-verification.md](docs/evidence/FEAT-004-verification.md) (and optional push of Phase 7-8 commits to GitHub).
0. **FEAT-003:** implemented through Phase 10. Waiting on Len for physical-device checks (REQ-023 steps are in the evidence log) and the layered maya art (D-2).
1. **Claude UI screenshot capture (requested 2026-11-21):** capture fresh UI screenshots from the current codebase (`ba0c56a`) using [tool/ux_screenshots_test.dart](tool/ux_screenshots_test.dart).
   - Working directory: `C:\Users\User\Desktop\PersonalProjects\04-FUN-STUFF\WARANG\Warang` (inner repo root, not the outer `WARANG/` folder).
   - Command (choose a fresh label such as `claude-review` or `latest`):
     `flutter test tool/ux_screenshots_test.dart --update-goldens --dart-define=UX_LABEL=claude-review`
   - Output: 30 PNGs (15 screens in both dark and light themes, 390x844 @ 2x DPR) written to `docs/evidence/FEAT-001/<UX_LABEL>/`.
   - Hard rules: never run `--update-goldens` on `UX_LABEL=final` or `UX_LABEL=feat-002-baseline`, do not modify app code or tests unless Len asks, delete `tool/failures/` if created, preserve the listed untracked paths, and do not commit generated screenshots unless Len asks.
   - Known Windows gotcha: if Flutter fails to delete `build\unit_test_assets`, remove that ignored directory and rerun.
   - Note: OSM map tiles do not load in the test host (map renders as ground colour and `Codec failed to produce an image` logs are expected); `08_home_scrolled_*` and `12_capture_*` depend on the system date/clock.
2. **Len physical-device validation:** Len runs the FEAT-001 and FEAT-002 physical-device checklists.

External names: `WarangToggle`, `gazeTarget`
