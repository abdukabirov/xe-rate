import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_rate/theme/rate_watchlist.dart';

void main() {
  const labels = ['BTC Bitcoin', 'ETH Ethereum', 'SOL Solana'];
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('saves favorites and restores them in a new list', (
    tester,
  ) async {
    Widget watchlist() => MaterialApp(
      home: RateWatchlist(
        title: 'Crypto markets',
        valueHeading: 'Price',
        onRefresh: () async {},
        isRefreshing: false,
        error: null,
        itemCount: labels.length,
        favoritesKey: 'testFavorites',
        itemId: (index) => labels[index],
        searchLabel: (index) => labels[index],
        itemBuilder: (_, index) => Text(labels[index]),
      ),
    );
    await tester.pumpWidget(watchlist());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add to favorites').first);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(watchlist());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text('BTC Bitcoin'), findsOneWidget);
    expect(find.text('ETH Ethereum'), findsNothing);
    await tester.tap(find.byTooltip('Remove from favorites'));
    await tester.pumpAndSettle();
    expect(find.text('No favorites in this list.'), findsOneWidget);
    await tester.tap(find.text('Show all rates'));
    await tester.pumpAndSettle();
    expect(find.text('ETH Ethereum'), findsOneWidget);
  });

  testWidgets('filters by name and code and restores the list when cleared', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RateWatchlist(
          title: 'Crypto markets',
          valueHeading: 'Price / 24h',
          onRefresh: () async {},
          isRefreshing: false,
          error: null,
          itemCount: labels.length,
          favoritesKey: 'testFavorites',
          itemId: (index) => labels[index],
          searchLabel: (index) => labels[index],
          itemBuilder: (_, index) => Text(labels[index]),
        ),
      ),
    );

    final search = find.byType(TextField);
    await tester.pumpAndSettle();
    expect(search, findsOneWidget);
    await tester.enterText(search, 'eth');
    await tester.pump();
    expect(find.text('ETH Ethereum'), findsOneWidget);
    expect(find.text('BTC Bitcoin'), findsNothing);

    await tester.enterText(search, 'solana');
    await tester.pump();
    expect(find.text('SOL Solana'), findsOneWidget);
    expect(find.text('ETH Ethereum'), findsNothing);

    await tester.enterText(search, 'missing');
    await tester.pump();
    expect(find.text('No matching results.'), findsOneWidget);

    await tester.tap(find.text('Reset search'));
    await tester.pump();
    expect(find.text('BTC Bitcoin'), findsOneWidget);
    expect(find.text('ETH Ethereum'), findsOneWidget);
  });

  testWidgets('keeps loaded rates visible and retries a failed refresh', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: RateWatchlist(
          title: 'Crypto markets',
          valueHeading: 'Price / 24h',
          onRefresh: () async => retries++,
          isRefreshing: false,
          error: 'Unable to load cryptocurrency prices.',
          itemCount: 1,
          favoritesKey: 'testFavorites',
          itemId: (_) => labels.first,
          searchLabel: (_) => labels.first,
          itemBuilder: (_, _) => const Text('BTC Bitcoin'),
        ),
      ),
    );

    expect(
      find.text('Could not refresh. Showing last loaded rates.'),
      findsOneWidget,
    );
    expect(find.text('BTC Bitcoin'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(retries, 1);
  });
}
