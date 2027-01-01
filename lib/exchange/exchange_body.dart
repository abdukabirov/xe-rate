import 'package:x_rate/currency/currency_picker_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_rate/api/currency_api.dart';
import 'package:x_rate/api/exchange_api.dart';
import 'package:x_rate/currency/currency_flag.dart';
import 'package:x_rate/theme/refresh_sliver.dart';

import 'conversion_history_entry.dart';

class ExchangeBody extends StatefulWidget {
  const ExchangeBody({
    super.key,
    this.api = const ExchangeAPI(),
    this.requestedPair,
  });

  final ExchangeAPI api;
  final (String, String, int)? requestedPair;

  @override
  ExchangeBodyState createState() => ExchangeBodyState();
}

class ExchangeBodyState extends State<ExchangeBody> {
  static const _historyKey = 'exchange.conversionHistory';
  static const _historyLimit = 10;

  String fromCurrency = 'GBP';
  String toCurrency = 'EUR';
  final _amountController = TextEditingController();
  final _scrollController = ScrollController();
  String result = '';
  ReferenceQuote? _referenceQuote;
  PairConversion? _pairQuote;
  int _requestId = 0;
  bool _loading = false;
  bool _invalidAmount = false;
  double? _refreshedRate;
  List<ConversionHistoryEntry> _history = [];
  late final Future<SharedPreferences?> _historyReady;
  Future<void> _historyWrites = Future.value();

  @override
  void initState() {
    super.initState();
    if (widget.requestedPair case (final from, final to, _)) {
      fromCurrency = from;
      toCurrency = to;
    }
    _historyReady = _loadHistory();
  }

  @override
  void didUpdateWidget(covariant ExchangeBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.requestedPair case (
      final from,
      final to,
      _,
    ) when widget.requestedPair != oldWidget.requestedPair) {
      _invalidateResult();
      fromCurrency = from;
      toCurrency = to;
    }
  }

  Future<SharedPreferences?> _loadHistory() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final stored = preferences.getStringList(_historyKey) ?? [];
      final entries = [
        ..._history,
        ...stored
            .map(ConversionHistoryEntry.decode)
            .whereType<ConversionHistoryEntry>()
            .where((entry) => !_history.any(entry.hasSameInput)),
      ].take(_historyLimit).toList();
      if (mounted) {
        setState(() => _history = entries);
      } else {
        _history = entries;
      }
      return preferences;
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveHistory() async {
    final preferences = await _historyReady;
    if (preferences == null) return;
    final entries = _history.map((entry) => entry.encode()).toList();
    _historyWrites = _historyWrites.then((_) async {
      try {
        await preferences.setStringList(_historyKey, entries);
      } catch (_) {
        // History remains available in this session if storage fails.
      }
    });
    await _historyWrites;
  }

  Future<void> _clearHistory() async {
    final clear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear conversion history?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear history'),
          ),
        ],
      ),
    );
    if (!mounted || clear != true) return;
    setState(() => _history = []);
    await _saveHistory();
  }

  void _reuseConversion(ConversionHistoryEntry entry) {
    setState(() {
      _invalidateResult();
      fromCurrency = entry.from;
      toCurrency = entry.to;
      _amountController.text = entry.amount;
    });
    final duration = _motionDuration(context);
    if (duration == Duration.zero) {
      _scrollController.jumpTo(0);
    } else {
      _scrollController.animateTo(0, duration: duration, curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _invalidateResult() {
    _requestId++;
    result = '';
    _referenceQuote = null;
    _pairQuote = null;
    _loading = false;
    _invalidAmount = false;
    _refreshedRate = null;
  }

  Future<void> _openCurrencyPicker(bool isFromCurrency) async {
    final currency = await pickCurrency(context);
    if (!mounted || currency == null) return;
    setState(() {
      _invalidateResult();
      if (isFromCurrency) {
        fromCurrency = currency.code;
      } else {
        toCurrency = currency.code;
      }
    });
  }

  void _switchCurrencies() {
    setState(() {
      _invalidateResult();
      final temp = fromCurrency;
      fromCurrency = toCurrency;
      toCurrency = temp;
    });
  }

  Future<void> _refresh() async {
    if (_loading) return;
    final amount = double.tryParse(_amountController.text.trim());
    if (amount != null && amount.isFinite && amount > 0) {
      await convertCurrency(recordHistory: false);
      return;
    }
    final id = ++_requestId;
    setState(() => _loading = true);
    try {
      final rate = widget.api.usesReferenceRates
          ? (await widget.api.refreshReferenceQuote(
              fromCurrency,
              toCurrency,
              1,
            )).rate
          : (await widget.api.convertPair(fromCurrency, toCurrency, 1)).rate;
      if (!mounted || id != _requestId) return;
      setState(() => _refreshedRate = rate);
      if (rate == null) throw StateError('Rate unavailable');
    } catch (_) {
      if (mounted && id == _requestId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not refresh the exchange rate.')),
        );
      }
    } finally {
      if (mounted && id == _requestId) setState(() => _loading = false);
    }
  }

  Future<void> convertCurrency({bool recordHistory = true}) async {
    final requestId = ++_requestId;
    final input = _amountController.text.trim();
    final amount = double.tryParse(input);
    if (amount == null || !amount.isFinite || amount <= 0) {
      setState(() {
        result = '';
        _invalidAmount = true;
        _loading = false;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      result = '';
      _invalidAmount = false;
      _loading = true;
    });
    String conversionResult;
    ReferenceQuote? quote;
    PairConversion? pairQuote;
    try {
      if (widget.api.usesReferenceRates) {
        quote = await (recordHistory
            ? widget.api.referenceQuote(fromCurrency, toCurrency, amount)
            : widget.api.refreshReferenceQuote(
                fromCurrency,
                toCurrency,
                amount,
              ));
        conversionResult = quote.result;
      } else {
        pairQuote = await widget.api.convertPair(
          fromCurrency,
          toCurrency,
          amount,
        );
        conversionResult = pairQuote.result;
      }
    } catch (_) {
      conversionResult = ExchangeAPI.requestError;
    }

    if (!mounted || requestId != _requestId) return;
    final success = conversionResult.endsWith(' $toCurrency');
    setState(() {
      result = conversionResult;
      _referenceQuote = quote;
      _pairQuote = pairQuote;
      _loading = false;
      if (success && recordHistory) {
        final entry = ConversionHistoryEntry(
          from: fromCurrency,
          to: toCurrency,
          amount: input,
          result: conversionResult,
        );
        _history = [
          entry,
          ..._history.where((previous) => !entry.hasSameInput(previous)),
        ].take(_historyLimit).toList();
      }
    });
    if (success && recordHistory) {
      await _saveHistory();
    }
  }

  Future<void> _copyResult() async {
    final value = result;
    var message = 'Result copied';
    try {
      await Clipboard.setData(ClipboardData(text: value));
    } on PlatformException {
      message = 'Could not copy result';
    }
    if (!mounted || result != value) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isConverted = result.endsWith(' $toCurrency');

    return CustomScrollView(
      controller: _scrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        RefreshSliver(onRefresh: _refresh),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CURRENCY TOOLS',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.primary,
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Currency converter',
                            style: theme.textTheme.displaySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (_refreshedRate case final rate?)
                      Text('1 $fromCurrency = $rate $toCurrency'),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final from = _selector(
                          context,
                          'From',
                          fromCurrency,
                          true,
                        );
                        final to = _selector(context, 'To', toCurrency, false);
                        final swap = IconButton.filledTonal(
                          tooltip: 'Swap currencies',
                          onPressed: _switchCurrencies,
                          icon: const Icon(Icons.swap_horiz_rounded),
                        );
                        if (constraints.maxWidth < 300 ||
                            MediaQuery.textScalerOf(context).scale(16) > 24) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              from,
                              Center(child: swap),
                              to,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: from),
                            swap,
                            Expanded(child: to),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _amountController,
                      decoration: InputDecoration(
                        labelText: 'Amount',
                        hintText: 'Enter amount in $fromCurrency',
                        errorText: _invalidAmount
                            ? 'Enter an amount greater than zero'
                            : null,
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.clear),
                          tooltip: 'Clear amount',
                          onPressed: () {
                            _amountController.clear();
                            setState(_invalidateResult);
                          },
                        ),
                      ),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) {
                        if (!_loading) convertCurrency();
                      },
                      onChanged: (_) => setState(_invalidateResult),
                    ),
                    const SizedBox(height: 20),
                    result.isNotEmpty
                        ? TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: _motionDuration(context),
                            curve: Curves.easeOutCubic,
                            builder: (_, progress, child) =>
                                Transform.translate(
                                  offset: Offset(0, 6 * (1 - progress)),
                                  child: Opacity(
                                    opacity: progress,
                                    alwaysIncludeSemantics: true,
                                    child: child,
                                  ),
                                ),
                            child: Semantics(
                              liveRegion: true,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  color: isConverted
                                      ? colors.primaryContainer
                                      : colors.errorContainer,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (isConverted)
                                        Text(
                                          '${_amountController.text.trim()} $fromCurrency',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      Text(
                                        result,
                                        style: isConverted
                                            ? theme.textTheme.headlineMedium
                                                  ?.copyWith(
                                                    color: colors
                                                        .onPrimaryContainer,
                                                  )
                                            : theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    color:
                                                        colors.onErrorContainer,
                                                  ),
                                      ),
                                      if (isConverted)
                                        TextButton.icon(
                                          onPressed: _copyResult,
                                          icon: const Icon(Icons.copy_rounded),
                                          label: const Text('Copy result'),
                                        ),
                                      if (_referenceQuote
                                          case final quote?) ...[
                                        Text(
                                          '1 $fromCurrency = ${quote.rate} $toCurrency',
                                        ),
                                        Text(
                                          'Open ER reference rate · ${quote.updatedAt.toIso8601String().substring(0, 10)} UTC',
                                        ),
                                      ],
                                      if (_pairQuote case final pair?
                                          when isConverted) ...[
                                        if (pair.rate case final rate?)
                                          Text(
                                            '1 $fromCurrency = $rate $toCurrency',
                                          ),
                                        Text(
                                          pair.updatedAt == null
                                              ? 'ExchangeRate-API · update time unavailable'
                                              : 'ExchangeRate-API · ${pair.updatedAt!.toIso8601String().substring(0, 10)} UTC',
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'RESULT',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.primary,
                                    letterSpacing: 2,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _loading ? 'Calculating…' : '— $toCurrency',
                                  style: theme.textTheme.displaySmall,
                                ),
                              ],
                            ),
                          ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _loading ? null : convertCurrency,
                      child: _loading
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: 'Converting',
                              ),
                            )
                          : const Text('Convert'),
                    ),

                    if (_history.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('Recent conversions'),
                        children: [
                          for (final entry in _history)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${entry.amount} ${entry.from} → ${entry.to}',
                              ),
                              subtitle: Text(
                                'Previous result: ${entry.result}',
                              ),
                              trailing: const Icon(Icons.replay_rounded),
                              onTap: () => _reuseConversion(entry),
                            ),
                          TextButton(
                            onPressed: _clearHistory,
                            child: const Text('Clear history'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _selector(
    BuildContext context,
    String label,
    String code,
    bool isFrom,
  ) {
    final theme = Theme.of(context);
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 72),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      onPressed: () => _openCurrencyPicker(isFrom),
      child: Column(
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: _motionDuration(context),
            child: Column(
              key: ValueKey(code),
              children: [
                CurrencyFlag(region: currencyFlagRegion(code), width: 24),
                Text(
                  code,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Duration _motionDuration(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 150);
}
