// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nox_iptv/screens/ramadan/channel_hls.dart';

http.Response manifest(int first) => http.Response(
    [
      '#EXTM3U',
      '#EXT-X-VERSION:3',
      '#EXT-X-TARGETDURATION:2',
      '#EXT-X-MEDIA-SEQUENCE:$first',
      '#EXT-X-DISCONTINUITY-SEQUENCE:$first',
      for (var i = first; i < first + 3; i++) ...[
        '#EXT-X-DISCONTINUITY',
        '#EXTINF:2.000,',
        '$i.ts'
      ],
      ''
    ].join('\n'),
    200,
    headers: {'content-type': 'application/vnd.apple.mpegurl'});

void main() {
  test(
      'window skips duplicate segments, rejects rollback and retries failed transfer',
      () async {
    var seq = 2;
    final requests = <String>[];
    final client = MockClient((request) async {
      final name = request.url.pathSegments.last;
      if (name == 'index.m3u8') return manifest(seq);
      requests.add(name);
      if (requests.length == 2) return http.Response('', 503);
      return http.Response.bytes([71, ...List.filled(187, 0)], 200,
          headers: {'content-type': 'video/mp2t'});
    });
    final probe =
        WindowProbe(client, Uri.parse('http://127.0.0.1:8765'), 'r27-c1');
    expect(await probe.poll(), 4);
    expect(await probe.poll(), 4);
    seq = 1;
    await expectLater(probe.poll(), throwsFormatException);
    seq = 3;
    await expectLater(probe.poll(), throwsFormatException);
    expect(await probe.poll(), 5);
    expect(requests, ['4.ts', '5.ts', '5.ts']);
    probe.close();
  });
  test('window rejects invalid origin, path, playlist, redirects and oversize',
      () async {
    final base = Uri.parse('http://127.0.0.1:8765');
    var requests = 0;
    final client = MockClient((request) async {
      expect(request.url, base.resolve('/live/v1/r27-c1/window/index.m3u8'));
      requests++;
      if (requests == 1) {
        return http.Response('', 302,
            headers: {'location': 'https://example.invalid/'});
      }
      return http.Response(
          requests == 2
              ? '#EXTM3U\n#EXT-X-MEDIA-SEQUENCE:1\nhttps://example.invalid/x.ts\n'
              : 'x' * 1025,
          200,
          headers: {'content-type': 'application/vnd.apple.mpegurl'});
    });
    expect(() => WindowProbe(client, base, '../r27-c1'), throwsFormatException);
    expect(
        () => WindowProbe(
            client, Uri.parse('https://example.invalid/'), 'r27-c1'),
        throwsFormatException);
    final probe = WindowProbe(client, base, 'r27-c1');
    for (var i = 0; i < 3; i++) {
      await expectLater(probe.poll(), throwsFormatException);
    }
    probe.close();
    expect(requests, 3);
  });

  test('window rejects overlap and discards pending response after close',
      () async {
    final gate = Completer<http.Response>();
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      return gate.future;
    });
    final probe =
        WindowProbe(client, Uri.parse('http://127.0.0.1:8765'), 'r27-c1');
    final pending = probe.poll();
    await expectLater(probe.poll(), throwsStateError);
    probe.close();
    gate.complete(manifest(0));
    await expectLater(pending, throwsFormatException);
    await expectLater(probe.poll(), throwsStateError);
    expect(requests, 1);
  });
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
