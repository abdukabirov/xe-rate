import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ExchangeAPI {
  const ExchangeAPI();

  static const requestError = 'Unable to convert currency. Please try again.';

  Future<String> convertCurrency(
    String fromCurrency,
    String toCurrency,
    double amount,
  ) async {
    const apiKey = String.fromEnvironment('EXCHANGE_RATE_API_KEY');
    if (apiKey.trim().isEmpty) {
      return 'Error: Exchange is unavailable without an API key.';
    }
    // The web endpoint's CORS wildcard does not permit Authorization headers.
    final url = Uri(
      scheme: 'https',
      host: 'v6.exchangerate-api.com',
      pathSegments: [
        'v6',
        if (kIsWeb) apiKey,
        'pair',
        fromCurrency,
        toCurrency,
        amount.toString(),
      ],
    );

    try {
      final response = await http
          .get(
            url,
            headers: kIsWeb ? null : {'Authorization': 'Bearer $apiKey'},
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return requestError;
      final decoded = json.decode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['result'] != 'success') {
        return requestError;
      }
      final result = decoded['conversion_result'];
      if (result is! num || !result.isFinite) return requestError;
      return '${result.toStringAsFixed(2)} $toCurrency';
    } on TimeoutException {
      return 'The conversion request timed out. Please try again.';
    } on http.ClientException {
      return requestError;
    } on FormatException {
      return requestError;
    }
  }
}
