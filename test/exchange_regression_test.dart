import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_rate/api/exchange_api.dart';
import 'package:x_rate/exchange/exchange_body.dart';

class _PendingExchange implements ExchangeAPI {
  @override
  bool get usesReferenceRates => false;

  @override
  Future<ReferenceQuote> referenceQuote(
    String from,
    String to,
    double amount,
  ) => throw UnsupportedError('Not used by this fixture');

  @override
  Future<ReferenceQuote> refreshReferenceQuote(
    String from,
    String to,
    double amount,
  ) => referenceQuote(from, to, amount);

  final requests = <Completer<String>>[];

  @override
  Future<PairConversion> convertPair(
    String from,
    String to,
    double amount,
  ) async => (
    result: await convertCurrency(from, to, amount),
    rate: null,
    updatedAt: null,
  );

  @override
  Future<String> convertCurrency(String from, String to, double amount) {
    final request = Completer<String>();
    requests.add(request);
    return request.future;
  }
}

Future<_PendingExchange> _openExchange(WidgetTester tester) async {
  final api = _PendingExchange();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: ExchangeBody(api: api)),
    ),
  );
  return api;
}

Future<void> _convert(WidgetTester tester, String amount) async {
  await tester.enterText(find.byType(TextField), amount);
  await tester.pump();
  await tester.tap(find.text('Convert'));
  await tester.pump();
}

void main() {
  testWidgets('shows the result immediately with reduced motion', (
    tester,
  ) async {
    final api = _PendingExchange();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(body: ExchangeBody(api: api)),
      ),
    );
    await _convert(tester, '10');
    api.requests.single.complete('11.00 EUR');
    await tester.pump();

    final transition = find.ancestor(
      of: find.text('11.00 EUR'),
      matching: find.byType(TweenAnimationBuilder<double>),
    );
    expect(
      tester.widget<TweenAnimationBuilder<double>>(transition).duration,
      Duration.zero,
    );
  });

  testWidgets('restores a saved conversion and reuses its inputs', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final api = await _openExchange(tester);
    await tester.tap(find.byTooltip('Swap currencies'));
    await tester.pumpAndSettle();
    await _convert(tester, '12.50');
    api.requests.single.complete('10.00 GBP');
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    final reopenedApi = await _openExchange(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recent conversions'));
    await tester.pumpAndSettle();
    final entry = find.text('12.50 EUR → GBP');
    await tester.ensureVisible(entry);
    expect(find.text('Previous result: 10.00 GBP'), findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '12.50',
    );
    expect(find.text('Enter amount in EUR'), findsOneWidget);
    expect(find.text('GBP'), findsOneWidget);
    expect(reopenedApi.requests, isEmpty);
    expect(find.text('Copy result'), findsNothing);
  });

  testWidgets('copies a successful conversion result', (tester) async {
    Object? copiedText;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = (call.arguments as Map)['text'];
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final api = await _openExchange(tester);
    expect(find.text('Copy result'), findsNothing);
    await _convert(tester, '10');
    api.requests.single.complete('11.00 EUR');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Copy result'));
    await tester.tap(find.text('Copy result'));
    await tester.pump();

    expect(copiedText, '11.00 EUR');
    expect(find.text('Result copied'), findsOneWidget);
  });

  testWidgets('invalid amounts show an inline error without calling the API', (
    tester,
  ) async {
    final api = await _openExchange(tester);
    await _convert(tester, '0');

    expect(find.text('Enter an amount greater than zero'), findsOneWidget);
    expect(api.requests, isEmpty);
  });

  testWidgets('editing and clearing amounts remove the displayed result', (
    tester,
  ) async {
    final api = await _openExchange(tester);
    await _convert(tester, '10');
    api.requests.single.complete('11.00 EUR');
    await tester.pump();
    expect(find.textContaining('11.00 EUR'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '20');
    await tester.pump();
    expect(find.textContaining('11.00 EUR'), findsNothing);

    await tester.tap(find.text('Convert'));
    api.requests.last.complete('22.00 EUR');
    await tester.pump();
    expect(find.textContaining('22.00 EUR'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pump();
    final input = tester.widget<EditableText>(find.byType(EditableText));
    expect(input.controller.text, isEmpty);
    expect(find.textContaining('22.00 EUR'), findsNothing);
  });

  testWidgets('a completed request cannot replace a newer conversion', (
    tester,
  ) async {
    final api = await _openExchange(tester);
    await _convert(tester, '10');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await _convert(tester, '20');
    expect(api.requests, hasLength(2));

    api.requests.last.complete('22.00 EUR');
    await tester.pump();
    api.requests.first.complete('11.00 EUR');
    await tester.pump();

    expect(find.textContaining('22.00 EUR'), findsOneWidget);
    expect(find.textContaining('11.00 EUR'), findsNothing);
  });

  testWidgets('switching currencies invalidates a pending conversion', (
    tester,
  ) async {
    final api = await _openExchange(tester);
    await _convert(tester, '10');
    await tester.tap(find.byIcon(Icons.swap_horiz_rounded));
    await tester.pump();
    api.requests.single.complete('11.00 EUR');
    await tester.pump();

    expect(find.text('Enter amount in EUR'), findsOneWidget);
    expect(find.textContaining('11.00 EUR'), findsNothing);
  });

  testWidgets('transport errors never expose raw exception text', (
    tester,
  ) async {
    final api = await _openExchange(tester);
    await _convert(tester, '10');
    api.requests.single.completeError(
      http.ClientException(
        'Connection failed',
        Uri.https('example.invalid', '/dummy-sensitive-path'),
      ),
    );
    await tester.pump();

    expect(
      find.textContaining('Unable to convert currency. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('dummy-sensitive-path'), findsNothing);
    expect(find.textContaining('ClientException'), findsNothing);
  });
}
