import 'package:flutter_test/flutter_test.dart';
import 'package:x_rate/api/fx_history.dart';

void main() {
  test('sorts matching daily rates and skips invalid observations', () {
    final points = parseFxHistory(
      [
        {'date': '2026-01-03', 'base': 'GBP', 'quote': 'EUR', 'rate': 1.2},
        {'date': '2026-01-01', 'base': 'GBP', 'quote': 'EUR', 'rate': 1.1},
        {'date': '2026-01-02', 'base': 'GBP', 'quote': 'USD', 'rate': 1.3},
        {'date': '2026-02-31', 'base': 'GBP', 'quote': 'EUR', 'rate': 1.1},
        {'date': '2026-01-02', 'base': 'GBP', 'quote': 'EUR', 'rate': 0},
      ],
      'GBP',
      'EUR',
    );
    expect(points, [
      (date: DateTime.utc(2026, 1, 1), rate: 1.1),
      (date: DateTime.utc(2026, 1, 3), rate: 1.2),
    ]);
  });

  test('distinguishes an empty series from a malformed response', () {
    expect(parseFxHistory([], 'GBP', 'EUR'), isEmpty);
    expect(() => parseFxHistory([{}], 'GBP', 'EUR'), throwsFormatException);
  });
}
