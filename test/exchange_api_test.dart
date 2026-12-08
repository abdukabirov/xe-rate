import 'package:flutter_test/flutter_test.dart';
import 'package:x_rate/api/exchange_api.dart';

void main() {
  test('reports missing optional Exchange configuration', () async {
    final result = await ExchangeAPI().convertCurrency('USD', 'EUR', 1);

    expect(result, 'Error: Exchange is unavailable without an API key.');
  });
}
