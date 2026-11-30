import 'dart:async';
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
import 'package:warang/app/camera/camerax_capture_camera.dart';
import 'package:warang/app/camera/capture_camera.dart';
import 'package:warang/app/device_providers.dart';
import 'package:warang/app/shell/app_shell.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/data/db/database.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/data/repository.dart';
import 'package:warang/features/capture/capture_screen.dart';
import 'package:warang/features/map/map_tile_store.dart';
import 'package:warang/features/maya/maya_companion.dart';

import 'support/fake_capture_camera.dart';

void main() {
  late Directory documents;
  late WarangDatabase database;
  late WarangRepository repository;
  late MapTileStore tileStore;
  late File fallbackPhoto;

  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    documents = Directory.systemTemp.createTempSync('warang_in_app_camera_');
    database = WarangDatabase.memory();
    repository = WarangRepository(
      database,
      photoStore: PhotoStore(documentsDirectory: documents),
    );
    await repository.initialize();
    await repository.setName('Len');
    tileStore = MapTileStore(databasePath: sqflite.inMemoryDatabasePath);
    fallbackPhoto = File(p.join(documents.path, 'fallback.jpg'))
      ..writeAsBytesSync(img.encodeJpg(img.Image(width: 40, height: 30)));
  });

  tearDown(() async {
    await tileStore.close();
    repository.dispose();
    await database.close();
    try {
      documents.deleteSync(recursive: true);
    } catch (_) {}
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget host(
    Widget home, {
    required FakeCaptureCamera camera,
    CameraPicker? picker,
    LocationReader? locate,
  }) => ProviderScope(
    overrides: [
      repositoryProvider.overrideWithValue(repository),
      mapTileStoreProvider.overrideWithValue(tileStore),
      clockProvider.overrideWithValue(() => DateTime(2026, 6, 15, 10, 30)),
      locationReaderProvider.overrideWithValue(locate ?? () async => null),
      cameraPickerProvider.overrideWithValue(
        picker ?? () async => XFile(fallbackPhoto.path),
      ),
      captureCameraProvider.overrideWithValue(camera),
    ],
    child: MaterialApp(theme: buildWarangTheme(Brightness.light), home: home),
  );

  testWidgets('R-1: capture opens Warang viewfinder and never calls picker', (
    tester,
  ) async {
    phone(tester);
    var pickerCalls = 0;
    final camera = FakeCaptureCamera(tempDirectory: documents);
    await tester.pumpWidget(
      host(
        const AppShell(),
        camera: camera,
        picker: () async {
          pickerCalls++;
          return XFile(fallbackPhoto.path);
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byType(WarangCaptureButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(CaptureScreen), findsOneWidget);
    expect(camera.startCalls, hasLength(1));
    expect(pickerCalls, 0);
    // C-5 / M2: Gala never appears on the capture route.
    expect(find.byType(MayaCompanion), findsNothing);
    expect(find.bySemanticsLabel('Take photo'), findsOneWidget);
  });

  testWidgets('R-3: one tap shoots and one tap saves a moment with location', (
    tester,
  ) async {
    phone(tester);
    final camera = FakeCaptureCamera(tempDirectory: documents);
    await tester.pumpWidget(
      host(
        const CaptureScreen(),
        camera: camera,
        locate: () async => const LocationFix(
          latitude: 11.9686,
          longitude: 121.918,
          accuracyM: 12.0,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Take photo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(camera.takePhotoCalls, 1);
    expect(find.text('Save'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      for (var i = 0; i < 40 && repository.moments.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    });
    await tester.pump();

    expect(repository.moments, hasLength(1));
    final saved = repository.moments.single;
    expect(saved.caption, isNull);
    expect(saved.latitude, 11.9686);
    expect(saved.longitude, 121.918);
    expect(saved.relPath, isNotNull);
  });

  testWidgets('R-5: F3 explainer requests permission and enters live preview', (
    tester,
  ) async {
    phone(tester);
    final camera = FakeCaptureCamera(
      tempDirectory: documents,
      initialStatus: CaptureCameraStatus.denied,
      initialHasRequestedPermission: false,
    );
    await tester.pumpWidget(
      host(const CaptureScreen(fetchLocation: false), camera: camera),
    );
    await tester.pump();

    expect(
      find.text(
        'Warang uses your camera to take photos here, without leaving the app. '
        'Photos stay on this phone.',
      ),
      findsOneWidget,
    );
    expect(find.text('Allow camera'), findsOneWidget);
    expect(find.text("Use my phone's camera"), findsOneWidget);

    camera.setNextStatus(CaptureCameraStatus.ready);
    await tester.tap(find.text('Allow camera'));
    await tester.pump();
    await tester.pump();

    expect(camera.startCalls.last.requestPermission, isTrue);
    expect(find.bySemanticsLabel('Take photo'), findsOneWidget);
  });

  testWidgets('R-5: F4 denied once, permanently denied, restricted, failed', (
    tester,
  ) async {
    phone(tester);
    final camera = FakeCaptureCamera(
      tempDirectory: documents,
      initialStatus: CaptureCameraStatus.denied,
      initialHasRequestedPermission: true,
    );
    await tester.pumpWidget(
      host(const CaptureScreen(fetchLocation: false), camera: camera),
    );
    await tester.pump();

    // Denied once.
    expect(find.text("Warang can't use the camera yet."), findsOneWidget);
    expect(find.text('Allow camera'), findsOneWidget);
    expect(find.text("Use my phone's camera"), findsOneWidget);

    // Permanently denied.
    camera.emitStatus(CaptureCameraStatus.permanentlyDenied);
    await tester.pump();
    expect(
      find.text('Camera is off for Warang in your phone settings.'),
      findsOneWidget,
    );
    expect(find.text('Open settings'), findsOneWidget);
    expect(find.text("Use my phone's camera"), findsOneWidget);
    await tester.tap(find.text('Open settings'));
    await tester.pump();
    expect(camera.openSettingsCalls, 1);

    // Restricted.
    camera.emitStatus(CaptureCameraStatus.restricted);
    await tester.pump();
    expect(
      find.text('Camera is off for Warang in your phone settings.'),
      findsOneWidget,
    );
    expect(find.text('Open settings'), findsOneWidget);

    // Start failure.
    camera.emitStatus(CaptureCameraStatus.failed);
    await tester.pump();
    expect(find.text("The camera didn't start."), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text("Use my phone's camera"), findsOneWidget);

    camera.setNextStatus(CaptureCameraStatus.ready);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.bySemanticsLabel('Take photo'), findsOneWidget);
  });

  testWidgets('R-6: fallback button calls picker and lands on review', (
    tester,
  ) async {
    phone(tester);
    var pickerCalls = 0;
    final camera = FakeCaptureCamera(
      tempDirectory: documents,
      initialStatus: CaptureCameraStatus.permanentlyDenied,
    );
    await tester.pumpWidget(
      host(
        const CaptureScreen(fetchLocation: false),
        camera: camera,
        picker: () async {
          pickerCalls++;
          return XFile(fallbackPhoto.path);
        },
      ),
    );
    await tester.pump();

    await tester.tap(find.text("Use my phone's camera"));
    await tester.pump();
    await tester.pump();

    expect(camera.stopCalls, greaterThanOrEqualTo(1));
    expect(pickerCalls, 1);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Retake'), findsOneWidget);
  });

  testWidgets(
    'R-7: camera stops on inactive, restarts on resumed, stays stopped in review',
    (tester) async {
      phone(tester);
      final camera = FakeCaptureCamera(tempDirectory: documents);
      await tester.pumpWidget(
        host(const CaptureScreen(fetchLocation: false), camera: camera),
      );
      await tester.pump();
      expect(camera.startCalls, hasLength(1));
      expect(camera.isRunning, isTrue);

      // Backgrounding stops the camera.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(camera.stopCalls, 1);
      expect(camera.isRunning, isFalse);

      // Resuming restarts it with the same lens and flash.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(camera.startCalls, hasLength(2));
      expect(camera.isRunning, isTrue);

      // Shooting stops the camera and moves to review.
      await tester.tap(find.bySemanticsLabel('Take photo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(camera.stopCalls, 2);
      expect(camera.isRunning, isFalse);

      // Lifecycle changes in review never restart the camera.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(camera.startCalls, hasLength(2));
      expect(camera.isRunning, isFalse);
    },
  );

  testWidgets('R-7: Close on viewfinder stops camera and pops null', (
    tester,
  ) async {
    phone(tester);
    final camera = FakeCaptureCamera(tempDirectory: documents);
    Object? poppedResult = 'sentinel';
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              poppedResult = await Navigator.of(context).push<Object?>(
                MaterialPageRoute<Object?>(
                  builder: (_) => const CaptureScreen(fetchLocation: false),
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
        camera: camera,
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(CaptureScreen), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Close camera'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(camera.stopCalls, greaterThanOrEqualTo(1));
    expect(find.byType(CaptureScreen), findsNothing);
    expect(poppedResult, isNull);
  });

  test('front camera horizontal flip constant defaults to true', () {
    expect(kFlipFrontCameraStillsHorizontally, isTrue);
  });

  testWidgets(
    'Phase 3: starting shimmer shows and controls never move when ready',
    (tester) async {
      phone(tester);
      final gate = Completer<void>();
      final camera = FakeCaptureCamera(
        tempDirectory: documents,
        startCompleter: gate,
      );
      await tester.pumpWidget(
        host(const CaptureScreen(fetchLocation: false), camera: camera),
      );
      await tester.pump();

      expect(find.bySemanticsLabel('Opening camera...'), findsOneWidget);
      final closeBefore = tester.getRect(find.bySemanticsLabel('Close camera'));
      final flashBefore = tester.getRect(find.bySemanticsLabel('Flash off'));
      final shutterBefore = tester.getRect(find.bySemanticsLabel('Take photo'));
      final flipBefore = tester.getRect(
        find.bySemanticsLabel('Switch to front camera'),
      );

      gate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.bySemanticsLabel('Opening camera...'), findsNothing);
      expect(
        tester.getRect(find.bySemanticsLabel('Close camera')),
        closeBefore,
      );
      expect(tester.getRect(find.bySemanticsLabel('Flash off')), flashBefore);
      expect(
        tester.getRect(find.bySemanticsLabel('Take photo')),
        shutterBefore,
      );
      expect(
        tester.getRect(find.bySemanticsLabel('Switch to front camera')),
        flipBefore,
      );
    },
  );

  testWidgets('Phase 3: zoom chips, flash cycle, lens flip, and tap to focus', (
    tester,
  ) async {
    phone(tester);
    final camera = FakeCaptureCamera(
      tempDirectory: documents,
      minZoom: 0.5,
      maxZoom: 3.0,
    );
    await tester.pumpWidget(
      host(const CaptureScreen(fetchLocation: false), camera: camera),
    );
    await tester.pump();
    await tester.pump();

    // Zoom chips reflect minZoom/maxZoom.
    expect(find.bySemanticsLabel('Zoom .5x'), findsOneWidget);
    expect(find.bySemanticsLabel('Zoom 1x'), findsOneWidget);
    expect(find.bySemanticsLabel('Zoom 2x'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Zoom 2x'));
    await tester.pump();
    expect(camera.zoomCalls, contains(2.0));

    // Flash cycles off -> auto -> on -> off.
    await tester.tap(find.bySemanticsLabel('Flash off'));
    await tester.pump();
    expect(camera.flashCalls.last, CaptureFlash.auto);
    expect(find.bySemanticsLabel('Flash auto'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Flash auto'));
    await tester.pump();
    expect(camera.flashCalls.last, CaptureFlash.on);
    expect(find.bySemanticsLabel('Flash on'), findsOneWidget);

    // Tap to focus passes normalized coordinates to the camera.
    await tester.tapAt(const Offset(195, 422));
    await tester.pump();
    expect(camera.focusCalls, hasLength(1));
    expect(camera.focusCalls.single.dx, inInclusiveRange(0.0, 1.0));
    expect(camera.focusCalls.single.dy, inInclusiveRange(0.0, 1.0));
    // Flush the 1-second focus fade timer cleanly.
    await tester.pump(const Duration(seconds: 2));

    // Flip switches to front lens and resets zoom.
    await tester.tap(find.bySemanticsLabel('Switch to front camera'));
    await tester.pump();
    expect(camera.startCalls.last.lens, CameraLens.front);
    expect(find.bySemanticsLabel('Switch to back camera'), findsOneWidget);
  });

  testWidgets('Phase 3: landscape places control cluster away from notch', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(left: 48);
    tester.view.viewPadding = const FakeViewPadding(left: 48);
    addTearDown(tester.view.reset);

    final camera = FakeCaptureCamera(tempDirectory: documents);
    await tester.pumpWidget(
      host(const CaptureScreen(fetchLocation: false), camera: camera),
    );
    await tester.pump();
    await tester.pump();

    // Notch on left -> shutter sits on the right half.
    final shutterCenter = tester.getCenter(find.bySemanticsLabel('Take photo'));
    expect(shutterCenter.dx, greaterThan(422));

    // Notch on right -> shutter moves to the left half.
    tester.view.padding = const FakeViewPadding(right: 48);
    tester.view.viewPadding = const FakeViewPadding(right: 48);
    await tester.pump();
    final shutterLeft = tester.getCenter(find.bySemanticsLabel('Take photo'));
    expect(shutterLeft.dx, lessThan(422));
  });
}
