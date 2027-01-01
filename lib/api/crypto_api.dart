import 'package:dio/dio.dart';

typedef PricePoint = ({DateTime time, double price});

class CryptoModel {
  final String? id;
  final String name;
  final String? assetName;
  final double price;
  final String image;
  final double? percent;
  final double? change24h;
  final double? marketCap;
  final double? volume24h;
  final int? rank;

  CryptoModel({
    this.id,
    required this.name,
    this.assetName,
    required this.price,
    required this.image,
    required this.percent,
    this.change24h,
    this.marketCap,
    this.volume24h,
    this.rank,
  });
}

class Coins {
  final _history = <(String, int), (DateTime, Future<List<PricePoint>>)>{};
  final _pendingHistory = <(String, int), Future<List<PricePoint>>>{};
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 10),
    ),
  );

  Future<List<CryptoModel>> getCrypto() async {
    const url =
        'https://api.coingecko.com/api/v3/coins/markets'
        '?vs_currency=usd'
        '&order=market_cap_desc'
        '&per_page=100'
        '&page=1'
        '&sparkline=false'
        '&price_change_percentage=24h';

    final response = await _dio.get<Object?>(url);
    return parseMarkets(response.data);
  }

  Future<List<PricePoint>> getHistory(
    String id,
    int days, {
    bool refresh = false,
  }) {
    final key = (id, days);
    if (_pendingHistory[key] case final pending?) return pending;
    final now = DateTime.now();
    final existing = _history[key];
    if (!refresh &&
        existing != null &&
        now.difference(existing.$1).inMinutes < 5) {
      return existing.$2;
    }
    late final Future<List<PricePoint>> pending;
    pending = _requestHistory(id, days)
        .onError((error, stack) {
          if (_history[key]?.$2 == pending) _history.remove(key);
          Error.throwWithStackTrace(
            error ?? StateError('Price history failed'),
            stack,
          );
        })
        .whenComplete(() => _pendingHistory.remove(key));
    _pendingHistory[key] = pending;
    _history[key] = (now, pending);
    return pending;
  }

  Future<List<PricePoint>> _requestHistory(String id, int days) async {
    final response = await _dio.get<Object?>(
      'https://api.coingecko.com/api/v3/coins/${Uri.encodeComponent(id)}/market_chart',
      queryParameters: {'vs_currency': 'usd', 'days': days},
    );
    final payload = response.data;
    if (payload is! Map || payload['prices'] is! List) {
      throw const FormatException('Invalid price history');
    }
    final points = <PricePoint>[];
    for (final row in payload['prices'] as List) {
      if (row case [final num timestamp, final num price]
          when timestamp.isFinite &&
              timestamp >= 0 &&
              timestamp <= 8640000000000000 &&
              price.isFinite &&
              price >= 0) {
        points.add((
          time: DateTime.fromMillisecondsSinceEpoch(
            timestamp.toInt(),
            isUtc: true,
          ),
          price: price.toDouble(),
        ));
      }
    }
    points.sort((left, right) => left.time.compareTo(right.time));
    return points;
  }

  static List<CryptoModel> parseMarkets(Object? payload) {
    if (payload is! List) {
      throw const FormatException('Unexpected cryptocurrency response.');
    }

    final markets = <CryptoModel>[];
    for (final coin in payload) {
      if (coin is! Map) continue;
      final symbol = coin['symbol'];
      final price = coin['current_price'];
      if (symbol is! String ||
          symbol.isEmpty ||
          price is! num ||
          !price.isFinite) {
        continue;
      }

      final image = coin['image'];
      final assetName = coin['name'];
      final percent = coin['price_change_percentage_24h'];
      markets.add(
        CryptoModel(
          id: coin['id'] is String ? coin['id'] as String : null,
          change24h: _finite(coin['price_change_24h']),
          marketCap: _finite(coin['market_cap']),
          volume24h: _finite(coin['total_volume']),
          rank: coin['market_cap_rank'] is int
              ? coin['market_cap_rank'] as int
              : null,
          name: symbol.toUpperCase(),
          assetName: assetName is String && assetName.trim().isNotEmpty
              ? assetName.trim()
              : null,
          price: price.toDouble(),
          image: image is String ? image : '',
          percent: percent is num && percent.isFinite
              ? percent.toDouble()
              : null,
        ),
      );
    }
    if (payload.isNotEmpty && markets.isEmpty) {
      throw const FormatException('No valid cryptocurrency prices.');
    }
    return markets;
  }

  static double? _finite(Object? value) =>
      value is num && value.isFinite ? value.toDouble() : null;
}
