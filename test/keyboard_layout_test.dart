// Text fields with the on-screen keyboard up: every input keeps its full
// height, its typed text sits in the middle of the well, and it stays clear
// of the keyboard. Each screen is opened the way the user opens it.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warang/app/app.dart';
import 'package:warang/app/app_state.dart';
import 'package:warang/app/device_providers.dart';
import 'package:warang/app/shell/dock.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/data/db/database.dart';
import 'package:warang/data/places/place_book.dart';
import 'package:warang/data/places/place_book_installer.dart';
import 'package:warang/data/repository.dart';
import 'package:warang/features/capture/capture_screen.dart';
import 'package:warang/features/home_tab/trip_form_screen.dart';
import 'package:warang/features/map/map_tile_store.dart';
import 'package:warang/features/places/place_picker_sheet.dart';
import 'package:warang/features/search/search_tab_screen.dart';

import 'support/place_book_fixture.dart';

class _ReadyPlaceBookNotifier extends PlaceBookNotifier {
  _ReadyPlaceBookNotifier(this._book);
  final PlaceBook _book;

  @override
  PlaceBookState build() => PlaceBookState.ready(_book);
}

const _screen = Size(390, 844);

/// A typical phone keyboard with its suggestion strip.
const _keyboard = 336.0;

void main() {
  late WarangDatabase database;
  late WarangRepository repository;
  late MapTileStore tileStore;
  late PlaceBook placeBook;

  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    database = WarangDatabase.memory();
    repository = WarangRepository(database);
    await repository.initialize();
    await repository.setName('Len');
    tileStore = MapTileStore(databasePath: sqflite.inMemoryDatabasePath);
    placeBook = await openFixturePlaceBook();
  });

  tearDown(() async {
    await placeBook.close();
    await tileStore.close();
    repository.dispose();
    await database.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var index = 0; index < 8; index++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> open(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = _screen;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 48, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repository),
          mapTileStoreProvider.overrideWithValue(tileStore),
          placeBookProvider.overrideWith(
            () => _ReadyPlaceBookNotifier(placeBook),
          ),
          locationReaderProvider.overrideWithValue(
            () async =>
                const LocationFix(latitude: 11.9686, longitude: 121.918),
          ),
        ],
        child: MaterialApp(
          theme: buildWarangTheme(Brightness.dark),
          home: home,
        ),
      ),
    );
    await settle(tester);
  }

  /// Raises the keyboard the way Android does: the view gains a bottom
  /// inset and the system bar padding under it goes to zero.
  Future<void> raiseKeyboard(WidgetTester tester) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
    tester.view.padding = const FakeViewPadding(top: 48);
    await settle(tester);
  }

  /// Types [text] into [field] with the keyboard up, then checks the well.
  Future<void> expectWellIntact(
    WidgetTester tester,
    Finder field,
    String text,
  ) async {
    await tester.enterText(field, text);
    await settle(tester);
    final well = tester.getRect(
      find.ancestor(of: field, matching: find.byType(ClaySurface)).first,
    );
    final typed = tester.getRect(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(well.height, greaterThanOrEqualTo(56), reason: 'well collapsed');
    expect(
      well.bottom,
      lessThanOrEqualTo(_screen.height - _keyboard),
      reason: 'well under the keyboard',
    );
    expect(
      typed.center.dy,
      closeTo(well.center.dy, 1),
      reason: 'typed text off centre in the well',
    );
    expect(typed.top, greaterThanOrEqualTo(well.top));
    expect(typed.bottom, lessThanOrEqualTo(well.bottom));
  }

  testWidgets('new trip name and place keep their well above the keyboard', (
    tester,
  ) async {
    await open(tester, const TripFormScreen());
    await raiseKeyboard(tester);
    final field = find.byType(TextField);
    await expectWellIntact(tester, field, 'Antique');
    // The question stays on screen above its answer.
    expect(find.text('Where to?').hitTestable(), findsOneWidget);
    // The button rides on the keyboard, not a keyboard's height above it.
    final next = tester.getRect(find.byType(WarangButton));
    expect(next.bottom, closeTo(_screen.height - _keyboard - 16, 1));

    await tester.tap(find.text('Next'));
    await settle(tester);
    await expectWellIntact(tester, find.byType(TextField), 'Tibiao');
  });

  testWidgets('place search text is centred with the clear button showing', (
    tester,
  ) async {
    await open(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showPlacePickerSheet(context),
              child: const Text('Pick'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pick'));
    await settle(tester);
    await raiseKeyboard(tester);
    await expectWellIntact(
      tester,
      find.descendant(
        of: find.byType(PlacePickerSheet),
        matching: find.byType(TextField),
      ),
      'testing',
    );
  });

  testWidgets('search tab text is centred with the clear button showing', (
    tester,
  ) async {
    await open(tester, const Scaffold(body: SearchTabScreen()));
    await raiseKeyboard(tester);
    await expectWellIntact(tester, find.byType(TextField), 'beach');
  });

  testWidgets('onboarding name keeps its well above the keyboard', (
    tester,
  ) async {
    await tester.runAsync(() => repository.setName(''));
    await open(tester, const WarangHome());
    await tester.tap(find.byType(TextField));
    await raiseKeyboard(tester);
    await expectWellIntact(tester, find.byType(TextField), 'Len');
    // Its Start button stays above the keyboard too.
    expect(
      tester.getRect(find.widgetWithText(WarangButton, 'Start')).bottom,
      lessThanOrEqualTo(_screen.height - _keyboard),
    );
  });

  testWidgets('the dock steps aside while typing on the search tab', (
    tester,
  ) async {
    await open(tester, const WarangHome());
    await tester.tap(find.bySemanticsLabel('Search').first);
    await settle(tester);
    await tester.tap(find.byType(TextField));
    await raiseKeyboard(tester);
    await tester.enterText(find.byType(TextField), 'beach');
    await settle(tester);
    expect(find.byType(WarangDock).hitTestable(), findsNothing);
  });

  testWidgets('the whole caption well scrolls above the keyboard', (
    tester,
  ) async {
    late File file;
    await tester.runAsync(() async {
      final directory = Directory.systemTemp.createTempSync('warang_kb_');
      addTearDown(() => directory.deleteSync(recursive: true));
      file = File(p.join(directory.path, 'shot.jpg'))
        ..writeAsBytesSync(img.encodeJpg(img.Image(width: 400, height: 300)));
    });
    await open(tester, CaptureScreen(initialPhoto: XFile(file.path)));
    await tester.tap(find.byType(TextField));
    await raiseKeyboard(tester);
    await tester.enterText(find.byType(TextField), 'Halo-halo by the pier');
    await settle(tester);
    final well = tester.getRect(
      find
          .ancestor(
            of: find.byType(TextField),
            matching: find.byType(ClaySurface),
          )
          .first,
    );
    expect(well.bottom, lessThanOrEqualTo(_screen.height - _keyboard + 0.01));
    // Save needs no scrolling and no closing of the keyboard.
    final save = tester.getRect(find.widgetWithText(WarangButton, 'Save'));
    expect(save.bottom, lessThanOrEqualTo(_screen.height - _keyboard));
    expect(save.top, greaterThanOrEqualTo(well.bottom));
  });
}
