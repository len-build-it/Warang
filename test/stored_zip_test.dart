import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:warang/data/backup/stored_zip.dart';

void main() {
  late Directory folder;
  late File archive;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('warang_zip_');
    archive = File(p.join(folder.path, 'archive.zip'));
  });

  tearDown(() => folder.deleteSync(recursive: true));

  final photo = Uint8List.fromList(
    List.generate(600 * 1024, (index) => (index * 31) & 0xFF),
  );

  Future<void> write({int? limit16, int? limit32}) async {
    final source = File(p.join(folder.path, 'photo.jpg'))
      ..writeAsBytesSync(photo);
    final writer = await StoredZipWriter.create(
      archive,
      limit16: limit16 ?? 0xFFFF,
      limit32: limit32 ?? 0xFFFFFFFF,
    );
    await writer.addBytes('manifest.json', 'hello'.codeUnits);
    await writer.addFile('photos/ñ.jpg', source);
    await writer.addBytes('empty', const []);
    await writer.finish();
  }

  Future<void> expectReadable() async {
    final reader = await StoredZipReader.open(archive);
    addTearDown(reader.close);
    expect(reader.entries.keys, ['manifest.json', 'photos/ñ.jpg', 'empty']);
    expect(
      await reader.readBytes(reader.entries['manifest.json']!),
      'hello'.codeUnits,
    );
    final copy = File(p.join(folder.path, 'copy.jpg'));
    await reader.extract(reader.entries['photos/ñ.jpg']!, copy);
    expect(copy.readAsBytesSync(), photo);
    expect(await reader.readBytes(reader.entries['empty']!), isEmpty);
  }

  test('CRC-32 matches the published check value', () {
    expect(crc32('123456789'.codeUnits), 0xCBF43926);
    expect(crc32('6789'.codeUnits, crc32('12345'.codeUnits)), 0xCBF43926);
  });

  test('files come back exactly as they were stored', () async {
    await write();
    await expectReadable();
  });

  test('a library past the ZIP64 limits comes back too', () async {
    await write(limit16: 2, limit32: 1000);
    await expectReadable();
  });

  test(
    'other programs can read the archive',
    () async {
      for (final limits in [(null, null), (2, 1000)]) {
        await write(limit16: limits.$1, limit32: limits.$2);
        final result = await Process.run('unzip', ['-t', archive.path]);
        expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      }
    },
    skip: Platform.isLinux ? false : 'Needs unzip',
  );

  test('a changed photo byte is found', () async {
    await write();
    final bytes = archive.readAsBytesSync();
    bytes[200 * 1024] ^= 1;
    archive.writeAsBytesSync(bytes);
    final reader = await StoredZipReader.open(archive);
    addTearDown(reader.close);
    await expectLater(
      reader.verify(reader.entries['photos/ñ.jpg']!),
      throwsFormatException,
    );
  });

  test('an archive cut short at any point is refused', () async {
    await write();
    final bytes = archive.readAsBytesSync();
    for (final length in [
      0,
      21,
      22,
      1000,
      bytes.length ~/ 2,
      bytes.length - 23,
      bytes.length - 1,
    ]) {
      archive.writeAsBytesSync(bytes.sublist(0, length));
      await expectLater(
        StoredZipReader.open(archive),
        throwsFormatException,
        reason: '$length bytes',
      );
    }
  });

  // The file is rewritten 2520 times, which can pass the default 30 seconds
  // when a virus scanner checks every write.
  test(
    'damage anywhere in the directory never gives another error',
    () async {
      for (final limits in [(null, null), (2, 1000)]) {
        await write(limit16: limits.$1, limit32: limits.$2);
        final bytes = archive.readAsBytesSync();
        final directory = bytes.length - 420;
        for (var at = directory; at < bytes.length; at++) {
          for (final value in [0x00, 0x7F, 0xFF]) {
            final damaged = Uint8List.fromList(bytes)..[at] = value;
            archive.writeAsBytesSync(damaged);
            try {
              final reader = await StoredZipReader.open(archive);
              await reader.close();
            } on FormatException {
              // Refused, as it should be.
            }
          }
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test('two directory records cannot share the same bytes', () async {
    // The way to make a small file unpack into a large one without
    // compression. The second record is pointed at the first entry.
    final writer = await StoredZipWriter.create(archive);
    await writer.addBytes('a', 'same'.codeUnits);
    await writer.addBytes('b', 'same'.codeUnits);
    await writer.finish();
    final bytes = archive.readAsBytesSync();
    final second = bytes.length - 22 - 47;
    expect(bytes[second + 46], 'b'.codeUnitAt(0));
    bytes.setRange(second + 42, second + 46, [0, 0, 0, 0]);
    archive.writeAsBytesSync(bytes);
    await expectLater(StoredZipReader.open(archive), throwsFormatException);
  });
}
