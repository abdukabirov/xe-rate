import 'package:flutter/material.dart';
import 'package:x_rate/api/currency_api.dart';

class CurrencyBody extends StatelessWidget {
  const CurrencyBody({super.key, required this.currency});

  final CurrencyModel currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      constraints: const BoxConstraints(minHeight: 76),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: theme.cardColor,
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 36,
            child: currency.flagUrl.isEmpty
                ? const Icon(Icons.language)
                : Image.network(
                    currency.flagUrl,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const Icon(Icons.language),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(currency.targetCurrency, style: theme.textTheme.bodyLarge),
                Text(
                  currency.currencyName,
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${currency.rate.toStringAsFixed(2)} ${currency.displaySymbol}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Text(
                  '1 ${currency.baseCode}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
