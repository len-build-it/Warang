import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:warang/app/app.dart';
import 'package:warang/app/app_state.dart';
import 'package:warang/app/backup_providers.dart';
import 'package:warang/app/shell/app_shell.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/data/backup/library_backup.dart';
import 'package:warang/data/db/database.dart';
import 'package:warang/data/files/photo_store.dart';
import 'package:warang/data/repository.dart';
import 'package:warang/features/map/map_tile_store.dart';
import 'package:warang/features/settings/settings_screen.dart';

/// Stands in for the system file picker: [cloud] is the place the person
/// saves to and picks from.
class _FakeBackupFiles extends BackupFiles {
  _FakeBackupFiles(this.cloud);
  final File cloud;
  bool cancels = false;
  Object? error;
  String? savedName;

  @override
  Future<bool> save(File archive, String name) async {
    if (error != null) throw error!;
    if (cancels) return false;
    savedName = name;
    await archive.copy(cloud.path);
    return true;
  }

  @override
  Future<bool> open(File destination) async {
    if (error != null) throw error!;
    if (cancels) return false;
    await cloud.copy(destination.path);
    return true;
  }
}

class _Phone {
  _Phone(this.name) {
    documents = Directory.systemTemp.createTempSync('warang_flow_');
    database = WarangDatabase.memory();
    repository = WarangRepository(
      database,
      photoStore: PhotoStore(documentsDirectory: documents),
    );
    backup = LibraryBackup(
      database: database,
      photoStore: repository.photoStore,
      workDirectory: () async => Directory(p.join(documents.path, 'work')),
      now: () => DateTime(2026, 12, 26, 9, 30),
    );
  }

  final String name;
  late final Directory documents;
  late final WarangDatabase database;
  late final WarangRepository repository;
  late final LibraryBackup backup;

  Future<void> start({int moments = 0, bool trip = false}) async {
    await repository.initialize();
    if (name.isNotEmpty) await repository.setName(name);
    if (trip) await repository.addTrip('Boracay', null, null, null);
    for (var index = 0; index < moments; index++) {
      await repository.captureMoment(
        photo: File(p.join(documents.path, 'camera.jpg'))
          ..writeAsBytesSync(img.encodeJpg(img.Image(width: 40, height: 30))),
        caption: '$name $index',
      );
    }
  }

  Future<void> stop() async {
    repository.dispose();
    await database.close();
    documents.deleteSync(recursive: true);
  }
}

void main() {
  late _Phone old;
  late _Phone phone;
  late _FakeBackupFiles files;
  late MapTileStore tileStore;

  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() async {
    old = _Phone('Len');
    await old.start(moments: 2, trip: true);
    files = _FakeBackupFiles(File(p.join(old.documents.path, 'cloud.zip')));
    tileStore = MapTileStore(databasePath: sqflite.inMemoryDatabasePath);
  });

  tearDown(() async {
    await tileStore.close();
    await phone.stop();
    await old.stop();
  });

  Future<void> saveOldBackup() async {
    final created = await old.backup.create();
    await created.file.copy(files.cloud.path);
  }

  Widget app(Widget home) => ProviderScope(
    overrides: [
      repositoryProvider.overrideWithValue(phone.repository),
      libraryBackupProvider.overrideWithValue(phone.backup),
      backupFilesProvider.overrideWithValue(files),
      mapTileStoreProvider.overrideWithValue(tileStore),
    ],
    child: MaterialApp(theme: buildWarangTheme(Brightness.light), home: home),
  );

  /// Lets real file and database work finish. Each file operation needs a
  /// turn of its own, so the turns are many and short.
  Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
    for (var turn = 0; turn < 3000; turn++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('Never appeared: $finder');
  }

  Future<void> openSettings(WidgetTester tester) async {
    await tester.pumpWidget(app(const SettingsScreen()));
    await pumpUntil(tester, find.text('Never'));
  }

  Future<void> tapRow(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pump();
    await tester.tap(find.text(label));
    await tester.pump();
  }

  testWidgets('a backup is saved and its date is shown', (tester) async {
    phone = _Phone('Ana');
    await tester.runAsync(() => phone.start(moments: 1));
    await openSettings(tester);

    await tapRow(tester, 'Back up');
    expect(find.text('Getting your backup ready'), findsOneWidget);
    await pumpUntil(tester, find.text('Backup saved.'));

    expect(files.savedName, 'Warang backup 2026-12-26.zip');
    expect(files.cloud.existsSync(), isTrue);
    await pumpUntil(tester, find.text('26 Dec 2026'));
    expect(find.text('Keep Warang open.'), findsNothing);
    expect(
      Directory(p.join(phone.documents.path, 'work')).existsSync(),
      isFalse,
    );
  });

  testWidgets('closing the picker does not count as a backup', (tester) async {
    phone = _Phone('Ana');
    await tester.runAsync(phone.start);
    files.cancels = true;
    await openSettings(tester);

    await tapRow(tester, 'Back up');
    await pumpUntil(tester, find.text('No backup was saved.'));

    await pumpUntil(tester, find.text('Never'));
  });

  testWidgets('a full phone or cloud is named as the cause', (tester) async {
    phone = _Phone('Ana');
    await tester.runAsync(phone.start);
    files.error = PlatformException(code: 'no_space');
    await openSettings(tester);

    await tapRow(tester, 'Back up');
    await pumpUntil(
      tester,
      find.text('Not enough free space for a backup. Nothing was saved.'),
    );
    await pumpUntil(tester, find.text('Never'));
  });

  testWidgets('a restore says what will be deleted and waits for a yes', (
    tester,
  ) async {
    phone = _Phone('Ana');
    await tester.runAsync(() async {
      await phone.start(moments: 1);
      await saveOldBackup();
    });
    await openSettings(tester);

    await tapRow(tester, 'Restore');
    await pumpUntil(tester, find.text('Replace moments?'));
    expect(
      find.textContaining(
        'The backup from 26 Dec 2026 has 2 moments and 1 trip.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('what is on this phone now: 1 moment.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await pumpUntil(tester, find.byType(SettingsScreen).hitTestable());
    expect(phone.repository.profile.name, 'Ana');
    expect(phone.repository.moments, hasLength(1));

    await tapRow(tester, 'Restore');
    await pumpUntil(tester, find.text('Replace'));
    await tester.tap(find.text('Replace'));
    await pumpUntil(tester, find.text('2 moments restored.'));

    expect(phone.repository.profile.name, 'Len');
    expect(phone.repository.moments, hasLength(2));
    await pumpUntil(tester, find.text('26 Dec 2026'));
  });

  testWidgets('a restore offers to back up this phone first', (tester) async {
    phone = _Phone('Ana');
    await tester.runAsync(() async {
      await phone.start(moments: 1);
      await saveOldBackup();
    });
    await openSettings(tester);

    await tapRow(tester, 'Restore');
    await pumpUntil(tester, find.text('Back up first'));
    // Replacing everything never wears the amber of Save.
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Replace'))
          .style
          ?.backgroundColor
          ?.resolve({}),
      isNot(WarangColors.accent),
    );
    await tester.tap(find.text('Back up first'));
    await pumpUntil(tester, find.text('Backup saved.'));

    expect(phone.repository.profile.name, 'Ana');
    expect(phone.repository.moments, hasLength(1));
  });

  testWidgets('a wrong file is refused in plain words', (tester) async {
    phone = _Phone('Ana');
    await tester.runAsync(() => phone.start(moments: 1));
    files.cloud.writeAsBytesSync(List.filled(4000, 7));
    await openSettings(tester);

    await tapRow(tester, 'Restore');
    await pumpUntil(
      tester,
      find.text(
        'This file is not a complete Warang backup. Nothing was changed.',
      ),
    );
    expect(phone.repository.moments, hasLength(1));
  });

  testWidgets('back does not leave a running job', (tester) async {
    phone = _Phone('Ana');
    await tester.runAsync(phone.start);
    await openSettings(tester);

    await tapRow(tester, 'Back up');
    unawaited(tester.binding.handlePopRoute());
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Keep Warang open.'), findsOneWidget);
    await pumpUntil(tester, find.text('Backup saved.'));
  });

  testWidgets('a new phone restores from the welcome screen', (tester) async {
    phone = _Phone('');
    await tester.runAsync(() async {
      await phone.start();
      await saveOldBackup();
    });
    await tester.pumpWidget(app(const WarangHome()));
    await tester.pump();

    await tapRow(tester, 'Restore a backup');
    await pumpUntil(tester, find.text('Restore backup?'));
    await tester.tap(find.text('Restore'));
    await pumpUntil(tester, find.byType(AppShell));

    await pumpUntil(tester, find.text('2 moments restored.'));
    expect(phone.repository.profile.name, 'Len');
    expect(phone.repository.moments, hasLength(2));
    // The map keeps timers for its tiles; let them end with the tree.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  test('the picker channel sends the file and its name', () async {
    phone = _Phone('Ana');
    TestWidgetsFlutterBinding.ensureInitialized();
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('ph.warang.app/backup_files');
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'save';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    expect(await const BackupFiles().save(File('/a.zip'), 'b.zip'), isTrue);
    expect(await const BackupFiles().open(File('/c.zip')), isFalse);
    expect(calls.map((call) => (call.method, call.arguments.toString())), [
      ('save', '{path: /a.zip, name: b.zip}'),
      ('open', '{path: /c.zip}'),
    ]);
  });
}
