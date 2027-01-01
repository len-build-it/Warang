import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/features/home_tab/trip_photo.dart';

void main() {
  testWidgets('an empty photo box shows the album page, in the trip colour', (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync('warang_drawings');
    addTearDown(() => folder.deleteSync(recursive: true));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: Center(
          child: SizedBox.square(
            dimension: 100,
            child: MomentPhoto(
              moment: null,
              photoStore: PhotoStore(documentsDirectory: folder),
              tone: WarangKeepsake.dagat,
            ),
          ),
        ),
      ),
    );
    // While the file is looked up, the page is plain: no sketch flashes up
    // before a photo that exists.
    expect(find.byType(AlbumSpot), findsNothing);
    await tester.pump();
    final spot = tester.widget<AlbumSpot>(find.byType(AlbumSpot));
    expect(spot.tone, WarangKeepsake.dagat);
  });

  testWidgets('the album page paints at every size in use', (tester) async {
    for (final side in [0.0, 12.0, 48.0, 320.0]) {
      await tester.pumpWidget(
        Center(
          child: SizedBox.square(dimension: side, child: const AlbumSpot()),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a pin sketches a missing photo, but not one that is loading', (
    tester,
  ) async {
    Widget pin({required bool loading}) => MaterialApp(
      theme: buildWarangTheme(Brightness.light),
      home: Center(child: WarangPhotoPin(loading: loading)),
    );
    await tester.pumpWidget(pin(loading: true));
    expect(find.byType(AlbumSpot), findsNothing);
    await tester.pumpWidget(pin(loading: false));
    expect(tester.widget<AlbumSpot>(find.byType(AlbumSpot)).corners, isFalse);
  });

  testWidgets('the capture button shows the camera and keeps its size', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildWarangTheme(Brightness.light),
        home: Center(child: WarangCaptureButton(onPressed: () {})),
      ),
    );
    expect(find.byType(GalaCamera), findsOneWidget);
    expect(find.bySemanticsLabel('Capture a moment'), findsOneWidget);
    expect(tester.getSize(find.byType(WarangCaptureButton)).width, 84);
  });
}
