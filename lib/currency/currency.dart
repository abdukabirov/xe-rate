import '../theme/rate_watchlist.dart';
import 'package:flutter/material.dart';
import 'package:x_rate/api/currency_api.dart'; // Import currency API file

import 'currency_body.dart';

class Currency extends StatefulWidget {
  final VoidCallback toggleTheme;
  final ThemeData theme;

  const Currency({super.key, required this.toggleTheme, required this.theme});

  @override
  CurrencyState createState() => CurrencyState();
}

class CurrencyState extends State<Currency> {
  List<CurrencyModel>? currencyList;
  bool isRefreshing = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    loadCurrency();
  }

  Future<void> loadCurrency() async {
    try {
      final fetchedCurrencies = await getCurrencies();

      if (!mounted) return;
      setState(() {
        currencyList = fetchedCurrencies;
        errorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorMessage = 'Unable to load currency rates.';
      });
    }
  }

  Future<void> refreshData() async {
    if (isRefreshing) return;
    setState(() {
      isRefreshing = true;
    });

    await loadCurrency();

    if (mounted) {
      setState(() {
        isRefreshing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return RateWatchlist(
      title: 'Currency rates',
      valueHeading: 'Per 1 GBP',
      onRefresh: refreshData,
      isRefreshing: isRefreshing,
      error: errorMessage,
      itemCount: currencyList?.length,
      itemBuilder: (_, index) => CurrencyBody(currency: currencyList![index]),
    );
  }
}
