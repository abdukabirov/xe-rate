import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_rate/xe_app.dart';

void main() {
  testWidgets('back from a detail leaves inactive tab roots intact', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const XchangeApp());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(NavigationDestination, 'Convert'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(NavigationDestination, 'Markets'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => const Scaffold(body: Text('Asset details')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.widgetWithText(NavigationDestination, 'Convert'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Currency converter'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps a detail route open when switching sections', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const XchangeApp());
    await tester.pump(const Duration(milliseconds: 300));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => const Scaffold(body: Text('Asset details')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Asset details'), findsOneWidget);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Convert'));
    await tester.pump();
    expect(find.text('Asset details').hitTestable(), findsNothing);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Markets'));
    await tester.pump();
    expect(find.text('Asset details').hitTestable(), findsOneWidget);
    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(navigator.canPop(), isFalse);
    expect(find.text('Asset details'), findsNothing);
  });

  testWidgets('keeps the conversion draft when visiting another tab', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const XchangeApp());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(NavigationDestination, 'Convert'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '42.50');
    await tester.tap(find.widgetWithText(NavigationDestination, 'Markets'));
    await tester.pump();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Convert'));
    await tester.pump();

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      '42.50',
    );
  });

  testWidgets('restores a saved dark theme when the app starts', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'isDarkMode': true});

    await tester.pumpWidget(const XchangeApp());
    await tester.pump(const Duration(milliseconds: 300));

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });

  testWidgets('the drawer toggle persists the theme across a restart', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const XchangeApp());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(NavigationDestination, 'Convert'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byType(EndDrawerButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump(const Duration(milliseconds: 300));

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('isDarkMode'), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const XchangeApp());
    await tester.pump(const Duration(milliseconds: 300));

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
