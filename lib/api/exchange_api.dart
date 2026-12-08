import 'dart:convert';

import 'package:http/http.dart' as http;

class ExchangeAPI {
  Future<String> convertCurrency(
      String fromCurrency, String toCurrency, double amount) async {
    const apiKey = String.fromEnvironment('EXCHANGE_RATE_API_KEY');
    if (apiKey.trim().isEmpty) {
      return 'Error: Exchange is unavailable without an API key.';
    }
    var url = Uri.parse(
        'https://v6.exchangerate-api.com/v6/$apiKey/pair/$fromCurrency/$toCurrency/$amount');

    var response = await http.get(url).timeout(const Duration(seconds: 10));
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return 'Error: Invalid server response';
      }
      final jsonResponse = decoded;
      if (jsonResponse['result'] == 'success') {
        final conversionResult = jsonResponse['conversion_result'];
        if (conversionResult is! num) {
          return 'Error: Invalid conversion result';
        }
        return '${conversionResult.toDouble().toStringAsFixed(2)} $toCurrency';
      } else {
        return 'Error: ${jsonResponse['error-type']}';
      }
    } else {
      return 'Server error with status code: ${response.statusCode}';
    }
  }
}
