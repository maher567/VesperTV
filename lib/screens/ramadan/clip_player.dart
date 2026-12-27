// SPDX-License-Identifier: GPL-3.0-only
import 'dart:math';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'package:nox_iptv/services/archive_api_service.dart';
import 'package:nox_iptv/models/archive_models.dart';

typedef OpenClip = Future<void> Function(BuildContext, File);

// The HTTP client owns the session. Only a disposable local file reaches the isolated player.
Future<void> deliverClip(BuildContext context, Uri base, http.Client client,
    ArchiveApiService api, ArchiveVideo episode, OpenClip open) async {
  final id = episode.id;
  if (!RegExp(r'^r27-e[0-9]+$').hasMatch(id)) throw const FormatException();
  final streams = await api.fetchStreams(base.origin, ArchiveType.series, id);
  final expected = base.resolve('/media/$id.mp4');
  if (streams.single.url != expected.toString()) throw const FormatException();
  if (!context.mounted) return;
  await openPreviewFile(context, client, expected, open);
}

Future<void> openPreviewFile(BuildContext context, http.Client client,
    Uri expected, OpenClip open) async {
  final dir = await (await getTemporaryDirectory()).createTemp('r27-');
  try {
    final file = File('${dir.path}/clip.mp4');
    final output = await file.open(mode: FileMode.write);
    try {
      await copyPreviewRanges(client, expected, output);
    } finally {
      await output.close();
    }
    if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
      await open(context, file);
    }
  } finally {
    await dir.delete(recursive: true);
  }
}

// Only the local, immutable test pattern. 25 windows cover the 1,600,028
// byte fixture. No player headers, local HTTP listener or whole-file buffer.
Future<void> copyPreviewRanges(
    http.Client client, Uri expected, RandomAccessFile output) async {
  const window = 64 * 1024;
  int? total;
  var offset = 0;
  do {
    final last = min(offset + window, total ?? window) - 1;
    final request = http.Request('GET', expected)
      ..headers['Range'] = 'bytes=$offset-$last';
    final response = await client.send(request);
    final span = RegExp(r'^bytes ([0-9]+)-([0-9]+)/([0-9]+)$')
        .firstMatch(response.headers['content-range'] ?? '');
    final size = int.tryParse(span?.group(3) ?? '') ?? 0;
    final end = min(last, size - 1);
    if (response.statusCode != 206 ||
        response.headers['content-type'] != 'video/mp4' ||
        size < 12 ||
        size > 25 * window ||
        (total != null && total != size) ||
        span?.group(1) != '$offset' ||
        span?.group(2) != '$end' ||
        response.contentLength != end - offset + 1) {
      await response.stream.listen(null).cancel();
      throw const FormatException();
    }
    total = size;
    await for (final chunk
        in response.stream.timeout(const Duration(seconds: 8))) {
      if (offset + chunk.length > end + 1) throw const FormatException();
      for (var i = max(0, 4 - offset); i < min(chunk.length, 8 - offset); i++) {
        if (chunk[i] != 'ftyp'.codeUnitAt(offset + i - 4)) {
          throw const FormatException();
        }
      }
      await output.writeFrom(chunk);
      offset += chunk.length;
    }
    if (offset != end + 1) throw const FormatException();
  } while (offset < total);
}
