import 'dart:convert';

import 'package:http/http.dart' as http;

typedef FxPoint = ({DateTime date, double rate});

class FxHistory {
  final _cache = <String, ({DateTime fetched, List<FxPoint> points})>{};
  final _pending = <String, Future<List<FxPoint>>>{};
  static final _code = RegExp(r'^[A-Z]{3}$');

  Future<List<FxPoint>> load(String base, String quote, int days) async {
    if (!_code.hasMatch(base) ||
        !_code.hasMatch(quote) ||
        days < 1 ||
        days > 365) {
      throw ArgumentError('Invalid pair or period');
    }
    final key = '$base/$quote/$days';
    final now = DateTime.now().toUtc();
    final cached = _cache[key];
    if (cached != null &&
        now.difference(cached.fetched) < const Duration(hours: 1)) {
      return cached.points;
    }
    final existing = _pending[key];
    if (existing != null) return existing;
    final request = _fetch(base, quote, days, now);
    _pending[key] = request;
    try {
      final points = await request;
      if (_cache.length >= 50) _cache.remove(_cache.keys.first);
      _cache[key] = (fetched: now, points: points);
      return points;
    } finally {
      _pending.remove(key);
    }
  }

  Future<List<FxPoint>> _fetch(
    String base,
    String quote,
    int days,
    DateTime now,
  ) async {
    final from = now
        .subtract(Duration(days: days))
        .toIso8601String()
        .substring(0, 10);
    final response = await http
        .get(
          Uri.https('api.frankfurter.dev', '/v2/rates', {
            'base': base,
            'quotes': quote,
            'from': from,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 404) return const [];
    if (response.statusCode != 200) throw StateError('History request failed');
    return parseFxHistory(jsonDecode(response.body), base, quote);
  }
}

List<FxPoint> parseFxHistory(Object? payload, String base, String quote) {
  if (payload is! List) throw const FormatException('Expected rate history');
  final dates = <DateTime, double>{};
  for (final entry in payload) {
    if (entry is! Map || entry['base'] != base || entry['quote'] != quote) {
      continue;
    }
    final dateText = entry['date'];
    final rate = entry['rate'];
    if (dateText is! String ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dateText) ||
        rate is! num ||
        !rate.isFinite ||
        rate <= 0) {
      continue;
    }
    final date = DateTime.tryParse('${dateText}T00:00:00Z');
    if (date == null || date.toIso8601String().substring(0, 10) != dateText) {
      continue;
    }
    dates[date] = rate.toDouble();
  }
  if (payload.isNotEmpty && dates.isEmpty) {
    throw const FormatException('Invalid rate history');
  }
  return List.unmodifiable(
    dates.entries.map((entry) => (date: entry.key, rate: entry.value)).toList()
      ..sort((a, b) => a.date.compareTo(b.date)),
  );
}
