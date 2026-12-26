import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:warang/data/backup/backup_manifest.dart';
import 'package:warang/data/backup/library_backup.dart';
import 'package:warang/data/backup/stored_zip.dart';
import 'package:warang/data/db/database.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/data/repository.dart';

/// One installation of the app: its own folder and its own database file.
class _Phone {
  _Phone._(this.documents, this.database, this.repository, this.backup);

  static Future<_Phone> create() async {
    final documents = Directory.systemTemp.createTempSync('warang_backup_');
    Directory(p.join(documents.path, 'warang')).createSync();
    final database = WarangDatabase.open(
      File(p.join(documents.path, 'warang', 'warang.sqlite')),
    );
    final store = PhotoStore(documentsDirectory: documents);
    final repository = WarangRepository(database, photoStore: store);
    await repository.initialize();
    final phone = _Phone._(
      documents,
      database,
      repository,
      LibraryBackup(
        database: database,
        photoStore: store,
        workDirectory: () async => Directory(p.join(documents.path, 'work')),
        now: () => DateTime(2026, 12, 26, 9, 30),
      ),
    );
    addTearDown(() async {
      repository.dispose();
      await database.close();
      documents.deleteSync(recursive: true);
    });
    return phone;
  }

  final Directory documents;
  final WarangDatabase database;
  final WarangRepository repository;
  final LibraryBackup backup;

  Future<String> snap(String caption, int shade, {DateTime? at}) async {
    final moment = await repository.captureMoment(
      photo: File(p.join(documents.path, 'camera.jpg'))
        ..writeAsBytesSync(_jpeg(shade)),
      caption: caption,
      latitude: 11.9686,
      longitude: 121.918,
      cropOffset: 0.25,
      capturedAt: at ?? DateTime(2026, 9, 7, 16),
    );
    return moment.id;
  }

  /// Every row and every file, to compare a library before and after.
  Future<Map<String, Object?>> contents() async => {
    for (final table in database.allTables)
      table.actualTableName: [
        for (final row
            in await database
                .customSelect(
                  'SELECT * FROM ${table.actualTableName} ORDER BY 1',
                )
                .get())
          row.data,
      ],
    'files': files(),
  };

  Map<String, String> files() {
    final root = Directory(p.join(documents.path, 'warang'));
    return {
      for (final file in root.listSync(recursive: true).whereType<File>())
        if (p.extension(file.path) == '.jpg')
          p.posix.joinAll(p.split(p.relative(file.path, from: documents.path))):
              base64Encode(file.readAsBytesSync()),
    };
  }

  /// What the system file picker does: copies a file into the app.
  Future<OpenedBackup> pick(File archive) async =>
      backup.open(await archive.copy((await backup.newArchiveFile()).path));

  Future<void> restoreFrom(File archive) async {
    final opened = await pick(archive);
    try {
      await backup.restore(opened);
    } finally {
      await opened.close();
    }
    await repository.initialize();
  }
}

Uint8List _jpeg(int shade) {
  final image = img.Image(width: 40, height: 30);
  img.fill(image, color: img.ColorRgb8(shade, 120, 255 - shade));
  return img.encodeJpg(image);
}

/// Writes [source] again with some entries changed, added, or left out.
Future<File> _repack(File source, Map<String, List<int>?> changes) async {
  final reader = await StoredZipReader.open(source);
  final target = File('${source.path}.changed');
  final writer = await StoredZipWriter.create(target);
  for (final entry in reader.entries.values) {
    if (changes.containsKey(entry.name)) continue;
    await writer.addBytes(entry.name, await reader.readBytes(entry));
  }
  for (final MapEntry(key: name, value: bytes) in changes.entries) {
    if (bytes != null) await writer.addBytes(name, bytes);
  }
  await writer.finish();
  await reader.close();
  return target;
}

/// Runs SQL on the library inside [source], as an older or hostile app might
/// have left it.
Future<File> _editLibrary(File source, List<String> statements) async {
  final reader = await StoredZipReader.open(source);
  final file = File('${source.path}.sqlite');
  await reader.extract(reader.entries[LibraryBackup.libraryEntry]!, file);
  await reader.close();
  final database = WarangDatabase.open(file);
  await database.customStatement('PRAGMA foreign_keys = OFF');
  for (final statement in statements) {
    await database.customStatement(statement);
  }
  await database.close();
  return _repack(source, {LibraryBackup.libraryEntry: file.readAsBytesSync()});
}

void main() {
  late _Phone old;

  // Each phone here is a database file of its own.
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    old = await _Phone.create();
    await old.repository.setName('Len');
    await old.repository.setAvatar(
      File(p.join(old.documents.path, 'me.jpg'))..writeAsBytesSync(_jpeg(9)),
    );
    await old.repository.addTrip(
      'Boracay',
      'Malay, Aklan',
      DateTime(2026, 9, 6),
      DateTime(2026, 9, 14),
    );
    final beach = await old.snap('Sunset', 200);
    await old.repository.attachUserPlace(beach, 'White Beach');
    await old.snap('Everyday lunch', 80, at: DateTime(2026, 10, 1));
  });

  Future<File> archiveOf(_Phone phone) async {
    final created = await phone.backup.create();
    expect(created.missingPhotos, 0);
    return created.file.copy(p.join(phone.documents.path, 'saved.zip'));
  }

  test('a new phone gets the same library', () async {
    final before = await old.contents();
    final archive = await archiveOf(old);
    final phone = await _Phone.create();

    await phone.restoreFrom(archive);

    final after = await phone.contents();
    for (final table in ['profiles', 'trips', 'places', 'moments', 'photos']) {
      expect(after[table], before[table], reason: table);
    }
    expect(after['files'], before['files']);
    expect(phone.repository.profile.name, 'Len');
    expect(await phone.repository.searchAsync('white beach'), hasLength(1));
    expect(await phone.repository.searchAsync('boracay'), hasLength(1));
    expect(phone.repository.lastBackupAt, DateTime(2026, 12, 26, 9, 30));
    // The restored library works on: a new capture joins the restored trip.
    await phone.snap('After the restore', 30);
    expect(phone.repository.moments, hasLength(3));
  });

  test('a restore replaces the library and its files', () async {
    final archive = await archiveOf(old);
    final before = await old.contents();
    final phone = await _Phone.create();
    await phone.repository.setName('Someone');
    await phone.snap('Gone after the restore', 10);

    await phone.restoreFrom(archive);

    expect((await phone.contents())['files'], before['files']);
    expect(
      phone.repository.moments.map((moment) => moment.caption),
      unorderedEquals(['Sunset', 'Everyday lunch']),
    );
    expect(await phone.repository.searchAsync('gone'), isEmpty);
  });

  test('a phone can go back to its own backup', () async {
    final photos = old.files().values.toSet();
    final archive = await archiveOf(old);
    await old.repository.softDeleteMoment(old.repository.moments.first.id);
    await old.snap('Later', 10);

    await old.restoreFrom(archive);

    expect(old.files().values.toSet(), photos);
    expect(old.files(), hasLength(5));
    for (final moment in old.repository.moments) {
      expect(old.files().keys, contains(moment.relPath));
      expect(old.files().keys, contains(moment.thumbRelPath));
    }
    // The next launch must not take any of it away.
    final sweep = await old.repository.photoStore.sweepOrphans(old.database);
    expect((sweep.deletedFiles, sweep.softDeletedRows), (0, 0));
  });

  test('the manifest counts what the backup holds', () async {
    final created = await old.backup.create();
    expect(created.manifest.moments, 2);
    expect(created.manifest.photos, 2);
    expect(created.manifest.trips, 1);
    expect(created.manifest.createdAt, DateTime(2026, 12, 26, 9, 30));
  });

  test('deleted moments leave no trace in the file', () async {
    final id = await old.snap('Secretplan', 10);
    await old.repository.attachUserPlace(id, 'Hiddencove');
    final hidden = old.repository.places.firstWhere(
      (place) => place.name == 'Hiddencove',
    );
    await old.repository.softDeleteMoment(id);
    await old.database.placesDao.updatePlace(
      hidden.id,
      PlacesCompanion(deletedAt: Value(DateTime(2026, 12))),
    );

    final created = await old.backup.create();

    expect(created.manifest.moments, 2);
    final text = latin1.decode(created.file.readAsBytesSync()).toLowerCase();
    expect(text, contains('sunset'));
    expect(text, isNot(contains('secretplan')));
    expect(text, isNot(contains('hiddencove')));
    // The library on the phone keeps its own rows.
    expect((await old.contents())['moments'], hasLength(3));
  });

  test('a photo missing from the phone does not stop the backup', () async {
    final lost = old.repository.moments.first;
    await (await old.repository.photoStore.resolve(lost.relPath!)).delete();

    final created = await old.backup.create();

    expect(created.missingPhotos, 1);
    expect(created.manifest.photos, 1);
    expect(created.manifest.moments, 2);
    final phone = await _Phone.create();
    await phone.restoreFrom(created.file);
    expect(phone.repository.moments, hasLength(2));
  });

  test('only a saved backup counts as the last backup', () async {
    final created = await old.backup.create();
    expect(old.repository.lastBackupAt, isNull);
    await old.repository.markBackedUp(created.manifest.createdAt);
    expect(old.repository.lastBackupAt, DateTime(2026, 12, 26, 9, 30));
  });

  test('a backup from an older Warang is brought up to date', () async {
    final archive = await _editLibrary(await archiveOf(old), [
      'ALTER TABLE photos DROP COLUMN crop_offset',
      'PRAGMA user_version = 3',
    ]);
    final phone = await _Phone.create();

    await phone.restoreFrom(archive);

    expect(phone.repository.moments, hasLength(2));
    expect(phone.repository.moments.first.cropOffset, 0);
  });

  group('a refused archive changes nothing:', () {
    late _Phone phone;
    late Map<String, Object?> before;

    setUp(() async {
      phone = await _Phone.create();
      await phone.repository.setName('Someone');
      await phone.snap('Must survive', 10);
      before = await phone.contents();
    });

    Future<void> expectRefused(File archive, Matcher error) async {
      await expectLater(phone.restoreFrom(archive), throwsA(error));
      expect(await phone.contents(), before);
      expect(
        Directory(p.join(phone.documents.path, 'warang', 'restore')),
        isNot(_exists),
      );
    }

    test('not a ZIP file', () async {
      final file = File(p.join(phone.documents.path, 'song.mp3'))
        ..writeAsBytesSync(List.filled(5000, 7));
      await expectRefused(file, isFormatException);
    });

    test('another ZIP file', () async {
      final file = File(p.join(phone.documents.path, 'other.zip'));
      final writer = await StoredZipWriter.create(file);
      await writer.addBytes('readme.txt', 'hi'.codeUnits);
      await writer.finish();
      await expectRefused(file, isFormatException);
    });

    test('cut short', () async {
      final archive = await archiveOf(old);
      final bytes = archive.readAsBytesSync();
      archive.writeAsBytesSync(bytes.sublist(0, bytes.length - 500));
      await expectRefused(archive, isFormatException);
    });

    test('one damaged photo', () async {
      final archive = await archiveOf(old);
      final bytes = archive.readAsBytesSync();
      // The last bytes before the directory belong to the last photo.
      final directory = ByteData.sublistView(
        bytes,
      ).getUint32(bytes.length - 6, Endian.little);
      bytes[directory - 10] ^= 1;
      archive.writeAsBytesSync(bytes);
      await expectRefused(archive, isFormatException);
    });

    test('one missing photo', () async {
      final archive = await _repack(await archiveOf(old), {
        old.repository.moments.first.relPath!: null,
      });
      await expectRefused(archive, isFormatException);
    });

    test('a later archive format', () async {
      final archive = await _repack(await archiveOf(old), {
        BackupManifest.entryName: utf8.encode(
          '{"format":"warang-backup","formatVersion":2}',
        ),
      });
      await expectRefused(archive, isA<NewerBackupException>());
    });

    test('a later database', () async {
      final archive = await _editLibrary(await archiveOf(old), [
        'PRAGMA user_version = ${WarangDatabase.currentSchemaVersion + 1}',
      ]);
      await expectRefused(archive, isA<NewerBackupException>());
    });

    test('a library that is not a database', () async {
      final archive = await _repack(await archiveOf(old), {
        LibraryBackup.libraryEntry: List.filled(4096, 1),
      });
      await expectRefused(archive, isFormatException);
    });

    test('a database with a missing table', () async {
      final archive = await _editLibrary(await archiveOf(old), [
        'DROP TABLE places',
      ]);
      await expectRefused(archive, isFormatException);
    });

    test('a moment without its trip', () async {
      final archive = await _editLibrary(await archiveOf(old), [
        'DELETE FROM trips WHERE is_everyday = 0',
      ]);
      await expectRefused(archive, isFormatException);
    });

    for (final path in [
      '../../outside.jpg',
      '/data/outside.jpg',
      'warang/warang.sqlite',
      'warang/photos/../warang.sqlite',
      r'warang\photos\a.jpg',
    ]) {
      test('a photo path of $path', () async {
        final edited = await _editLibrary(await archiveOf(old), [
          "UPDATE photos SET rel_path = '$path'",
        ]);
        final archive = await _repack(edited, {path: _jpeg(1)});
        await expectRefused(archive, isFormatException);
      });
    }
  });

  test('a failed file write puts everything back', () async {
    final archive = await archiveOf(old);
    final phone = await _Phone.create();
    // A file where the restore needs a folder: the avatar cannot be written.
    File(p.join(phone.documents.path, 'warang', 'profile')).createSync();
    final before = await phone.contents();

    await expectLater(
      phone.restoreFrom(archive),
      throwsA(isA<FileSystemException>()),
    );

    expect(await phone.contents(), before);
  });

  test('a failed database write puts everything back', () async {
    final archive = await archiveOf(old);
    final phone = await _Phone.create();
    await phone.snap('Must survive', 10);
    await phone.database.customStatement('''
      CREATE TRIGGER disk_full BEFORE INSERT ON photos BEGIN
        SELECT RAISE(ABORT, 'disk full');
      END
    ''');
    final before = await phone.contents();

    await expectLater(phone.restoreFrom(archive), throwsA(anything));

    expect(await phone.contents(), before);
    expect(await phone.repository.searchAsync('survive'), hasLength(1));
  });

  test('the launch sweep and a restore take turns', () async {
    final archive = await archiveOf(old);
    final phone = await _Phone.create();
    final opened = await phone.pick(archive);
    final store = phone.repository.photoStore;

    await Future.wait([
      store.sweepOrphans(phone.database),
      phone.backup.restore(opened),
      store.sweepOrphans(phone.database),
    ]);
    await opened.close();

    expect(phone.files(), old.files());
  });

  test('the sweep clears a restore that was cut off', () async {
    final stray = File(p.join(old.documents.path, 'warang', 'restore', '0'))
      ..createSync(recursive: true);
    await old.repository.photoStore.sweepOrphans(old.database);
    expect(stray.existsSync(), isFalse);
    expect(old.files(), hasLength(5));
  });
}

final _exists = predicate<FileSystemEntity>(
  (entity) => entity.existsSync(),
  'exists',
);
