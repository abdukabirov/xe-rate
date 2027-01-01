import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:x_rate/api/exchange_api.dart';

void main() {
  test('reports missing optional Exchange configuration', () async {
    final client = MockClient((_) => throw StateError('Unexpected request'));
    final result = await ExchangeAPI.withClient(
      '',
      client,
    ).convertCurrency('USD', 'EUR', 1);

    expect(result, contains('Set EXCHANGE_RATE_API_KEY'));
  });

  test(
    'sends the key in the bearer header and can retry after a 503',
    () async {
      var requests = 0;
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(
          request.url.toString(),
          'https://v6.exchangerate-api.com/v6/pair/USD/EUR/10.0',
        );
        expect(request.headers['authorization'], 'Bearer test-key');
        if (requests++ == 0) return http.Response('', 503);
        return http.Response(
          '{"result":"success","conversion_result":9.25,'
          '"conversion_rate":0.925,"time_last_update_unix":1767225600}',
          200,
        );
      });
      final api = ExchangeAPI.withClient(' test-key ', client);
      expect(
        await api.convertCurrency('USD', 'EUR', 10),
        contains('temporarily unavailable'),
      );
      final quote = await api.convertPair('USD', 'EUR', 10);
      expect(quote.result, '9.25 EUR');
      expect(quote.rate, 0.925);
      expect(quote.updatedAt, DateTime.utc(2026, 1, 1));
    },
  );

  test('distinguishes authentication, quota and malformed responses', () async {
    final cases = [
      (401, '', 'rejected access'),
      (403, '{"result":"error","error-type":"invalid-key"}', 'rejected access'),
      (429, '', 'rate limit'),
      (200, '{"result":"error","error-type":"quota-reached"}', 'quota'),
      (
        200,
        '{"result":"success","conversion_result":"oops"}',
        ExchangeAPI.requestError,
      ),
      (200, '<html>', ExchangeAPI.requestError),
    ];
    for (final (status, body, message) in cases) {
      final client = MockClient((_) async => http.Response(body, status));
      final api = ExchangeAPI.withClient('test-key', client);
      expect(await api.convertCurrency('EUR', 'GBP', 10), contains(message));
    }
  });
}
