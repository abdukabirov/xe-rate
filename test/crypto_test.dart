import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:x_rate/api/crypto_api.dart';
import 'package:x_rate/crypto/crypto.dart';
import 'package:x_rate/crypto/crypto_body.dart';

void main() {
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
