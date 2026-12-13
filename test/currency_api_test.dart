import 'package:flutter_test/flutter_test.dart';
import 'package:x_rate/api/currency_api.dart';

void main() {
  test('keeps valid rates when individual response entries are invalid', () {
    final currencies = parseCurrencies({
      'result': 'success',
      'rates': {
        'USD': 1.25,
        'BAD': 'not-a-rate',
        'NAN': double.nan,
        'ZERO': 0,
        'NEG': -1,
      },
    });

    expect(currencies, hasLength(1));
    expect(currencies.single.targetCurrency, 'USD');
    expect(currencies.single.rate, 1.25);
  });

  test('rejects a response with no valid currency rates', () {
    expect(
      () => parseCurrencies({
        'result': 'success',
        'rates': {'BAD': 'not-a-rate', 'NAN': double.nan},
      }),
      throwsFormatException,
    );
  });
}
