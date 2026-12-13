import 'package:currency_picker/currency_picker.dart';
import 'package:flutter/material.dart';
import 'package:x_rate/api/exchange_api.dart';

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

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _invalidateResult() {
    _requestId++;
    result = '';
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
      setState(() => result = 'Please enter a valid amount');
      return;
    }

    setState(() => result = '');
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
    setState(() => result = conversionResult);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - 24).clamp(0.0, double.infinity),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              IntrinsicHeight(
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: _currencyCard(
                        fromCurrency,
                        () => _openCurrencyPicker(true),
                      ),
                    ),
                    GestureDetector(
                      onTap: _switchCurrencies,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5.0),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          transitionBuilder:
                              (Widget child, Animation<double> animation) {
                                return ScaleTransition(
                                  scale: animation,
                                  child: child,
                                );
                              },
                          child: Icon(
                            Icons.swap_horiz_rounded,
                            key: ValueKey<String>(fromCurrency + toCurrency),
                            size: 40.0,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _currencyCard(
                        toCurrency,
                        () => _openCurrencyPicker(false),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _amountController,
                decoration: InputDecoration(
                  labelText: 'Amount',
                  hintText: 'Enter amount in $fromCurrency',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear),
                    tooltip: 'Clear amount',
                    onPressed: () {
                      _amountController.clear();
                      setState(_invalidateResult);
                    },
                  ),
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(_invalidateResult),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: convertCurrency,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(50.0),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                ),
                child: Text('Convert', style: _actionLabelStyle(context)),
              ),
              const SizedBox(height: 20),
              Text(
                result,
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _currencyCard(String currencyCode, VoidCallback onTap) {
    return Card(
      elevation: 4.0,
      color: Theme.of(context).primaryColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12.0),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [Text(currencyCode, style: _actionLabelStyle(context))],
          ),
        ),
      ),
    );
  }

  TextStyle? _actionLabelStyle(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.bodyMedium?.copyWith(
      color: theme.brightness == Brightness.dark ? Colors.black : Colors.white,
    );
  }
}
