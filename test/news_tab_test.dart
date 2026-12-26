// The News tab (S10): bundled postcards, and a visible message while the
// notes load or when there are none.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warang/app/theme/components.dart';
import 'package:warang/app/theme/tokens.dart';
import 'package:warang/features/news_tab/news_tab_screen.dart';

void main() {
  Widget app(Widget home) =>
      MaterialApp(theme: buildWarangTheme(Brightness.light), home: home);

  testWidgets('bundled news articles render without a network source', (
    tester,
  ) async {
    // Tall enough to build every postcard in the lazy list.
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const NewsTabScreen()));
    await tester.pumpAndSettle();

    expect(find.text('News'), findsOneWidget);
    expect(find.text('Seven pools, one waterfall'), findsOneWidget);
    expect(find.text('Your book stays with you'), findsOneWidget);
    expect(find.textContaining('no account required'), findsOneWidget);
    expect(find.textContaining('travelbook'), findsNothing);
    // Each note is a postcard with postage and the address of a real place.
    expect(find.byType(WarangPostage), findsNWidgets(4));
    expect(find.text('Jawili Falls'), findsOneWidget);
    expect(find.text('Tangalan, Aklan'), findsOneWidget);
  });

  testWidgets('while loading, a message instead of a lone spinner', (
    tester,
  ) async {
    final pending = Completer<List<NewsArticle>>();
    await tester.pumpWidget(app(NewsTabScreen(entries: pending.future)));
    await tester.pump();
    expect(find.text('Unpacking the postcards'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    pending.complete(const []);
    // The empty state shows Gala with a continuous idle breathing ticker, so
    // pump past the FutureBuilder rebuild instead of waiting forever to settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('No postcards yet'), findsOneWidget);
    expect(find.text('New notes arrive with app updates.'), findsOneWidget);
  });
}
