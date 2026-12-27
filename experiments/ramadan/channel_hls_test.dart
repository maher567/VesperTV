// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nox_iptv/screens/ramadan/channel_hls.dart';

void main() {
  testWidgets(
      'reject nonlocal and malformed HLS before player or segment access',
      (t) async {
    await t.pumpWidget(const SizedBox());
    final context = t.element(find.byType(SizedBox));
    final base = Uri.parse('http://127.0.0.1:8765');
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      expect(request.url, base.resolve('/live/v1/r27-c1/hls/index.m3u8'));
      return http.Response('#EXTM3U\nhttps://example.invalid/0.ts\n', 200,
          headers: {'content-type': 'application/vnd.apple.mpegurl'});
    });
    Future<void> reject(Uri origin, String id) => expectLater(
        stageChannelHls(
            context, client, origin, id, (_, __) async => fail('opened')),
        throwsFormatException);
    await reject(Uri.parse('https://example.invalid'), 'r27-c1');
    await reject(base, 'r27-c1/../x');
    expect(requests, 0);
    await t.runAsync(
        () => reject(base, 'r27-c1').timeout(const Duration(seconds: 10)));
    expect(requests, 1);
  });
}
