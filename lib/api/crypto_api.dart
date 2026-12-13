import 'package:dio/dio.dart';

class CryptoModel {
  final String name;
  final String? assetName;
  final double price;
  final String image;
  final double? percent;

  CryptoModel({
    required this.name,
    this.assetName,
    required this.price,
    required this.image,
    required this.percent,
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
}
