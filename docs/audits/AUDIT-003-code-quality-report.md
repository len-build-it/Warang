# AUDIT-003: Code quality audit (clean-code, ponytail-audit, council)

Created: 2027-01-01T20:30:00+08:00.
Revised: 2027-01-01T20:45:00+08:00, after an external review whose corrections were re-checked against the source.

Audited checkout: `Warang-master`, branch `master`, commit `f7f9cb016e2ef515c2e84dcb36b62b9abaf9c4af`.
Changes made: none to product code, tests, tools, config, or existing documents.
This file is the only file added, and it is not committed.

## Corrections found during implementation

Read these before the sections below, which are left as approved.

- F-01 was reproduced by `test/photo_sweep_race_test.dart`, for both a capture and an avatar, so it is no longer only inferred.
- This audit covered `master` only and did not look at the unmerged branches on `origin`.
  `origin/fix/ui-review-2` and `origin/build/phone-check-4` already add `PhotoStore.exclusive` around the sweep for restore, which does not cover captures or avatar changes.
  The F-01 fix extends that lock to both.
- Do not delete `assets/Logo.png` or `design/warang-canvas.html`.
  You approved keeping both as brand and design sources (AUDIT-001 remediation D-2), which section 4 and AUDIT-002 missed.
- Do not delete the `site/mockup-r2/design/` pages.
  Their README says they are canvas sources kept for reference, so "broken" was wrong.
- The net figure in section 4 drops from about 1,900 removable lines to well under half of that.

## 1. How far to trust this report

An earlier report, `docs/audits/AUDIT-002-ponytail-clean-code-report.md`, already existed (untracked, same commit, same two skills).
It was left untouched.
This report reaches its own findings from the source and then spot-checks AUDIT-002 in section 6.

Evidence labels used below:

- **[read]** - I read the cited lines and the behaviour follows from the code.
- **[grep]** - a text search over `lib/`, `test/`, and `tool/` (generated `.g.dart` files excluded) supports the caller count.
- **[inferred]** - a consequence reasoned from code that was read, but never reproduced by running it.

No finding in this report was reproduced on an emulator or a device.

### Commands actually run

| Command | Result |
| --- | --- |
| `flutter analyze --no-pub` | `No issues found! (ran in 85.6s)` |
| `flutter test --no-pub` | exit 0, `All tests passed!`, 466 tests |
| `git status --short` after the tests | only the pre-existing untracked AUDIT-002 |
| `sha256sum` and `wc -c` on the assets in section 4 | used for the asset findings |
| `grep` caller searches | used wherever **[grep]** appears |

### Coverage

`lib/` has 66 hand-written Dart files and 21,389 lines.
I read the repository, database, DAOs, tables, models, core rules, photo store, most of the tile store, capture, directions, shell, settings, and stamps code.
I read only parts of `warang_map.dart`, `travel_mode_screen.dart`, `maya_companion.dart`, the Maya rig, the theme files, and the trip, news, and onboarding screens.
Tests, `tool/`, and `site/` were only searched and sampled.
A gap in this report is therefore not proof that an area is clean.

## 2. Summary

The baseline is healthy: the analyzer is clean, all 466 tests pass, and a search of `lib/` found no `TODO`, `FIXME`, or Material `Icons.` use.

The problems worth acting on, in order:

1. The launch-time photo sweep can delete the files of a photo being saved at the same moment (F-01, inferred, not reproduced).
2. A handful of real latent defects (F-02 to F-05).
3. Missing safety nets: no CI, and one hard-coded asset size (F-06, F-07).
4. Maintainability debt concentrated in about ten very large files (section 3.3).
5. Dead code and dead assets that are cheap to remove (section 4).

## 3. Clean-code findings

### 3.1 Correctness risks

#### F-01 - High - Orphan sweep is not coordinated with photo writes [read, inferred]

- `lib/main.dart:33` starts `sweepOrphans` with `unawaited` after the first frame.
- `lib/data/files/photo_store.dart:250-251` takes a snapshot of the photo rows, then awaits two `exists()` calls per photo (`:256-268`).
- `lib/data/files/photo_store.dart:301-318` then lists every file under `warang/photos` and `warang/profile` and deletes any file not in that earlier snapshot.
- `lib/data/repository.dart:116-135` (`captureMoment`) writes the photo files first and inserts the database row afterwards.
- `lib/data/repository.dart:148-158` (`setAvatar`) has the same order: the file is written under `warang/profile` before the profile row is updated.
- A search of `photo_store.dart` found no lock, and `sweepOrphans` has one caller.
- The sweep became unawaited in commit `4d5dfad` (AUDIT-001 phase 3, following AUD-034).

Consequence: if a capture or avatar change writes files while the sweep is still running, the sweep can delete them while the row is still saved, which loses the image.
The window is short for a small library and grows with the number of photos.
This was not reproduced, so confirm it with a failing test before fixing it.
Smallest fix: record a time in `main` before `runApp`, and have the sweep skip files modified after it, less a few seconds for coarse file timestamps.
Every write from the current run is then out of the sweep's reach, and leftovers from earlier runs are still removed.
Making writers await the sweep also works, but only if both `captureMoment` and `setAvatar` do.

#### F-02 - Medium - The "location timed out" state cannot occur in production [read]

- `lib/features/directions/directions_controller.dart:82-91` handles `TimeoutException` as `locationTimeout`.
- The production reader, `lib/app/device_providers.dart:84-106`, catches every `Exception`, including the timeout, and returns `null`.

Consequence: a slow GPS fix shows the generic no-location message, and the timeout branch only runs with a test fake.

#### F-03 - Medium - Map move listeners accumulate [read, inferred]

- `lib/features/map/warang_map.dart:506-537` creates a new `tick` closure on every `moveToPlace` call.
- `removeListener(tick)` before `addListener(tick)` therefore removes nothing.
- `_moveAnim?.stop()` cancels the ticker, so the earlier call's `whenComplete` cleanup does not run.

Consequence: each interrupted move leaves one more listener on the controller.
On later moves every leaked listener also calls `_mapController.move` toward its old target on each frame.
The newest listener runs last and overrides them, so the cost is wasted work and extra map events.
Smallest fix: keep the current callback in a field and remove that one.

#### F-04 - Low - `didUpdateWidget` compares against the wrong widget [read]

`lib/features/home_tab/trip_photo.dart:57-65` builds the old path with `widget.thumbnail` instead of `oldWidget.thumbnail`.
It only matters if a caller flips `thumbnail` on a live widget, so it is latent.

#### F-05 - Low - Unhandled error path in the nearby-place suggestion [read]

`lib/features/capture/capture_screen.dart:315-329` queries the place book without `try`.
Both callers can surface the error: `:425` does not await it, and `_getPosition` (`:301-313`) awaits it but is itself not awaited at `:108`.
Catching inside `_lookupNearby` covers both.
A database error there becomes an unhandled async error instead of "no suggestion".

#### F-06 - Medium - No CI [read]

`git ls-files .github` returns nothing.
The clean analyzer and the passing tests are checked only when someone runs them by hand.

#### F-07 - Medium - Bundled place book size is a hand-copied number [read, grep]

- `lib/data/places/place_book_installer.dart:32` hard-codes `expectedBytes: 25964544`.
- The asset is currently exactly 25,964,544 bytes, so it is correct today.
- No test or tool refers to `PlaceBookAssetSpec.bundled`.

Consequence [inferred]: if the asset is rebuilt and the number is not updated, the size check at `:56-68` fails on every launch and the 26 MB file is copied again each time, with no error shown.
AUDIT-001 already discussed the size-only check.

### 3.2 Consistency and contracts

| ID | Severity | Finding | Evidence |
| --- | --- | --- | --- |
| F-08 | Medium | Writes to watched tables reload or notify more than once: an explicit `_refreshAll` plus a stream listener for each watched table touched. | `lib/data/repository.dart:61-81`, `:732-767` [read] |
| F-09 | Medium | One photo query per moment on each refresh (N+1). | `lib/data/repository.dart:818` [read] |
| F-10 | Medium | State is mutated and post-frame work is scheduled from inside builders. | `lib/features/home_tab/home_tab_screen.dart:60-71`, `lib/features/travel_mode/travel_mode_screen.dart:405` calling `:312-340` [read] |
| F-11 | Low | `placeMoment` skips the range check and does not clear `accuracyM`, unlike `setMomentLocation`. No code reads a stored accuracy for behaviour today. | `lib/data/repository.dart:368-392` vs `:678-696` [read, grep] |
| F-12 | Low | `editMomentDetails` does not check that `tripId` exists. | `lib/data/repository.dart:310-364` [read] |
| F-13 | Low | `TripsDao.getActive` has no ordering while `watchActive` does. The home tab re-sorts, and other consumers were not checked. | `lib/data/db/daos.dart:47-63`, `home_tab_screen.dart:54-55` [read] |
| F-14 | Low | `put`, `totalBytes`, and `clear` lack the closed-store guard and error handling that `get` has. | `lib/features/map/map_tile_store.dart` [read] |
| F-15 | Low | Comment says `main.dart` overrides the tile store provider, and it does not. | `lib/app/app_state.dart:17` vs `lib/main.dart` [read] |
| F-16 | Low | Font licence texts are bundled but never registered, so the in-app Licences page does not list them. | `pubspec.yaml` assets, `lib/features/settings/about_screen.dart:105`, zero hits for `LicenseRegistry` [grep] |
| F-17 | Low | `math.Random()` bypasses the injectable `randomFactory`. | `lib/features/maya/maya_companion.dart:498` [read] |
| F-18 | Low | Day counting skips `.toLocal()`, unlike the two other day rules. | `lib/core/memory_stats.dart`, `lib/core/stamps.dart`, `lib/core/trip_rules.dart` [read] |
| F-19 | Low | Settings reads repository trips and moments outside a listener. | `lib/features/settings/settings_screen.dart`, `_SettingsScreenState.build` [read] |
| F-20 | Low | On a successful fallback capture, a resume that arrives before the picker returns would restart the camera, and nothing stops it on the review screen or in `dispose`. The picker is only offered from the permission card, so the restart may fail anyway. | `lib/features/capture/capture_screen.dart:113-123`, `:167-181`, `:406-411` [read, inferred] |

### 3.3 Maintainability

#### Large units [read for sizes]

| File | Lines | Main issue |
| --- | --- | --- |
| `app/theme/clay_components.dart` | 1403 | Many unrelated widgets, and `WarangStamp` merges four kinds behind nullable fields and flags |
| `features/maya/rig/maya_state_machine.dart` | 1200 | `_recompute` spans `:752-1199` |
| `features/travel_mode/travel_mode_screen.dart` | 1197 | Very long `_content`, plus `MomentCard` in the same file |
| `features/map/warang_map.dart` | 1171 | Map, location, pins, and animation together, with 21 constructor parameters |
| `features/capture/viewfinder.dart` | 963 | Preview, both orientations, and shared pills together |
| `data/repository.dart` | 886 | Profile, trips, moments, places, milestones, and search in one class |
| `features/capture/capture_screen.dart` | 793 | `_buildReviewScaffold` spans `:472-792` |

Split these only when a feature already has to touch them.
A rewrite for size alone would risk working behaviour for little gain.

#### Boundaries [read]

- `lib/core/place_categories.dart` imports Flutter and the theme, and the database layer imports it.
- `lib/data/repository.dart:14` imports from `features/stamps`.
- `lib/features/directions/osrm_route_source.dart:7` imports the About screen only to get the version string.

#### Duplication [read]

- `features/places/place_picker_sheet.dart:137-159` and `:174-192` repeat the same load and error block, and `:271-289` and `:327-345` repeat the status ladder.
- `features/travel_mode/travel_mode_screen.dart:279-291` and `:293-304` repeat the place search flow.
- `features/travel_mode/moment_edit_sheet.dart:235-256` and `:264-280` repeat the chip scroller.
- `data/db/database.dart:289-292`, `:320-324`, and `:341-345` repeat the place-name subquery.

## 4. Ponytail audit (over-engineering only)

Ranked biggest cut first.
Line counts are file or method lengths, not a measured diff.

- `delete:` orphaned 832-line, 815,628-byte browser HTML snapshot.
  Nothing. [design/warang-canvas.html] [grep]
- `delete:` two finished FEAT-006 gate scripts, 442 lines, whose evidence images are committed under `docs/evidence/FEAT-006/`.
  Nothing. [tool/maya/render_parts_sheet_test.dart, tool/maya/render_parity_sheet_test.dart]
- `delete:` three design export pages that load a `support.js` that is not there.
  Nothing, 396 lines. [site/mockup-r2/design/]
- `delete:` six repository methods with no production caller (`attachBookPlace`, `attachUserPlace`, `clearPlace`, `setPlaceCategory`, `updateMoment`, `setMomentLocation`), about 100 lines.
  Use `editMomentDetails` and `placeMoment`, and migrate the tests that call the old ones first. [lib/data/repository.dart:257-306, 395-404, 657-696] [grep]
- `yagni:` test-only `PlaceBook.memory` and its SQL splitter, about 60 lines.
  Move to the test fixture. [lib/data/places/place_book.dart:86-132, 389-404] [grep]
- `yagni:` test-only `MayaZone.localCenter`.
  Move into its test. [lib/features/maya/rig/maya_zone.dart:76] [grep]
- `delete:` `lookToward` plumbing that nothing outside the rig sets, and `MayaCompanion.float`, which is never read.
  Nothing, and update the two callers that pass `float`. [lib/features/maya/maya_companion.dart, rig/maya_state_machine.dart] [grep]
- `yagni:` `MayaRig` wraps one `CustomPaint` for one caller, 24 lines.
  Inline it. [lib/features/maya/rig/maya_rig.dart] [grep]
- `yagni:` parameters no caller passes: `ClayPressable.onLongPress` and `toggled`, `WarangField.keyboardType`, `WarangSpeechBubble.visibleFor`, `showWarangSheet.isScrollControlled`, `PlacePickerSheet.initialQuery`, `startTouchReaction.duration`, `OsrmRouteSource.httpClient`, `StampTitles.load(bundle:)`.
  Delete. [grep]
- `delete:` unused `byId` queries on trips and places, and the one on moments that only a test uses.
  Nothing. [lib/data/db/daos.dart:65, 144, 221] [grep]
- `delete:` `categoryCounts` used only by a test.
  Nothing. [lib/data/places/place_book.dart:153-164] [grep]
- `yagni:` `lockReadOnly` is never passed.
  Remove the parameter. [lib/data/places/place_book.dart:76] [grep]
- `delete:` three `AppMeta` keys written and never read.
  Nothing. [lib/data/db/database.dart:190-196] [grep]
- `delete:` unused `sqflite` setup in two tests.
  Nothing. [test/maya_hooks_test.dart:8-41, test/tactile_memories_test.dart:7-28] [grep]
- `stdlib:` hand-written luminance in two tests.
  `Color.computeLuminance()`. [test/contrast_test.dart, test/clay_components_test.dart:443] [grep]
- `delete:` two Gala PNGs (1,160,885 and 123,942 bytes) ship in the app although no `lib/` code loads them.
  Remove from `flutter.assets`, but only together with retiring the parity script, which loads both. [pubspec.yaml:40, 44] [grep]
- `delete:` `assets/Logo.png` is byte-identical to two other files and referenced nowhere.
  Nothing. [assets/Logo.png] [grep]
- `stdlib:` optional: `uuid` serves one line.
  A `Random.secure()` v4 generator would drop it, at the cost of owning ID code. [lib/core/ids.dart]

net: about -1,900 lines possible (mostly `design/`, `site/`, and `tool/`), and -1 dependency possible.
This figure is an estimate and excludes the test-harness consolidation that AUDIT-002 proposes, which I did not measure.

## 5. Council synthesis

Question: what should be done with these findings, and in what order?

**Observed facts.** Analyzer clean, 466 tests pass, no CI, large files, and the code paths cited above.

**Unverified assumptions.** F-01 and F-03 behave on a phone as the code suggests.
No outside process uses the files marked for deletion.

- **Devil's advocate.** The biggest numbers here are dead bytes and lines, which users barely notice.
  Deleting tested methods removes tests, and a careless migration could drop coverage that protects the surviving paths.
  F-01 might be theoretical.
- **Simplicity.** Delete first, refactor rarely.
  Do not add a state framework, a file-per-widget split, or a repository-per-table layer to satisfy size limits.
- **Security and reliability.** F-01 is the only finding that can destroy user data, so it comes first even unreproduced.
  The app is offline-only with `allowBackup=false`, so a lost photo has no second copy that I found.
  Whether that is intended is a product question outside this audit.
- **Architecture.** The boundary leaks are small and local.
  Fix each one when its file is next changed, and do not decompose the large files as a separate project.

**Agreement.** Prove and fix F-01 first, then add CI.
**Trade-off left open.** Removing `sqflite` would drop two dependencies but overrides the recorded tile-cache task (T17), and `intl` could go only if English-only is intended.
**Proposed decision.** (1) A failing test for F-01, then the small fix.
(2) CI running analyze and test.
(3) F-02 to F-05 and F-07.
(4) The safe deletions.
(5) Large files only alongside feature work.
**Revisit if** F-01 cannot be made to fail in a test, or a planned feature needs one of the large files restructured.

This is a proposal, and implementation needs your approval under `AGENTS.md`.

## 6. Spot-check of AUDIT-002

| AUDIT-002 item | Verdict | Note |
| --- | --- | --- |
| P-01 six dead repository methods | Confirmed | |
| P-02 test-only `PlaceBook.memory` | Confirmed | |
| P-07 `MayaZone.localCenter` | Confirmed | |
| P-11 `lookToward` and `float` | Confirmed | |
| P-14 `byId` and category list | Confirmed | |
| P-18 `AppMeta` keys and `OsrmRouteSource.httpClient` | Confirmed | `now` also has no match in the directions tests |
| P-21 `checkLocationAccess` test parameters | Confirmed | |
| P-22 parameter list | Partly checked | Items listed in section 4 confirmed, the rest not checked |
| P-25 unbundle Gala PNGs | Confirmed with caveat | `tool/maya/render_parity_sheet_test.dart` loads them as assets and would fail |
| P-26, P-27 duplicate and orphan files | Confirmed | Hash prefix `e27c74381f77f14b` matches all three PNGs |
| P-34 broken design exports | Confirmed for the HTML | `make_map.py` inputs not checked |
| P-38, P-39 | Confirmed | |
| P-04 to P-06, P-08 to P-10, P-12, P-13, P-15 to P-17, P-19, P-20, P-23, P-24, P-28 to P-33, P-35 to P-37, P-40 to P-42 | Not fully checked | Treat as leads |
| CC-01, CC-02 | Confirmed for the imports in section 3.3 | |
| CC-07, CC-18 | Confirmed in part | See F-08 to F-10 |
| CC-08 four latent defects | Confirmed | See F-02, F-03, F-04, F-16 |
| CC-13 44 delayed calls in 23 files, weak reduced-motion test | Confirmed | Other CC-13 claims not checked |
| CC-25 stale provider comment | Confirmed | |
| Net figure of -2,380 lines and 3 dependencies | Not verified | An estimate that includes gated and optional items |

I found no claim in the checked rows to be false.
I disagree with some severities: AUDIT-002 rates broad maintainability and test-style items as High, while only data-loss risk is High here.
I did not find F-01, F-05, or F-06 in AUDIT-001 or AUDIT-002 by keyword search.

### Candidates I checked and rejected

- Cancelling the fallback camera picker leaves the camera stopped in code (`capture_screen.dart:167-171`), but the lifecycle handler restarts it on resume (`:113-123`).
  Not reported as a defect.
  The success path is F-20.
- `_remapMomentPlaces` drops `placeId` for an unknown place, but `_momentFromRow` does the same (`repository.dart:817-824`), so it is consistent behaviour.

## 7. Guardrails before any cleanup

- Keep `MayaPose.footTap` (recorded decision AUDIT-001 D-1, as cited by AUDIT-002).
- Keep the tile cache in `sqflite` unless you override T17 (`docs/IMPLEMENTATION_PLAN.md:654-655`).
- Keep `kFlipFrontCameraStillsHorizontally` until the front camera is checked on a phone.
- Keep the `CaptureCamera` interface, which the tests use as a seam.
- Check the FEAT-007 spec before removing `MayaPlace.tour`.

## 8. Limitations

- No emulator, device, or field testing was done.
- Performance was not measured.
- No dedicated security review was done.
- Only the `Warang-master` checkout was audited, not the other worktrees.
- Line numbers refer to commit `f7f9cb0` and will drift after changes.
