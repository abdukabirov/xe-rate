import 'package:flutter/material.dart';

class CurrencyFlag extends StatelessWidget {
  const CurrencyFlag({super.key, required this.url, this.width = 44});

  final String url;
  final double width;

  @override
  Widget build(BuildContext context) {
    const fallback = Icon(Icons.language, size: 21);
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: width * .72,
        child: url.isEmpty
            ? fallback
            : Image.network(
                url,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
