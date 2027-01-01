import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:warang/core/ids.dart';
import 'package:warang/data/db/database.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/data/repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory documents;
  late PhotoStore store;

  setUp(() async {
    documents = await Directory.systemTemp.createTemp('warang-photo-store-');
    store = PhotoStore(documentsDirectory: documents);
  });

  tearDown(() async {
    if (await documents.exists()) await documents.delete(recursive: true);
  });

  test('storageBytes totals photos and thumbnails', () async {
    expect(await store.storageBytes(), 0);
    final source = File(p.join(documents.path, 'camera-output.png'))
      ..writeAsBytesSync(_imageBytes(width: 64, height: 48));
    final stored = await store.importPhotoAsset(source);

    final full = await store.resolve(stored.relPath);
    final thumb = await store.resolve(stored.thumbRelPath);
    expect(
      await store.storageBytes(),
      await full.length() + await thumb.length(),
    );
  });

  test(
    'imports a resized original and a 600px square thumbnail at relative paths',
    () async {
      final source = File(p.join(documents.path, 'camera-output.png'))
        ..writeAsBytesSync(_imageBytes(width: 2400, height: 1200));

      final stored = await store.importPhotoAsset(
        source,
        now: DateTime(2026, 8),
      );

      expect(
        stored.relPath,
        matches(RegExp(r'^warang/photos/2026/08/[0-9a-f-]+\.jpg$')),
      );
      expect(stored.thumbRelPath, contains('/thumbs/'));
      for (final path in [stored.relPath, stored.thumbRelPath]) {
        expect(path, isNot(contains(':')));
        expect(path, isNot(startsWith('/')));
        expect(path, isNot(startsWith('\\')));
      }
      expect(stored.width, 2000);
      expect(stored.height, 1000);
      expect(stored.cropOffset, 0.0);
      final fullImage = img.decodeImage(
        await (await store.resolve(stored.relPath)).readAsBytes(),
      );
      final thumbImage = img.decodeImage(
        await (await store.resolve(stored.thumbRelPath)).readAsBytes(),
      );
      expect(fullImage!.width, 2000);
      expect(fullImage.height, 1000);
      expect(thumbImage!.width, 600);
      expect(thumbImage.height, 600);
    },
  );

  test(
    'crops 600px square thumbnail according to cropOffset while keeping full 3:4 original',
    () async {
      // Portrait 3:4 image (900x1200) with distinct top (red), middle (green),
      // and bottom (blue) horizontal bands.
      final portrait = img.Image(width: 900, height: 1200);
      for (var y = 0; y < portrait.height; y++) {
        final color = y < 300
            ? img.ColorRgb8(230, 30, 30)
            : (y < 900
                  ? img.ColorRgb8(30, 210, 50)
                  : img.ColorRgb8(30, 60, 230));
        for (var x = 0; x < portrait.width; x++) {
          portrait.setPixel(x, y, color);
        }
      }
      final encoded = Uint8List.fromList(img.encodePng(portrait));

      final topStored = await store.storeBytesAsset(encoded, cropOffset: -1.0);
      final bottomStored = await store.storeBytesAsset(
        encoded,
        cropOffset: 1.0,
      );

      expect(topStored.width, 900);
      expect(topStored.height, 1200);
      expect(topStored.cropOffset, -1.0);
      expect(bottomStored.cropOffset, 1.0);

      final topThumb = img.decodeImage(
        await (await store.resolve(topStored.thumbRelPath)).readAsBytes(),
      )!;
      final bottomThumb = img.decodeImage(
        await (await store.resolve(bottomStored.thumbRelPath)).readAsBytes(),
      )!;
      expect(topThumb.width, 600);
      expect(topThumb.height, 600);
      expect(bottomThumb.width, 600);
      expect(bottomThumb.height, 600);

      // Top crop includes the red band at the top edge.
      final topEdgePixel = topThumb.getPixel(300, 10);
      expect(topEdgePixel.r, greaterThan(180));
      expect(topEdgePixel.b, lessThan(80));

      // Bottom crop includes the blue band at the bottom edge.
      final bottomEdgePixel = bottomThumb.getPixel(300, 590);
      expect(bottomEdgePixel.b, greaterThan(180));
      expect(bottomEdgePixel.r, lessThan(80));
    },
  );

  test(
    'resolution remains relative when the documents directory changes',
    () async {
      final stored = await store.storeBytesAsset(
        Uint8List.fromList(_imageBytes(width: 400, height: 200)),
      );
      final otherDocuments = await Directory.systemTemp.createTemp(
        'warang-photo-store-other-',
      );
      addTearDown(() async {
        if (await otherDocuments.exists()) {
          await otherDocuments.delete(recursive: true);
        }
      });

      final resolved = await PhotoStore(
        documentsDirectory: otherDocuments,
      ).resolve(stored.relPath);

      expect(resolved.path, p.join(otherDocuments.path, stored.relPath));
      expect(resolved.path, isNot(contains(documents.path)));
    },
  );

  test(
    'orphan sweep removes unreferenced files and missing-file rows only',
    () async {
      final database = WarangDatabase.memory();
      final repository = WarangRepository(database, photoStore: store);
      await repository.initialize();
      try {
        final valid = await store.storeBytesAsset(
          Uint8List.fromList(_imageBytes(width: 640, height: 480)),
        );
        final moment = await repository.addMoment(
          relPath: valid.relPath,
          thumbRelPath: valid.thumbRelPath,
          width: valid.width,
          height: valid.height,
          bytes: valid.bytes,
        );
        final unreferenced = await store.storeBytesAsset(
          Uint8List.fromList(_imageBytes(width: 640, height: 480)),
        );
        final missingMoment = await repository.addMoment();
        await database.photosDao.insertPhoto(
          PhotosCompanion.insert(
            id: newId(),
            momentId: missingMoment.id,
            relPath: 'warang/photos/2026/08/missing.jpg',
            thumbRelPath: 'warang/photos/2026/08/thumbs/missing.jpg',
            width: 1,
            height: 1,
            bytes: 1,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );

        // The sweep runs at launch, over what earlier runs left behind.
        final result = await PhotoStore(
          documentsDirectory: documents,
        ).sweepOrphans(database);

        expect(result.deletedFiles, 2);
        expect(result.softDeletedRows, 1);
        expect(await (await store.resolve(valid.relPath)).exists(), isTrue);
        expect(
          await (await store.resolve(valid.thumbRelPath)).exists(),
          isTrue,
        );
        expect(
          await (await store.resolve(unreferenced.relPath)).exists(),
          isFalse,
        );
        expect(
          await (await store.resolve(unreferenced.thumbRelPath)).exists(),
          isFalse,
        );
        expect(await database.photosDao.firstForMoment(moment.id), isNotNull);
        expect(
          await database.photosDao.firstForMoment(missingMoment.id),
          isNull,
        );
      } finally {
        repository.dispose();
        await database.close();
      }
    },
  );

  test(
    'downscales synthetic >30 MP (48 MP) JPEG via subsampled decode instead of rejecting (FEAT-009 REQ-002)',
    () async {
      final jpeg48Mp = _syntheticBaselineJpeg(width: 8000, height: 6000);
      final stored = await store.storeBytesAsset(jpeg48Mp, cropOffset: -0.5);

      expect(stored.width, 2000);
      expect(stored.height, 1500);
      expect(stored.cropOffset, -0.5);

      final fullImage = img.decodeImage(
        await (await store.resolve(stored.relPath)).readAsBytes(),
      )!;
      final thumbImage = img.decodeImage(
        await (await store.resolve(stored.thumbRelPath)).readAsBytes(),
      )!;
      expect(fullImage.width, 2000);
      expect(fullImage.height, 1500);
      expect(thumbImage.width, 600);
      expect(thumbImage.height, 600);
    },
  );

  test(
    'rejects images over 200 MP hard memory guard from header before full decode',
    () async {
      final tinyBmp = Uint8List.fromList(
        img.encodeBmp(img.Image(width: 1, height: 1)),
      );
      // BMP DIB header width is bytes 18..21 and height is bytes 22..25 (LE).
      // 15000 x 15000 = 225 MP exceeds the 200 MP hard memory guard.
      final headerView = ByteData.sublistView(tinyBmp);
      headerView.setInt32(18, 15000, Endian.little);
      headerView.setInt32(22, 15000, Endian.little);

      await expectLater(
        store.storeBytesAsset(tinyBmp),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Image dimensions are too large',
          ),
        ),
      );
    },
  );
}

/// Builds a valid ISO/IEC 10918-1 baseline grayscale JPEG of exact [width] by
/// [height] (both multiples of 8) using 1-bit DC=0 / AC=EOB Huffman codes so
/// a 48 MP image takes <200 KB and builds in milliseconds for codec testing.
Uint8List _syntheticBaselineJpeg({required int width, required int height}) {
  assert(width % 8 == 0 && height % 8 == 0);
  final blocks = (width ~/ 8) * (height ~/ 8);
  // Each 8x8 block is two 0-bits (DC=0, AC=EOB); pad to whole bytes.
  final scanByteLength = (blocks * 2 + 7) ~/ 8;
  final out = BytesBuilder(copy: false);

  // SOI
  out.add(const [0xFF, 0xD8]);

  // DQT (table 0, 8-bit, 64 entries of 16)
  out.add(const [0xFF, 0xDB, 0x00, 0x43, 0x00]);
  out.add(Uint8List(64)..fillRange(0, 64, 16));

  // SOF0 (8-bit precision, height, width, 1 component: Y 1x1 quant 0)
  out.add([
    0xFF,
    0xC0,
    0x00,
    0x0B,
    0x08,
    (height >> 8) & 0xFF,
    height & 0xFF,
    (width >> 8) & 0xFF,
    width & 0xFF,
    0x01,
    0x01,
    0x11,
    0x00,
  ]);

  // DHT DC table 0: one 1-bit code (0) -> symbol 0x00 (DC diff = 0)
  out.add(const [
    0xFF,
    0xC4,
    0x00,
    0x14,
    0x00,
    1,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0x00,
  ]);

  // DHT AC table 0: one 1-bit code (0) -> symbol 0x00 (EOB)
  out.add(const [
    0xFF,
    0xC4,
    0x00,
    0x14,
    0x10,
    1,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0x00,
  ]);

  // SOS (1 component, DC=0 / AC=0, spectral 0..63, approx 0)
  out.add(const [0xFF, 0xDA, 0x00, 0x08, 0x01, 0x01, 0x00, 0x00, 0x3F, 0x00]);

  // Scan data: all zeros (no 0xFF bytes, so no byte-stuffing required).
  out.add(Uint8List(scanByteLength));

  // EOI
  out.add(const [0xFF, 0xD9]);
  return out.toBytes();
}

List<int> _imageBytes({required int width, required int height}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(224, 160, 32));
  return img.encodePng(image);
}
