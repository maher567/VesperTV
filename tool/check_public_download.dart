// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../lib/services/public_download.dart';
import '../lib/models/game_highlight.dart';

Future<void> main() async {
  final dir = await Directory.systemTemp.createTemp('public-video-');
  try {
    final uri = Uri.https('archive.org', '/download/test/movie.mp4');
    final file = File('${dir.path}/test.mp4');
    const headers = {'content-type': 'video/mp4', 'etag': '"test1"'};
    final first = MockClient(
      (_) async => http.Response('abc', 200, headers: headers),
    );
    await savePublicMp4(first, uri, file, (_, __) {});
    if (await file.readAsString() != 'abc') throw StateError('First save');
    final part = File('${file.path}.maher.part');
    await part.writeAsString('abc');
    await File('${part.path}.json').writeAsString(
      r'{"url":"https://archive.org/download/test/movie.mp4","tag":"\"test1\""}',
    );
    final next = MockClient((req) async {
      if (req.headers['range'] != 'bytes=3-' ||
          req.headers['if-range'] != '"test1"')
        throw StateError('Range');
      return http.Response(
        'def',
        206,
        headers: {...headers, 'content-range': 'bytes 3-5/6'},
      );
    });
    await savePublicMp4(next, uri, file, (_, __) {});
    if (await file.readAsString() != 'abcdef' || await part.exists())
      throw StateError('Resume');
    final html = MockClient(
      (_) async => http.Response(
        'not a video',
        200,
        headers: {'content-type': 'text/html'},
      ),
    );
    try {
      await savePublicMp4(html, uri, file, (_, __) {});
      throw StateError('Accepted HTML');
    } on HttpException {
      if (await file.readAsString() != 'abcdef')
        throw StateError('Overwrote video');
    }
    final h = espnHighlight({
      'links': {
        'source': {
          'href': 'https://example.com/a.mp4',
          'HLS': {'href': 'https://example.com/a.m3u8'},
        },
      },
    });
    if (h?.progressiveUrl != 'https://example.com/a.mp4' ||
        h?.url != 'https://example.com/a.m3u8')
      throw StateError('ESPN sources');
    print(
      'Save, resume, HTML rejection, original file protection and ESPN sources passed.',
    );
  } finally {
    await dir.delete(recursive: true);
  }
}
