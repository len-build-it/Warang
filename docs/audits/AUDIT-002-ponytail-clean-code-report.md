# AUDIT-002: Ponytail and Clean Code Audit

Created: 2026-12-26T22:18:00+08:00
Audited repository: `Warang-master` (branch `master`, commit `f7f9cb0`, clean working tree)
Worktree note: `Warang/` is detached at `d5740e4` (42 commits behind `master`) and lacks FEAT-005, FEAT-006, FEAT-008, FEAT-009 Part A, AUDIT-001 Phase 6, and `site/`, so `Warang-master` was audited as the main project checkout.
Toolchain: `Flutter 3.44.7` (channel stable, revision `84fc5cbb22`), `Dart 3.12.2`
Analyzer baseline: `flutter analyze` reported `No issues found!` (0 warnings, 0 errors, 0 `ignore:` comments in hand-written files)
Changes applied: 0 product, test, tool, config, or existing doc files modified (read-only audit report only).

## Executive summary

This report audits the entire `Warang-master` checkout under two skills: `ponytail-audit` (over-engineering and unnecessary complexity) and `clean-code` (Robert C. Martin readability, boundaries, responsibilities, and maintainability).
All 66 hand-written Dart files under `lib/` (21,389 lines), 49 Dart files under `test/` (14,395 lines), 6 scripts under `tool/` (2,591 lines), 5 source files under `site/mockup-r2/` (861 lines), `pubspec.yaml`, `assets/`, and `design/` were inspected.
Generated files (`lib/data/db/database.g.dart`, `lib/data/db/daos.g.dart`, `lib/features/maya/rig/maya_paths.g.dart`) were excluded from manual refactoring findings.

### Codebase inventory

| Area | Files | Lines | Notes |
| --- | --- | --- | --- |
| `lib/` hand-written Dart | 66 | 21,389 | 18 files > 400 lines; 41 methods > 60 lines |
| `lib/` generated (`.g.dart`) | 3 | 8,405 | Excluded from hand-written edits |
| `test/` Dart | 49 | 14,395 | 2 files in `test/support/`; 44 `Future.delayed` calls across 23 files |
| `tool/` Dart & Python | 6 | 2,591 | Includes 2 completed FEAT-006 gate scripts |
| `site/mockup-r2/` source | 5 | 861 | Plus 61 referenced WebP assets |

### Audit summary

| Part | Metric | Count |
| --- | --- | --- |
| Part 1: Ponytail Audit (`ponytail-audit`) | `delete:` entries | 16 |
| Part 1: Ponytail Audit (`ponytail-audit`) | `yagni:` entries | 9 |
| Part 1: Ponytail Audit (`ponytail-audit`) | `shrink:` entries | 10 |
| Part 1: Ponytail Audit (`ponytail-audit`) | `native:` entries | 4 |
| Part 1: Ponytail Audit (`ponytail-audit`) | `stdlib:` entries | 3 |
| Part 1: Ponytail Audit (`ponytail-audit`) | Detailed sections | 42 (`P-01` to `P-42`) |
| Part 1: Ponytail Audit (`ponytail-audit`) | Estimated removable lines | ~2,380 lines (~560 safe `lib/`, ~145 spec-gated/optional `lib/`, ~1,675 `test/`/`tool/`/`site/`) |
| Part 1: Ponytail Audit (`ponytail-audit`) | Removable direct deps | 3 possible (1 safe: `uuid`; 2 T17-gated: `sqflite`, `sqflite_common_ffi`; +1 optional: `intl`) |
| Part 1: Ponytail Audit (`ponytail-audit`) | Dead/duplicate repo bytes | ~4.4 MB (~1.28 MB removable from shipped APK asset bundle) |
| Part 2: Clean Code Audit (`clean-code`) | High severity | 13 (`CC-01` to `CC-13`) |
| Part 2: Clean Code Audit (`clean-code`) | Medium severity | 11 (`CC-14` to `CC-24`) |
| Part 2: Clean Code Audit (`clean-code`) | Low severity | 6 (`CC-25` to `CC-30`) |

> [!IMPORTANT]
> **Spec and decision guardrails:** Several items flagged by pure code analysis are constrained by approved decisions in `HANDOFF.md` and project specs.
> Do not cut or change any of these without explicit Len approval:
> - `AUDIT-001 D-1` (2026-11-26): `MayaPose.footTap` (`lib/features/maya/maya_companion.dart:29`, `lib/features/maya/rig/maya_state_machine.dart:991-996`) was explicitly kept by Len.
> - `T17` (`docs/IMPLEMENTATION_PLAN.md` and `HANDOFF.md`): architecture rule keeping the map tile cache in `sqflite`; removing `sqflite` and `sqflite_common_ffi` (`P-28`) requires explicitly overriding T17.
> - `FEAT-008` revision 2 (2026-11-30): `kFlipFrontCameraStillsHorizontally` (`lib/app/camera/camerax_capture_camera.dart:16-21`) was explicitly required until on-phone verification confirms front-camera orientation.
> - `FEAT-006` Phase 4 / `FEAT-007`: `MayaPlace.tour` (`lib/features/maya/maya_companion.dart:46`) was pre-built for FEAT-007, which is approved and queued next.
> - `CaptureCamera` (`lib/app/camera/capture_camera.dart:26-95`): single production implementation (`CameraxCaptureCamera`), verified as an essential test and screenshot seam (`FakeCaptureCamera` used 25+ times).
> - `NewsTabScreen` pull-to-refresh (`lib/features/news_tab/news_tab_screen.dart:83-89`): check S10 spec before removing.

---

## Part 1: Ponytail Audit (`ponytail-audit`)

### 1.1 Ranked ponytail ledger

One line per finding, ranked biggest cut first.

```text
shrink: 49-file test harness duplication (DB/repo 33-39x, tile store 23x, photo store 23x, viewport 28x, settle 14+x, Maya harness 5x, JPEG builders 11x, PlaceBook stub 6x). Extract shared helpers in test/support/. [test/ + tool/ux_screenshots_test.dart]
delete: Completed one-shot FEAT-006 gate scripts (442 lines total) keeping 1.28 MB of raster Gala assets bundled. Remove both scripts once evidence PNGs remain committed. [tool/maya/render_parts_sheet_test.dart, tool/maya/render_parity_sheet_test.dart]
delete: Broken unrunnable Claude Design HTML duplicates (~396 lines, missing ./support.js and dead /_blob/ URLs) plus throwaway make_map.py (34 lines). Remove dead design exports. [site/mockup-r2/design/Home2.dc.html, site/mockup-r2/design/Home2PhoneDark.dc.html, site/mockup-r2/design/Home2PhoneLight.dc.html, site/mockup-r2/tools/make_map.py]
delete: 3 byte-for-byte identical copies of 1.16 MB Gala PNG (2.32 MB redundant; assets/Logo.png unreferenced). Delete assets/Logo.png and point trace_gala.py at design/warang-maya.png. [assets/Logo.png, tool/maya/source/gala_source.png, design/warang-maya.png]
delete: 2 pre-FEAT-006 raster Gala PNGs bundled in production flutter.assets (1.28 MB shipped in APKs, 0 lib/ callers). Drop from flutter.assets (and delete body.png). [pubspec.yaml:40,44; assets/maya/body.png]
delete: Orphaned 815 KB browser Save Page As HTML dump with dead blob URLs and unused fonts. Nothing. [design/warang-canvas.html]
delete: 6 superseded production-dead mutation methods on WarangRepository (~93 lines). Port validation to placeMoment/editMomentDetails and migrate legacy tests. [lib/data/repository.dart:257-306,395-404,657-696]
yagni: 1:1 mirror DTOs Profile, Trip, Place and manual row mappers (~115 lines, optional architectural cut). Use Drift generated row classes directly or strip dead columns. [lib/core/models.dart:1-85, lib/data/repository.dart:844-885]
native: Dual SQLite stack sqflite + sqflite_common_ffi used in 1 prod file (T17-gated). Migrate MapTileStore to drift/sqlite3 to drop 2 deps and 26-file sqfliteFfiInit boilerplate. [pubspec.yaml:23,34; lib/features/map/map_tile_store.dart:13]
shrink: Duplicated viewfinder scrim helpers (45 lines), landscape ZoomStrip (18 lines), and _nearestPreset loop (11 lines). One _scrim helper, build zoomSection once, presets.reduce. [lib/features/capture/viewfinder.dart:374-444,615-648,813-825]
delete: Dead/speculative persistence model fields (bio, description, tagsJson, coverMomentId + dead coverMoment loop, sortIndex, bytes, Photos.position, authorId, AppMeta.deletedAt, unread timestamps; ~63 safe model/helper lines). Nothing. [lib/core/models.dart, lib/data/db/tables.dart, lib/data/repository.dart, lib/features/home_tab/trip_photo.dart:104-114]
yagni: Test-only SQL fixture loader PlaceBook.memory + _splitSqlStatements (~62 lines in lib/). Move to test/support/place_book_fixture.dart. [lib/data/places/place_book.dart:86-131,389-404]
delete: Dead generated design/icons/codepoints.json (72 lines, unread while fantasticon.json duplicates codepoints). Delete or generate fantasticon.json from build_icons.py. [design/icons/codepoints.json, design/icons/build_icons.py:744-747]
delete: Dead code in trace_gala.py (CANVAS_W/H, own_black, ignored eyes_black param, no-op dilate(0), head_fill alias, duplicate cam_fill, unread maya_paths.json). Nothing. [tool/maya/trace_gala.py:41,153,184,210-214,258,275,356,409,418,462-465]
yagni: 4 unused speculative CLI flags threaded through 4 layers in build_place_book.py. Remove flags and regex schema patching. [tool/place_book/build_place_book.py:34-35,243-245,370-373,427,495-498]
native: Hand-rolled PlaceBookStatus/PlaceBookState/PlaceBookNotifier (~45 lines). Replace with Riverpod AsyncNotifier<PlaceBook> and AsyncValue. [lib/data/places/place_book_installer.dart:117-179]
shrink: Repeated generation guard + _setState + catch blocks (~25 lines) and duplicated DirectionsCard message/action columns (~20 lines). Extract _emitIfCurrent and _messageAction. [lib/features/directions/directions_controller.dart:81-110,170-233; lib/features/directions/directions_card.dart:108-149]
shrink: Duplicated PlaceBook async guard and 21-line status ladder in PlacePickerSheet (~40 lines). Extract _executeBookQuery and _buildBookStatusWidget. [lib/features/places/place_picker_sheet.dart:136-192,269-289,327-347]
yagni: Test-only MayaZone.localCenter + partId in production enum (~38 lines). Move to test/maya_zone_test.dart. [lib/features/maya/rig/maya_zone.dart:66-105]
delete: Stock widget_test.dart (16 lines) and tiny overlapping shared_surfaces_test.dart (35 lines). Move valid checks to theme_tokens_test.dart and clay_components_test.dart. [test/widget_test.dart, test/shared_surfaces_test.dart]
native: Hand-rolled row mappers in PlacesDao.findUserByLowerName and PhotosDao.getLive/_photoFromRow (~35 lines). Use Drift mapFromRow and typed select().join(). [lib/data/db/daos.dart:159-184,255-263,285-299]
shrink: Repeated .m-* mask rules, inline style blocks, and duplicate SVG arrows in site mockup. Use CSS custom property and classes. [site/mockup-r2/index.html:35-46,69,87-124,217-219,246-250,260,335-351]
shrink: Duplicated blink-progress math and redundant puff-spring branch (~19 lines) plus unreachable cheer/puffed/null switch cases (~10 lines). Extract _computeBlinkProgress and drop dead cases. [lib/features/maya/rig/maya_state_machine.dart:582-593,627-657,799-806,826-829]
yagni: Test-only widget/function DI hooks duplicating Riverpod (WarangMapSurface.checkLocation/readPosition, CaptureScreen.fetchLocation, checkLocationAccess 3 callbacks, PhotoStore.storeBytesAsset). Override Riverpod providers in tests. [lib/features/map/warang_map.dart:44-45,92-97,120-136; lib/features/capture/capture_screen.dart:36-37,88,106; lib/app/device_providers.dart:37-49; lib/data/files/photo_store.dart:241-247]
yagni: 1-export delegating wrapper MayaRig (1 caller, unused crop param; ~25 lines, -1 file). Inline CustomPaint(painter: MayaPainter(...)). [lib/features/maya/rig/maya_rig.dart:1-24]
delete: Dead lookToward flag/plumbing (~20 lines) and dead MayaCompanion.float (~5 lines, 0 reads). Nothing. [lib/features/maya/maya_companion.dart:124-125,136-140,175,318-320; lib/features/maya/rig/maya_state_machine.dart:94,98,130,268-274,701-702]
shrink: Duplicated RGBA/JPEG helpers in PhotoStore (~20 lines). Extract _imageFromRgba and _encodeNormalizedJpg. [lib/data/files/photo_store.dart:427-472]
shrink: Duplicated BoxFit.contain art-to-widget math across 3 rig files (~20 lines). Share one MayaPainter.artToLocal helper. [lib/features/maya/rig/maya_gaze.dart:58-69, lib/features/maya/rig/maya_zone.dart:77-104, lib/features/maya/rig/maya_painter.dart:157-170,199-205]
shrink: Duplicated _PinPop/_PinLeave TweenAnimationBuilder (~20 lines) and fake _positionFromCached + Position? _position (~14 lines) and _initialCenter full sort (~6 lines). Merge into _PinScaleFade, store LatLng?, use single-pass reduce. [lib/features/map/warang_map.dart:110,460-472,781-799,997-1053]
yagni: Single-prod-impl RouteSource interface plus tiny 1-export files polyline.dart, straight_line.dart, ids.dart (~33 lines). Use RouteFetcher typedef and inline helpers. [lib/features/directions/route_source.dart:40-47, polyline.dart:1-44, straight_line.dart:1-13, lib/core/ids.dart:1-4]
delete: Unused DAO byId methods (~17 lines) and duplicate stamp-category lists (~17 lines). Keep one stamp category list; remove dead byId queries. [lib/data/db/daos.dart:65-69,144-148,221-227; lib/core/place_categories.dart:163-165; lib/core/stamps.dart:7-20]
native: Manual schema/PRAGMA checks in MapTileStore._open (~15 lines) and dead lockReadOnly/_ensureQueryOnly in PlaceBook (~12 lines). Use sqflite version/onUpgrade and NativeDatabase setup callback. [lib/features/map/map_tile_store.dart:85-135; lib/data/places/place_book.dart:76-77,134-145,154,181,310]
delete: Dead AppMeta keys written on every startup (~13 lines) and unused OsrmRouteSource httpClient/now params (~13 lines). Nothing. [lib/data/db/database.dart:172,187,190-196; lib/features/directions/osrm_route_source.dart:18-25,33-35,151,156,164]
shrink: Duplicate _ensurePermission mapping (~12 lines), duplicate pin diamond (~12 lines), inline WarangSettingsCard in YouSheet/StampPageSheet (~20 lines), redundant WarangColors aliases (~12 lines), duplicate search helpers in TravelModeScreen (~12 lines). Reuse shared helpers/widgets. [lib/app/camera/camerax_capture_camera.dart:193-231; lib/app/theme/components.dart:371-385,453-466; lib/app/shell/you_sheet.dart:234-261; lib/features/stamps/stamp_page_sheet.dart:89-115; lib/app/theme/tokens.dart:12,33-49; lib/features/travel_mode/travel_mode_screen.dart:277-305]
delete: Unused MilestoneKind (~10 lines), PlaceBook.categoryCounts (~10 lines), unused glyphs searchEmpty/theme (~10 lines), dead sqflite imports in 2 tests. Nothing (regenerate icon font from source). [lib/core/milestones.dart:7,10,12,29,38,59; lib/data/places/place_book.dart:153-162; lib/app/theme/warang_icons.dart:38-41,79-82,165,176; test/maya_hooks_test.dart:8-9,40-41; test/tactile_memories_test.dart:7-8,27-28]
delete: Zero-caller public getters, constants, types, and 19 dead optional parameters across lib/ (see P-22). Nothing. [multiple lib/ files]
stdlib: Hand-rolled WCAG sRGB luminance duplicated in 2 tests. Use Color.computeLuminance() via one test/support/ helper. [test/contrast_test.dart:10-23, test/clay_components_test.dart:438-446]
stdlib: uuid package used for 1 line. Replace with ~10 lines of dart:math Random.secure() RFC 4122 v4 (-1 dep). [pubspec.yaml:25, lib/core/ids.dart:1-4]
stdlib: intl package used only for 4 English DateFormat patterns (optional if English-only). Replace with small formatter (-1 dep). [pubspec.yaml:18, lib/core/formatting.dart:1,16,20,27,34]
yagni: uses-material-design: true kept alive by 4 BackButton/CloseButton widgets and showLicensePage (0 Icons.* in lib/, custom WarangIcons has back/close). Replace buttons to drop bundled MaterialIcons font. [pubspec.yaml:38]
yagni: NewsTabScreen pull-to-refresh over static bundled JSON asset (check S10 spec; ~12 lines). Unwrap RefreshIndicator. [lib/features/news_tab/news_tab_screen.dart:83-89,102-104]
delete: Unused seed param in _defaultFixtureJpeg and duplicated _photo/_ReadyPlaceBookNotifier in ux_screenshots_test.dart. Reuse shared fixture helper. [test/support/fake_capture_camera.dart:221-237, tool/ux_screenshots_test.dart:42,45-51,80-100]
net: -2,380 lines (approx: -560 safe lib, -145 spec-gated/optional lib, -1,675 test/tool/site), -3 deps possible (1 safe: uuid; 2 T17-gated: sqflite, sqflite_common_ffi; +1 optional: intl), -4.4 MB dead/duplicate repo files (-1.28 MB shipped APK assets).
```

### 1.2 Detailed ponytail findings - production code (`lib/`)

#### P-01 (`delete:`): 6 superseded production-dead mutation methods on `WarangRepository`
- Location: `lib/data/repository.dart:257-273`, `277-294`, `297-306`, `395-404`, `657-675`, `678-696`
- Symbols and caller proof (across `lib/`, `test/`, `tool/`):
  - `attachBookPlace` (`257-273`): `lib=0`, `test=3` (`test/migration_test.dart:566,580-581`), `tool=0`.
  - `attachUserPlace` (`277-294`): `lib=0`, `test=3` (`test/data_layer_test.dart:168`, `test/migration_test.dart:602,604`), `tool=0`.
  - `clearPlace` (`297-306`): 0 external `lib/` callers (called only by dead `attachUserPlace` at line 280), `test=2` (`test/data_layer_test.dart:180`, `test/migration_test.dart:632`), `tool=0`.
  - `setPlaceCategory` (`395-404`): `lib=0`, `test=2` (`test/migration_test.dart:597,607`), `tool=0`.
  - `updateMoment` (`657-675`): `lib=0`, `test=6` (`test/data_layer_test.dart`, `test/phase4_regression_test.dart`, `test/trips_shelf_test.dart`), `tool=0`.
  - `setMomentLocation` (`678-696`): `lib=0`, `test=3` (`test/data_layer_test.dart:192,194,199`), `tool=0`.
- Estimated cut: ~93 lines.
- Replacement: Nothing; all production callers already use `editMomentDetails` (`lib/features/travel_mode/moment_edit_sheet.dart:115`) and `placeMoment` (`lib/features/travel_mode/travel_mode_screen.dart:259`).
- Caveat: Before deleting, port coordinate bounds checking and `accuracyM` clearing from `setMomentLocation` into `placeMoment`, and `tripId` existence validation from `updateMoment` into `editMomentDetails` (see `CC-12`).

#### P-02 (`yagni:`): Test-only SQL fixture loader embedded in production `PlaceBook`
- Location: `lib/data/places/place_book.dart:86-131`, `389-404`
- Symbols: `PlaceBook.memory`, `_splitSqlStatements`
- Caller proof: `lib=0`, `test=2` (`test/place_book_test.dart:98`, `test/support/place_book_fixture.dart:25`), `tool=0`.
- Estimated cut: ~62 lines from `lib/`.
- Replacement: Move fixture creation and `_splitSqlStatements` into `test/support/place_book_fixture.dart`, exposing only a small `@visibleForTesting` constructor if needed.

#### P-03 (`delete:`): Dead and speculative persistence fields on core models and tables
- Locations and symbols (all verified with 0 active writes or reads in `lib/`):
  - `Profile.bio`: `lib/core/models.dart:6,16`, `lib/data/db/tables.dart:8`, `lib/data/repository.dart:849` (0 reads/writes).
  - `Trip.description`: `lib/core/models.dart:28,44`, `lib/data/db/tables.dart:23`, `lib/data/repository.dart:860` (0 reads/writes).
  - `Trip.tagsJson`: `lib/core/models.dart:33,49`, `lib/data/db/tables.dart:28`, `lib/data/repository.dart:865` (0 reads/writes).
  - `Trip.coverMomentId`: `lib/core/models.dart:31,47`, `lib/data/db/tables.dart:26`, `lib/data/repository.dart:863` (0 writes anywhere; only a dead loop in `coverMoment` at `lib/features/home_tab/trip_photo.dart:104-114`).
  - `Moment.sortIndex`: `lib/core/models.dart:99,124`, `lib/data/db/tables.dart:69`, `lib/data/repository.dart:787,831` (0 writes, always `0`, no-op `OrderingTerm` in `lib/data/db/daos.dart:201,213`).
  - `Moment.bytes`: `lib/core/models.dart:104,131`, `lib/data/repository.dart:792,836` (0 reads on `Moment`).
  - `Photos.position`: `lib/data/db/tables.dart:87`, `lib/data/db/daos.dart:271,293` (0 writes, always `0`).
  - `authorId` on all 4 models and 6 tables: `lib/core/models.dart:7,17,37,55,70,83,107,136`, `lib/data/db/tables.dart:12,35,53,73,96,109`, `lib/data/repository.dart:795,839,850,869,883` (0 reads/writes, always `'local'`).
  - `AppMeta.deletedAt`: `lib/data/db/tables.dart:108` (`AppMetaDao` has no delete method; filter at `lib/data/db/daos.dart:310` is always true).
  - Unread `createdAt`/`updatedAt`/`deletedAt` on `Profile`, `Place`, and `Moment`: `lib/core/models.dart:8-10,18-20,68-69,71,81-82,84,106,108-109,135,137-138` (only `Trip` timestamps are read).
- Estimated cut: ~63 safe lines in `models.dart`, `repository.dart`, and `trip_photo.dart`.
- Replacement: Nothing for model fields; replace `coverMoment(Trip trip, List<Moment> tripMoments)` with `tripMoments.where((m) => m.hasPhoto).firstOrNull`.
- Caveat: Dropping physical SQLite columns from `tables.dart` requires a Drift schema migration, so model-layer cleanup is safer first.

#### P-04 (`native:`): Hand-rolled `PlaceBookNotifier` duplicating Riverpod `AsyncNotifier<PlaceBook>`
- Location: `lib/data/places/place_book_installer.dart:117-179`
- Symbols: `PlaceBookStatus`, `PlaceBookState`, `PlaceBookNotifier`, `placeBookProvider`
- Caller proof: Consumed in `lib/main.dart:34`, `lib/features/capture/capture_screen.dart:316,420-421`, and `lib/features/places/place_picker_sheet.dart:120,205-212,271-278,327-334`. `PlaceBookState.error` (`line 133`) has 0 readers in `lib/`.
- Estimated cut: ~45 lines.
- Replacement: `AsyncNotifierProvider<PlaceBookNotifier, PlaceBook>` using `AsyncLoading`/`AsyncData`/`AsyncError` and `ref.invalidate(placeBookProvider)`.

#### P-05 (`shrink:`): Duplicated viewfinder scrims, landscape `ZoomStrip`, and `_nearestPreset`
- Location: `lib/features/capture/viewfinder.dart:374-444`, `615-648`, `813-825`
- Symbols: `_portraitScrims`, `_landscapeScrim`, `_buildLandscapeControls`, `_ZoomStrip._nearestPreset`
- Caller proof: Internal private methods called only inside `viewfinder.dart`.
- Estimated cut: ~74 lines (45 in scrims, 18 in duplicated `_ZoomStrip`, 11 in `_nearestPreset`).
- Replacement: Extract one `_scrim(...)` helper, construct `zoomSection` once before conditionally placing it before/after the control column, and replace `_nearestPreset` with `presets.reduce((a, b) => (currentZoom - a).abs() <= (currentZoom - b).abs() ? a : b)`.

#### P-06 (`shrink:`): Duplicated async guard and status ladder in `PlacePickerSheet`
- Location: `lib/features/places/place_picker_sheet.dart:136-158` vs `170-192` (`_runQuery`); `269-289` vs `327-347` (`_buildBody`)
- Caller proof: Internal private methods; `_runQuery` repeats the full loading/generation/try/catch/finally block twice, and `_buildBody` repeats the identical 21-line `preparing`/`failed`/`_loading`/`_queryFailed` ladder twice.
- Estimated cut: ~40 lines.
- Replacement: Extract `_executeBookQuery` and `_buildBookStatusWidget`.

#### P-07 (`yagni:`): Test-only `MayaZone.localCenter` in production enum
- Location: `lib/features/maya/rig/maya_zone.dart:66-105`
- Symbols: `MayaZone.localCenter`, `partId` (only called by `localCenter`)
- Caller proof: `lib=0`, `test=5` (`test/maya_zone_test.dart:69,83,98,112,125`), `tool=0`.
- Estimated cut: ~38 lines from `lib/`.
- Replacement: Move `localCenter` and its `partId` mapping into `test/maya_zone_test.dart`.

#### P-08 (`native:`): Hand-rolled column-by-column row mappers in DAOs
- Location: `lib/data/db/daos.dart:159-184`, `255-263`, `285-299`
- Symbols: `PlacesDao.findUserByLowerName`, `PhotosDao.getLive`, `_photoFromRow`
- Caller proof: `findUserByLowerName` has 1 caller (`lib/data/repository.dart:432`); `getLive` has 1 caller (`lib/data/files/photo_store.dart:251`).
- Estimated cut: ~35 lines.
- Replacement: Drift's native `places.mapFromRow(row)` and typed `select(photos).join([innerJoin(moments, ...)])`.

#### P-09 (`yagni:`): 1-export delegating wrapper file `MayaRig`
- Location: `lib/features/maya/rig/maya_rig.dart:1-24`
- Symbol: `MayaRig` (plus unused `crop` parameter at lines `12,17`)
- Caller proof: `lib=1` (`lib/features/maya/maya_companion.dart:774`), `test=0`, `tool=0`. `MayaHead` (`maya_companion.dart:809-812`) already bypasses `MayaRig`.
- Estimated cut: ~25 lines (`-1` file).
- Replacement: Inline `CustomPaint(size: Size.infinite, painter: MayaPainter(parts: parts ?? partsFor(pose), pose: rigPose))` at `maya_companion.dart:774` and delete `maya_rig.dart`.

#### P-10 (`shrink:`): Repeated generation guards, catches, and message columns in `directions/`
- Location: `lib/features/directions/directions_controller.dart:81-110,170-233`; `lib/features/directions/directions_card.dart:108-149`
- Caller proof: Internal repetition (7 generation-guard + `_setState` blocks and 2 near-identical catch blocks in `DirectionsController`; duplicated `noLocation`/`locationTimeout` message+button columns in `DirectionsCard`).
- Estimated cut: ~45 lines (~25 in controller, ~20 in card).
- Replacement: Extract `_emitIfCurrent(int gen, DirectionsState next)` and `_messageAction(...)`.

#### P-11 (`delete:`): Dead `lookToward` plumbing and dead `MayaCompanion.float`
- Location:
  - `lookToward`: `lib/features/maya/maya_companion.dart:125,139-140,175,318-320` and `lib/features/maya/rig/maya_state_machine.dart:94,98,130,268-274,701-702`
  - `float`: `lib/features/maya/maya_companion.dart:124,136-137` (no-op call sites at `lib/features/onboarding/onboarding_screen.dart:137`, `test/maya_idle_test.dart:257`)
- Caller proof: `lookToward` has 0 external callers (all 9 matches are internal self-plumbing; onboarding uses `gazeTarget`). `widget.float` has 0 reads anywhere.
- Estimated cut: ~25 lines (~20 for `lookToward`, ~5 for `float`).
- Replacement: Nothing.

#### P-12 (`shrink:`): Duplicated RGBA/JPEG, `BoxFit.contain`, and pin-animation helpers
- Locations:
  - `lib/data/files/photo_store.dart:427-472` (`_encodeAvatarBytes`, `_encodeAvatarFromRgba`, `_encodePhotoAndThumbFromRgba`; ~20 lines).
  - `lib/features/maya/rig/maya_gaze.dart:58-69`, `lib/features/maya/rig/maya_zone.dart:77-104`, `lib/features/maya/rig/maya_painter.dart:157-170,199-205` (same `applyBoxFit` + `inscribe` math repeated 4 times; ~20 lines).
  - `lib/features/map/warang_map.dart:997-1053` (`_PinPop` and `_PinLeave`; ~20 lines).
- Estimated cut: ~60 lines total.
- Replacement: Extract `_imageFromRgba` + `_encodeNormalizedJpg`, `MayaPainter.artToLocal`, and `_PinScaleFade`.

#### P-13 (`shrink:` / `delete:`): Duplicated blink math, puff-spring branch, and unreachable pose cases
- Location: `lib/features/maya/rig/maya_state_machine.dart:582-593`, `627-637` vs `647-657`, `799-806`, `826-829`
- Caller proof: Internal private methods. `startReaction` is never called with `MayaPose.cheer` (`lib/features/maya/maya_companion.dart:267,454,489,509` only pass `hop`, `dizzy`, `puffed`). `case MayaPose.puffed:` and `case null:` fall straight into `default: break;`.
- Estimated cut: ~29 lines (~19 blink/puff shrink, ~10 dead switch cases).
- Replacement: Extract `_computeBlinkProgress()`, collapse `_stepReaction` puff-spring update, and remove unreachable switch cases.

#### P-14 (`delete:`): Unused DAO `byId` methods and duplicate stamp-category lists
- Locations:
  - `TripsDao.byId` (`lib/data/db/daos.dart:65-69`): 0 refs.
  - `PlacesDao.byId` (`lib/data/db/daos.dart:144-148`): 0 refs.
  - `MomentsDao.byId` (`lib/data/db/daos.dart:221-227`): `lib=0`, `test=1` (`test/data_layer_test.dart:45`).
  - `PlaceCategories.stampCategories` (`lib/core/place_categories.dart:163-165`, `lib=0`, `test=2`) duplicates `stampCategoryKeys` (`lib/core/stamps.dart:7-20`).
- Estimated cut: ~34 lines (~17 DAOs, ~17 duplicate list).
- Replacement: Remove unused `byId` queries and keep a single pure-Dart stamp-category list (see `CC-01`).

#### P-15 (`yagni:`): Single-production-implementation `RouteSource` and 3 tiny 1-export files
- Locations:
  - `lib/features/directions/route_source.dart:40-47`: `RouteSource` has 1 production implementation (`OsrmRouteSource`) and 1 test fake (`_FakeRouteSource` in `test/directions_controller_test.dart:10`); `dispose()` is never called polymorphically.
  - `lib/features/directions/polyline.dart:1-44`: `decodePolyline6`, 1 production caller (`osrm_route_source.dart:115`).
  - `lib/features/directions/straight_line.dart:1-13`: `straightLine`, 1 production caller (`directions_controller.dart:169`).
  - `lib/core/ids.dart:1-4`: `newId() => const Uuid().v4()`, 1-line wrapper (`-1` file).
- Estimated cut: ~33 lines (`-3` files).
- Replacement: Replace `RouteSource` with a `RouteFetcher` function typedef (matching `LocationReader` in `device_providers.dart:27`), inline `decodePolyline6` in `osrm_route_source.dart`, move `straightLine` onto `RouteResult`, and inline `newId` (see `P-29` to also drop `uuid`).

#### P-16 (`native:`): Manual SQLite schema checks and lazy `query_only` pragma plumbing
- Locations:
  - `lib/features/map/map_tile_store.dart:85-135`: runs `CREATE TABLE IF NOT EXISTS`, `PRAGMA table_info(tiles)`, and `CREATE INDEX IF NOT EXISTS` on every open.
  - `lib/data/places/place_book.dart:76-77,134,138-142,145,154,181,310`: dead `lockReadOnly` param and lazy `_ensureQueryOnly()` check on every query.
- Estimated cut: ~27 lines (~15 in `map_tile_store.dart`, ~12 in `place_book.dart`).
- Replacement: Use `sqflite`'s `version: 2`, `onCreate`, and `onUpgrade` callbacks (or migrate per `P-28`), and `NativeDatabase.createInBackground(file, setup: (db) => db.execute('PRAGMA query_only = ON'))`.

#### P-17 (`shrink:`): Fake `Position` wrapper, full sort for max date, and duplicate search helpers
- Locations:
  - `lib/features/map/warang_map.dart:110,781-793,795-799`: stores `geolocator` `Position?` and constructs a 13-line dummy `Position` with 6 zeroed fields just to read `latitude`/`longitude` (~14 lines).
  - `lib/features/map/warang_map.dart:460-472`: `_initialCenter` sorts the entire moment list `O(n log n)` instead of finding the newest element (~6 lines).
  - `lib/features/travel_mode/travel_mode_screen.dart:277-305`: `_openMapPlaceSearch` and `_searchDuringPlacement` duplicate the same `showPlacePickerSheet` flow (~12 lines).
- Estimated cut: ~32 lines.
- Replacement: Store `LatLng? _position`, use single-pass `reduce`, and extract `_pickBookPlace()`.

#### P-18 (`delete:`): Dead `AppMeta` keys written on startup and unused `OsrmRouteSource` DI params
- Locations:
  - `lib/data/db/database.dart:172,187,190-196`: writes `activeProfileId`, `everydayTripId`, and `'schemaVersion'` with 0 readers across the entire repo (~13 lines).
  - `lib/features/directions/osrm_route_source.dart:18-19,23-25,33-35,151,156,164`: `httpClient` and `now` constructor params have 0 callers across `lib/`, `test/`, `tool/` (~13 lines).
- Estimated cut: ~26 lines.
- Replacement: Nothing.

#### P-19 (`shrink:`): Small repeated UI blocks and redundant theme aliases
- Locations:
  - `lib/app/camera/camerax_capture_camera.dart:193-204` vs `218-231` (`_ensurePermission` repeated status mapping; ~12 lines).
  - `lib/app/theme/components.dart:371-385` vs `453-466` (duplicated diamond pin pointer; ~12 lines).
  - `lib/app/shell/you_sheet.dart:234-261` and `lib/features/stamps/stamp_page_sheet.dart:89-115` (inline re-implementations of `WarangSettingsCard` from `components.dart:501-518`; ~20 lines).
  - `lib/app/theme/tokens.dart:12,33-49` (0-external-caller `WarangColors` aliases duplicating `WarangKeepsake.amber` and `MapPalette` literals; ~12 lines).
- Estimated cut: ~56 lines.
- Replacement: Extract `_resolvePermission`, `_PinPointer`, reuse `WarangSettingsCard`, and inline single-use color aliases.

#### P-20 (`delete:`): Unused `MilestoneKind`, `PlaceBook.categoryCounts`, and 2 unused icon glyphs
- Locations:
  - `lib/core/milestones.dart:7,10,12,29,38,59` and `lib/data/repository.dart:518`: `Milestone.kind` has 0 readers in `lib/` or `tool/` (only 4 test assertions; ~10 lines).
  - `lib/data/places/place_book.dart:153-162`: `PlaceBook.categoryCounts()` has 0 `lib/` callers (`test=1` at `test/place_book_test.dart:289`; ~10 lines).
  - `lib/app/theme/warang_icons.dart:38-41,79-82,165,176`: `WarangGlyphs.searchEmpty` and `WarangGlyphs.theme` have 0 references across `lib/`, `test/`, `tool/` (~10 lines; delete source SVGs and regenerate, do not hand-edit generated font).
- Estimated cut: ~30 lines.
- Replacement: Nothing (assert on `milestone.key` in tests).

#### P-21 (`yagni:`): Test-only widget and function DI hooks duplicating Riverpod providers
- Locations:
  - `lib/features/map/warang_map.dart:44-45,92-97,120-136` (`checkLocation`, `readPosition`; 0 prod callers; ~18 lines).
  - `lib/features/capture/capture_screen.dart:36-37,88,106` (`fetchLocation`; 0 prod callers, duplicates `locationReaderProvider`; ~5 lines).
  - `lib/app/device_providers.dart:37-39,42,44,49` (`checkLocationAccess` params `isServiceEnabled`, `checkPermission`, `requestPermission`; 0 callers pass them; ~6 lines).
  - `lib/data/files/photo_store.dart:241-247` (`storeBytesAsset`; 0 prod callers, dead `now` param; ~7 lines).
- Estimated cut: ~36 lines.
- Replacement: Override existing Riverpod providers in tests instead of bolting test-only callbacks onto widgets.

#### P-22 (`delete:`): Zero-caller public symbols and 19 dead optional parameters
- Zero-caller public getters, constants, and types (`lib=0, test=0, tool=0`):
  - `MayaStateMachine.reaction` (`lib/features/maya/rig/maya_state_machine.dart:217`)
  - `MayaStateMachine.isBlinking` (`lib/features/maya/rig/maya_state_machine.dart:287-288`)
  - `MayaStateMachine.idleDuration` (`lib/features/maya/rig/maya_state_machine.dart:308-310`)
  - `MayaLayer` (`lib/features/maya/rig/maya_state_machine.dart:12-13`, doc comment mentions only)
  - `TravelModeScreenState.directionsController` (`lib/features/travel_mode/travel_mode_screen.dart:68-70`)
  - `PhotoStore.thumbnailLongEdge` (`lib/data/files/photo_store.dart:51`)
  - `MapTileRecord.isStale` (`lib/features/map/map_tile_store.dart:56`; line 493 duplicates its formula inline)
  - `_LandingPinState.animating` (`lib/features/map/warang_map.dart:929`)
- Dead optional parameters (0 callers pass them, or constant value always passed):
  - `ClayPressable.onLongPress` and `toggled` (`lib/app/theme/clay.dart:663,667,675,682,695,741,762`)
  - `WarangPolaroid.photoAspectRatio` (`lib/app/theme/clay_components.dart:992,1005,1031`; always `1`)
  - `WarangField.keyboardType` (`lib/app/theme/clay_components.dart:179,200,302`)
  - `WarangSpeechBubble.visibleFor` (`lib/app/theme/clay_components.dart:1242,1248,1275`)
  - `showWarangSheet.isScrollControlled` (`lib/app/theme/clay_components.dart:1094,1099`)
  - `WarangSpring.simulate.velocity` (`lib/app/theme/motion.dart:19-20`)
  - `pickProfilePhoto.picker` (`lib/app/shell/you_sheet.dart:353,355-356`)
  - `PlacePickerSheet.initialQuery` (`lib/features/places/place_picker_sheet.dart:46,55,67,75,82-84`)
  - `startTouchReaction.duration` (`lib/features/maya/rig/maya_state_machine.dart:381,392-393`)
  - `MayaPainter.localToArt.crop` (`lib/features/maya/rig/maya_painter.dart:157-158`)
  - `MayaGaze.reach` and `get target` (`lib/features/maya/rig/maya_gaze.dart:21,28,44`)
  - `StampTitles.load.bundle` (`lib/features/stamps/stamp_titles.dart:8,15-21`)
  - `PhotoStore.importAvatar.now` (`lib/data/files/photo_store.dart:71`)
  - `WarangRepository._ensureUserPlace.categoryKey` (`lib/data/repository.dart:426-447`)
  - `WarangDatabase._createSearchIndex.recreate` (`lib/data/db/database.dart:129,225,236-238`; line 71 already drops triggers)
  - `_EverydayCard.trip` (`lib/features/home_tab/home_tab_screen.dart:104,207,213`)
  - `MomentSearchResults.onResultsReady` `bool` payload (`lib/features/search/search_tab_screen.dart:121-126,150,158,202-206`; always `true`)
  - `_TripFormScreenState._answer(BuildContext context)` (`lib/features/home_tab/trip_form_screen.dart:154,244`)
  - `_MomentPrint` unused `press` callback parameter (`lib/features/home_tab/trip_detail_screen.dart:325`)
- Estimated cut: ~70 lines combined.

#### P-23 (`yagni:` / `shrink:`): Micro-cuts and visibility tightening
- `NewsTabScreen` pull-to-refresh over static bundled JSON asset (`lib/features/news_tab/news_tab_screen.dart:83-89,102-104`, ~12 lines; verify S10 spec before cutting).
- `MomentPhoto.thumbnail` (`lib/features/home_tab/trip_photo.dart:20,28,38-40,59-61`): 0 prod callers pass `false` (either remove it or reuse `MomentPhoto(thumbnail: false)` inside `MomentPolaroid` per `CC-11`).
- `ClayDepthSpec.of()` (`lib/app/theme/clay.dart:56-79`): replace map lookup + `StateError` with exhaustive `switch (depth)` (~6 lines).
- `WarangButton` (`lib/app/theme/clay_components.dart:73-78,84-126`): fold duplicate `variant` switch and remove redundant `math.max(height, 48)` (~6 lines).
- `OnboardingScreen` (`lib/features/onboarding/onboarding_screen.dart:93-99`): drop unnecessary `Completer` wrapper around `Timer` (~4 lines).
- `CaptureScreen` (`lib/features/capture/capture_screen.dart:100-103,285-287`): reuse `_ensureStatusSubscription()` in `initState` and pass `_camera.setFocusPoint` directly (~6 lines).
- `PhotoStore` (`lib/data/files/photo_store.dart:46-55,389`): remove `_relativePath` alias and merge duplicate `documentsDirectory` fields (~4 lines).
- `snap_crop.dart` (`lib/core/snap_crop.dart:44-45,67-76`): inline `isPortraitPhoto` and deduplicate `((clamped + 1.0) * 0.5 * slack).round().clamp(0, slack)` (~7 lines).
- `lib/features/maya/rig/maya_painter.dart:189`: inline 1-line `_matrixOf` wrapper (~1 line).
- `lib/features/map/warang_map.dart:474`: inline 1-line `_restoreCamera` wrapper (~1 line).
- `lib/features/maya/maya_companion.dart:495-499`: bind `final pool = choices.isEmpty ? lines : choices;` (~2 lines).
- `lib/features/home_tab/home_tab_screen.dart:320-321,328,341`: make single-caller `TripShelfCard.now` non-nullable (`~2 lines`).
- `lib/features/travel_mode/travel_mode_screen.dart:37,40,475,481,487`: make single-caller `onOpenYou` non-nullable (`~3 lines`).
- Over-exported internal symbols with 0 external callers (make private): `ClayDepthSpec` (`lib/app/theme/clay.dart:27-205`), `WarangButtonVariant` (`lib/app/theme/clay_components.dart:20`), `WarangCaptureButton.diameter` (`lib/app/theme/components.dart:145`), `Viewfinder.computeLayout` (`lib/features/capture/viewfinder.dart:44`), `OsrmRouteSource.buildUri` (`lib/features/directions/osrm_route_source.dart:42`), `alreadyHereMetres` (`lib/features/directions/directions_controller.dart:12`), `momentById` (`lib/features/travel_mode/travel_mode_screen.dart:651-656`), `somewhereNewMetres` (`lib/core/milestones.dart:20`), `stampTierThresholds` (`lib/core/stamps.dart:23-28`), `StampTitles.assetPath` (`lib/features/stamps/stamp_titles.dart:7-40`), `mapTileMaxAge`/`mapTileMaxBytes`/`refreshMetadata` (`lib/features/map/map_tile_store.dart:15-16,262`).
- Note: `CameraPermissionCard` (`lib/features/capture/camera_permission_card.dart:1-90`) has 1 caller (`viewfinder.dart:358`) but is worth keeping separate because `viewfinder.dart` is already 963 lines.

#### P-24 (`yagni:` - optional architectural cut): 1:1 mirror DTOs `Profile`, `Trip`, `Place`
- Location: `lib/core/models.dart:1-85`, `lib/data/repository.dart:844-885`
- Evidence: Zero domain methods; mirror Drift columns identically.
- Estimated cut: ~115 lines if replaced with Drift row classes directly.
- Caveat: Keeping decoupled core models is valid clean architecture once the dead persistence columns in `P-03` are stripped; treat this cut as optional.

### 1.3 Detailed ponytail findings - dependencies and assets

#### P-25 (`delete:`): Two pre-FEAT-006 raster Gala PNGs bundled in production `flutter.assets`
- Location: `pubspec.yaml:40,44`, `design/warang-maya.png` (1,160,885 B), `assets/maya/body.png` (123,942 B)
- Caller proof: 0 callers in `lib/`; only `tool/maya/render_parity_sheet_test.dart:21,42,200-201` loads them (`flutter_launcher_icons` reads `design/warang-maya.png` from disk at build time, not from the asset bundle).
- Estimated cut: 1.28 MB removed from every shipped APK.
- Replacement: Remove lines 40 and 44 from `pubspec.yaml` (and delete `assets/maya/body.png` if the parity script is retired per `P-33`).

#### P-26 (`delete:`): Three byte-for-byte identical copies of the 1.16 MB Gala PNG
- Locations: `assets/Logo.png`, `design/warang-maya.png`, `tool/maya/source/gala_source.png`
- Proof: Identical SHA-256 prefix `e27c74381f77f14b` (1,160,885 B each = 3.48 MB in Git, 2.32 MB redundant). `assets/Logo.png` is undeclared in `pubspec.yaml` and unreferenced anywhere.
- Replacement: Delete `assets/Logo.png` and point `tool/maya/trace_gala.py:36` and `tool/maya/render_parts_sheet_test.dart:104` at `design/warang-maya.png`.

#### P-27 (`delete:`): Orphaned 815 KB browser HTML dump in `design/`
- Location: `design/warang-canvas.html` (815,628 B, 833 lines)
- Proof: Unreferenced Claude Design snapshot containing dead `blob:https://...` URLs (`line 43`) and unused embedded fonts.
- Replacement: Nothing.

#### P-28 (`native:` - T17-gated): Dual SQLite stacks (`sqflite` + `sqflite_common_ffi` alongside `drift` + `sqlite3_flutter_libs`)
- Location: `pubspec.yaml:23,34`, `lib/features/map/map_tile_store.dart:13`
- Proof: `WarangDatabase` and `PlaceBook` both use `drift` + `sqlite3_flutter_libs`. Only `map_tile_store.dart` imports `sqflite`, yet it pulls a second native SQLite plugin and forces `sqfliteFfiInit()` into 26 test files.
- Estimated cut: `-2` deps (`sqflite`, `sqflite_common_ffi`).
- Caveat: Requires explicitly overriding architecture rule T17 in `docs/IMPLEMENTATION_PLAN.md`.

#### P-29 (`stdlib:`): `uuid` dependency used for a single 1-line wrapper
- Location: `pubspec.yaml:25`, `lib/core/ids.dart:1-4`
- Proof: Sole caller is `newId() => const Uuid().v4()`.
- Estimated cut: `-1` dep.
- Replacement: ~10 lines using `dart:math` `Random.secure()` for RFC 4122 v4.

#### P-30 (`delete:`): Dead generated `design/icons/codepoints.json`
- Location: `design/icons/codepoints.json` (72 lines, 1,633 B), `design/icons/build_icons.py:744-747`, `design/icons/fantasticon.json:13-84`
- Proof: Written by `build_icons.py`, read by nothing while `fantasticon.json` manually duplicates the same map.
- Replacement: Delete `codepoints.json` or generate `fantasticon.json` directly from `build_icons.py`.

#### P-31 (`yagni:` / `stdlib:` - optional): `uses-material-design: true` and `intl`
- `uses-material-design: true` (`pubspec.yaml:38`): 0 `Icons.*` refs in `lib/`; kept alive by 4 `BackButton`/`CloseButton` widgets (`lib/features/home_tab/trip_detail_screen.dart:168`, `lib/features/settings/about_screen.dart:35`, `lib/features/settings/settings_screen.dart:45`, `lib/features/home_tab/trip_form_screen.dart:212`) and `showLicensePage` (`about_screen.dart:105`), even though `WarangIcons` already provides `WarangGlyphs.back` and `WarangGlyphs.close`.
- `intl` (`pubspec.yaml:18`): used only for 4 English `DateFormat` patterns in `lib/core/formatting.dart:1,16,20,27,34` (plus 2 tests). Optional cut (`-1` dep) only if English-only formatting is intended.

### 1.4 Detailed ponytail findings - tests, tooling, and site

#### P-32 (`shrink:`): Massive test harness and fixture duplication across 49 test files
- `WarangDatabase.memory()` + `WarangRepository`: repeated 33-39 times across 27 files.
- `MapTileStore` in-memory setup: 23 times across 19 files.
- `PhotoStore` temp directory setup: 23 times across 15 files.
- `tester.view.physicalSize` + `addTearDown(tester.view.reset)`: 28 times across 22 files.
- `settle(tester)` sleep-and-pump loops: 14+ files.
- Maya widget host harness: 5 files (`test/maya_gaze_test.dart`, `test/maya_hooks_test.dart`, `test/maya_idle_test.dart`, `test/maya_test.dart`, `test/maya_zone_test.dart`).
- Inline `img.encodeJpg`/`img.encodePng` builders: 11 files.
- `_ReadyPlaceBookNotifier` stub: 6 files (`test/keyboard_layout_test.dart:32`, `test/map_places_test.dart:24`, `test/phase4_regression_test.dart:76`, `test/places_flow_test.dart:26`, `test/reduced_motion_test.dart:36`, `tool/ux_screenshots_test.dart:45`).
- Replacement: Centralize shared fixtures and builders in `test/support/`.

#### P-33 (`delete:`): Completed one-shot FEAT-006 gate scripts
- Locations: `tool/maya/render_parts_sheet_test.dart` (230 lines), `tool/maya/render_parity_sheet_test.dart` (212 lines)
- Proof: One-shot scripts whose output PNGs are already committed under `docs/evidence/FEAT-006/phase-1/` and `docs/evidence/FEAT-006/phase-2/`. Keeping `render_parity_sheet_test.dart` is the sole anchor for `1.28 MB` of unused raster Gala assets in `pubspec.yaml:40,44`.

#### P-34 (`delete:`): Unrunnable Claude Design HTML duplicates and throwaway script in `site/mockup-r2/`
- Locations: `site/mockup-r2/design/Home2.dc.html` (348 lines), `site/mockup-r2/design/Home2PhoneDark.dc.html` (24 lines), `site/mockup-r2/design/Home2PhoneLight.dc.html` (24 lines), `site/mockup-r2/tools/make_map.py` (34 lines)
- Proof: All 3 `.dc.html` files reference a missing `./support.js` (`line 6`) and dead `/_blob/` URLs; `make_map.py` reads missing `t12/{x}_{y}.png` tiles (`line 8`), writes to uncreated `out/`, and writes a stray `mapcheck.png` (`line 34`).

#### P-35 (`delete:`): Dead code and unused outputs in `tool/maya/trace_gala.py`
- Location: `tool/maya/trace_gala.py:41,153,184,210-214,258,275,356,409,418,462-465`
- Proof: `CANVAS_W`/`CANVAS_H` unused; `own_black` never called (all 7 `silhouette` calls pass `pid=...`); `eyes_black` parameter ignored in `write()`; `dilate(body_vis, 0)` is a no-op; `head_fill = head_full` is an alias; line 184 duplicates `cam_fill`; `build/maya/maya_paths.json` is written on every run and read by nothing.

#### P-36 (`yagni:`): 4 unused speculative CLI flags in `tool/place_book/build_place_book.py`
- Location: `tool/place_book/build_place_book.py:34-35,243-245,370-373,427,495-498`
- Symbols: `--drop-alt-names`, `--drop-village-suburb`, `--drop-fts-prefix`, `--strict-food`
- Proof: Never invoked in `tool/place_book/README.md` or anywhere in the repo, yet threaded across 4 layers with fragile regex mutation of `schema.sql` (`line 427`).

#### P-37 (`delete:`): Stock `test/widget_test.dart` and tiny overlapping `test/shared_surfaces_test.dart`
- Locations: `test/widget_test.dart:1-16`, `test/shared_surfaces_test.dart:1-35`
- Proof: `widget_test.dart` contains a single color assertion with default template comments; `shared_surfaces_test.dart` overlaps `clay_components_test.dart` and `reduced_motion_test.dart` (and its reduced-motion test asserts nothing about motion; see `CC-13`).

#### P-38 (`stdlib:`): Hand-rolled WCAG sRGB luminance duplicated in 2 tests
- Locations: `test/contrast_test.dart:10-23`, `test/clay_components_test.dart:438-446`
- Replacement: Flutter's `Color.computeLuminance()`, already used in `test/theme_tokens_test.dart:6-12`.

#### P-39 (`delete:`): Dead `sqflite` imports and `sqfliteFfiInit()` in 2 tests
- Locations: `test/maya_hooks_test.dart:8-9,40-41`, `test/tactile_memories_test.dart:7-8,27-28`
- Proof: Neither test touches `sqflite` or `MapTileStore`.

#### P-40 (`delete:`): Unused `seed` param and duplicated screenshot helpers
- Locations: `test/support/fake_capture_camera.dart:221-237` (`_defaultFixtureJpeg(int seed)` never uses `seed`), `tool/ux_screenshots_test.dart:42,45-51,80-100` (duplicates `_ReadyPlaceBookNotifier` and `_photo`).

#### P-41 (`shrink:`): Repeated CSS masks, inline styles, and SVG arrows in `site/mockup-r2/index.html`
- Location: `site/mockup-r2/index.html:35-46,69,87-124,217-219,246-250,260,335-351`
- Replacement: Collapse 12 `.m-*` rules into one custom-property rule and extract shared CSS classes.

#### P-42 (`delete:`): Verified clean / non-finding note (excluded from cuts)
The following candidates were explicitly checked and are NOT recommended for blind deletion:
- `CaptureCamera` (`lib/app/camera/capture_camera.dart:26-95`): essential test and screenshot seam (`FakeCaptureCamera`, 25+ usages).
- `MayaPose.footTap` (`lib/features/maya/maya_companion.dart:29`): explicitly retained by Len under `AUDIT-001 D-1`.
- `kFlipFrontCameraStillsHorizontally` (`lib/app/camera/camerax_capture_camera.dart:16-21`): explicitly required by `FEAT-008` rev 2 until on-phone test confirms orientation.
- `MayaPlace.tour` (`lib/features/maya/maya_companion.dart:46`): pre-built for approved next feature `FEAT-007`.
- `base64Decode` (`lib/features/map/map_tile_store.dart:624`): `public_symbols.py` regex false positive; calls `dart:convert`.
- `lib/app/theme/typography.dart`: all 12 roles and family constants actively used.
- `sqlite3_flutter_libs` (`pubspec.yaml:24`): 0 Dart imports, but required native library bundle for `drift` (note: pub flags `0.6.0+eol`).
- All 61 WebP files under `site/mockup-r2/assets/`: verified referenced (33 dynamically in JS).

---

## Part 2: Clean Code Audit (`clean-code`)

### High severity

#### CC-01: Framework, UI, and theme leakage into `lib/core/` and transitively into `lib/data/db/`
- Principle: Keep construction, framework, persistence, and UI details outside business rules.
- Locations: `lib/core/place_categories.dart:1-42`, `lib/core/snap_crop.dart:3,81-90`, `lib/data/db/database.dart:8,41-52`
- Evidence: `PlaceCategory` embeds `WarangGlyph`, `KeepsakeTone`, and `Color` helpers, importing `package:flutter/widgets.dart` and `lib/app/theme/*`. Because `WarangDatabase` imports `PlaceCategories` solely to build an FTS5 SQL `CASE` expression, the SQLite layer transitively depends on Flutter widgets, colors, and icon glyphs. Similarly, `snapAlignment` imports `package:flutter/painting.dart` inside `core/snap_crop.dart`.
- Suggested refactoring: Split pure domain `PlaceCategory` metadata (`key`, `name`, `countsForStamps`) from UI visuals (`PlaceCategoryVisuals` in `lib/app/theme/`), removing the duplicate category list in `lib/core/stamps.dart`. Move `snapAlignment` to a UI helper file.

#### CC-02: Inverted layer dependencies between `data/`, `features/`, and Riverpod
- Principle: Clean module boundaries; business and data layers must not depend on UI feature screens or DI frameworks.
- Locations:
  - `lib/data/repository.dart:14,504` imports `../features/stamps/stamp_titles.dart` and calls `StampTitles.load()` (static mutable singleton hitting `rootBundle`).
  - `lib/features/directions/osrm_route_source.dart:7,22` imports `../settings/about_screen.dart` solely for `AboutScreen.version` in the HTTP `User-Agent` header.
  - `lib/data/files/photo_store.dart:12,249-294` imports `../db/database.dart` to run DAO queries and transactions inside `sweepOrphans`.
  - `lib/data/places/place_book_installer.dart:4-6,117-179` mixes `flutter_riverpod` UI state providers with filesystem asset installation.
- Suggested refactoring: Move `appVersion` to `lib/core/app_info.dart`; move `StampTitles` loader to `lib/data/` and inject a loader function into `WarangRepository`; move Riverpod providers to `lib/app/`; pass referenced paths into `PhotoStore` or extract a `PhotoOrphanSweeper` coordinator.

#### CC-03: Circular import cycles in `app/theme/` and `features/maya/`
- Principle: Acyclic, readable module dependencies.
- Locations:
  - `lib/app/theme/components.dart:1-17` <-> `lib/app/theme/clay_components.dart:12` and `lib/app/theme/tokens.dart:3` (`show WarangIcon`).
  - `lib/features/maya/rig/maya_state_machine.dart:8` (`show MayaFigure, MayaPose`) <-> `lib/features/maya/maya_companion.dart:16`.
- Suggested refactoring: Move `WarangIcon` into a leaf `warang_icon.dart` file (and make `components.dart` a pure barrel or split map widgets out). Move `MayaPose` and `partsFor(MayaPose)` into `lib/features/maya/rig/maya_pose.dart`.

#### CC-04: God classes and 448-line god method in the Maya rig
- Principle: Small, focused classes and functions at one level of abstraction.
- Locations: `lib/features/maya/rig/maya_state_machine.dart:89-1200` (1,112-line class, ~42 mutable fields; `_recompute` at `752-1199` is 448 lines); `lib/features/maya/maya_companion.dart:1-814` (`MayaCompanionState` at `158-711` is 554 lines, 30+ fields).
- Evidence: `_recompute` accumulates ~20 mutable locals across 10 sequential animation phases. `maya_companion.dart` bundles `contextPose`, `MayaLines` asset caching, widget lifecycle, spring drag physics, gesture recognition, daily static stretch tracking, `MayaFigure`, and `MayaHead`.
- Suggested refactoring: Introduce a `_RigFrame` accumulator and split `_recompute` into cohesive phase methods (`_applyPoseReaction`, `_applyTouchReaction`, `_applyBasePoseLife`, `_applyAmbient`, `_resolveFaceAndBlink`, `_buildRigPose`). Extract `MayaLines`, `MayaFigure`/`MayaHead`, and `_MayaGestureController` out of `maya_companion.dart`.

#### CC-05: God screens and giant build methods in `travel_mode/`, `map/`, and `capture/`
- Principle: Single responsibility; small functions at one level of abstraction.
- Locations:
  - `lib/features/travel_mode/travel_mode_screen.dart:46-640` (`_content` at `343-639` is 297 lines; also houses public `MomentCard` at `969-1197`, 229 lines, `build` 145 lines).
  - `lib/features/map/warang_map.dart:103-902` (`WarangMapSurfaceState`, 800 lines, 19 mutable fields; file total 1,171 lines; `_landing` declared at line 865 far from `_landed`/`_leaving`/`_returning` at lines 142-148).
  - `lib/features/capture/capture_screen.dart:50-793` (`_CaptureScreenState`, 744 lines, 23 mutable fields; `_buildReviewScaffold` at `470-792` is 323 lines).
  - `lib/features/capture/viewfinder.dart:1-963` (`build` at `204-372` is 169 lines; `_buildPortraitControls` `464-552` is 89 lines; `_buildLandscapeControls` `554-654` is 101 lines).
- Suggested refactoring: Extract `MomentCard` to `moment_card.dart`; split `_content` overlay modes into dedicated widgets; split `warang_map.dart` into pin clustering, location service, and animation helpers; split `capture_screen.dart` into viewfinder stage, review stage, and session controller; extract `_ViewfinderPreviewLayer` and shared control builders in `viewfinder.dart`.

#### CC-06: God theme and data files with mixed responsibilities
- Principle: Single responsibility; avoid dumping grounds.
- Locations:
  - `lib/app/theme/clay_components.dart:1-1403`: 9 unrelated widgets; `WarangStamp` (`414-667`) merges 4 stamp kinds behind nullable fields + boolean flags + global mutable `_stampsShown` (`line 405`).
  - `lib/data/repository.dart:24-886`: 34 methods mixing 7 domains (profile, trips, moments, places, milestones/stamps, FTS search, reactive cache).
  - `lib/data/files/photo_store.dart:45-539`: mixes path sandboxing, EXIF/SOF header parsing, `dart:ui` subsampled decode, isolate transcoding, file I/O, and DB orphan sweeping.
  - `lib/features/map/map_tile_store.dart:59-424`: mixes OSM tile cache, unrelated `map_camera`/`map_location` app state (`clear()` clears only `tiles`), Web Mercator math, HTTP fetching/ETag revalidation, and Flutter `ImageProvider`.
- Suggested refactoring: Split `clay_components.dart` by component (and split `WarangStamp` into `_StampFrame` + dedicated kinds); decompose `WarangRepository` by aggregate; split `PhotoStore` into header inspector, transcoder, file store, and orphan sweeper; split `CachedTileProvider` and map-state persistence out of `MapTileStore`.

#### CC-07: Command-Query Separation violations and hidden side effects (including inside `build()`)
- Principle: Separate commands from queries; eliminate hidden side effects.
- Locations:
  - `lib/features/travel_mode/travel_mode_screen.dart:312-336,404`: `_content` (called from `build`) calls `_revealPin`, mutating `_revealed` and scheduling a post-frame map camera pan/zoom.
  - `lib/features/home_tab/home_tab_screen.dart:46-167`: inside `AnimatedBuilder.builder`, mutates `_shelved` (`line 66`), schedules post-frame Maya animation (`lines 67-71`), calls `ref.watch(clockProvider)()` inside a `for` loop (`line 130`), and scans all moments per trip `O(trips * moments)`.
  - `lib/app/camera/camerax_capture_camera.dart:266-280`: `_mapCameraException` looks like a pure mapper but mutates `_hasRequestedPermission = true` in 3 of 4 branches.
  - `lib/features/map/map_tile_store.dart:162-222`: `get()` fires an untracked `unawaited(_touchLastAccessed(...))` SQL `UPDATE` that `close()` (`410-423`) does not drain.
  - `lib/features/maya/rig/maya_state_machine.dart:783,878,1056-1069`: `_recompute` secretly mutates `_flashOpacity`, `_prevBodyY`, and steps 4 springs when `dt > 0`.
  - `lib/features/maya/maya_companion.dart:389-395`: `bool _recordRecent(Object key)` mutates `_recent` and returns whether calm mode is active.
- Suggested refactoring: Trigger `_revealPin` and Maya shelf nods from listeners rather than `build()`; hoist `now` and group moments by `tripId` once in `HomeTabScreen`; separate pure mapping from state mutation in `_mapCameraException`, `_recompute`, and `_recordRecent`; track/await pending tile touch writes or make `touchLastAccessed` explicit.

#### CC-08: Broken boundary contracts and latent defects surfaced during clean-code review
- Principle: Make contracts explicit; protect correctness with accurate boundaries.
- Locations and evidence:
  - `lib/features/directions/directions_controller.dart:78-100` vs `lib/app/device_providers.dart:81-107`: `DirectionsController.request` handles `TimeoutException` -> `DirectionsStatus.locationTimeout`, but production `locationReaderProvider` catches all `Exception` (including `TimeoutException`) and returns `null`, making `locationTimeout` unreachable in production.
  - `lib/features/map/warang_map.dart:506-537`: `moveToPlace` defines a fresh local closure `void tick()` each call and calls `controller..removeListener(tick)..addListener(tick)`. Removing a brand-new closure is a no-op; interrupting an animation via `_moveAnim?.stop()` cancels `.whenComplete(...)` and leaks the previous listener.
  - `lib/features/home_tab/trip_photo.dart:59-61`: `_MomentPhotoState.didUpdateWidget` computes `oldPath` using `widget.thumbnail` instead of `oldWidget.thumbnail`, so flipping `thumbnail` alone fails to re-resolve `_file`.
  - `pubspec.yaml:46-48` vs `lib/features/settings/about_screen.dart:105`: 3 OFL font licence files are bundled and tested in `test/identity_assets_test.dart:25-39`, yet `LicenseRegistry.addLicense` is never called anywhere in `lib/` (0 hits), so `showLicensePage` omits them.
- Suggested refactoring: Surface typed location status (`fix`/`denied`/`timeout`) to directions; store `VoidCallback? _moveTick` on `WarangMapSurfaceState`; use `oldWidget.thumbnail` in `_MomentPhotoState.didUpdateWidget`; register bundled OFL font licences with `LicenseRegistry.addLicense`.

#### CC-09: Grab-bag parameter lists and boolean mode flags
- Principle: Keep parameters few and meaningful; avoid boolean flags; model concepts explicitly.
- Locations:
  - `WarangMapSurface` (`lib/features/map/warang_map.dart:22-98`): 21 constructor parameters (duplicates `palette`/`dark` already available from `Theme.of(context)`).
  - `WarangField` (`lib/app/theme/clay_components.dart:164-184`): 20 parameters including `multiline`, `pill`, `autofocus`.
  - `Viewfinder` (`lib/features/capture/viewfinder.dart:19-87`): 14 required parameters duplicating camera state alongside 8 callbacks.
  - `WarangRepository.addMoment` (`lib/data/repository.dart:179-253`, 13 named params), `editMomentDetails` (`310-364`, 9 params including booleans `clearPlace` and `updateCategory`), `captureMoment` (`103-137`, 8 params).
  - `PlacePickerSheet` (`lib/features/places/place_picker_sheet.dart:39-75`): 3 mode booleans (`allowUserPlace`, `allowClear`, `showNearbyWhenEmpty`).
  - `MomentEditSheet` (`lib/features/travel_mode/moment_edit_sheet.dart:42-46,76-122`): re-encodes `PlacePickResult` into 5 parallel mutable fields.
  - `WarangMapSurfaceState._refreshLocation` (`lib/features/map/warang_map.dart:684-779`): `userInitiated` branches 7 times.
  - `CameraPermissionCard` (`lib/features/capture/camera_permission_card.dart:19-41`): `hasRequestedPermission` flag inside a switch with unreachable `starting`/`ready` states.
  - `ClaySurface` (`lib/app/theme/clay.dart:212-249`): `circle` (silently ignores `borderRadius`) and `bottomSheet` flags.
  - `MayaStateMachine.startReaction`/`startTouchReaction` (`lib/features/maya/rig/maya_state_machine.dart:352-384`): 5 params including `calm` and `held`.
  - `PlaceBookInstaller.ensureReady({bool retry = false})` (`lib/data/places/place_book_installer.dart:158`).
  - `MayaCompanionState.say(String text, {bool hop = false})` (`lib/features/maya/maya_companion.dart:265`).
- Suggested refactoring: Introduce small parameter/value objects (`MomentDraft`, `sealed class PlaceChange`), mode enums/named constructors (`ClaySurface.circle`, `PlacePickerSheet`), and separate methods (`retry()`, `recenter()`).

#### CC-10: Oversized multi-phase functions (> 60 lines) across data, camera, directions, and tabs
- Principle: Keep functions small, focused, and at one level of abstraction.
- Locations (excluding those already called out in `CC-04`/`CC-05`):
  - `computeCategoryStamps` (107 lines): `lib/core/stamps.dart:102-208`
  - `CameraxCaptureCamera.start` (91 lines): `lib/app/camera/camerax_capture_camera.dart:94-184`
  - `_createSearchIndex` (88 lines): `lib/data/db/database.dart:225-312`
  - `migration.onUpgrade` (87 lines): `lib/data/db/database.dart:61-147`
  - `OsrmRouteSource.route` (81 lines): `lib/features/directions/osrm_route_source.dart:65-145`
  - `sweepOrphans` (77 lines): `lib/data/files/photo_store.dart:249-325`
  - `_runQuery` (77 lines): `lib/features/places/place_picker_sheet.dart:117-193`
  - `_claimMilestones` (65 lines): `lib/data/repository.dart:471-535`
  - `DirectionsCard._body` (135 lines): `lib/features/directions/directions_card.dart:82-216`
  - `MomentEditSheet.build` (167 lines): `lib/features/travel_mode/moment_edit_sheet.dart:133-299`
  - `_TripDetailView.build` (163 lines): `lib/features/home_tab/trip_detail_screen.dart:134-296`
  - `_YouSheetState.build` (160 lines): `lib/app/shell/you_sheet.dart:110-269`
  - `_OnboardingScreenState.build` (123 lines, nests async `start()` closure): `lib/features/onboarding/onboarding_screen.dart:77-199`
  - `_WarangDockState.build` (112 lines) and `WarangRail.build` (100 lines): `lib/app/shell/dock.dart:76-187,254-361`
  - `_SettingsScreenState.build` (102 lines): `lib/features/settings/settings_screen.dart:34-135`
  - `_AboutScreenState.build` (93 lines): `lib/features/settings/about_screen.dart:25-117`
  - `_MomentSearchResultsState.build` (92 lines): `lib/features/search/search_tab_screen.dart:190-281`
  - `_TripFormScreenState.build` (91 lines): `lib/features/home_tab/trip_form_screen.dart:191-281`
  - `StampPageSheet.build` (77 lines): `lib/features/stamps/stamp_page_sheet.dart:44-120`
- Suggested refactoring: Split each function along its natural phase boundaries (setup, validation, computation, I/O, rendering).

#### CC-11: Duplicated business logic, photo pipelines, and UI primitives
- Principle: DRY; single source of truth for behavior and presentation.
- Locations and evidence:
  - `MomentPhoto` vs `MomentPolaroid`: `lib/features/home_tab/trip_photo.dart:15-101` vs `lib/features/travel_mode/moment_polaroid.dart:14-118` duplicate photo resolution, placeholder, alignment, and `Image.file`; `hasPhoto` check duplicated in `home_tab_screen.dart:223` and `trip_photo.dart:106`.
  - Calendar-day truncation duplicated 3 ways with timezone mismatch: `lib/core/memory_stats.dart:35-43` (omits `.toLocal()`), `lib/core/stamps.dart:121-122` (`.toLocal()` packed int), `lib/core/trip_rules.dart:32-35` (`.toLocal()` `DateTime`).
  - Active dated trip rule duplicated: `lib/core/trip_rules.dart:51-65` vs `lib/data/db/daos.dart:71-92`.
  - `WarangDock` vs `WarangRail` (`lib/app/shell/dock.dart:196-361`): `WarangRail` duplicates slot layout while omitting `maxScaleFactor: 1.6`, `overflow: TextOverflow.fade`, `softWrap: false`, and `assert(items.length == 4)`.
  - Confirmation `AlertDialog` boilerplate: `lib/features/home_tab/trip_detail_screen.dart:104-131`, `lib/features/settings/settings_screen.dart:137-155`, `lib/features/map/warang_map.dart:703-720`.
  - Maya empty states across 4 screens with drifted gaps (`10`/`14`/`16`): `home_tab_screen.dart:457-481`, `trip_detail_screen.dart:238-256`, `news_tab_screen.dart:218-250`, `search_tab_screen.dart:236-261`.
  - `DirectionsCard._ModeChip` (`lib/features/directions/directions_card.dart:247-303`) hand-rolls an `InkWell` chip instead of reusing `ClayPressable`/`WarangChip`.
  - `CaptureScreen` photo load/reset sequence repeated 4 times (`lib/features/capture/capture_screen.dart:92-95,153-157,175-177,211-214`).
  - `PhotoStore` EXIF dimension-swap (`119-121` vs `154-157`) and double `_inspectHeader` (`392-406` vs `511-528`).
  - `WarangDatabase` moment FTS5 place-name subquery duplicated 3 times (`lib/data/db/database.dart:285-296,314-327,336-348`).
  - `tables.dart` repeats 4 audit columns across all 6 Drift tables (`lib/data/db/tables.dart:9-12,32-35,50-53,70-73,93-96,106-109`).
  - Trim-blank-to-null repeated 5 times in `lib/data/repository.dart:206+219,346,557,585,665`.
  - `WarangMapSurface` repeats `momentsWithMapCoordinates` inline twice (`warang_map.dart:349-350,462-466`) and pin `FutureBuilder` twice (`814-828` vs `877-888`).
  - `MomentEditSheet` duplicates chip scroller (`230-249` vs `257-273`).
  - `TravelModeScreen` duplicates cheer snackbar (`147-158` vs `1016-1027`).
  - `MapTileStore` repeats tile `WHERE` clause 4 times and `SUM(length(bytes))` twice (`map_tile_store.dart:149,171,237,275,301,323`).
- Suggested refactoring: Extract one helper/mixin per repeated concept (`Moment.hasPhoto`, `localCalendarDay`, `showWarangConfirmDialog`, `MayaEmptyState`, Drift `AuditColumns` mixin, `trimToNull`, `_applyPhoto`).

#### CC-12: Inconsistent validation, ordering, sync I/O in async/UI, and silent exception swallowing
- Principle: Keep error handling explicit and observable; keep contracts consistent across parallel paths.
- Locations:
  - `placeMoment` (`lib/data/repository.dart:368-392`) omits lat/lng bounds checks and does not clear `accuracyM`, unlike `setMomentLocation` (`678-696`).
  - `editMomentDetails` (`lib/data/repository.dart:310-364`) omits `tripId` existence check, unlike `updateMoment` (`657-675`).
  - `TripsDao.getActive()` omits `orderBy` whereas `TripsDao.watchActive()` orders by `isEveryday DESC, updatedAt DESC` (`lib/data/db/daos.dart:47-63`).
  - `MapTileStore` (`lib/features/map/map_tile_store.dart:140-408`): 6 methods check `_closed` and catch exceptions; `put`, `totalBytes`, and `clear` do neither; `refreshMetadata` checks `_closed` without catching.
  - `CameraxCaptureCamera` (`lib/app/camera/camerax_capture_camera.dart:313-314,334,356,365,368,382`): sync `existsSync`/`createSync` inside async `takePhoto`, plus 5 empty catch blocks.
  - `CaptureScreen` (`lib/features/capture/capture_screen.dart:93,155,176,212,230-239`): sync `readOrientedSizeSync` in `initState`/`setState` and sync `existsSync`/`deleteSync` with `on Object catch (_) {}`.
  - `WarangRepository._claimMilestones` (`lib/data/repository.dart:486-488,505-507`) silently swallows `FormatException` and `StampTitles.load()` exceptions.
  - `PhotoStore` (`lib/data/files/photo_store.dart:123-125,187-188`) catches `on Object`, masking `Error` subclasses.
- Suggested refactoring: Unify validation and ordering in the surviving repository/DAO paths, define one error/closed policy in `MapTileStore`, move sync disk I/O to async helpers, catch specific `Exception` types, and log unexpected failures under `kDebugMode`.

#### CC-13: Test suite, tooling, and site clean-code debt
- Principle: Treat tests and tools as production code: deterministic, clearly named, and focused.
- Locations and evidence:
  - 44 real-time `Future<void>.delayed` sleeps across 23 test files and 156 `pump(Duration)` calls across 30 files; `test/stamps_test.dart:528-556` repeats the same 6x50ms loop 4 times verbatim; `test/map_tile_store_test.dart:67,267,327` sleeps to wait for tile revalidation.
  - `test/stamps_test.dart:202-231`: host-CPU-dependent latency assertion (`expect(watch.elapsedMilliseconds, lessThan(16))` on 10,000 moments).
  - `test/shared_surfaces_test.dart:20-33`: tautological reduced-motion test that only checks `findsOneWidget`.
  - `test/maya_zone_test.dart:41-56`: forgets `MayaCompanionState.resetMorningStretch()` in `setUp`/`tearDown`.
  - Phase/ticket-named test files instead of behavioral names: `test/phase4_regression_test.dart` (488 lines, `AUD-*` names), `test/phase_six_layout_test.dart` (437 lines), oversized `test/in_app_camera_test.dart` (876 lines), 344 lines of manual DDL in `test/migration_test.dart:14-359`.
  - `tool/ux_screenshots_test.dart:140,156-161,236-243,612-929`: 6 colliding numeric screenshot prefixes (`28_*` to `33_*`), 1.92 s real wall-clock `settle()` called ~60+ times, and temp directory `warang_ux_` never deleted in `tearDown`.
  - `tool/maya/trace_gala.py:108-357`: 250-line `main()` with 4 nested closures, no missing-file guard on `cv2.imread` (`line 113`), and duplicated color palette with `tool/maya/drawn_parts.py:9-20`.
  - `tool/place_book/build_place_book.py:253,364-476`: 113-line `build_place_book()` with hardcoded diagnostic prints (`397-407`) and untyped 6-tuples; `tool/place_book/README.md:29` misstates `.gitignore:56` coverage of `*.osm.pbf.md5`.
  - `site/mockup-r2/index.html:215,249,273-275,323-354,372-375`: `renderStamps()` destroys/rebuilds all 16 buttons + 12 images every 2.2 s instead of toggling active classes; draft placeholders (`[Len to confirm.]`, `[CONTACT EMAIL]`, `#join`, `#privacy-policy`) remain live.

### Medium severity

#### CC-14: Imperative shell-to-feature coupling via `GlobalKey<TravelModeScreenState>`
- Location: `lib/app/shell/app_shell.dart:28,38,53,69`
- Evidence: `AppShell` uses Riverpod for tab/selection/placement/filter state, except for `_travelKey.currentState?.showCaptured(moment)` and `focusPlace(placeId)`.
- Suggested refactoring: Model pending capture/place-focus actions as Riverpod state consumed by `TravelModeScreen`.

#### CC-15: Hidden `ProviderScope.containerOf` lookup in free function `pickProfilePhoto`
- Location: `lib/app/shell/you_sheet.dart:350-373`
- Evidence: Accepts `WarangRepository` explicitly but secretly reads `galleryPickerProvider` via `ProviderScope.containerOf(context, listen: false)`.
- Suggested refactoring: Accept `WidgetRef ref` (matching `showMomentOnMap` in `lib/app/app_state.dart:101`) or a required `GalleryPicker`.

#### CC-16: Leaked `geolocator` plugin calls and representation in UI widgets
- Locations: `lib/features/map/warang_map.dart:110,131-136,725-745,781-793`; `lib/features/travel_mode/travel_mode_screen.dart:9,569`
- Evidence: Both widgets bypass `device_providers.dart` to call `Geolocator` directly (`getCurrentPosition`, `openLocationSettings`, `openAppSettings`), and `warang_map.dart` stores `Position?` and synthesizes a fake `Position` object.
- Suggested refactoring: Route location operations and `openLocationSettings`/`openAppSettings` through `device_providers.dart` and store `LatLng?`.

#### CC-17: Raw nullable state bags requiring force-unwraps or 21-field manual copies
- Locations: `lib/features/directions/directions_controller.dart:26-46` (`DirectionsState` forcing `state.route!` in `directions_card.dart:156,187`, plus implicit carryover of old `_state.route` on line 188); `lib/features/directions/route_source.dart:7-21` (`RouteResult` pairing `isStraightLine` with nullable `seconds`); `lib/core/models.dart:87-139` (`Moment` flattening 3 records without `copyWith`, forcing 21-arg copy in `repository.dart:769-801`).
- Suggested refactoring: Use Dart 3 `sealed class` states for `DirectionsState`/`RouteResult`, and add `Moment.copyWith` (or small nested value objects).

#### CC-18: N+1 photo query and double refresh on every repository mutation
- Location: `lib/data/repository.dart:61-81,740-767,803-820`
- Evidence: Every write calls `await _refreshAll()` AND triggers 4 Drift `watchActive()` stream subscriptions, causing redundant DB reads (including N+1 `photosDao.firstForMoment(row.id)` at line 818) and double `notifyListeners()`.
- Suggested refactoring: Fetch first photos in one batched query/join and unify reactive vs imperative refresh paths.

#### CC-19: Drift-prone duplicated constants and cross-file formatting coupling
- Locations:
  - `lib/features/maya/rig/maya_state_machine.dart:123`: hardcoded `_bellyWDelta = Offset(148.9 - 150.7, 176.9 - 198.5)` copied from generated `maya_paths.g.dart`.
  - `lib/features/home_tab/trip_form_screen.dart:13-20` (`tripColorNames`) vs `lib/core/trip_rules.dart:5-12` (`tripColorKeys`) vs `lib/app/theme/palette.dart:126` (`WarangKeepsake.tripTones`).
  - `design/icons/build_icons.py:744-747` vs `design/icons/fantasticon.json:13-84` (70 manually mirrored codepoints).
  - `lib/features/onboarding/onboarding_screen.dart:62,67`: measures caret width using `WarangType.body` and `18.0` inset while `WarangField` renders `WarangType.bodyL` and `16.0` inset.
  - `lib/features/capture/capture_screen.dart:383-387`: `.split(' · ')` couples directly to `formatCoordinates` separator in `lib/core/formatting.dart:12`.
  - `lib/features/places/place_picker_sheet.dart:114`: uses visual animation token `WarangMotion.fade` as SQLite search debounce duration.
  - `lib/features/maya/maya_companion.dart:458-459` vs `769,773`: duplicates `settled` pose check and `size * 0.06` padding between hit-testing and rendering.
- Suggested refactoring: Derive `_bellyWDelta` from `mayaPartSpecs`, add `label` to `KeepsakeTone`, generate `fantasticon.json`, share `WarangField` metrics, expose `formatCoordinatePair`, define local `_searchDebounce`, and expose `MayaFigure.topPaddingFor`.

#### CC-20: Asymmetric magic-number padding compensation in `SettingsScreen` and `AboutScreen`
- Locations: `lib/features/settings/settings_screen.dart:43,47,108-129,184`; `lib/features/settings/about_screen.dart:33,37-83,85-86`
- Evidence: Both use `EdgeInsets.fromLTRB(8, 4, 20, 34)` with scattered `left: 12` offsets. `AboutScreen` shifts every `Center` child 6 px left of true center; `SettingsScreen` omits `left: 12` on its footer row.
- Suggested refactoring: Use a transparent `AppBar` (matching `TripFormScreen:209-217`) or uniform horizontal padding.

#### CC-21: Non-deterministic clock/random usage and process-global mutable statics
- Locations:
  - `lib/features/settings/settings_screen.dart:115` (`DateTime.now()` instead of `clockProvider`; lines `116-117` also read `repository.trips`/`moments` outside a listener).
  - `lib/features/map/map_tile_store.dart:56,192,401,493,543,565` (hardcoded `DateTime.now()`).
  - `lib/features/maya/maya_companion.dart:497` (`math.Random()` ignores `randomFactory` at line 164).
  - Process-global statics forcing test resets: `MayaCompanionState._lastMorningStretchDay` (`maya_companion.dart:167`), `_stampsShown` (`clay_components.dart:405`), `StampTitles._cached`/`_loading` (`stamp_titles.dart:7-40`).
- Suggested refactoring: Inject `clockProvider`, use `randomFactory`, and scope session-tracking state to providers/controllers.

#### CC-22: Mixed responsibilities in `place_book.dart` (404 lines)
- Location: `lib/data/places/place_book.dart:1-404`
- Evidence: Bundles `BookPlace` DTO, Drift DB wrapper, SQL queries, test fixture seeding, accent folding/tokenization, and multi-key ranking.
- Suggested refactoring: Extract pure-Dart `place_search_ranker.dart` and move fixture seeding to `test/support/`.

#### CC-23: Divergent `SystemUiOverlayStyle`, reduced-motion checks, and `ClayPainter` structure
- Locations:
  - `lib/features/home_tab/trip_detail_screen.dart:151-152`, `about_screen.dart:28-29`, `settings_screen.dart:38-39` vs `onboarding_screen.dart:102-111` (inconsistent navigation-bar styling).
  - `lib/app/theme/components.dart:229,241` (`MediaQuery.of(context).disableAnimations` instead of `WarangMotion.reduced(context)`).
  - `lib/app/theme/clay.dart:317-339,442-518` (unexplained `.18`/`.80`/`.12` calibration constants and 77-line `_ClayPainter.paint`).
- Suggested refactoring: Centralize `WarangTheme.systemOverlayStyle(Brightness)`, use `WarangMotion.reduced(context)`, name baseline alpha constants, and split `_ClayPainter.paint` into shadow/lighting/outline helpers.

#### CC-24: Cross-screen import and shared widget trapped in feature file
- Locations: `lib/features/home_tab/trip_detail_screen.dart:14` importing `TripName` from `home_tab_screen.dart:406-430`; `lib/features/capture/capture_screen.dart:568,574` importing `ViewfinderPill` from the bottom of 963-line `viewfinder.dart:893-963`.
- Suggested refactoring: Move `TripName` to shared home-tab widgets and `ViewfinderPill` to a small `capture_pill.dart` (or theme components).

### Low severity

#### CC-25: Stale, inaccurate, or historical comments
- Locations: `lib/app/app_state.dart:17` (falsely claims `main.dart` overrides `mapTileStoreProvider`), `lib/app/shell/you_sheet.dart:56-59` (references "old drawer" and omits stamps), `lib/features/maya/maya_companion.dart:136-140` (dead `float`/`lookToward` docs), `lib/features/travel_mode/travel_mode_screen.dart:68-70` (unused `directionsController` doc), `home_tab_screen.dart:20-21`, `search_tab_screen.dart:19-20,67`, `trip_form_screen.dart:200,213`.
- Note: `lib/features/directions/osrm_route_source.dart:54` is one place that *needs* a brief rationale comment explaining why FOSSGIS OSRM uses `/driving/` even for `TravelMode.walk`.

#### CC-26: Pervasive unnamed magic numbers and duplicated magic strings
- Locations: `lib/features/maya/maya_companion.dart:392,394,408,431,447,520-523,555,558,569,574,584-586,603`; `lib/features/maya/rig/maya_state_machine.dart:763-1193`; `lib/features/places/place_picker_sheet.dart:141,160,215`; `lib/features/travel_mode/travel_mode_screen.dart:107,333,551,610,1039,1065`; `lib/data/places/place_book.dart:311` (`111320.0`, `1.05`); `lib/data/places/place_book_installer.dart:32` (`25964544`); `'osm-standard'` duplicated in `map_tile_store.dart:144` and `warang_map.dart:152`.

#### CC-27: `AnimatedBuilder` used for `ChangeNotifier` instead of `ListenableBuilder`
- Locations: `lib/app/app.dart:34-39`, `lib/app/shell/you_sheet.dart:32-34,67-69`, `lib/features/home_tab/home_tab_screen.dart:49`, `lib/features/home_tab/trip_detail_screen.dart:29`, `lib/features/settings/settings_screen.dart:59` (while `search_tab_screen.dart:93,114` and `maya_companion.dart:634` already use `ListenableBuilder`).

#### CC-28: Misplaced pure formatters and repeated manual pluralization ternaries
- Locations: `formatRouteDistance`/`formatRouteDuration` (`lib/features/directions/directions_card.dart:9-22`), `_formatBytes` (`lib/features/settings/settings_screen.dart:276-282`), nested-ternary date range (`lib/features/home_tab/trip_detail_screen.dart:143-147`), manual singular/plural ternaries (`home_tab_screen.dart:181,188,195`, `trip_detail_screen.dart:113`).
- Suggested refactoring: Centralize in `lib/core/formatting.dart` with a small `pluralWord` helper and unit tests in `test/core_rules_test.dart`.

#### CC-29: Minor lifecycle, equality, normalization, and regex rough edges
- `lib/app/theme/clay_components.dart:222-241`: `_WarangFieldState.didUpdateWidget` keeps `_ownFocus` allocated until `dispose()` when swapped to an external `FocusNode`.
- `lib/data/places/place_book.dart:44-56`: `BookPlace.==`/`hashCode` omit `altNames` and `weight` without a comment.
- `lib/data/places/fts_query.dart:34,37`: allocates two `RegExp` instances per call instead of caching module-level `final`s.
- `lib/features/home_tab/trip_form_screen.dart:124-141`: asymmetric `place` normalization and positional vs named params between `addTrip` and `updateTrip`.
- `lib/features/search/search_tab_screen.dart:176-181,202-206`: `didUpdateWidget` omits `widget.repository != oldWidget.repository`; `onResultsReady` schedules a post-frame callback on every build with results.
- `lib/features/capture/capture_screen.dart:108`: `_getPosition()` lacks `unawaited(...)`.
- `lib/main.dart:32-35`: post-frame `sweepOrphans` and `ensureReady` lack debug error handlers.
- `lib/features/travel_mode/travel_mode_screen.dart:138`: singular name `trip` used for an `Iterable<Trip>`.
- `lib/features/capture/capture_screen.dart:714-719` and `lib/features/travel_mode/travel_mode_screen.dart:1131,1135`: repeated `PlaceCategories.byKey(...)` on consecutive lines.
- `lib/features/onboarding/onboarding_screen.dart:78,153,161-163,189-191`: uncached `WarangNeutrals.of(context)` and mixed `theme.textTheme` vs `WarangType`.

#### CC-30: Inconsistent route/sheet opening and milestone ownership
- `TripFormScreen.open(...)` (`trip_form_screen.dart:30-37`), `showStampPageSheet(...)` (`stamp_page_sheet.dart:14-29`, echoing `stamp.categoryKey`), and raw `Navigator.push` (`home_tab_screen.dart:41-43`).
- `MilestoneKind.categoryStamp` declared in `lib/core/milestones.dart:7` but constructed only in `lib/data/repository.dart:516-521`.

---

## Part 3: Suggested cleanup waves (read-only recommendations)

No changes have been made; every wave below requires explicit Len approval and a dedicated plan before execution.

1. **Wave 1 - Zero-risk fixes, dead assets, and dead code (~1.28 MB APK cut, ~4.4 MB repo cut):**
   Fix the 4 latent bugs in `CC-08` (`MomentPhoto.didUpdateWidget`, `WarangMapSurfaceState.moveToPlace`, `LicenseRegistry.addLicense` for OFL fonts, and `DirectionsStatus.locationTimeout` contract), delete `assets/Logo.png`, `design/warang-canvas.html`, `design/icons/codepoints.json`, `site/mockup-r2/design/*`, `site/mockup-r2/tools/make_map.py`, unbundle raster Gala PNGs from `pubspec.yaml:40,44`, retire completed `tool/maya/render_*_test.dart`, and remove zero-caller symbols/params (`P-11`, `P-18`, `P-20`, `P-22`, `P-35`, `P-36`).
2. **Wave 2 - Test and tooling consolidation:**
   Extract shared DB/repo/tile/photo/viewport/Maya/`PlaceBook` fixtures into `test/support/`, replace real-time sleeps with completers (`CC-13`), remove dead `sqflite` imports (`P-39`), replace hand-rolled luminance (`P-38`), delete `test/widget_test.dart` and `test/shared_surfaces_test.dart` (`P-37`), fix colliding screenshot prefixes and temp-dir leak in `tool/ux_screenshots_test.dart`, and rename phase/ticket test files to behavioral names.
3. **Wave 3 - Boundary, dependency, and repository cleanup:**
   Break `core/` -> Flutter/theme leakage (`CC-01`), invert `data/` -> `features/` and `osrm_route_source` -> `about_screen` imports (`CC-02`), break both circular import cycles (`CC-03`), drop `uuid` (`P-29`), port missing validation to `placeMoment`/`editMomentDetails` and remove the 6 dead `WarangRepository` methods (`P-01`), migrate `PlaceBookNotifier` to `AsyncNotifier` (`P-04`), move `PlaceBook.memory` and `MayaZone.localCenter` to tests (`P-02`, `P-07`), and decide on T17 (`sqflite` -> `drift`, `P-28`) and `uses-material-design: true`/`intl` (`P-31`).
4. **Wave 4 - God-file and god-method decompositions:**
   Decompose `MayaStateMachine._recompute`, `maya_companion.dart`, `TravelModeScreen`, `WarangMapSurfaceState`, `CaptureScreen`, `Viewfinder`, `clay_components.dart`, `WarangRepository`, `PhotoStore`, and `MapTileStore`, resolving `CC-04` to `CC-07` and `CC-09` to `CC-11`.

---

## Appendix: Verification methods and integrity check

- Static analysis: `flutter analyze` in `Warang-master` -> `No issues found! (ran in 237.4s)`.
- Public symbol scan: `python docs/audits/AUDIT-001/scripts/public_symbols.py` -> 1,126 declarations scanned, 6 zero-outside-ref hits (5 confirmed, 1 false positive `base64Decode` excluded), 23 test/tool-only hits.
- Complexity scan: `python docs/audits/AUDIT-001/scripts/complexity.py` -> 18 files > 400 lines, 41 methods > 60 lines.
- Duplicate scan: `python docs/audits/AUDIT-001/scripts/duplicates.py` -> 153 merged duplicate pairs (>= 8 normalized lines).
- Cross-repo caller verification: Python regex pass across all 118 hand-written Dart files in `lib/`, `test/`, and `tool/` confirming every cited caller count.
- Asset verification: SHA-256 hash and exact byte-size check on `assets/Logo.png`, `design/warang-maya.png`, `tool/maya/source/gala_source.png`, `assets/maya/body.png`, `design/warang-canvas.html`, `design/icons/codepoints.json`, and `site/mockup-r2/*`.
- Manual review: full line-by-line review across 6 parallel scoped passes covering all 66 hand-written `lib/` files, 49 `test/` files, 6 `tool/` scripts, and 5 `site/mockup-r2/` source files.
