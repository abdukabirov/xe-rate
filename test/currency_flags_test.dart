import 'package:currency_picker/currency_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:x_rate/api/currency_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'mapped flags are bundled and shared currencies remain neutral',
    () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets().toSet();
      for (final currency in CurrencyService().getAll()) {
        final region = currencyFlagRegion(currency.code);
        if (region.isNotEmpty) {
          expect(
            assets,
            contains('packages/country_flags/res/si/$region.si'),
            reason: currency.code,
          );
        }
      }
      for (final code in ['XAF', 'XOF', 'XCD', 'XXX', 'UNKNOWN']) {
        expect(currencyFlagRegion(code), isEmpty);
      }
      expect(currencyFlagRegion(' eur '), 'eu');
    },
  );
}
