import '../theme/rate_watchlist.dart';
import 'package:flutter/material.dart';
import 'package:x_rate/api/crypto_api.dart';

import 'crypto_body.dart';

class Crypto extends StatefulWidget {
  final VoidCallback toggleTheme;
  final ThemeData theme;
  final Future<List<CryptoModel>> Function()? loadCoins;

  const Crypto({
    super.key,
    required this.toggleTheme,
    required this.theme,
    this.loadCoins,
  });

  @override
  State<Crypto> createState() => _CryptoState();
}

class _CryptoState extends State<Crypto> {
  List<CryptoModel>? cryptoList;
  bool isRefreshing = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    refreshData();
  }

  Future<void> loadCrypto() async {
    try {
      final fetchedCrypto = await (widget.loadCoins ?? Coins().getCrypto)();
      if (!mounted) return;

      setState(() {
        cryptoList = fetchedCrypto;
        errorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        errorMessage = 'Unable to load cryptocurrency prices.';
      });
    }
  }

  Future<void> refreshData() async {
    if (isRefreshing) return;
    setState(() {
      isRefreshing = true;
    });

    await loadCrypto();

    if (mounted) {
      setState(() {
        isRefreshing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return RateWatchlist(
      title: 'Crypto markets',
      valueHeading: 'Price / 24h',
      onRefresh: refreshData,
      isRefreshing: isRefreshing,
      error: errorMessage,
      itemCount: cryptoList?.length,
      itemBuilder: (_, index) => CryptoBody(crypto: cryptoList![index]),
    );
  }
}
