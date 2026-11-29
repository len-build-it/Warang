/// Apostrophes users type in names such as "McDonald's": ASCII, right and
/// left single quotation marks.
final apostrophePattern = RegExp('[\'’‘]');
final _edgeApostrophes = RegExp('^[\'’‘]+|[\'’‘]+\$');

/// Builds a safe SQLite FTS5 `MATCH` expression from raw user input.
///
/// Splits on whitespace, strips FTS5 operator and punctuation characters,
/// quotes each remaining token so reserved words such as `NEAR`, `AND`, `OR`,
/// and `NOT` match literally, and appends `*` to the last token for prefix
/// search. Returns `null` when no searchable token remains.
///
/// Apostrophe and plural spellings of one token are ORed together, so
/// "McDonald's", "McDonalds", and "mcdonalds" all find a place indexed as
/// "McDonald's", which the `unicode61` tokenizer stores as `mcdonald` + `s`.
String? buildFtsQuery(String input) {
  final tokens = searchTokens(input);
  if (tokens.isEmpty) return null;
  final parts = <String>[];
  for (var i = 0; i < tokens.length; i++) {
    final star = i == tokens.length - 1 ? '*' : '';
    final variants = [for (final v in tokenVariants(tokens[i])) '"$v"$star'];
    parts.add(
      variants.length == 1 ? variants.single : '(${variants.join(' OR ')})',
    );
  }
  return parts.join(' AND ');
}

/// Splits [input] into search tokens with FTS5 syntax and punctuation
/// removed; apostrophes inside a word are kept, ones at its ends are dropped.
List<String> searchTokens(String input) => input
    .replaceAll(
      RegExp(r'["\-\*\(\)\^\:\+\~\{\}\[\]\\/,.;!?@#\$%&=<>\|\`]'),
      ' ',
    )
    .split(RegExp(r'\s+'))
    .map((token) => token.replaceAll(_edgeApostrophes, ''))
    .where((token) => token.isNotEmpty)
    .toList();

/// Spellings of one [token] that should match the same places: the token as
/// typed, without its apostrophes, and without a plural or possessive "s".
List<String> tokenVariants(String token) {
  final joined = token.replaceAll(apostrophePattern, '');
  final variants = <String>[token, joined];
  final lower = joined.toLowerCase();
  if (lower.length >= 4 && lower.endsWith('s') && !lower.endsWith('ss')) {
    variants.add(joined.substring(0, joined.length - 1));
  }
  final seen = <String>{};
  return [
    for (final v in variants)
      if (v.isNotEmpty && seen.add(v.toLowerCase())) v,
  ];
}
