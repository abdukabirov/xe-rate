import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';

class CurrencyFlag extends StatelessWidget {
  const CurrencyFlag({super.key, required this.region, this.width = 44});

  final String region;
  final double width;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(Icons.language, size: width * .55);
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: width * .72,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: region.isEmpty
              ? fallback
              : CountryFlag.fromCountryCode(region, fallback: fallback),
        ),
      ),
    );
  }
}
