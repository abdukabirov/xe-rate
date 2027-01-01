import '../theme/rate_watchlist.dart';
import 'package:flutter/material.dart';
import 'package:x_rate/api/crypto_api.dart';
import 'package:x_rate/exchange/sidebar.dart';

import 'crypto_body.dart';
import 'asset_detail.dart';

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
  final _coins = Coins();
  int _marketMode = 0;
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
      final fetchedCrypto = await (widget.loadCoins ?? _coins.getCrypto)();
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
    final markets = cryptoList ?? [];
    final visible = switch (_marketMode) {
      1 =>
        markets.where((asset) => (asset.percent ?? 0) > 0).toList()
          ..sort((a, b) => b.percent!.compareTo(a.percent!)),
      2 =>
        markets.where((asset) => (asset.percent ?? 0) < 0).toList()
          ..sort((a, b) => a.percent!.compareTo(b.percent!)),
      _ => markets,
    };
    return RateWatchlist(
      title: 'Crypto markets',
      settings: Sidebar(toggleTheme: widget.toggleTheme),
      valueHeading: 'Price / 24h',
      onRefresh: refreshData,
      isRefreshing: isRefreshing,
      error: errorMessage,
      itemCount: cryptoList == null ? null : visible.length,
      controls: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(
          spacing: 8,
          children: [
            for (final (index, label) in [
              'Market',
              'Gainers',
              'Losers',
            ].indexed)
              ChoiceChip(
                label: Text(label),
                selected: _marketMode == index,
                onSelected: (_) => setState(() => _marketMode = index),
              ),
          ],
        ),
      ),
      emptyMessage: _marketMode == 0
          ? 'No rates available.'
          : 'No assets moved in this direction.',
      favoritesKey: 'favoriteCrypto',
      itemId: (index) {
        final coin = visible[index];
        return coin.id ?? '${coin.name}:${coin.assetName ?? ''}';
      },
      searchLabel: (index) {
        final coin = visible[index];
        return '${coin.name} ${coin.assetName ?? ''}';
      },
      itemBuilder: (_, index) => CryptoBody(crypto: visible[index]),
      openItem: (context, index, favorite, toggleFavorite) {
        final asset = visible[index];
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AssetDetail(
              asset: asset,
              favorite: favorite,
              toggleFavorite: toggleFavorite,
              loadHistory: (days) => asset.id == null
                  ? Future.value(const <PricePoint>[])
                  : _coins.getHistory(asset.id!, days),
              refreshHistory: (days) => asset.id == null
                  ? Future.value(const <PricePoint>[])
                  : _coins.getHistory(asset.id!, days, refresh: true),
              reloadAsset: () async {
                final coins = await (widget.loadCoins ?? _coins.getCrypto)();
                return coins
                    .where((coin) => coin.id == asset.id && asset.id != null)
                    .firstOrNull;
              },
            ),
          ),
        );
      },
    );
  }
}
