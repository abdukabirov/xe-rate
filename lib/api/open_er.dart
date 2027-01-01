import 'dart:convert';

import 'package:http/http.dart' as http;

/// Shares a dated Open ER snapshot between the rates catalogue and converter.
class OpenEr {
  OpenEr({http.Client? client, DateTime Function()? clock})
    : _get = client?.get ?? http.get,
      _clock = clock ?? DateTime.now;

  static final shared = OpenEr();

  final Future<http.Response> Function(Uri) _get;
  final DateTime Function() _clock;
  final _cache = <String, (DateTime, Map<String, dynamic>)>{};
  final _pending = <String, Future<Map<String, dynamic>>>{};

  Future<Map<String, dynamic>> latest(String base, {bool refresh = false}) {
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(base)) {
      throw ArgumentError.value(base, 'base');
    }
    final now = _clock();
    _cache.removeWhere((_, entry) => !entry.$1.isAfter(now));
    if (!refresh) {
      if (_cache[base] case (_, final snapshot)) return Future.value(snapshot);
    }
    return _pending.putIfAbsent(base, () => _fetch(base));
  }

  Future<Map<String, dynamic>> _fetch(String base) async {
    try {
      final response = await _get(
        Uri.https('open.er-api.com', '/v6/latest/$base'),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        throw const FormatException('Rate unavailable');
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic> ||
          data['result'] != 'success' ||
          data['base_code'] != base ||
          data['rates'] is! Map<String, dynamic>) {
        throw const FormatException('Invalid reference-rate response');
      }
      final next = data['time_next_update_unix'];
      if (next is int && next > 0 && next < 10000000000) {
        final expiry = DateTime.fromMillisecondsSinceEpoch(
          next * 1000,
          isUtc: true,
        );
        if (expiry.isAfter(_clock())) _cache[base] = (expiry, data);
      }
      return data;
    } finally {
      _pending.remove(base);
    }
  }
}
