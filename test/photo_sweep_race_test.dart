import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:warang/data/db/database.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/data/repository.dart';

/// Holds a save between writing its files and saving its row (AUDIT-003 F-01).
class _PausingStore extends PhotoStore {
  _PausingStore(Directory documents) : super(documentsDirectory: documents);

  final written = Completer<String>();
  final resume = Completer<void>();

  Future<void> _pause(String relPath) async {
    written.complete(relPath);
    await resume.future;
  }

  @override
  Future<StoredPhoto> importPhotoAsset(
    File source, {
    DateTime? now,
    double cropOffset = 0.0,
  }) async {
    final stored = await super.importPhotoAsset(
      source,
      now: now,
      cropOffset: cropOffset,
    );
    await _pause(stored.relPath);
    return stored;
  }

  @override
  Future<String> importAvatar(File source, {DateTime? now}) async {
    final relPath = await super.importAvatar(source, now: now);
    await _pause(relPath);
    return relPath;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory documents;
  late _PausingStore store;
  late WarangDatabase database;
  late WarangRepository repository;
  late File source;

  setUp(() async {
    documents = await Directory.systemTemp.createTemp('warang-sweep-race-');
    store = _PausingStore(documents);
    database = WarangDatabase.memory();
    repository = WarangRepository(database, photoStore: store);
    await repository.initialize();
    source = File(p.join(documents.path, 'source.png'))
      ..writeAsBytesSync(img.encodePng(img.Image(width: 64, height: 48)));
  });

  tearDown(() async {
    repository.dispose();
    await database.close();
    if (await documents.exists()) await documents.delete(recursive: true);
  });

  /// Starts a sweep while [save] is paused, then lets both finish.
  Future<String> sweepDuring(Future<Object?> Function() save) async {
    final saving = save();
    final relPath = await store.written.future;
    final sweep = store.sweepOrphans(database);
    // A sweep that does not wait for the save finishes well inside this.
    await Future.any([sweep, Future<void>.delayed(const Duration(seconds: 2))]);
    store.resume.complete();
    await saving;
    await sweep;
    return relPath;
  }

  Future<bool> exists(String relPath) async =>
      (await store.resolve(relPath)).exists();

  test('a photo being captured during a sweep keeps its file', () async {
    final relPath = await sweepDuring(
      () => repository.captureMoment(photo: source),
    );

    expect(await exists(relPath), isTrue);
  });

  test('an avatar being changed during a sweep keeps its file', () async {
    final relPath = await sweepDuring(() => repository.setAvatar(source));

    expect(await exists(relPath), isTrue);
  });

  test('a file no row names is removed, even one written this run', () async {
    store.resume.complete();
    final orphan = await store.importPhotoAsset(source);

    await store.sweepOrphans(database);

    expect(await exists(orphan.relPath), isFalse);
    expect(await exists(orphan.thumbRelPath), isFalse);
  });
}
