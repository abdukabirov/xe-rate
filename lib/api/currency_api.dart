import 'dart:convert';
import 'package:http/http.dart' as http;

class CurrencyModel {
  final String baseCode;
  final String targetCurrency;
  final double rate;
  final String flagUrl;
  final String displaySymbol;
  final String currencyName;

  CurrencyModel({
    required this.baseCode,
    required this.targetCurrency,
    required this.rate,
    required this.flagUrl,
    required this.displaySymbol,
    required this.currencyName,
  });
}

class CurrencyInfo {
  final String name;
  final String symbol;
  final String flag;

  const CurrencyInfo({
    required this.name,
    required this.symbol,
    required this.flag,
  });
}

final Map<String, CurrencyInfo> currencyData = {
  "USD": const CurrencyInfo(
    name: "US Dollar",
    symbol: "\$",
    flag: "https://flagcdn.com/w80/us.png",
  ),
  "EUR": const CurrencyInfo(
    name: "Euro",
    symbol: "€",
    flag: "https://flagcdn.com/w80/eu.png",
  ),
  "GBP": const CurrencyInfo(
    name: "British Pound",
    symbol: "£",
    flag: "https://flagcdn.com/w80/gb.png",
  ),
  "JPY": const CurrencyInfo(
    name: "Japanese Yen",
    symbol: "¥",
    flag: "https://flagcdn.com/w80/jp.png",
  ),
  "CAD": const CurrencyInfo(
    name: "Canadian Dollar",
    symbol: "\$",
    flag: "https://flagcdn.com/w80/ca.png",
  ),
  "AUD": const CurrencyInfo(
    name: "Australian Dollar",
    symbol: "\$",
    flag: "https://flagcdn.com/w80/au.png",
  ),
  "INR": const CurrencyInfo(
    name: "Indian Rupee",
    symbol: "₹",
    flag: "https://flagcdn.com/w80/in.png",
  ),
};

Future<List<CurrencyModel>> getCurrencies() async {
  const baseCurrency = "GBP";

  final url = Uri.parse("https://open.er-api.com/v6/latest/$baseCurrency");

  final response = await http.get(url).timeout(const Duration(seconds: 10));

  if (response.statusCode != 200) {
    throw Exception("Currency API error");
  }

  final data = jsonDecode(response.body);
  if (data is! Map<String, dynamic>) {
    throw const FormatException('Unexpected currency API response.');
  }

  if (data["result"] != "success") {
    throw Exception("API failed");
  }

  final rates = data["rates"];
  if (rates is! Map<String, dynamic>) {
    throw const FormatException('Currency API rates are missing.');
  }

  return rates.entries.map((entry) {
    final code = entry.key;

    final info =
        currencyData[code] ??
        CurrencyInfo(
          name: code,
          symbol: code,
          flag: "https://flagcdn.com/w80/un.png",
        );

    final value = entry.value;
    if (value is! num) {
      throw FormatException('Invalid rate for $code.');
    }

    return CurrencyModel(
      baseCode: baseCurrency,
      targetCurrency: code,
      rate: value.toDouble(),
      flagUrl: info.flag,
      displaySymbol: info.symbol,
      currencyName: info.name,
    );
  }).toList();
}
