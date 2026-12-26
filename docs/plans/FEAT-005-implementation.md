# Implementation Plan: FEAT-005 Directions to a place

Created: 2026-11-29T18:25:00+08:00
Updated: 2026-11-29T18:25:00+08:00
Revision: 1
Status: Approved
Feature spec and revision: [docs/features/FEAT-005-directions-to-a-place.md](../features/FEAT-005-directions-to-a-place.md) revision 1
Approved baseline and architecture revisions: `docs/IMPLEMENTATION_PLAN.md` section 2 as narrowed by FEAT-005 "Relationship to existing documents"; FEAT-003 revision 2 for appearance; FEAT-004 revision 1 for the place marker
Len's chat approval: 2026-11-29 18:07 (Asia/Manila), project-thread decision card "Approve as written" (spec and plan revision 1, no Google Maps button)
Target branch: `feat/directions-to-a-place`, created from `master` after AUDIT-001 remediation Phase 6 is committed (verify with `git log` before Phase 0)

## Scope

This plan implements REQ-001 to REQ-013 of FEAT-005, with Len's decision L-1 and the proposed decisions D-4 to D-7.

No package dependency may be added to `pubspec.yaml`.
The only new network call is the D-1 route request.
If a task seems to need any other network call, a new dependency, a schema change, or a design change beyond FEAT-005, record it in `HANDOFF.md` and leave it undone.

Do not edit these files, which other work owns right now: `lib/data/places/place_book.dart`, `lib/data/places/fts_query.dart`, `lib/app/theme/components.dart` (`WarangField`), and their tests.
If a conflict appears when rebasing on `master`, keep the other work's version and adapt this branch.

Preserve existing untracked work: `.agents/skills/*`, `.agents/templates/`, `.claude/`, `CLAUDE.md`, `releases/`, `scripts/`, and `docs/evidence/FEAT-001/claude-review/`.
Never stage those paths, and never use `git add -A` or `git add .`.

New names: `RouteSource`, `OsrmRouteSource`, `RouteResult`, `RouteFailure`, `TravelMode`, `decodePolyline6`, `straightLine`, `routeSourceProvider`, `DirectionsCard`, `isStraightLine`, `lib/features/directions/`
External names: FOSSGIS OSRM (`routing.openstreetmap.de`), OSRM route API v1, `dart:io` `HttpClient`, `flutter_map` `PolylineLayer`, `latlong2` `Distance`, OSRM `NoRoute` code

### Execution mode

Phases run continuously without routine approval stops.
There are two planned stops:

1. **Service stop (Phase 1):** if the D-1 request shape does not work, or Philippine routes look wrong, stop and report to Len before writing app code.
2. **Visual review stop (after Phase 4):** send Len the directions screenshots in both themes and wait for approval before Phase 5.

### Gates that every phase must pass

Run from the repository root (`C:\Users\User\Desktop\PersonalProjects\04-FUN-STUFF\WARANG\Warang`), in this order, before the checkpoint commit:

1. `dart format lib test tool`, then `dart format --output=none --set-exit-if-changed lib test tool` -> exit 0.
2. `flutter analyze` -> `No issues found!`.
3. `flutter test` -> `All tests passed!`, with the count recorded; the count may only grow.
4. `flutter build apk --debug` -> exit 0.
5. Visual gate: `flutter test tool/ux_screenshots_test.dart --update-goldens --dart-define=UX_LABEL=feat-005-phase-N` renders all screens in both themes; compare with the previous phase and list every difference in the evidence log.
   Never run `--update-goldens` on an older label.
   Delete `tool/failures/` after each run and never commit it.

Record actual output for each gate in `docs/evidence/FEAT-005-verification.md`, created in Phase 0 from `.agents/templates/docs/VERIFICATION.md`.
Tests never touch the real network: every test uses a fake `RouteSource` or a local `HttpServer` bound to `127.0.0.1`.

## Phase 0: Approved documents and baseline

Requirements: none (documents)
State: Complete

### Tasks

- [x] Create the branch from `master` and record the starting commit.
- [x] Commit the spec and this plan, the `docs/SPEC_INDEX.md` rows, and the `HANDOFF.md` approval rows quoting Len's actual words.
- [x] Add a dated FEAT-005 amendment note under section 2 of `docs/IMPLEMENTATION_PLAN.md` that links the spec's narrowing.
- [x] Record the baseline gate results, including the test count.

### Verification

- [x] Gates 1 to 4 pass on the untouched baseline; output in the evidence log.
- [x] Claim check: `python .agents/skills/implementation-plan/scripts/check_claims.py docs/features/FEAT-005-directions-to-a-place.md docs/plans/FEAT-005-implementation.md` prints `0 problems`.

### Review and checkpoint

- [x] Stage only the documents above and verify the staged diff.

Checkpoint message: `docs(feat-005): directions spec, plan, and network amendment`

## Phase 1: Prove the routing service

Requirements: FEAT-005/D-1, REQ-003, REQ-006, REQ-008
State: Complete

### Tasks

- [x] From Len's PC, send the D-1 request with `curl` and the D-1 User-Agent for: Kalibo Cathedral to Kalibo International Airport (foot and car), Intramuros to SM Mall of Asia (car), and Kalibo to White Beach, Boracay (car, expected to fail or cross by a ferry line).
- [x] Save each raw response under `docs/evidence/FEAT-005/phase-1/`.
- [x] Record: the profile paths that work, the response fields, the `code` values for success and no route, the polyline precision, and whether the route follows real roads when drawn over the map.
- [x] Send no more than one request per second.

### Verification

- [x] Each saved response parses as JSON, and the evidence log lists the actual distance and duration for each route.
- [x] If any D-1 detail is wrong, correct the spec in this phase and note the correction; if the service is unusable, take the Service stop.

### Review and checkpoint

Checkpoint message: `docs(feat-005): routing service probe evidence`

## Phase 2: Routing core

Requirements: REQ-002, REQ-003, REQ-006, REQ-007, REQ-008, REQ-011
State: Complete

### Tasks

- [x] `lib/features/directions/route_source.dart`: `TravelMode` (walk, drive), `RouteResult` (points, metres, seconds, `isStraightLine`), `RouteFailure` (offline, timeout, rateLimited, service, noRoute), and the abstract `RouteSource`.
- [x] `lib/features/directions/osrm_route_source.dart`: builds the D-1 URL, sets only the User-Agent, uses a 10 s connect and response timeout, maps HTTP and OSRM codes to `RouteFailure`, and enforces a minimum one-second gap between requests.
- [x] `lib/features/directions/polyline.dart`: `decodePolyline6`.
- [x] `lib/features/directions/straight_line.dart`: `straightLine(start, end)` returning a two-point `RouteResult` with `isStraightLine: true` and the `Distance` metres.
- [x] `routeSourceProvider` in `lib/app/device_providers.dart`, overridable in tests like `locationReaderProvider`.

### Verification

- [x] Unit tests: polyline decoding against the Phase 1 sample; URL and headers for both modes match REQ-003 exactly; 200, `NoRoute`, 429, 500, socket error, and timeout each map to the right result or failure, using a local `HttpServer`.
- [x] A test shows a second request within one second waits rather than being sent at once.

### Review and checkpoint

Checkpoint message: `feat(directions): route source, OSRM client, and straight-line fallback`

## Phase 3: Directions state

Requirements: REQ-002, REQ-007, REQ-009, REQ-010, REQ-011
State: Complete

### Tasks

- [x] A directions controller owned by `TravelModeScreen` next to `_markedPlace`, with states: idle, locating, routing, shown (road), shown (fallback with reason), no location, already here.
- [x] Reads the location once with `locationReaderProvider`; never sends a request when it returns null or when the straight-line distance is under 50 m.
- [x] Each request carries a generation number; a result from an older generation is dropped (REQ-011).
- [x] Clearing the marked place, closing the card, or tapping the map resets to idle.

### Verification

- [x] Tests with fake location and route sources cover every state and REQ-002, REQ-009, REQ-010, and REQ-011 exactly as written in the spec.

### Review and checkpoint

Checkpoint message: `feat(directions): directions state on the travel map`

## Phase 4: Map line and directions card

Requirements: REQ-001, REQ-004, REQ-005, REQ-007, REQ-012, REQ-013
State: Complete (awaiting Len's visual review stop)

### Tasks

- [x] Directions control on `_placeMarker` in `lib/features/map/warang_map.dart`, 48 dp, tooltip "Directions", new `directions` glyph only if the icon font already has one; otherwise reuse the closest existing glyph and note it in `HANDOFF.md`.
- [x] `PolylineLayer` above tiles and below markers, styled per spec D-3, solid for roads and dashed for the fallback.
- [x] Camera fit to the route bounds with padding that clears the card and the top pill, using the FEAT-003 map spring or a jump under reduced motion.
- [x] `lib/features/directions/directions_card.dart`: clay card with the Walk/Drive toggle, distance (`formatting.dart` style: metres under 1 km, one decimal km above), "about N min" or "about N h M min", source line, Try again, and close.
- [x] About screen privacy text adds the routing service and what it receives.
- [x] Add directions screens to `tool/ux_screenshots_test.dart`: road route, fallback, no location, both themes, text scale 1.0 and 2.0.

### Verification

- [x] Widget tests for REQ-001, REQ-004, REQ-005, REQ-007, and REQ-012.
- [x] Visual gate output checked against REQ-013; every clip or overlap fixed before the stop.
- [ ] **Planned stop:** send Len the directions screenshots in both themes and wait for approval; record his words and time in `HANDOFF.md`.

### Review and checkpoint

Checkpoint message: `feat(directions): route line, directions card, and attribution`

## Phase 5: Device check and handoff

Requirements: all
State: Awaiting approval

### Tasks

- [ ] On a physical Android phone: get directions in Kalibo by Walk and Drive, then repeat in airplane mode and confirm the labelled straight line and no error tile.
- [ ] With a proxy or `adb` network log, confirm the only hosts contacted are the tile host and `routing.openstreetmap.de`, and that route requests appear only after a Directions tap.
- [ ] Update `docs/SPEC_INDEX.md` and `HANDOFF.md`; set Independent verification as the next action.

### Verification

- [ ] Device results and the network log are saved under `docs/evidence/FEAT-005/phase-5/`.
- [ ] Claim check prints `0 problems` on every Markdown file this phase changed.

### Review and checkpoint

Checkpoint message: `docs(feat-005): device checks and handoff`

## Independent verification

Executed by: an agent or session that did not write this work
State: Awaiting implementation

- [ ] Reread the approved documents and the code, and try to disprove each claim in this plan, the evidence, and the handoff.
- [ ] Confirm by test or log that no route request is sent without a tap and that requests carry only two coordinates and the mode.
- [ ] Record each claim as Confirmed, Corrected, or Withdrawn with its proof in the evidence.
- [ ] Correct documents only; send any needed product change back to Len as new work.
- [ ] Claim check prints `0 problems` on every corrected document.

The implementing agent stops before this phase and sets it as the next action in `HANDOFF.md`.

## Recovery

Follow project `AGENTS.md` for the three-attempt limit and immediate blockers.
Record unresolved work and attempt counts in `HANDOFF.md`.
Interrupted or failing work remains uncommitted and the phase remains incomplete.
If the routing service blocks the app's requests at any point, keep the straight-line fallback working and report to Len; do not switch services without his approval.
