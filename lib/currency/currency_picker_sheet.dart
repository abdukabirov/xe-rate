import 'package:currency_picker/currency_picker.dart';
import 'package:flutter/material.dart';
import 'package:x_rate/api/currency_api.dart';

import 'currency_flag.dart';

Future<Currency?> pickCurrency(BuildContext context) {
  return showModalBottomSheet<Currency>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _CurrencyPickerSheet(),
  );
}

class _CurrencyPickerSheet extends StatefulWidget {
  const _CurrencyPickerSheet();

  @override
  State<_CurrencyPickerSheet> createState() => _CurrencyPickerSheetState();
}

class _CurrencyPickerSheetState extends State<_CurrencyPickerSheet> {
  final _currencies = CurrencyService().getAll();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final matches = _currencies
        .where(
          (currency) => '${currency.code} ${currency.name}'
              .toLowerCase()
              .contains(_query),
        )
        .toList();
    return FractionallySizedBox(
      heightFactor: .85,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: const InputDecoration(
                labelText: 'Search currencies',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: matches.isEmpty
                ? const Center(child: Text('No currencies found'))
                : ListView.builder(
                    itemCount: matches.length,
                    itemBuilder: (context, index) {
                      final currency = matches[index];
                      return ListTile(
                        leading: CurrencyFlag(
                          region: currencyFlagRegion(currency.code),
                        ),
                        title: Text(currency.code),
                        subtitle: Text(currency.name),
                        onTap: () => Navigator.pop(context, currency),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
