import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:latlong2/latlong.dart';

import 'fts_query.dart';

/// A single named place from the bundled offline Philippine place book.
class BookPlace {
  const BookPlace({
    required this.osmRef,
    required this.name,
    required this.category,
    required this.latitude,
    required this.longitude,
    this.altNames = '',
    this.town = '',
    this.province = '',
    this.weight = 0,
  });

  final String osmRef;
  final String name;
  final String altNames;
  final String category;
  final double latitude;
  final double longitude;
  final String town;
  final String province;
  final int weight;

  LatLng get latLng => LatLng(latitude, longitude);

  String get locationSubtitle {
    if (town.isNotEmpty && province.isNotEmpty && town != province) {
      return '$town, $province';
    }
    if (town.isNotEmpty) return town;
    return province;
  }

  @override
  bool operator ==(Object other) =>
      other is BookPlace &&
      other.osmRef == osmRef &&
      other.name == name &&
      other.category == category &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.town == town &&
      other.province == province;

  @override
  int get hashCode =>
      Object.hash(osmRef, name, category, latitude, longitude, town, province);
}

class _PlaceBookDb extends GeneratedDatabase {
  _PlaceBookDb(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration =>
      MigrationStrategy(onCreate: (_) async {}, onUpgrade: (_, _, _) async {});

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];
}

/// Read-only handle to the offline Philippine place book SQLite file.
class PlaceBook {
  PlaceBook._(this._db, {bool lockReadOnly = true})
    : _queryOnlyApplied = !lockReadOnly;

  /// Opens a copied place book file on disk in read-only mode.
  factory PlaceBook.openFile(File file) {
    final executor = NativeDatabase.createInBackground(file);
    return PlaceBook._(_PlaceBookDb(executor));
  }

  /// Creates an in-memory place book from [schemaSql] and [places] for tests.
  static Future<PlaceBook> memory({
    required String schemaSql,
    required Iterable<BookPlace> places,
    Map<String, String> meta = const {
      'schema_version': '1',
      'source': 'Test fixture',
      'source_date': '2026-11-22',
      'built_at': '2026-11-22T00:00:00Z',
      'licence': 'ODbL 1.0 - OpenStreetMap contributors',
    },
  }) async {
    final db = _PlaceBookDb(NativeDatabase.memory());
    for (final statement in _splitSqlStatements(schemaSql)) {
      await db.customStatement(statement);
    }
    for (final entry in meta.entries) {
      await db.customInsert(
        'INSERT INTO meta (key, value) VALUES (?, ?)',
        variables: [
          Variable.withString(entry.key),
          Variable.withString(entry.value),
        ],
      );
    }
    for (final place in places) {
      await db.customInsert(
        '''INSERT INTO places (
             osm_ref, name, alt_names, category, lat, lon, town, province, weight
           ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)''',
        variables: [
          Variable.withString(place.osmRef),
          Variable.withString(place.name),
          Variable.withString(place.altNames),
          Variable.withString(place.category),
          Variable.withReal(place.latitude),
          Variable.withReal(place.longitude),
          Variable.withString(place.town),
          Variable.withString(place.province),
          Variable.withInt(place.weight),
        ],
      );
    }
    await db.customStatement(
      "INSERT INTO places_fts(places_fts) VALUES('rebuild')",
    );
    return PlaceBook._(db);
  }

  final _PlaceBookDb _db;
  bool _queryOnlyApplied;
  static const _distance = Distance();

  Future<void> _ensureQueryOnly() async {
    if (_queryOnlyApplied) return;
    await _db.customStatement('PRAGMA query_only = ON');
    _queryOnlyApplied = true;
  }

  Future<Map<String, String>> readMeta() async {
    await _ensureQueryOnly();
    final rows = await _db.customSelect('SELECT key, value FROM meta').get();
    return {
      for (final row in rows)
        row.read<String>('key'): row.read<String>('value'),
    };
  }

  Future<Map<String, int>> categoryCounts() async {
    await _ensureQueryOnly();
    final rows = await _db
        .customSelect(
          'SELECT category, COUNT(*) AS cnt FROM places GROUP BY category',
        )
        .get();
    return {
      for (final row in rows)
        row.read<String>('category'): row.read<int>('cnt'),
    };
  }

  /// How many FTS rows each candidate pool reads before ranking in Dart.
  static const _candidatePool = 300;

  /// Searches places offline using FTS5, ranked by text match then nearness.
  ///
  /// Text match is bucketed coarsely (see [_matchBucket]) so that small BM25
  /// differences, such as a branch with an empty town column, never outrank
  /// a nearer branch with the same name. Within a bucket, places nearer to
  /// [near] come first by real distance.
  Future<List<BookPlace>> search(
    String text, {
    LatLng? near,
    int limit = 30,
  }) async {
    final trimmed = text.trim();
    if (trimmed.length < 2) return const [];
    final ftsQuery = buildFtsQuery(trimmed);
    if (ftsQuery == null) return const [];
    await _ensureQueryOnly();

    // Two pools: the best text matches anywhere, and the nearest matches.
    final pools = [
      await _queryFtsPlaces(ftsQuery, limit: _candidatePool),
      if (near != null)
        await _queryFtsPlaces(ftsQuery, near: near, limit: _candidatePool),
    ];
    final queryTokens = [
      for (final token in searchTokens(trimmed))
        {for (final v in tokenVariants(token)) ..._normalizedWords(v)},
    ];
    final queryText = _normalizedWords(trimmed).join(' ');
    final seen = <String>{};
    final ranked = <_RankedPlace>[];
    for (final row in pools.expand((rows) => rows)) {
      final place = _placeFromRow(row);
      if (!seen.add(place.osmRef)) continue;
      ranked.add(
        _RankedPlace(
          place,
          bucket: _matchBucket(place, queryTokens, queryText),
          bm25: row.read<double>('score'),
          metres: near == null
              ? 0
              : _distance.as(LengthUnit.Meter, near, place.latLng),
        ),
      );
    }
    ranked.sort(_RankedPlace.compare);
    return [for (final r in ranked.take(limit)) r.place];
  }

  /// 0: the whole name equals the query; 1: every query word starts a word
  /// of the name; 2: the same over name and alternative names; 3: the match
  /// also relies on the town or province.
  static int _matchBucket(
    BookPlace place,
    List<Set<String>> queryTokens,
    String queryText,
  ) {
    if (_normalizedWords(place.name).join(' ') == queryText) return 0;
    bool covers(Set<String> words) => queryTokens.every(
      (variants) =>
          variants.any((v) => words.any((word) => word.startsWith(v))),
    );
    final name = _wordSet(place.name);
    if (covers(name)) return 1;
    if (covers({...name, ..._wordSet(place.altNames)})) return 2;
    return 3;
  }

  /// Lowercase, accent-folded words with apostrophes joined, so "McDonald's"
  /// becomes `mcdonalds`.
  static List<String> _normalizedWords(String text) => _fold(text.toLowerCase())
      .replaceAll(apostrophePattern, '')
      .split(RegExp('[^a-z0-9]+'))
      .where((word) => word.isNotEmpty)
      .toList();

  /// Words of [text] with apostrophes both joined and split, matching how
  /// the FTS tokenizer and [tokenVariants] see them.
  static Set<String> _wordSet(String text) => {
    ..._normalizedWords(text),
    ..._normalizedWords(text.replaceAll(apostrophePattern, ' ')),
  };

  static const _foldFrom = 'àáâãäåèéêëìíîïòóôõöùúûüñçý';
  static const _foldTo = 'aaaaaaeeeeiiiiooooouuuuncy';

  /// Folds the accents common in Philippine place names, like the FTS
  /// tokenizer's `remove_diacritics`.
  static String _fold(String text) {
    final out = StringBuffer();
    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      final i = _foldFrom.indexOf(char);
      out.write(i < 0 ? char : _foldTo[i]);
    }
    return out.toString();
  }

  Future<List<QueryRow>> _queryFtsPlaces(
    String ftsQuery, {
    LatLng? near,
    required int limit,
  }) {
    // Longitude degrees shrink with latitude; scaling keeps the SQL order
    // close to real distance. The final order uses real distance in Dart.
    final lonScale = near == null
        ? 1.0
        : math.cos(near.latitude * math.pi / 180.0).abs().clamp(0.1, 1.0);
    final order = near == null
        ? 'score ASC, p.weight DESC, p.name ASC'
        : '((p.lat - ?) * (p.lat - ?) + (p.lon - ?) * (p.lon - ?) * ?) ASC';
    final variables = <Variable>[
      Variable.withString(ftsQuery),
      if (near != null) ...[
        Variable.withReal(near.latitude),
        Variable.withReal(near.latitude),
        Variable.withReal(near.longitude),
        Variable.withReal(near.longitude),
        Variable.withReal(lonScale * lonScale),
      ],
      Variable.withInt(limit),
    ];
    return _db.customSelect(
      '''SELECT p.osm_ref, p.name, p.alt_names, p.category,
                      p.lat, p.lon, p.town, p.province, p.weight,
                      bm25(places_fts, 10.0, 5.0, 2.0, 1.0) AS score
               FROM places_fts
               JOIN places p ON p.id = places_fts.rowid
               WHERE places_fts MATCH ?
               ORDER BY $order
               LIMIT ?''',
      variables: variables,
    ).get();
  }

  /// Returns places within [radiusMetres] of [point], sorted nearest first.
  Future<List<BookPlace>> nearby(
    LatLng point,
    double radiusMetres, {
    int limit = 8,
  }) async {
    if (radiusMetres <= 0 || limit <= 0) return const [];
    await _ensureQueryOnly();
    final latDelta = (radiusMetres / 111320.0) * 1.05;
    final cosLat = math
        .cos(point.latitude * math.pi / 180.0)
        .abs()
        .clamp(0.1, 1.0);
    final lonDelta = latDelta / cosLat;

    final rows = await _db
        .customSelect(
          '''SELECT osm_ref, name, alt_names, category,
                    lat, lon, town, province, weight
             FROM places
             WHERE lat BETWEEN ? AND ?
               AND lon BETWEEN ? AND ?''',
          variables: [
            Variable.withReal(point.latitude - latDelta),
            Variable.withReal(point.latitude + latDelta),
            Variable.withReal(point.longitude - lonDelta),
            Variable.withReal(point.longitude + lonDelta),
          ],
        )
        .get();

    final withDistance = <(BookPlace, double)>[];
    for (final row in rows) {
      final place = _placeFromRow(row);
      final metres = _distance.as(LengthUnit.Meter, point, place.latLng);
      if (metres <= radiusMetres) {
        withDistance.add((place, metres));
      }
    }
    withDistance.sort((a, b) => a.$2.compareTo(b.$2));
    return withDistance.take(limit).map((e) => e.$1).toList();
  }

  /// The town that most of the nearest places are in, within 3 km of
  /// [point]. Asking a few places keeps one wrong address, or a point near a
  /// border, from naming the wrong town.
  Future<String?> townNear(LatLng point) async {
    final places = await nearby(point, 3000, limit: 25);
    final votes = <String, int>{};
    for (final place in places) {
      final town = place.town.trim();
      // Some source addresses hold a house number or a list of villages.
      if (town.isEmpty || town.contains(RegExp('[0-9,/]'))) continue;
      votes[town] = (votes[town] ?? 0) + 1;
      if (votes.values.fold(0, (sum, count) => sum + count) == 5) break;
    }
    String? best;
    for (final MapEntry(key: town, value: count) in votes.entries) {
      if (best == null || count > votes[best]!) best = town;
    }
    return best;
  }

  Future<void> close() => _db.close();

  static BookPlace _placeFromRow(QueryRow row) => BookPlace(
    osmRef: row.read<String>('osm_ref'),
    name: row.read<String>('name'),
    altNames: row.read<String>('alt_names'),
    category: row.read<String>('category'),
    latitude: row.read<double>('lat'),
    longitude: row.read<double>('lon'),
    town: row.read<String>('town'),
    province: row.read<String>('province'),
    weight: row.read<int>('weight'),
  );
}

/// A search candidate with the keys [PlaceBook.search] sorts by.
class _RankedPlace {
  const _RankedPlace(
    this.place, {
    required this.bucket,
    required this.bm25,
    required this.metres,
  });

  final BookPlace place;
  final int bucket;
  final double bm25;
  final double metres;

  /// Bucket, then distance, then BM25 (lower is better), weight, and name.
  static int compare(_RankedPlace a, _RankedPlace b) {
    var c = a.bucket.compareTo(b.bucket);
    if (c != 0) return c;
    c = a.metres.compareTo(b.metres);
    if (c != 0) return c;
    c = a.bm25.compareTo(b.bm25);
    if (c != 0) return c;
    c = b.place.weight.compareTo(a.place.weight);
    if (c != 0) return c;
    return a.place.name.compareTo(b.place.name);
  }
}

List<String> _splitSqlStatements(String sql) {
  final statements = <String>[];
  final buffer = StringBuffer();
  for (final line in sql.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('--')) continue;
    buffer.writeln(line);
    if (trimmed.endsWith(';')) {
      statements.add(buffer.toString().trim());
      buffer.clear();
    }
  }
  final rest = buffer.toString().trim();
  if (rest.isNotEmpty) statements.add(rest);
  return statements;
}
