import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:warang/app/app.dart';
import 'package:warang/app/app_state.dart';
import 'package:warang/app/camera/capture_camera.dart';
import 'package:warang/app/device_providers.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/core/models.dart';
import 'package:warang/core/snap_crop.dart';
import 'package:warang/data/db/database.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/data/repository.dart';
import 'package:warang/features/capture/capture_screen.dart';
import 'package:warang/features/home_tab/trip_photo.dart';
import 'package:warang/features/travel_mode/moment_polaroid.dart';

import 'support/fake_capture_camera.dart';

List<int> _bandedJpeg({required int width, required int height}) {
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final t = height > width ? y / height : x / width;
      final color = t < 0.33
          ? img.ColorRgb8(230, 40, 40)
          : (t < 0.66
                ? img.ColorRgb8(40, 200, 60)
                : img.ColorRgb8(40, 70, 230));
      image.setPixel(x, y, color);
    }
  }
  return img.encodeJpg(image, quality: 90);
}

void main() {
  late Directory documents;
  late WarangDatabase database;
  late WarangRepository repository;
  late PhotoStore photoStore;

  setUp(() async {
    documents = await Directory.systemTemp.createTemp('warang-reframe-');
    photoStore = PhotoStore(documentsDirectory: documents);
    database = WarangDatabase.memory();
    repository = WarangRepository(database, photoStore: photoStore);
    await repository.initialize();
  });

  tearDown(() async {
    repository.dispose();
    await database.close();
    if (await documents.exists()) {
      try {
        await documents.delete(recursive: true);
      } on FileSystemException {
        // Windows may briefly hold an open handle on a decoded image file.
      }
    }
  });

  Widget host(
    Widget child, {
    CaptureCamera? camera,
    Future<XFile?> Function()? picker,
  }) => ProviderScope(
    overrides: [
      repositoryProvider.overrideWithValue(repository),
      photoStoreProvider.overrideWithValue(photoStore),
      clockProvider.overrideWithValue(() => DateTime(2026, 12, 5, 16, 0)),
      locationReaderProvider.overrideWithValue(() async => null),
      if (camera != null) captureCameraProvider.overrideWithValue(camera),
      if (picker != null) cameraPickerProvider.overrideWithValue(picker),
    ],
    child: MaterialApp(theme: buildWarangTheme(Brightness.light), home: child),
  );

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets(
    'portrait review supports vertical drag-to-reframe, persists cropOffset, and Retake resets it (FEAT-009 REQ-003)',
    (tester) async {
      phone(tester);
      final camera = FakeCaptureCamera(
        tempDirectory: documents,
        photoBytes: _bandedJpeg(width: 600, height: 800),
      );
      await tester.pumpWidget(
        host(const CaptureScreen(fetchLocation: false), camera: camera),
      );
      await tester.pump();
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Take photo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Square 1:1 reframe surface and Taglish hint are shown.
      final surfaceFinder = find.byKey(CaptureScreen.reframeSurfaceKey);
      expect(surfaceFinder, findsOneWidget);
      final surfaceSize = tester.getSize(surfaceFinder);
      expect(surfaceSize.width, closeTo(surfaceSize.height, 0.5));
      expect(find.text('Drag the photo to adjust it'), findsOneWidget);

      // Drag downward to bring the top of the portrait photo into view (negative cropOffset).
      await tester.drag(surfaceFinder, const Offset(0, 60));
      await tester.pump();

      // Verify Retake resets cropOffset back to 0.0 on the next shot.
      await tester.tap(find.bySemanticsLabel('Retake photograph'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.bySemanticsLabel('Take photo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Drag upward on the second shot -> positive cropOffset.
      await tester.drag(surfaceFinder, const Offset(0, -60));
      await tester.pump();

      await tester.ensureVisible(find.text('Save'));
      await tester.runAsync(() async {
        await tester.tap(find.text('Save'));
        for (var i = 0; i < 400 && repository.moments.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      });
      await tester.pump();

      expect(repository.moments, hasLength(1));
      final saved = repository.moments.single;
      expect(saved.width, 600);
      expect(saved.height, 800);
      expect(saved.cropOffset, greaterThan(0.2));
      expect(saved.cropOffset, lessThanOrEqualTo(1.0));
    },
  );

  testWidgets(
    'landscape review supports horizontal drag-to-reframe and image_picker fallback saves cropOffset (FEAT-009 REQ-003, REQ-004)',
    (tester) async {
      phone(tester);
      final fallbackFile = File(p.join(documents.path, 'fallback_43.jpg'))
        ..writeAsBytesSync(_bandedJpeg(width: 800, height: 600));
      final camera = FakeCaptureCamera(
        tempDirectory: documents,
        initialStatus: CaptureCameraStatus.denied,
      );

      await tester.pumpWidget(
        host(
          const CaptureScreen(fetchLocation: false),
          camera: camera,
          picker: () async => XFile(fallbackFile.path),
        ),
      );
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text("Use my phone's camera"));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final surfaceFinder = find.byKey(CaptureScreen.reframeSurfaceKey);
      expect(surfaceFinder, findsOneWidget);
      final surfaceSize = tester.getSize(surfaceFinder);
      expect(surfaceSize.width, closeTo(surfaceSize.height, 0.5));
      expect(find.text('Drag the photo to adjust it'), findsOneWidget);

      // Drag right on a landscape 4:3 fallback photo -> negative cropOffset.
      await tester.drag(surfaceFinder, const Offset(60, 0));
      await tester.pump();

      await tester.ensureVisible(find.text('Save'));
      await tester.runAsync(() async {
        await tester.tap(find.text('Save'));
        for (var i = 0; i < 400 && repository.moments.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      });
      await tester.pump();

      expect(repository.moments, hasLength(1));
      final saved = repository.moments.single;
      expect(saved.width, 800);
      expect(saved.height, 600);
      expect(saved.cropOffset, lessThan(-0.2));
      expect(saved.cropOffset, greaterThanOrEqualTo(-1.0));

      // Thumbnail is square (600x600).
      final thumbBytes = await tester.runAsync(
        () async =>
            (await photoStore.resolve(saved.thumbRelPath!)).readAsBytes(),
      );
      final thumb = img.decodeImage(thumbBytes!)!;
      expect(thumb.width, 600);
      expect(thumb.height, 600);
    },
  );

  testWidgets(
    'MomentPolaroid, MomentPhoto, and WarangPhotoPin render 1:1 square with cropOffset alignment and support legacy 0.0 moments (FEAT-009 REQ-007)',
    (tester) async {
      final portraitFile = File(p.join(documents.path, 'portrait.jpg'))
        ..writeAsBytesSync(_bandedJpeg(width: 600, height: 800));
      final reframed = (await tester.runAsync(
        () => repository.captureMoment(
          photo: portraitFile,
          caption: 'Reframed snap',
          cropOffset: -0.7,
        ),
      ))!;
      final resolvedFile = (await tester.runAsync(
        () => photoStore.resolve(reframed.relPath!),
      ))!;
      final legacy = Moment(
        id: 'legacy-1',
        tripId: repository.everyday.id,
        capturedAt: DateTime(2026, 9, 1),
        relPath: reframed.relPath,
        thumbRelPath: reframed.thumbRelPath,
        width: 600,
        height: 800,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildWarangTheme(Brightness.light),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(
                    width: 300,
                    child: MomentPolaroid(
                      moment: reframed,
                      photoStore: photoStore,
                      onPlaceOnMap: null,
                    ),
                  ),
                  SizedBox(
                    width: 120,
                    height: 120,
                    child: MomentPhoto(
                      moment: legacy,
                      photoStore: photoStore,
                      thumbnail: false,
                    ),
                  ),
                  WarangPhotoPin(
                    file: resolvedFile,
                    alignment: snapAlignment(
                      width: reframed.width,
                      height: reframed.height,
                      cropOffset: reframed.cropOffset,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pump();

      // MomentPolaroid enforces 1:1 AspectRatio.
      final polaroid = tester.widget<WarangPolaroid>(
        find.byType(WarangPolaroid),
      );
      expect(polaroid.photoAspectRatio, 1.0);

      // Images use the expected cropOffset alignments (reframed -0.7 vs legacy center).
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(3));
      expect(images[0].alignment, const Alignment(0.0, -0.7));
      expect(images[1].alignment, Alignment.center);
      expect(images[2].alignment, const Alignment(0.0, -0.7));
    },
  );
}
