// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nox_iptv/screens/ramadan/clip_player.dart';

void main() {
  final uri = Uri.parse('http://127.0.0.1/media/r27-e1.mp4');
  final data = [0, 0, 0, 12, ...'ftypisom'.codeUnits];

  Future<void> transfer(http.Client client) async {
    final dir = await Directory.systemTemp.createTemp();
    try {
      final output = await File('${dir.path}/test').open(mode: FileMode.write);
      try {
        await copyPreviewRanges(client, uri, output);
        expect(await output.length(), data.length);
      } finally {
        await output.close();
      }
    } finally {
      await dir.delete(recursive: true);
    }
  }

  test('accept split signature and a short final window', () async {
    await transfer(MockClient.streaming((req, _) async {
      expect(req.headers['Range'], 'bytes=0-65535');
      return http.StreamedResponse(
          Stream.fromIterable([data.sublist(0, 6), data.sublist(6)]), 206,
          contentLength: 12,
          headers: {
            'content-type': 'video/mp4',
            'content-range': 'bytes 0-11/12'
          });
    }));
  });

  test('reject ignored, displaced, oversized, truncated or invalid media',
      () async {
    for (final (code, span, body) in [
      (200, '0-11/12', data),
      (206, '1-11/12', data),
      (206, '0-65535/1638401', data),
      (206, '0-11/12', data.sublist(0, 10)),
      (206, '0-11/12', List.filled(12, 0)),
    ]) {
      final client = MockClient.streaming((_, __) async =>
          http.StreamedResponse(Stream.value(body), code,
              contentLength: span.startsWith('0-65535') ? 65536 : 12,
              headers: {
                'content-type': 'video/mp4',
                'content-range': 'bytes $span'
              }));
      await expectLater(transfer(client), throwsFormatException);
    }
  });

  test('stop on withdrawn second range or inconsistent total', () async {
    for (final code in [404, 403, 206]) {
      var requests = 0;
      final client = MockClient.streaming((req, _) async {
        if (++requests == 1) {
          return http.StreamedResponse(
              Stream.value([...data, ...List.filled(65536 - 12, 0)]), 206,
              contentLength: 65536,
              headers: {
                'content-type': 'video/mp4',
                'content-range': 'bytes 0-65535/65538'
              });
        }
        expect(req.headers['Range'], 'bytes=65536-65537');
        return http.StreamedResponse(Stream.value([0, 0]), code,
            contentLength: 2,
            headers: {
              'content-type': 'video/mp4',
              'content-range': 'bytes 65536-65537/65539'
            });
      });
      await expectLater(transfer(client), throwsFormatException);
      expect(requests, 2);
    }
  });
}
