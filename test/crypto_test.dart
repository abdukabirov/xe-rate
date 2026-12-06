import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:x_rate/api/crypto_api.dart';
import 'package:x_rate/crypto/crypto.dart';
import 'package:x_rate/crypto/crypto_body.dart';

void main() {
  testWidgets('loads immediately and retries a failed initial request',
      (tester) async {
    var attempts = 0;
    await tester.pumpWidget(MaterialApp(
      home: Crypto(
        toggleTheme: () {},
        theme: ThemeData.light(),
        loadCoins: () async {
          if (++attempts == 1) throw StateError('Request failed');
          return [];
        },
      ),
    ));
    expect(attempts, 1);

    await tester.pump();
    expect(find.text('Unable to load cryptocurrency prices.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(attempts, 2);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('ignores a request that completes after disposal',
      (tester) async {
    final request = Completer<List<CryptoModel>>();
    await tester.pumpWidget(MaterialApp(
      home: Crypto(
        toggleTheme: () {},
        theme: ThemeData.light(),
        loadCoins: () => request.future,
      ),
    ));

    await tester.pumpWidget(const SizedBox.shrink());
    request.complete([]);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a long ticker and keeps precision for small prices',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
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
                isPriceIncreasing: true,
              ),
            ),
          ),
        ),
      ),
    ));

    expect(find.byType(CircleAvatar), findsOneWidget);
    final price = find.text(r'$0.000123');
    expect(price, findsOneWidget);
    expect(
      find.ancestor(of: price, matching: find.byType(FittedBox)),
      findsOneWidget,
    );
    expect(find.text('1.25%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
