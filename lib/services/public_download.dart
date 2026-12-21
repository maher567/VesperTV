// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Resume only when the server confirms the same representation and offset.
/// Keep partial data alongside the destination, never under its finished name.
Future<void> savePublicMp4(
  http.Client client,
  Uri uri,
  File target,
  void Function(int, int?) progress,
) => savePublicMedia(client, uri, target, progress, audio: false);

Future<void> savePublicMedia(
  http.Client client,
  Uri uri,
  File target,
  void Function(int, int?) progress, {
  required bool audio,
}) async {
  final part = File('${target.path}.maher.part');
  final meta = File('${part.path}.json');
  var offset = 0;
  String? tag;
  if (await part.exists() && await meta.exists()) {
    final data = jsonDecode(await meta.readAsString());
    if (data['url'] != uri.toString())
      throw const FileSystemException('Different download');
    tag = data['tag'] as String?;
    if (tag != null && RegExp(r'^"[^"\r\n]+"$').hasMatch(tag)) {
      offset = await part.length();
    }
  } else if (await part.exists() || await meta.exists()) {
    throw const FileSystemException('Destination already in use');
  }
  final request = http.Request('GET', uri);
  if (offset > 0) {
    request.headers['Range'] = 'bytes=$offset-';
    request.headers['If-Range'] = tag!;
  }
  final response = await client
      .send(request)
      .timeout(const Duration(seconds: 35));
  final mime = response.headers['content-type']?.split(';').first.toLowerCase();
  if (![
    if (audio) ...['audio/mpeg', 'audio/mp3'] else 'video/mp4',
    'application/octet-stream',
    'binary/octet-stream',
  ].contains(mime)) {
    throw const HttpException('Unexpected media type');
  }
  int? total = response.contentLength;
  if (response.statusCode == 206 && offset > 0) {
    final match = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$')
        .firstMatch(response.headers['content-range'] ?? '');
    if (match == null ||
        int.parse(match[1]!) != offset ||
        int.parse(match[2]!) + 1 != int.parse(match[3]!) ||
        (response.headers['etag'] != null && response.headers['etag'] != tag)) {
      throw const HttpException('Wrong range');
    }
    total = int.parse(match[3]!);
  } else if (response.statusCode == 200) {
    offset = 0;
    await part.writeAsBytes([]);
    await meta.writeAsString(
      jsonEncode({'url': uri.toString(), 'tag': response.headers['etag']}),
    );
  } else {
    throw HttpException('HTTP ${response.statusCode}');
  }
  int received = offset;
  progress(received, total);
  final clock = Stopwatch()..start();
  final out = part.openWrite(mode: FileMode.append);
  try {
    await out.addStream(
      response.stream.timeout(const Duration(seconds: 60)).map((bytes) {
        received += bytes.length;
        if (clock.elapsedMilliseconds >= 300) {
          progress(received, total);
          clock.reset();
        }
        return bytes;
      }),
    );
    await out.flush();
  } finally {
    await out.close();
  }
  if (received == 0 ||
      (total != null && total != received) ||
      await part.length() != received) {
    throw const HttpException('Incomplete media');
  }
  await part.rename(target.path);
  await meta.delete();
}
