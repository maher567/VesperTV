// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'clip_player.dart';

// Only the exact four-second fixture from cms/hls.py. Never interpret
// server-supplied URIs, keys, tags or filesystem paths.
const _playlist = '''#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:2
#EXT-X-MEDIA-SEQUENCE:0
#EXT-X-PLAYLIST-TYPE:VOD
#EXTINF:2.000,
0.ts
#EXTINF:2.000,
1.ts
#EXT-X-ENDLIST
''';

Future<Uint8List> _get(
    http.Client client, Uri uri, String type, int limit) async {
  const timeout = Duration(seconds: 8);
  final response = await client
      .send(http.Request('GET', uri)..followRedirects = false)
      .timeout(timeout);
  final size = response.contentLength ?? 0;
  if (response.statusCode != 200 ||
      response.headers['content-type'] != type ||
      size <= 0 ||
      size > limit) {
    await response.stream.listen(null).cancel();
    throw const FormatException();
  }
  final data = Uint8List(size);
  var offset = 0;
  final clock = Stopwatch()..start();
  await for (final chunk in response.stream.timeout(timeout)) {
    if (clock.elapsed > timeout || offset + chunk.length > size) {
      throw const FormatException();
    }
    data.setRange(offset, offset + chunk.length, chunk);
    offset += chunk.length;
  }
  if (offset != size) throw const FormatException();
  return data;
}

Future<void> stageChannelHls(BuildContext context, http.Client client, Uri base,
    String id, OpenClip open) async {
  if (base.scheme != 'http' ||
      base.host != '127.0.0.1' ||
      base.userInfo.isNotEmpty ||
      !RegExp(r'^r27-c[1-9][0-9]{0,17}$').hasMatch(id)) {
    throw const FormatException();
  }
  final root = base.resolve('/live/v1/$id/hls/');
  final playlist = await _get(client, root.resolve('index.m3u8'),
      'application/vnd.apple.mpegurl', _playlist.length);
  if (String.fromCharCodes(playlist) != _playlist) {
    throw const FormatException();
  }
  final dir = await (await getTemporaryDirectory()).createTemp('r27-hls-');
  try {
    for (final name in ['0.ts', '1.ts']) {
      if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final bytes =
          await _get(client, root.resolve(name), 'video/mp2t', 256 * 1024);
      if (bytes.length % 188 != 0) throw const FormatException();
      for (var i = 0; i < bytes.length; i += 188) {
        if (bytes[i] != 0x47) throw const FormatException();
      }
      await File.fromUri(dir.uri.resolve(name)).writeAsBytes(bytes);
    }
    final file = await File.fromUri(dir.uri.resolve('index.m3u8'))
        .writeAsString(_playlist);
    if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
      await open(context, file);
    }
  } finally {
    await dir.delete(recursive: true);
  }
}
