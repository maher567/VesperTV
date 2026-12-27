// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nox_iptv/services/sports_db_source.dart';

void main() {
  final url = Uri.https('fixture.invalid', '/scores');
  testWidgets('six concurrent starts then two queued starts four seconds apart',
      (tester) async {
    final starts = <String>[];
    final client = MockClient((request) async {
      starts.add(request.url.path);
      return http.Response('{}', 200);
    });
    addTearDown(client.close);
    final work = SportsDbSource.withTestQueue(
        tester.binding.clock.now,
        () => Future.wait(List.generate(
            8, (i) => SportsDbSource.get(client, url.resolve('/$i')))));
    await tester.pump();
    // Concurrent MockClient handlers can run in any order within the burst.
    expect(starts, unorderedEquals(['/0', '/1', '/2', '/3', '/4', '/5']));
    await tester.pump(const Duration(milliseconds: 3999));
    expect(starts, hasLength(6));
    await tester.pump(const Duration(milliseconds: 1));
    expect(starts.last, '/6');
    await tester.pump(const Duration(milliseconds: 3999));
    expect(starts, hasLength(7));
    await tester.pump(const Duration(milliseconds: 1));
    expect(starts.last, '/7');
    expect(await work, hasLength(8));
  });

  testWidgets('a late 429 stops queued starts and leaves another bucket usable',
      (tester) async {
    final gate = Completer<http.Response>();
    var calls = 0;
    final client = MockClient((_) async {
      if (++calls == 1) return gate.future;
      return http.Response('{}', 200);
    });
    addTearDown(client.close);
    final work = SportsDbSource.withTestQueue(
        tester.binding.clock.now,
        () => Future.wait(List.generate(8, (_) async {
              try {
                return (await SportsDbSource.get(client, url)).statusCode;
              } on Exception catch (e) {
                if (!e.toString().contains('rate limit')) rethrow;
                return -1;
              }
            })));
    await tester.pump();
    expect(calls, 6);
    await tester.pump(const Duration(seconds: 1));
    gate.complete(http.Response('', 429, headers: {'retry-after': '30'}));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(calls, 6);
    final results = await work;
    expect(results.take(6), unorderedEquals([429, 200, 200, 200, 200, 200]));
    expect(results.skip(6), [-1, -1]);
    final fresh = SportsDbSource.withTestQueue(
        tester.binding.clock.now, () => SportsDbSource.get(client, url));
    await tester.pump();
    expect((await fresh).statusCode, 200);
    expect(calls, 7);
  });
}
