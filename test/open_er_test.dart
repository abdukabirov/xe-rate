import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:x_rate/api/open_er.dart';

void main() {
  test('shares requests and expires snapshots at the next update', () async {
    var now = DateTime.utc(2026, 1, 1);
    final next =
        now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
    var requests = 0;
    final source = OpenEr(
      clock: () => now,
      client: MockClient((request) async {
        requests++;
        expect(request.url.path, '/v6/latest/GBP');
        return http.Response(
          '{"result":"success","base_code":"GBP","rates":{"EUR":1.2},'
          '"time_next_update_unix":$next}',
          200,
        );
      }),
    );
    await Future.wait([source.latest('GBP'), source.latest('GBP')]);
    await source.latest('GBP');
    expect(requests, 1);
    await Future.wait([
      source.latest('GBP', refresh: true),
      source.latest('GBP', refresh: true),
    ]);
    expect(requests, 2);
    now = now.add(const Duration(hours: 1));
    await source.latest('GBP');
    expect(requests, 3);
  });
}
