import 'dart:convert';

/// The first entry of a backup: says what the file is and what it holds.
class BackupManifest {
  const BackupManifest({
    required this.createdAt,
    required this.schemaVersion,
    required this.moments,
    required this.photos,
    required this.trips,
  });

  static const entryName = 'manifest.json';

  /// Raised only when an older Warang could not read the archive layout.
  /// A changed database raises [schemaVersion] instead.
  static const formatVersion = 1;
  static const _format = 'warang-backup';

  final DateTime createdAt;

  /// The database schema of the library inside the backup.
  final int schemaVersion;
  final int moments;
  final int photos;

  /// Trips the person made; Everyday is not counted.
  final int trips;

  List<int> encode() => utf8.encode(
    const JsonEncoder.withIndent('  ').convert({
      'format': _format,
      'formatVersion': formatVersion,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'schemaVersion': schemaVersion,
      'moments': moments,
      'photos': photos,
      'trips': trips,
    }),
  );

  /// Reads a manifest. Throws a [FormatException] when [bytes] is not one,
  /// and [NewerBackupException] when a later Warang made it.
  factory BackupManifest.decode(List<int> bytes) {
    final json = jsonDecode(utf8.decode(bytes));
    if (json is! Map<String, Object?> || json['format'] != _format) {
      throw const FormatException('Not a Warang backup');
    }
    int count(String key) {
      final value = json[key];
      if (value is int && value >= 0) return value;
      throw FormatException('Backup manifest has no $key');
    }

    // Checked first: a later format may not have the fields below.
    if (count('formatVersion') > formatVersion) {
      throw const NewerBackupException();
    }
    final createdAt = json['createdAt'];
    if (createdAt is! String) {
      throw const FormatException('Backup manifest has no createdAt');
    }
    return BackupManifest(
      createdAt: DateTime.parse(createdAt).toLocal(),
      schemaVersion: count('schemaVersion'),
      moments: count('moments'),
      photos: count('photos'),
      trips: count('trips'),
    );
  }
}

/// The backup was made by a later version of Warang.
class NewerBackupException implements Exception {
  const NewerBackupException();
}
