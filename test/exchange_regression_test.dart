import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:x_rate/api/exchange_api.dart';
import 'package:x_rate/exchange/exchange_body.dart';

class _PendingExchange implements ExchangeAPI {
  final requests = <Completer<String>>[];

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
