import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/components.dart';
import '../../app/theme/tokens.dart';
import '../../core/formatting.dart';
import '../maya/maya_companion.dart';

final class NewsArticle {
  const NewsArticle({
    required this.title,
    required this.body,
    required this.place,
    required this.area,
    required this.picture,
    required this.badge,
    required this.date,
  });

  final String title;
  final String body;

  /// The two address lines: a place, then its town and province.
  final String place;
  final String area;

  /// The picture side, `assets/postcards/<picture>.webp`.
  final String picture;

  /// The badge category on the postage stamp.
  final String badge;
  final DateTime date;

  factory NewsArticle.fromJson(Map<String, Object?> json) {
    if (json case {
      'title': final String title,
      'body': final String body,
      'place': final String place,
      'area': final String area,
      'picture': final String picture,
      'badge': final String badge,
      'date': final String dateText,
    }) {
      final parsedDate = DateTime.tryParse(dateText);
      if (parsedDate == null) {
        throw FormatException('Invalid news article date: $dateText');
      }
      return NewsArticle(
        title: title,
        body: body,
        place: place,
        area: area,
        picture: picture,
        badge: badge,
        date: parsedDate,
      );
    }
    throw const FormatException('Malformed news article entry');
  }
}

/// The News tab (S10): each bundled note is a postcard. Content is bundled
/// and offline; nothing is fetched.
class NewsTabScreen extends StatefulWidget {
  const NewsTabScreen({super.key, this.entries});

  /// The notes to show; the bundled ones when null. Tests use this to show
  /// the loading and empty states.
  final Future<List<NewsArticle>>? entries;

  @override
  State<NewsTabScreen> createState() => _NewsTabScreenState();
}

class _NewsTabScreenState extends State<NewsTabScreen> {
  late Future<List<NewsArticle>> _entries = widget.entries ?? _loadEntries();

  Future<List<NewsArticle>> _loadEntries() async {
    final raw = await rootBundle.loadString('assets/data/news_items.json');
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    final articles = <NewsArticle>[];
    for (final item in decoded) {
      if (item is Map<String, Object?>) {
        try {
          articles.add(NewsArticle.fromJson(item));
        } on FormatException {
          // Skip malformed entries rather than crashing the feed.
        }
      }
    }
    return articles;
  }

  Future<void> _refresh() async {
    // Refresh only rereads the bundled notes. A remote source would be an
    // explicit product change.
    final next = widget.entries ?? _loadEntries();
    setState(() => _entries = next);
    await next;
  }

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<NewsArticle>>(
          future: _entries,
          builder: (context, snapshot) {
            final loading = snapshot.connectionState != ConnectionState.done;
            final entries = snapshot.data ?? const <NewsArticle>[];
            return RefreshIndicator(
              onRefresh: _refresh,
              color: WarangColors.accentText(Theme.of(context).brightness),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  20,
                  22,
                  20,
                  WarangLayout.dockClearance(context) + 16,
                ),
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'News',
                      style: WarangType.displayL.copyWith(color: neutrals.ink),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Postcards for going out and exploring.',
                    style: WarangType.body.copyWith(color: neutrals.inkSoft),
                  ),
                  const SizedBox(height: 24),
                  if (loading)
                    const _NewsMessage(
                      title: 'Unpacking the postcards',
                      line: 'Just a moment.',
                    )
                  else if (entries.isEmpty)
                    const _NewsMessage(
                      title: 'No postcards yet',
                      line: 'New notes arrive with app updates.',
                    )
                  else
                    for (final article in entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: _Postcard(article: article),
                      ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A postcard: its picture side on top, then the written side with the
/// message on the left and the postage and address on the right.
class _Postcard extends StatelessWidget {
  const _Postcard({required this.article});
  final NewsArticle article;

  @override
  Widget build(BuildContext context) {
    final soft = WarangType.meta.copyWith(color: WarangPaper.inkSoft);
    final message = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          article.title,
          style: WarangType.titleS.copyWith(color: WarangPaper.ink),
        ),
        const SizedBox(height: 6),
        Text(
          article.body,
          style: WarangType.body.copyWith(color: WarangPaper.inkSoft),
        ),
        const SizedBox(height: 10),
        Text(formatDate(article.date), style: soft),
      ],
    );
    final address = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: WarangPostage(
            id: 'news-${article.title}',
            badgeKey: article.badge,
            // The province; a note from the app says so.
            label: article.area.contains(',')
                ? article.area.split(',').last.trim()
                : 'Warang',
          ),
        ),
        const SizedBox(height: 10),
        for (final (index, line) in [article.place, article.area].indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 5),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: WarangPaper.line)),
            ),
            child: Text(
              line,
              style: index == 0 ? soft.copyWith(color: WarangPaper.ink) : soft,
            ),
          ),
      ],
    );
    // Large text needs the full width for the message.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    return MergeSemantics(
      child: ClaySurface(
        depth: ClayDepth.paper,
        color: WarangPaper.of(context),
        borderRadius: BorderRadius.circular(8),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 860 / 400,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Image.asset(
                  'assets/postcards/${article.picture}.webp',
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [message, const SizedBox(height: 14), address],
                    )
                  : IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 8, child: message),
                          const VerticalDivider(
                            width: 21,
                            thickness: 1,
                            color: WarangPaper.line,
                          ),
                          Expanded(flex: 5, child: address),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Loading and empty: the maya with a blank postcard and a plain message,
/// in place of a lone spinner.
class _NewsMessage extends StatelessWidget {
  const _NewsMessage({required this.title, required this.line});
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    final neutrals = WarangNeutrals.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          const MayaCompanion(
            size: 120,
            place: MayaPlace.news,
            pose: MayaPose.postcard,
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: WarangType.titleS.copyWith(color: neutrals.ink),
          ),
          const SizedBox(height: 6),
          Text(
            line,
            textAlign: TextAlign.center,
            style: WarangType.body.copyWith(color: neutrals.inkSoft),
          ),
        ],
      ),
    );
  }
}
