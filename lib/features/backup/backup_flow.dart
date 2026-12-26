import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../app/backup_providers.dart';
import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';
import '../../core/formatting.dart';
import '../../data/backup/backup_manifest.dart';
import '../../data/backup/library_backup.dart';

/// Builds a backup and lets the person choose where to save it.
Future<void> backUpLibrary(BuildContext context, WidgetRef ref) async {
  final repository = ref.read(repositoryProvider);
  final backup = ref.read(libraryBackupProvider);
  final files = ref.read(backupFilesProvider);
  final job = _Job.start(context, 'Getting your backup ready');
  String message;
  try {
    final created = await backup.create(onProgress: job.progress);
    job.step('Saving your backup');
    final day = DateFormat('yyyy-MM-dd').format(created.manifest.createdAt);
    if (await files.save(created.file, 'Warang backup $day.zip')) {
      await repository.markBackedUp(created.manifest.createdAt);
      message = switch (created.missingPhotos) {
        0 => 'Backup saved.',
        1 => 'Backup saved without 1 photo. Its file is not on this phone.',
        final count =>
          'Backup saved without $count photos. '
              'Their files are not on this phone.',
      };
    } else {
      message = 'No backup was saved.';
    }
  } on Object catch (error) {
    message = _hasNoSpace(error)
        ? 'Not enough free space for a backup. Nothing was saved.'
        : 'The backup could not be saved. Try again.';
  } finally {
    await _cleanUp(backup);
    job.end();
  }
  job.say(message);
}

/// Lets the person pick a backup, shows what it holds, and puts it on this
/// phone once they agree. [firstRun] is true on the welcome screen.
Future<void> restoreLibrary(
  BuildContext context,
  WidgetRef ref, {
  bool firstRun = false,
}) async {
  final repository = ref.read(repositoryProvider);
  final backup = ref.read(libraryBackupProvider);
  final files = ref.read(backupFilesProvider);
  // Read now: a restore on the welcome screen removes that screen.
  final selected = ref.read(selectedMomentProvider.notifier);
  final placing = ref.read(placingMomentProvider.notifier);
  final filter = ref.read(mapCategoryFilterProvider.notifier);

  final job = _Job.start(context, 'Opening the backup');
  OpenedBackup? opened;
  String? message;
  var restored = false;
  var backUpFirst = false;
  try {
    final archive = await backup.newArchiveFile();
    if (await files.open(archive)) {
      opened = await backup.open(archive);
      final choice = await job.ask(
        _RestoreDialog(
          backup: opened,
          moments: repository.moments.length,
          trips: repository.trips.where((trip) => !trip.isEveryday).length,
        ),
      );
      backUpFirst = choice == _RestoreChoice.backUpFirst;
      if (choice == _RestoreChoice.restore) {
        job.step('Restoring your moments');
        await backup.restore(opened, onProgress: job.progress);
        restored = true;
        selected.clear();
        placing.stop();
        filter.clear();
        await repository.initialize();
        message = '${countLabel(opened.moments, 'moment')} restored.';
      }
    }
  } on Object catch (error) {
    message = switch (error) {
      _ when restored =>
        'Your backup is restored. Close Warang and open it again.',
      NewerBackupException() =>
        'This backup is from a newer Warang. Update the app, then try again.',
      FormatException() || PlatformException(code: 'not_a_backup') =>
        'This file is not a complete Warang backup. Nothing was changed.',
      _ when _hasNoSpace(error) =>
        'Not enough free space to restore. Nothing was changed.',
      _ => 'The backup could not be restored. Nothing was changed.',
    };
  } finally {
    await opened?.close();
    await _cleanUp(backup);
    job.end();
  }
  if (message != null) {
    job.say(message, aboveNavigation: firstRun && restored);
  }
  if (backUpFirst && context.mounted) await backUpLibrary(context, ref);
}

Future<void> _cleanUp(LibraryBackup backup) async {
  try {
    await backup.cleanUp();
  } on FileSystemException {
    // Android empties this folder itself, and the next job starts with it.
  }
}

bool _hasNoSpace(Object error) => switch (error) {
  PlatformException(code: 'no_space') => true,
  // ENOSPC on Android and Linux.
  FileSystemException(osError: OSError(errorCode: 28)) => true,
  _ => false,
};

/// What the person chose when a restore asked first.
enum _RestoreChoice { restore, backUpFirst }

/// The dialog that covers the app while a backup or restore runs, so nothing
/// else can change the library.
class _Job {
  _Job._(this._navigator, this._route, this._state);

  factory _Job.start(BuildContext context, String label) {
    final state = ValueNotifier<(String, double?)>((label, null));
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _JobDialog(state: state),
    );
    navigator.push(route);
    return _Job._(navigator, route, state);
  }

  final NavigatorState _navigator;
  final Route<void> _route;
  final ValueNotifier<(String, double?)> _state;

  void step(String label) => _state.value = (label, null);

  void progress(double fraction) =>
      _state.value = (_state.value.$1, fraction.clamp(0, 1));

  Future<_RestoreChoice?> ask(Widget dialog) async => _navigator.mounted
      ? showDialog<_RestoreChoice>(
          context: _navigator.context,
          builder: (_) => dialog,
        )
      : null;

  void end() {
    if (_route.isActive) _navigator.removeRoute(_route);
  }

  void say(String message, {bool aboveNavigation = false}) {
    if (!_navigator.mounted) return;
    showWarangSnackBar(
      _navigator.context,
      message,
      aboveNavigation: aboveNavigation,
    );
  }
}

class _JobDialog extends StatelessWidget {
  const _JobDialog({required this.state});
  final ValueNotifier<(String, double?)> state;

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    return PopScope(
      canPop: false,
      child: AlertDialog(
        content: ValueListenableBuilder(
          valueListenable: state,
          builder: (context, value, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                value.$1,
                style: WarangType.titleS.copyWith(color: neutrals.ink),
              ),
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: value.$2,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
                backgroundColor: neutrals.hairline,
                semanticsLabel: value.$1,
              ),
              const SizedBox(height: 12),
              Text(
                'Keep Warang open.',
                style: WarangType.meta.copyWith(color: neutrals.inkSoft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RestoreDialog extends StatelessWidget {
  const _RestoreDialog({
    required this.backup,
    required this.moments,
    required this.trips,
  });

  final OpenedBackup backup;

  /// What this phone holds now.
  final int moments;
  final int trips;

  static String _contents(int moments, int trips) => trips == 0
      ? countLabel(moments, 'moment')
      : '${countLabel(moments, 'moment')} and ${countLabel(trips, 'trip')}';

  @override
  Widget build(BuildContext context) {
    final replaces = moments > 0 || trips > 0;
    final holds =
        'The backup from ${formatDate(backup.manifest.createdAt)} has '
        '${_contents(backup.moments, backup.trips)}.';
    return AlertDialog(
      title: Text(replaces ? 'Replace moments?' : 'Restore backup?'),
      content: SingleChildScrollView(
        child: Text(
          replaces
              ? '$holds\n\n'
                    'Warang will delete what is on this phone now: '
                    '${_contents(moments, trips)}. You cannot undo this. '
                    'To keep them, back up first.'
              : holds,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        if (replaces)
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_RestoreChoice.backUpFirst),
            child: const Text('Back up first'),
          ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_RestoreChoice.restore),
          style: replaces ? dangerDialogButton(context) : null,
          child: Text(replaces ? 'Replace' : 'Restore'),
        ),
      ],
    );
  }
}
