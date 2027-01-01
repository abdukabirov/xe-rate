import 'package:x_rate/theme/refresh_sliver.dart';
import 'currency_flag.dart';
import 'currency_picker_sheet.dart';
import 'package:flutter/material.dart';
import 'package:x_rate/exchange/sidebar.dart';
import 'package:x_rate/theme/rates_skeleton.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_rate/api/currency_api.dart';
import 'package:x_rate/api/fx_history.dart';

import 'currency_pair_page.dart';

class Currency extends StatefulWidget {
  final VoidCallback toggleTheme;
  final ThemeData theme;
  final void Function(String base, String quote)? onConvert;

  const Currency({
    super.key,
    required this.toggleTheme,
    required this.theme,
    this.onConvert,
  });

  @override
  CurrencyState createState() => CurrencyState();
}

class CurrencyState extends State<Currency> {
  final _history = FxHistory();
  final _search = TextEditingController();
  final _cache = <String, (DateTime, List<CurrencyModel>)>{};
  SharedPreferences? _preferences;
  Set<String> _favorites = {};
  List<CurrencyModel>? _rates;
  String _base = 'GBP';
  bool _loading = false;
  bool _error = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _restoreFavorites();
  }

  Future<void> _restoreFavorites() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved =
          preferences.getStringList('favoriteCurrencyPairs') ??
          (preferences.getStringList('favoriteCurrencies') ?? [])
              .map((code) => 'GBP/$code')
              .toList();
      if (!mounted) return;
      setState(() {
        _preferences = preferences;
        _favorites = saved.toSet();
      });
    } catch (_) {
      // The rates remain available if local storage is unavailable.
    }
  }

  Future<void> _load({bool refresh = false}) async {
    final base = _base;
    final id = ++_request;
    final cached = _cache[base];
    if (!refresh &&
        cached != null &&
        DateTime.now().difference(cached.$1) < const Duration(hours: 1)) {
      setState(() {
        _rates = cached.$2;
        _loading = false;
        _error = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final rates = await getCurrencies(baseCurrency: base, refresh: refresh);
      if (!mounted || id != _request) return;
      if (_cache.length >= 10) _cache.remove(_cache.keys.first);
      _cache[base] = (DateTime.now(), rates);
      setState(() => _rates = rates);
    } catch (_) {
      if (mounted && id == _request) setState(() => _error = true);
    } finally {
      if (mounted && id == _request) setState(() => _loading = false);
    }
  }

  Future<bool> _toggle(CurrencyModel pair) async {
    final preferences = _preferences;
    if (preferences == null) return false;
    final key = '${pair.baseCode}/${pair.targetCurrency}';
    final updated = {..._favorites};
    if (!updated.remove(key)) updated.add(key);
    try {
      if (!await preferences.setStringList(
        'favoriteCurrencyPairs',
        updated.toList(),
      )) {
        return false;
      }
      if (mounted) setState(() => _favorites = updated);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _open(CurrencyModel rate) async {
    FocusScope.of(context).unfocus();
    final reduce = MediaQuery.disableAnimationsOf(context);
    final convert = await Navigator.of(context).push<bool>(
      PageRouteBuilder(
        transitionDuration: reduce
            ? Duration.zero
            : const Duration(milliseconds: 220),
        reverseTransitionDuration: reduce
            ? Duration.zero
            : const Duration(milliseconds: 180),
        pageBuilder: (_, _, _) => CurrencyPairPage(
          pair: rate,
          history: _history,
          favorite: _favorites.contains(
            '${rate.baseCode}/${rate.targetCurrency}',
          ),
          onToggleFavorite: _preferences == null ? null : () => _toggle(rate),
          canConvert: widget.onConvert != null,
        ),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
    if (mounted && convert == true) {
      widget.onConvert?.call(rate.baseCode, rate.targetCurrency);
    }
  }

  Future<void> _pickBase() async {
    final currency = await pickCurrency(context);
    if (!mounted || currency == null || currency.code == _base) return;
    setState(() {
      _base = currency.code;
      _rates = _cache[_base]?.$2;
    });
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    final rates = (_rates ?? [])
        .where((rate) => rate.targetCurrency != _base)
        .toList();
    final matches = rates
        .where(
          (rate) => '${rate.targetCurrency} ${rate.currencyName}'
              .toLowerCase()
              .contains(query),
        )
        .toList();
    final updatedAt = rates.firstOrNull?.updatedAt;
    final saved = rates
        .where((rate) => _favorites.contains('$_base/${rate.targetCurrency}'))
        .toList();
    final quick = saved.isEmpty
        ? rates
              .where(
                (r) => const {
                  'USD',
                  'EUR',
                  'GBP',
                  'JPY',
                  'CHF',
                }.contains(r.targetCurrency),
              )
              .take(3)
        : saved;
    return Scaffold(
      appBar: AppBar(title: const Text('Rates')),
      endDrawer: Sidebar(toggleTheme: widget.toggleTheme),
      body: RefreshScrollView(
        onRefresh: () => _load(refresh: true),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList.list(
              children: [
                Text(
                  'FOREIGN EXCHANGE',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Rates', style: theme.textTheme.displaySmall),
                const SizedBox(height: 20),
                Material(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _pickBase,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          CurrencyFlag(region: currencyFlagRegion(_base)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Base currency',
                                  style: theme.textTheme.labelMedium,
                                ),
                                Text(
                                  _base,
                                  style: theme.textTheme.headlineMedium,
                                ),
                                if (updatedAt != null)
                                  Text('Updated ${fxDate(updatedAt)}'),
                              ],
                            ),
                          ),
                          const Icon(Icons.unfold_more_rounded),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Search currencies',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => setState(_search.clear),
                            icon: const Icon(Icons.clear),
                          ),
                  ),
                ),
                if (_loading && rates.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: RatesSkeleton(),
                  ),
                if (_error)
                  ListTile(
                    title: Text(
                      rates.isEmpty
                          ? 'Rates unavailable'
                          : 'Showing last loaded rates',
                    ),
                    trailing: TextButton(
                      onPressed: () => _load(refresh: true),
                      child: const Text('Retry'),
                    ),
                  ),
                if (query.isEmpty && quick.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    saved.isEmpty ? 'Common pairs' : 'Saved pairs',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: quick
                        .map(
                          (pair) => ActionChip(
                            label: Text('$_base / ${pair.targetCurrency}'),
                            onPressed: () => _open(pair),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 24),
                if (matches.isNotEmpty)
                  Text(
                    query.isEmpty ? 'All currencies' : 'Search results',
                    style: theme.textTheme.titleLarge,
                  ),
                if (!_loading && !_error && matches.isEmpty)
                  Text(
                    query.isEmpty
                        ? 'No rates available.'
                        : 'No currencies match your search.',
                  ),
              ],
            ),
          ),
          SliverList.builder(
            itemCount: matches.length,
            itemBuilder: (_, index) {
              final rate = matches[index];
              final favorite = _favorites.contains(
                '$_base/${rate.targetCurrency}',
              );
              return ListTile(
                leading: CurrencyFlag(region: rate.flagRegion),
                title: Text(rate.currencyName),
                subtitle: Text(rate.targetCurrency),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatFx(rate.rate),
                      style: theme.textTheme.titleMedium,
                    ),
                    if (favorite)
                      const Padding(
                        padding: EdgeInsetsDirectional.only(start: 8),
                        child: Icon(Icons.star, size: 16),
                      ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () => _open(rate),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}
