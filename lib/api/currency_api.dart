import 'dart:convert';
import 'package:currency_picker/currency_picker.dart';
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

const _flagRegions = {
  'AED': 'ae',
  'AFN': 'af',
  'ALL': 'al',
  'AMD': 'am',
  'AOA': 'ao',
  'ARS': 'ar',
  'AUD': 'au',
  'AZN': 'az',
  'BDT': 'bd',
  'BGN': 'bg',
  'BHD': 'bh',
  'BRL': 'br',
  'CAD': 'ca',
  'CHF': 'ch',
  'CLP': 'cl',
  'CNY': 'cn',
  'COP': 'co',
  'CZK': 'cz',
  'DKK': 'dk',
  'EGP': 'eg',
  'EUR': 'eu',
  'GBP': 'gb',
  'GEL': 'ge',
  'HKD': 'hk',
  'HUF': 'hu',
  'IDR': 'id',
  'ILS': 'il',
  'INR': 'in',
  'ISK': 'is',
  'JPY': 'jp',
  'KES': 'ke',
  'KRW': 'kr',
  'KWD': 'kw',
  'KZT': 'kz',
  'MAD': 'ma',
  'MXN': 'mx',
  'MYR': 'my',
  'NGN': 'ng',
  'NOK': 'no',
  'NZD': 'nz',
  'OMR': 'om',
  'PEN': 'pe',
  'PHP': 'ph',
  'PKR': 'pk',
  'PLN': 'pl',
  'QAR': 'qa',
  'RON': 'ro',
  'RSD': 'rs',
  'RUB': 'ru',
  'SAR': 'sa',
  'SEK': 'se',
  'SGD': 'sg',
  'THB': 'th',
  'TRY': 'tr',
  'TWD': 'tw',
  'UAH': 'ua',
  'USD': 'us',
  'UZS': 'uz',
  'VND': 'vn',
  'ZAR': 'za',
};

String currencyFlagUrl(String code) {
  final region = _flagRegions[code];
  return region == null ? '' : 'https://flagcdn.com/w80/$region.png';
}

final _currencyService = CurrencyService();

Future<List<CurrencyModel>> getCurrencies() async {
  const baseCurrency = "GBP";

  final url = Uri.parse("https://open.er-api.com/v6/latest/$baseCurrency");

  final response = await http.get(url).timeout(const Duration(seconds: 10));

  if (response.statusCode != 200) {
    throw Exception("Currency API error");
  }

  return parseCurrencies(jsonDecode(response.body));
}

List<CurrencyModel> parseCurrencies(Object? payload) {
  const baseCurrency = 'GBP';

  if (payload is! Map<String, dynamic>) {
    throw const FormatException('Unexpected currency API response.');
  }

  if (payload['result'] != 'success') {
    throw const FormatException('Currency API request failed.');
  }

  final rates = payload['rates'];
  if (rates is! Map<String, dynamic>) {
    throw const FormatException('Currency API rates are missing.');
  }

  final currencies = <CurrencyModel>[];
  for (final entry in rates.entries) {
    final value = entry.value;
    if (value is! num || !value.isFinite || value <= 0) continue;

    final code = entry.key;
    final info =
        currencyData[code] ??
        CurrencyInfo(
          name: _currencyService.findByCode(code)?.name ?? code,
          symbol: code,
          flag: '',
        );

    currencies.add(
      CurrencyModel(
        baseCode: baseCurrency,
        targetCurrency: code,
        rate: value.toDouble(),
        flagUrl: currencyFlagUrl(code),
        displaySymbol: info.symbol,
        currencyName: info.name,
      ),
    );
  }

  if (rates.isNotEmpty && currencies.isEmpty) {
    throw const FormatException('No valid currency rates were returned.');
  }

  return currencies;
}
