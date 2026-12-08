import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:x_rate/exchange/exchange_body.dart';

void main() {
  testWidgets('shows the default exchange currencies and can swap them', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ExchangeBody())),
    );

    expect(find.text('GBP'), findsOneWidget);
    expect(find.text('EUR'), findsOneWidget);
    expect(find.text('Enter amount in GBP'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.swap_horiz_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Enter amount in EUR'), findsOneWidget);
  });
}
