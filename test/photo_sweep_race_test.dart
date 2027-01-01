import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:warang/data/db/database.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/data/repository.dart';

/// Runs [duringSweep] once, at the first path the sweep resolves: after it has
/// read the photo rows and before it lists the files on disk (AUDIT-003 F-01).
class _InterleavingStore extends PhotoStore {
  _InterleavingStore(Directory documents)
    : super(documentsDirectory: documents);

  Future<void> Function()? duringSweep;

  @override
  Future<File> resolve(String relativePath) async {
    final hook = duringSweep;
    duringSweep = null;
    if (hook != null) await hook();
    return super.resolve(relativePath);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory documents;
  late _InterleavingStore store;
  late WarangDatabase database;
  late WarangRepository repository;
  late File source;

  setUp(() async {
    documents = await Directory.systemTemp.createTemp('warang-sweep-race-');
    store = _InterleavingStore(documents);
    database = WarangDatabase.memory();
    repository = WarangRepository(database, photoStore: store);
    await repository.initialize();
    source = File(p.join(documents.path, 'source.png'))
      ..writeAsBytesSync(img.encodePng(img.Image(width: 64, height: 48)));
    // The sweep only resolves paths when a photo already exists.
    await repository.captureMoment(photo: source);
  });

  tearDown(() async {
    repository.dispose();
    await database.close();
    if (await documents.exists()) await documents.delete(recursive: true);
  });

  Future<bool> exists(String relativePath) async =>
      (await store.resolve(relativePath)).exists();

  test('a photo captured during the sweep keeps its files', () async {
    late final String relPath;
    late final String thumbRelPath;
    store.duringSweep = () async {
      final moment = await repository.captureMoment(photo: source);
      relPath = moment.relPath!;
      thumbRelPath = moment.thumbRelPath!;
    };

    await store.sweepOrphans(database);

    expect(await exists(relPath), isTrue);
    expect(await exists(thumbRelPath), isTrue);
  });

  test('an avatar written before its profile row is saved survives', () async {
    late final String relPath;
    // The first half of setAvatar: the file exists, the row does not yet.
    store.duringSweep = () async {
      relPath = await store.importAvatar(source);
    };

    await store.sweepOrphans(database);

    expect(await exists(relPath), isTrue);
  });

  test('a file no row names from an earlier run is still removed', () async {
    final orphan = await store.importPhotoAsset(source);

    // A new store stands for the next launch.
    await PhotoStore(documentsDirectory: documents).sweepOrphans(database);

    expect(await exists(orphan.relPath), isFalse);
    expect(await exists(orphan.thumbRelPath), isFalse);
  });
}
