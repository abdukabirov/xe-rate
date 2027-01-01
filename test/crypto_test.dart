import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_rate/api/crypto_api.dart';
import 'package:x_rate/crypto/asset_detail.dart';
import 'package:x_rate/crypto/crypto.dart';
import 'package:x_rate/crypto/crypto_body.dart';

void main() {
  testWidgets('hour view uses only recent observations from the daily series', (
    tester,
  ) async {
    final now = DateTime.now().toUtc();
    final requestedDays = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: AssetDetail(
          asset: CryptoModel(name: 'BTC', price: 25, image: '', percent: 2),
          loadHistory: (days) async {
            requestedDays.add(days);
            return [
              (time: now.subtract(const Duration(hours: 2)), price: 10.0),
              (time: now.subtract(const Duration(minutes: 30)), price: 20.0),
              (time: now.subtract(const Duration(minutes: 5)), price: 25.0),
            ];
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('1H'));
    await tester.pumpAndSettle();
    expect(requestedDays, [1, 1]);
    final chart = tester.widget<LineChart>(find.byType(LineChart));
    expect(chart.data.lineBarsData.single.spots.map((spot) => spot.y), [
      20,
      25,
    ]);
    expect(find.text('Low \$20.0000 · High \$25.0000'), findsOneWidget);
  });

  testWidgets('labels retained history while a new period loads', (
    tester,
  ) async {
    final pending = Completer<List<PricePoint>>();
    final first = (time: DateTime.utc(2026, 12, 1), price: 20.0);
    final second = (time: DateTime.utc(2026, 12, 2), price: 25.0);
    await tester.pumpWidget(
      MaterialApp(
        home: AssetDetail(
          asset: CryptoModel(name: 'BTC', price: 25, image: '', percent: 2),
          loadHistory: (days) =>
              days == 1 ? Future.value([first, second]) : pending.future,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('7D'));
    await tester.pump();
    expect(find.text('Loading 7D · showing 24H'), findsOneWidget);
    expect(
      tester
          .widget<LineChart>(find.byType(LineChart))
          .data
          .lineTouchData
          .enabled,
      isFalse,
    );
    pending.complete([first, second]);
    await tester.pumpAndSettle();
    expect(find.text('Loading 7D · showing 24H'), findsNothing);
    expect(
      tester
          .widget<LineChart>(find.byType(LineChart))
          .data
          .lineTouchData
          .enabled,
      isTrue,
    );
  });

  testWidgets('saves an asset from its detail and reflects it in Markets', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        home: Crypto(
          toggleTheme: () {},
          theme: ThemeData.light(),
          loadCoins: () async => [
            CryptoModel(
              name: 'BTC',
              assetName: 'Bitcoin',
              price: 50000,
              image: '',
              percent: 2,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Bitcoin'));
    await tester.tap(find.text('Bitcoin'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add to favorites'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from favorites'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from favorites'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getStringList('favoriteCrypto'), ['BTC:Bitcoin']);
  });

  test('keeps available markets and preserves missing changes', () {
    final markets = Coins.parseMarkets([
      {'symbol': 'abc', 'current_price': null},
      {'symbol': 'btc', 'current_price': 50000, 'image': 'https://example.com'},
      {
        'symbol': 'eth',
        'current_price': 2500,
        'price_change_percentage_24h': 0,
      },
    ]);

    expect(markets.map((market) => market.name), ['BTC', 'ETH']);
    expect(markets.first.percent, isNull);
    expect(markets.last.percent, 0);
    expect(
      () => Coins.parseMarkets([
        {'symbol': 'abc'},
      ]),
      throwsFormatException,
    );
  });

  testWidgets('marks an unavailable daily change without displaying zero', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CryptoBody(
            crypto: CryptoModel(
              name: 'BTC',
              price: 50000,
              image: '',
              percent: null,
            ),
          ),
        ),
      ),
    );

    expect(find.text('—'), findsOneWidget);
    expect(find.text('0.00%'), findsNothing);
  });

  testWidgets('loads immediately and retries a failed initial request', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Crypto(
          toggleTheme: () {},
          theme: ThemeData.light(),
          loadCoins: () async {
            if (++attempts == 1) throw StateError('Request failed');
            return [];
          },
        ),
      ),
    );
    expect(attempts, 1);

    await tester.pump();
    expect(find.text('Unable to load cryptocurrency prices.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(attempts, 2);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('ignores a request that completes after disposal', (
    tester,
  ) async {
    final request = Completer<List<CryptoModel>>();
    await tester.pumpWidget(
      MaterialApp(
        home: Crypto(
          toggleTheme: () {},
          theme: ThemeData.light(),
          loadCoins: () => request.future,
        ),
      ),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    request.complete([]);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('does not display a positive crypto price as zero', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CryptoBody(
            crypto: CryptoModel(
              name: 'TEST',
              image: '',
              price: 0.000000123,
              percent: null,
            ),
          ),
        ),
      ),
    );

    expect(find.text(r'$1.23e-7'), findsOneWidget);
  });

  testWidgets('fits a long ticker and keeps precision for small prices', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 240,
              child: CryptoBody(
                crypto: CryptoModel(
                  name: 'VERY-LONG-CRYPTO-TICKER',
                  image: '',
                  price: 0.000123,
                  percent: 1.25,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byType(CircleAvatar), findsOneWidget);
    final price = find.text(r'$0.000123');
    expect(price, findsOneWidget);
    expect(
      find.ancestor(of: price, matching: find.byType(FittedBox)),
      findsOneWidget,
    );
    expect(find.text('+1.25%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
