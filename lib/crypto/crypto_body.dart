import 'package:flutter/material.dart';

import '../api/crypto_api.dart';

class CryptoBody extends StatelessWidget {
  const CryptoBody({super.key, required this.crypto});

  final CryptoModel crypto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = crypto.percent;
    final changeColor = change == null
        ? null
        : change >= 0
        ? Colors.green
        : Colors.red;

    return Container(
      constraints: const BoxConstraints(minHeight: 76),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: theme.cardColor,
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: crypto.image.isEmpty
                ? _tickerFallback()
                : Image.network(
                    crypto.image,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) =>
                        _tickerFallback(),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              crypto.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyLarge,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    _formatPrice(crypto.price),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    change == null ? '—' : '${change.toStringAsFixed(2)}%',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: changeColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatPrice(double price) {
    if (price >= 1000000) return '\$${(price / 1000000).toStringAsFixed(2)}M';
    if (price >= 1000) return '\$${(price / 1000).toStringAsFixed(2)}K';
    if (price >= 1) return '\$${price.toStringAsFixed(2)}';
    if (price > 0 && price < 0.000001) {
      return '\$${price.toStringAsExponential(2)}';
    }
    return '\$${price.toStringAsFixed(price < 0.01 ? 6 : 4)}';
  }

  Widget _tickerFallback() {
    return CircleAvatar(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: FittedBox(child: Text(crypto.name)),
      ),
    );
  }
}
