import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:x_rate/api/currency_api.dart';
import 'package:x_rate/currency/currency_body.dart';

void main() {
  test(
    'uses explicit currency-to-region mappings and leaves shared currencies neutral',
    () {
      for (final entry in {
        'EUR': 'eu',
        'USD': 'us',
        'GBP': 'gb',
        'JPY': 'jp',
        'CNY': 'cn',
        'AED': 'ae',
      }.entries) {
        expect(
          currencyFlagUrl(entry.key),
          'https://flagcdn.com/w80/${entry.value}.png',
        );
      }
      for (final code in ['XAF', 'XOF', 'XCD', 'XXX']) {
        expect(currencyFlagUrl(code), isEmpty);
      }
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('keeps currency values right aligned in ${brightness.name}', (
      tester,
    ) async {
      for (final width in [240.0, 360.0, 430.0, 768.0]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: CurrencyBody(
                    currency: CurrencyModel(
                      baseCode: 'GBP',
                      targetCurrency: 'XOF',
                      rate: 1234567.89,
                      flagUrl: '',
                      displaySymbol: 'XOF',
                      currencyName: 'West African CFA franc with a long name',
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.byIcon(Icons.language), findsOneWidget);
        final price = tester.getRect(find.text('1234567.89 XOF'));
        final base = tester.getRect(find.text('1 GBP'));
        final row = tester.getRect(find.byType(CurrencyBody));
        expect(price.right, closeTo(row.right - 16, 0.5));
        expect(price.right, closeTo(base.right, 0.5));
        expect(tester.takeException(), isNull);
      }
    });
  }
}
