import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:http/http.dart' as http;

class ExchangeAPI {
  const ExchangeAPI()
    : _apiKey = const String.fromEnvironment('EXCHANGE_RATE_API_KEY'),
      _client = null;

  const ExchangeAPI.withClient(this._apiKey, this._client);

  final String _apiKey;
  final http.Client? _client;

  static const requestError = 'Unable to convert currency. Please try again.';

  Future<String> convertCurrency(
    String fromCurrency,
    String toCurrency,
    double amount,
  ) async {
    final apiKey = _apiKey.trim();
    if (apiKey.isEmpty) {
      return _failure(
        'missing-key',
        'Exchange requires an API key. Set EXCHANGE_RATE_API_KEY and rebuild.',
      );
    }
    final url = Uri(
      scheme: 'https',
      host: 'v6.exchangerate-api.com',
      pathSegments: ['v6', 'pair', fromCurrency, toCurrency, amount.toString()],
    );

    try {
      final response = await (_client?.get ?? http.get)
          .call(url, headers: {'Authorization': 'Bearer $apiKey'})
          .timeout(const Duration(seconds: 10));
      final status = response.statusCode;
      if (status == 401 || status == 403) {
        return _failure(
          'authorization',
          'Exchange API rejected access. Check the configured key and account.',
          status,
        );
      }
      if (status == 429) {
        return _failure(
          'rate-limit',
          'Exchange API rate limit reached. Try again later.',
          status,
        );
      }
      if (status >= 500) {
        return _failure(
          'provider-unavailable',
          'Exchange API is temporarily unavailable. Try again shortly.',
          status,
        );
      }
      if (status != 200) {
        return _failure('unexpected-status', requestError, status);
      }
      final decoded = json.decode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return _failure('invalid-response', requestError, status);
      }
      if (decoded['result'] == 'error') {
        return switch (decoded['error-type']) {
          'invalid-key' || 'inactive-account' => _failure(
            'authorization',
            'Exchange API rejected access. Check the configured key and account.',
            status,
          ),
          'quota-reached' => _failure(
            'quota',
            'Exchange API quota reached. Try again later.',
            status,
          ),
          'unsupported-code' => _failure(
            'unsupported-currency',
            'Exchange API does not support this currency pair.',
            status,
          ),
          _ => _failure('provider-error', requestError, status),
        };
      }
      final result = decoded['conversion_result'];
      if (decoded['result'] != 'success' ||
          result is! num ||
          !result.isFinite) {
        return _failure('invalid-response', requestError, status);
      }
      return '${result.toStringAsFixed(2)} $toCurrency';
    } on TimeoutException {
      return _failure(
        'timeout',
        'The conversion request timed out. Please try again.',
      );
    } on http.ClientException {
      return _failure(
        'network',
        'Could not connect to Exchange API. Check your connection and try again.',
      );
    } on FormatException {
      return _failure('invalid-json', requestError);
    }
  }

  String _failure(String category, String message, [int? status]) {
    developer.log(
      status == null ? category : '$category (HTTP $status)',
      name: 'xe_rate.exchange',
    );
    return message;
  }
}
