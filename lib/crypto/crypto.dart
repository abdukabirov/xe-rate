import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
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
    return Scaffold(
      appBar: AppBar(
        title: const Center(child: Text('XE')),
      ),
      body: SafeArea(
        child: CupertinoScrollbar(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: <Widget>[
              CupertinoSliverRefreshControl(
                onRefresh: refreshData,
              ),
              cryptoList == null && errorMessage != null
                  ? _buildErrorState()
                  : cryptoList == null
                      ? _buildSkeletonLoading()
                      : SliverPadding(
                          padding: const EdgeInsets.symmetric(vertical: 0),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (BuildContext context, int index) {
                                final crypto = cryptoList![index];
                                return CryptoBody(
                                  crypto: crypto,
                                );
                              },
                              childCount: cryptoList!.length,
                            ),
                          ),
                        ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSkeletonLoading() {
    return SliverToBoxAdapter(
      child: Column(
        children: List.generate(
          20,
          (index) => ListTile(
            leading: Shimmer.fromColors(
              baseColor: Colors.grey[400]!,
              highlightColor: Colors.grey[300]!,
              child: const CircleAvatar(
                backgroundColor: Colors.white54,
                radius: 25,
              ),
            ),
            title: Shimmer.fromColors(
              baseColor: Colors.grey[400]!,
              highlightColor: Colors.grey[300]!,
              child: Container(
                height: 20,
                color: Colors.white54,
              ),
            ),
            subtitle: Shimmer.fromColors(
              baseColor: Colors.grey[400]!,
              highlightColor: Colors.grey[300]!,
              child: Container(
                height: 13,
                color: Colors.white54,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 12),
            Text(errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            TextButton(
              onPressed: isRefreshing ? null : refreshData,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
