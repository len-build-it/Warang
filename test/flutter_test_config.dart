import 'dart:async';

import 'package:sqflite/utils/utils.dart' as sqflite_utils;

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // sqflite starts a 10 second "database has been locked" timer for each
  // queued query. A widget test on a busy machine can end while one is still
  // running, which fails the test. The timer only prints a warning.
  // ignore: deprecated_member_use
  sqflite_utils.lockWarningDuration = null;
  await testMain();
}
