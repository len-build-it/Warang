import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/backup/library_backup.dart';
import 'app.dart';
import 'app_state.dart';

final libraryBackupProvider = Provider<LibraryBackup>((ref) {
  final repository = ref.watch(repositoryProvider);
  return LibraryBackup(
    database: repository.database,
    photoStore: repository.photoStore,
    workDirectory: () async => Directory(
      p.join((await getTemporaryDirectory()).path, 'warang_backup'),
    ),
    now: ref.watch(clockProvider),
  );
});

/// Moves a backup archive out of and into the app through the system file
/// picker. Both answer false when the person closes the picker, and throw a
/// [PlatformException] with the code `no_space`, `not_a_backup`, or `failed`.
class BackupFiles {
  const BackupFiles();

  static const _channel = MethodChannel('ph.warang.app/backup_files');

  Future<bool> save(File archive, String name) async =>
      await _channel.invokeMethod<bool>('save', {
        'path': archive.path,
        'name': name,
      }) ??
      false;

  Future<bool> open(File destination) async =>
      await _channel.invokeMethod<bool>('open', {'path': destination.path}) ??
      false;
}

final backupFilesProvider = Provider<BackupFiles>((ref) => const BackupFiles());
