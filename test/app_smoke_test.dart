import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:x_rate/exchange/exchange_body.dart';
import 'package:x_rate/theme/theme.dart';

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
    final selectors = find.byType(OutlinedButton);
    expect(tester.getSize(selectors.first).width, greaterThan(140));
    expect(
      tester.getSize(selectors.first).width,
      tester.getSize(selectors.last).width,
    );

    await tester.tap(find.byIcon(Icons.swap_horiz_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Enter amount in EUR'), findsOneWidget);
  });

  for (final theme in [lightTheme, darkTheme]) {
    testWidgets(
      'converter reflows with large text in ${theme.brightness.name}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        for (final width in [360.0, 411.0, 768.0, 1024.0]) {
          tester.view.physicalSize = Size(width, 420);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: const Scaffold(body: ExchangeBody()),
            ),
          );
          await tester.ensureVisible(find.text('Convert'));
          await tester.pump();
          expect(find.byTooltip('Swap currencies'), findsOneWidget);
          expect(find.text('Convert').hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  }
}
