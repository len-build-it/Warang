import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../../core/ids.dart';
import '../db/database.dart';
import '../files/photo_store.dart';
import 'backup_manifest.dart';
import 'stored_zip.dart';

/// Receives the finished part of a long job, from 0 to 1.
typedef BackupProgress = void Function(double fraction);

class CreatedBackup {
  const CreatedBackup({
    required this.file,
    required this.manifest,
    required this.missingPhotos,
  });

  final File file;
  final BackupManifest manifest;

  /// Photos whose files are gone from this phone, so no backup can hold them.
  final int missingPhotos;
}

/// Writes the whole library into one file, and puts it back.
///
/// The archive holds [BackupManifest], a copy of the library database, and
/// every photo under the relative path the database uses. The database copy
/// is opened with the app's own migrations, so a backup from an older Warang
/// is brought up to date the same way an older installation is.
class LibraryBackup {
  LibraryBackup({
    required this.database,
    required this.photoStore,
    required this.workDirectory,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final WarangDatabase database;
  final PhotoStore photoStore;

  /// A folder for temporary files that belongs to this class alone. Its
  /// contents are deleted at the start and the end of every job.
  final Future<Directory> Function() workDirectory;
  final DateTime Function() _now;

  static const libraryEntry = 'library.sqlite';

  /// Deletes the temporary files, among them the last created archive.
  Future<void> cleanUp() async {
    final work = await workDirectory();
    if (await work.exists()) await work.delete(recursive: true);
  }

  Future<Directory> _emptyWork() async {
    await cleanUp();
    return (await workDirectory()).create(recursive: true);
  }

  /// Builds an archive of the library in the work folder and reads it back.
  Future<CreatedBackup> create({BackupProgress? onProgress}) async {
    final work = await _emptyWork();
    try {
      return await _create(work, onProgress ?? (_) {});
    } on Object {
      await cleanUp();
      rethrow;
    }
  }

  Future<CreatedBackup> _create(Directory work, BackupProgress progress) async {
    final createdAt = _now();
    final snapshot = File(p.join(work.path, libraryEntry));
    await database.customStatement('VACUUM INTO ?', [snapshot.path]);

    final files = <String, File>{};
    var missingPhotos = 0;
    final BackupManifest manifest;
    final copy = _openCopy(snapshot);
    try {
      await _dropDeletedRows(copy);
      for (final photo in await copy.select(copy.photos).get()) {
        final full = await photoStore.resolve(photo.relPath);
        final thumb = await photoStore.resolve(photo.thumbRelPath);
        if (await full.exists() && await thumb.exists()) {
          files[photo.relPath] = full;
          files[photo.thumbRelPath] = thumb;
        } else {
          missingPhotos++;
          await (copy.delete(
            copy.photos,
          )..where((row) => row.id.equals(photo.id))).go();
        }
      }
      for (final profile in await copy.select(copy.profiles).get()) {
        final avatar = profile.avatarRelPath;
        if (avatar == null) continue;
        final file = await photoStore.resolve(avatar);
        if (await file.exists()) {
          files[avatar] = file;
        } else {
          await copy.profilesDao.updateProfile(
            profile.id,
            const ProfilesCompanion(avatarRelPath: Value(null)),
          );
        }
      }
      manifest = BackupManifest(
        createdAt: createdAt,
        schemaVersion: copy.schemaVersion,
        moments: await _count(copy, 'moments'),
        photos: await _count(copy, 'photos'),
        trips: await _count(copy, 'trips WHERE is_everyday = 0'),
      );
      // Rewrites the file, so deleted text does not stay in unused pages.
      await copy.customStatement('VACUUM');
    } finally {
      await copy.close();
    }

    final archive = File(p.join(work.path, 'backup.zip'));
    final writer = await StoredZipWriter.create(archive);
    try {
      await writer.addBytes(BackupManifest.entryName, manifest.encode());
      await writer.addFile(libraryEntry, snapshot);
      var written = 0;
      for (final MapEntry(key: name, value: file) in files.entries) {
        await writer.addFile(name, file);
        progress(++written / files.length / 2);
      }
      await writer.finish();
    } on Object {
      await writer.abort();
      rethrow;
    }
    await snapshot.delete();

    // A backup that cannot be restored is worse than none, because the person
    // would trust it. This is the same check a restore makes.
    final opened = await open(archive);
    try {
      final entries = opened._reader.entries.values;
      var checked = 0;
      for (final entry in entries) {
        await opened._reader.verify(entry);
        progress(0.5 + ++checked / entries.length / 2);
      }
    } finally {
      await opened.close();
    }
    return CreatedBackup(
      file: archive,
      manifest: manifest,
      missingPhotos: missingPhotos,
    );
  }

  static WarangDatabase _openCopy(File snapshot) {
    // Drift warns about a second database because two on the same file can
    // damage it. A copy is always its own file.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    return WarangDatabase.open(snapshot);
  }

  /// Things a person deleted must not travel in the file they share.
  static Future<void> _dropDeletedRows(WarangDatabase copy) async {
    await copy.transaction(() async {
      for (final statement in const [
        'DELETE FROM photos WHERE deleted_at IS NOT NULL OR moment_id IN '
            '(SELECT id FROM moments WHERE deleted_at IS NOT NULL)',
        'DELETE FROM moments WHERE deleted_at IS NOT NULL',
        'UPDATE moments SET place_id = NULL WHERE place_id IN '
            '(SELECT id FROM places WHERE deleted_at IS NOT NULL)',
        'DELETE FROM places WHERE deleted_at IS NOT NULL',
        'DELETE FROM trips WHERE deleted_at IS NOT NULL AND id NOT IN '
            '(SELECT trip_id FROM moments)',
        'UPDATE trips SET cover_moment_id = NULL WHERE cover_moment_id '
            'NOT IN (SELECT id FROM moments)',
        'DELETE FROM profiles WHERE deleted_at IS NOT NULL',
        'DELETE FROM app_meta WHERE deleted_at IS NOT NULL',
        // The search index keeps deleted words until its parts are merged.
        "INSERT INTO warang_search(warang_search) VALUES ('optimize')",
      ]) {
        await copy.customStatement(statement);
      }
    });
  }

  static Future<int> _count(WarangDatabase copy, String from) async {
    final row = await copy
        .customSelect('SELECT count(*) AS total FROM $from')
        .getSingle();
    return row.read<int>('total');
  }

  /// A new, empty path in the work folder for an archive to restore.
  Future<File> newArchiveFile() async =>
      File(p.join((await _emptyWork()).path, 'backup.zip'));

  /// Checks the archive the caller wrote to [newArchiveFile] and reads its
  /// library, without any change to the library on this phone.
  ///
  /// Throws a [FormatException] when the file is not a complete Warang
  /// backup, and [NewerBackupException] when a later Warang made it.
  Future<OpenedBackup> open(File archive) async {
    final reader = await StoredZipReader.open(archive);
    try {
      final manifestEntry = reader.entries[BackupManifest.entryName];
      final libraryFile = reader.entries[libraryEntry];
      if (manifestEntry == null || libraryFile == null) {
        throw const FormatException('Not a Warang backup');
      }
      final manifest = BackupManifest.decode(
        await reader.readBytes(manifestEntry, maxBytes: 64 * 1024),
      );
      final snapshot = File(p.join(archive.parent.path, libraryEntry));
      await reader.extract(libraryFile, snapshot);
      await _checkSchema(snapshot);
      final library = await _readLibrary(snapshot);
      for (final path in library.files) {
        if (!_isLibraryPath(path) || !reader.entries.containsKey(path)) {
          throw FormatException('Backup has no file for $path');
        }
      }
      return OpenedBackup._(manifest, reader, library);
    } on Object {
      await reader.close();
      rethrow;
    }
  }

  /// Reads the schema from the SQLite header, because opening a database
  /// from a later app would already try to change it.
  static Future<void> _checkSchema(File snapshot) async {
    final file = await snapshot.open();
    final Uint8List header;
    try {
      header = await file.read(100);
    } finally {
      await file.close();
    }
    if (header.length < 100 ||
        String.fromCharCodes(header, 0, 15) != 'SQLite format 3') {
      throw const FormatException('Backup library is not a database');
    }
    final version = ByteData.sublistView(header).getUint32(60);
    if (version < 1) throw const FormatException('Backup library is empty');
    if (version > WarangDatabase.currentSchemaVersion) {
      throw const NewerBackupException();
    }
  }

  static Future<_Library> _readLibrary(File snapshot) async {
    final copy = _openCopy(snapshot);
    try {
      final integrity = await copy
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      final strays = await copy.customSelect('PRAGMA foreign_key_check').get();
      if (integrity.data.values.first != 'ok' || strays.isNotEmpty) {
        throw const FormatException('Backup library is damaged');
      }
      final library = _Library(
        profiles: await copy.select(copy.profiles).get(),
        trips: await copy.select(copy.trips).get(),
        places: await copy.select(copy.places).get(),
        moments: await copy.select(copy.moments).get(),
        photos: await copy.select(copy.photos).get(),
        appMeta: await copy.select(copy.appMeta).get(),
      );
      if (!library.profiles.any((row) => row.deletedAt == null) ||
          !library.trips.any(
            (row) => row.isEveryday && row.deletedAt == null,
          )) {
        throw const FormatException('Backup library is not complete');
      }
      return library;
    } on FormatException {
      rethrow;
    } on Object catch (error) {
      // SQLite, a migration, or a value of the wrong type.
      throw FormatException('Backup library cannot be read: $error');
    } finally {
      await copy.close();
    }
  }

  /// Restored files may only land where the app itself puts photos, never
  /// over the database or outside the app's folder.
  static bool _isLibraryPath(String path) {
    if (!path.startsWith('warang/photos/') &&
        !path.startsWith('warang/profile/')) {
      return false;
    }
    try {
      return PhotoStore.validateRelativePath(path) == path;
    } on ArgumentError {
      return false;
    }
  }

  /// Replaces the library on this phone with [backup].
  ///
  /// Every photo is unpacked and checked before anything changes. The rows
  /// are then swapped in one transaction. When any step fails, the files made
  /// here are removed and the library is as it was.
  Future<void> restore(
    OpenedBackup backup, {
    BackupProgress? onProgress,
  }) async {
    await photoStore.exclusive(() => _restore(backup, onProgress ?? (_) {}));
    try {
      // Removes the photos of the library that was replaced.
      await photoStore.sweepOrphans(database);
    } on Exception {
      // The restore is complete; the next launch sweeps again.
    }
  }

  Future<void> _restore(OpenedBackup backup, BackupProgress progress) async {
    final library = backup._library;
    final staging = Directory(
      (await photoStore.resolve(PhotoStore.restoreFolder)).path,
    );
    final moved = <File>[];
    try {
      if (await staging.exists()) await staging.delete(recursive: true);
      await staging.create(recursive: true);

      final paths = library.files.toList();
      for (final (index, path) in paths.indexed) {
        await backup._reader.extract(
          backup._reader.entries[path]!,
          File(p.join(staging.path, '$index')),
        );
        progress((index + 1) / paths.length);
      }

      final newPaths = <String, String>{};
      for (final (index, path) in paths.indexed) {
        // A file of the current library is never overwritten, because it is
        // still needed if a later step fails.
        var target = path;
        var file = await photoStore.resolve(target);
        if (await FileSystemEntity.type(file.path) !=
            FileSystemEntityType.notFound) {
          target = p.posix.join(
            p.posix.dirname(path),
            '${newId()}${p.posix.extension(path)}',
          );
          file = await photoStore.resolve(target);
        }
        await file.parent.create(recursive: true);
        moved.add(await File(p.join(staging.path, '$index')).rename(file.path));
        newPaths[path] = target;
      }

      await _replaceRows(library, newPaths, backup.manifest.createdAt);
    } on Object {
      for (final file in moved) {
        await _deleteBestEffort(file);
      }
      rethrow;
    } finally {
      await _deleteBestEffort(staging);
    }
  }

  Future<void> _replaceRows(
    _Library library,
    Map<String, String> newPaths,
    DateTime createdAt,
  ) => database.transaction(() async {
    // Emptied first: each deleted row would otherwise search the whole index.
    await database.customStatement('DELETE FROM warang_search');
    // These rows are removed, not marked as deleted. A restore starts a new
    // library, and the backup can hold rows with the same IDs.
    for (final table in <TableInfo<Table, Object?>>[
      database.photos,
      database.moments,
      database.places,
      database.trips,
      database.profiles,
      database.appMeta,
    ]) {
      await database.delete(table).go();
    }
    await database.batch((batch) {
      batch
        ..insertAll(database.profiles, [
          for (final row in library.profiles)
            row.copyWith(avatarRelPath: Value(newPaths[row.avatarRelPath])),
        ])
        ..insertAll(database.trips, library.trips)
        ..insertAll(database.places, library.places)
        ..insertAll(database.moments, library.moments)
        ..insertAll(database.photos, [
          for (final row in library.photos)
            row.copyWith(
              relPath: newPaths[row.relPath],
              thumbRelPath: newPaths[row.thumbRelPath],
            ),
        ])
        ..insertAll(database.appMeta, library.appMeta);
    });
    // The phone now holds what that backup holds.
    await database.appMetaDao.writeLastBackup(createdAt, _now());
  });

  static Future<void> _deleteBestEffort(FileSystemEntity entity) async {
    try {
      if (await entity.exists()) await entity.delete(recursive: true);
    } on FileSystemException {
      // The orphan sweep removes it at the next launch.
    }
  }
}

/// A checked backup, ready to restore. Call [close] when done with it.
class OpenedBackup {
  OpenedBackup._(this.manifest, this._reader, this._library);

  final BackupManifest manifest;
  final StoredZipReader _reader;
  final _Library _library;

  int get moments => _library.moments.length;
  int get trips => _library.trips.where((trip) => !trip.isEveryday).length;

  Future<void> close() => _reader.close();
}

class _Library {
  const _Library({
    required this.profiles,
    required this.trips,
    required this.places,
    required this.moments,
    required this.photos,
    required this.appMeta,
  });

  final List<ProfileRow> profiles;
  final List<TripRow> trips;
  final List<PlaceRow> places;
  final List<MomentRow> moments;
  final List<PhotoRow> photos;
  final List<AppMetaRow> appMeta;

  Set<String> get files => {
    for (final photo in photos) ...[photo.relPath, photo.thumbRelPath],
    for (final profile in profiles) ?profile.avatarRelPath,
  };
}
