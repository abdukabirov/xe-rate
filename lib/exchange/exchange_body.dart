import 'package:currency_picker/currency_picker.dart';
import 'package:flutter/material.dart';
import 'package:x_rate/api/currency_api.dart';
import 'package:x_rate/api/exchange_api.dart';
import 'package:x_rate/currency/currency_flag.dart';

class ExchangeBody extends StatefulWidget {
  const ExchangeBody({super.key, this.api = const ExchangeAPI()});

  final ExchangeAPI api;

  @override
  ExchangeBodyState createState() => ExchangeBodyState();
}

class ExchangeBodyState extends State<ExchangeBody> {
  String fromCurrency = 'GBP';
  String toCurrency = 'EUR';
  final _amountController = TextEditingController();
  String result = '';
  int _requestId = 0;
  bool _loading = false;
  bool _invalidAmount = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _invalidateResult() {
    _requestId++;
    result = '';
    _loading = false;
    _invalidAmount = false;
  }

  void _openCurrencyPicker(bool isFromCurrency) {
    showCurrencyPicker(
      context: context,
      showFlag: true,
      showCurrencyName: true,
      showCurrencyCode: true,
      onSelect: (Currency currency) {
        if (!mounted) return;
        setState(() {
          _invalidateResult();
          if (isFromCurrency) {
            fromCurrency = currency.code;
          } else {
            toCurrency = currency.code;
          }
        });
      },
    );
  }

  void _switchCurrencies() {
    setState(() {
      _invalidateResult();
      final temp = fromCurrency;
      fromCurrency = toCurrency;
      toCurrency = temp;
    });
  }

  Future<void> convertCurrency() async {
    final requestId = ++_requestId;
    final amount = double.tryParse(_amountController.text);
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
    try {
      conversionResult = await widget.api.convertCurrency(
        fromCurrency,
        toCurrency,
        amount,
      );
    } catch (_) {
      conversionResult = ExchangeAPI.requestError;
    }

    if (!mounted || requestId != _requestId) return;
    setState(() {
      result = conversionResult;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isConverted = result.endsWith(' $toCurrency');

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Currency converter',
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: 20),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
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
                        style: theme.textTheme.titleLarge,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) {
                          if (!_loading) convertCurrency();
                        },
                        onChanged: (_) => setState(_invalidateResult),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _selector(
                              context,
                              'From',
                              fromCurrency,
                              true,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: IconButton.filledTonal(
                              tooltip: 'Swap currencies',
                              onPressed: _switchCurrencies,
                              icon: AnimatedSwitcher(
                                duration: _motionDuration(context),
                                child: Icon(
                                  Icons.swap_horiz_rounded,
                                  key: ValueKey(fromCurrency),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: _selector(context, 'To', toCurrency, false),
                          ),
                        ],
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
                    ],
                  ),
                ),
              ),
              if (result.isNotEmpty) ...[
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: isConverted
                          ? colors.surfaceContainerHighest
                          : colors.errorContainer,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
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
                                : theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onErrorContainer,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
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
                CurrencyFlag(url: currencyFlagUrl(code), width: 24),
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
