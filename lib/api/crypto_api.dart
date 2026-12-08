import 'package:dio/dio.dart';

class CryptoModel {
  final String name;
  final double price;
  final String image;
  final double percent;
  final bool isPriceIncreasing;

  CryptoModel({
    required this.name,
    required this.price,
    required this.image,
    required this.percent,
    required this.isPriceIncreasing,
  });
}

class Coins {
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 10),
    ),
  );

  Future<List<CryptoModel>> getCrypto() async {
    const url = 'https://api.coingecko.com/api/v3/coins/markets'
        '?vs_currency=usd'
        '&order=market_cap_desc'
        '&per_page=100'
        '&page=1'
        '&sparkline=false'
        '&price_change_percentage=24h';

    final response = await _dio.get<Object?>(url);
    final payload = response.data;
    if (payload is! List) {
      throw const FormatException('Unexpected cryptocurrency response.');
    }

    return payload.map<CryptoModel>((coin) {
      if (coin is! Map) {
        throw const FormatException('Invalid cryptocurrency item.');
      }

      final symbol = coin['symbol'];
      final currentPrice = coin['current_price'];
      final image = coin['image'];
      if (symbol is! String || currentPrice is! num || image is! String) {
        throw const FormatException('Invalid cryptocurrency fields.');
      }

      final rawPercent = coin['price_change_percentage_24h'];
      final percent = rawPercent is num ? rawPercent.toDouble() : 0.0;

      return CryptoModel(
        name: symbol.toUpperCase(),
        price: currentPrice.toDouble(),
        image: image,
        percent: percent,
        isPriceIncreasing: percent >= 0,
      );
    }).toList();
  }
}
