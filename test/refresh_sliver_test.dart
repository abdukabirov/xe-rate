import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:x_rate/theme/refresh_sliver.dart';

void main() {
  testWidgets('refresh shares the pending request until it completes', (
    tester,
  ) async {
    final request = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(
      CupertinoApp(
        home: RefreshScrollView(
          onRefresh: () {
            calls++;
            return request.future;
          },
          slivers: [const SliverToBoxAdapter(child: SizedBox(height: 800))],
        ),
      ),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(calls, 1);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pump();
    expect(calls, 1);
    request.complete();
    await tester.pumpAndSettle();
  });
}
