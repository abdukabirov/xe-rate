import 'package:currency_picker/currency_picker.dart';

import 'open_er.dart';

class CurrencyModel {
  final String baseCode;
  final String targetCurrency;
  final double rate;
  final String flagRegion;
  final String displaySymbol;
  final String currencyName;
  final DateTime? updatedAt;

  CurrencyModel({
    required this.baseCode,
    required this.targetCurrency,
    required this.rate,
    required this.flagRegion,
    required this.displaySymbol,
    required this.currencyName,
    this.updatedAt,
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
  "USD": const CurrencyInfo(name: "US Dollar", symbol: "\$", flag: "us"),
  "EUR": const CurrencyInfo(name: "Euro", symbol: "€", flag: "eu"),
  "GBP": const CurrencyInfo(name: "British Pound", symbol: "£", flag: "gb"),
  "JPY": const CurrencyInfo(name: "Japanese Yen", symbol: "¥", flag: "jp"),
  "CAD": const CurrencyInfo(name: "Canadian Dollar", symbol: "\$", flag: "ca"),
  "AUD": const CurrencyInfo(
    name: "Australian Dollar",
    symbol: "\$",
    flag: "au",
  ),
  "INR": const CurrencyInfo(name: "Indian Rupee", symbol: "₹", flag: "in"),
};

const _flagRegions = {
  'ANG': 'nl',
  'AWG': 'aw',
  'BAM': 'ba',
  'BBD': 'bb',
  'BIF': 'bi',
  'BMD': 'bm',
  'BND': 'bn',
  'BOB': 'bo',
  'BSD': 'bs',
  'BTN': 'bt',
  'BWP': 'bw',
  'BYN': 'by',
  'BZD': 'bz',
  'CDF': 'cd',
  'CRC': 'cr',
  'CUP': 'cu',
  'CVE': 'cv',
  'DJF': 'dj',
  'DOP': 'do',
  'DZD': 'dz',
  'ERN': 'er',
  'ETB': 'et',
  'FJD': 'fj',
  'GHS': 'gh',
  'GMD': 'gm',
  'GNF': 'gn',
  'GTQ': 'gt',
  'GYD': 'gy',
  'HNL': 'hn',
  'HRK': 'hr',
  'HTG': 'ht',
  'IQD': 'iq',
  'IRR': 'ir',
  'JMD': 'jm',
  'JOD': 'jo',
  'KGS': 'kg',
  'KHR': 'kh',
  'KMF': 'km',
  'KYD': 'ky',
  'LAK': 'la',
  'LBP': 'lb',
  'LKR': 'lk',
  'LRD': 'lr',
  'LSL': 'ls',
  'LYD': 'ly',
  'MDL': 'md',
  'MGA': 'mg',
  'MKD': 'mk',
  'MMK': 'mm',
  'MNT': 'mn',
  'MOP': 'mo',
  'MRU': 'mr',
  'MUR': 'mu',
  'MVR': 'mv',
  'MWK': 'mw',
  'MZN': 'mz',
  'NIO': 'ni',
  'NPR': 'np',
  'PGK': 'pg',
  'PYG': 'py',
  'RWF': 'rw',
  'SBD': 'sb',
  'SCR': 'sc',
  'SDG': 'sd',
  'SOS': 'so',
  'SRD': 'sr',
  'SSP': 'ss',
  'STN': 'st',
  'SYP': 'sy',
  'SZL': 'sz',
  'TJS': 'tj',
  'TMT': 'tm',
  'TND': 'tn',
  'TOP': 'to',
  'TTD': 'tt',
  'TZS': 'tz',
  'UGX': 'ug',
  'UYU': 'uy',
  'VES': 've',
  'VUV': 'vu',
  'WST': 'ws',
  'YER': 'ye',
  'ZMW': 'zm',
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

String currencyFlagRegion(String code) {
  final region = _flagRegions[code.trim().toUpperCase()];
  return region ?? '';
}

final _currencyService = CurrencyService();

Future<List<CurrencyModel>> getCurrencies({
  String baseCurrency = 'GBP',
  bool refresh = false,
}) async {
  final snapshot = await OpenEr.shared.latest(baseCurrency, refresh: refresh);
  return parseCurrencies(snapshot, baseCurrency: baseCurrency);
}

List<CurrencyModel> parseCurrencies(
  Object? payload, {
  String baseCurrency = 'GBP',
}) {
  if (payload is! Map<String, dynamic>) {
    throw const FormatException('Unexpected currency API response.');
  }

  if (payload['result'] != 'success') {
    throw const FormatException('Currency API request failed.');
  }
  if (payload['base_code'] != null && payload['base_code'] != baseCurrency) {
    throw const FormatException('Unexpected base currency.');
  }
  final timestamp = payload['time_last_update_unix'];
  final updatedAt = timestamp is int && timestamp > 0 && timestamp < 10000000000
      ? DateTime.fromMillisecondsSinceEpoch(timestamp * 1000, isUtc: true)
      : null;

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
        flagRegion: currencyFlagRegion(code),
        displaySymbol: info.symbol,
        currencyName: info.name,
        updatedAt: updatedAt,
      ),
    );
  }

  if (rates.isNotEmpty && currencies.isEmpty) {
    throw const FormatException('No valid currency rates were returned.');
  }

  return currencies;
}
