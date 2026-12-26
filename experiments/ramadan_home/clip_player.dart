// SPDX-License-Identifier: GPL-3.0-only
import 'dart:typed_data';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:nox_iptv/services/archive_api_service.dart';
import 'package:nox_iptv/models/archive_models.dart';

typedef OpenClip = Future<void> Function(BuildContext, Media);

// The HTTP client owns the session. Only a disposable local file reaches mpv.
Future<void> deliverClip(BuildContext context, Uri base, http.Client client,
    ArchiveApiService api, ArchiveVideo episode, OpenClip open) async {
  final id = episode.id;
  if (!RegExp(r'^r27-e[0-9]+$').hasMatch(id)) throw const FormatException();
  final streams = await api.fetchStreams(base.origin, ArchiveType.series, id);
  final expected = base.resolve('/media/$id.mp4');
  if (streams.single.url != expected.toString()) throw const FormatException();
  final response = await client.send(http.Request('GET', expected));
  if (response.statusCode != 200 ||
      response.headers['content-type'] != 'video/mp4') {
    await response.stream.drain<void>();
    throw const FormatException();
  }
  final bytes = BytesBuilder(copy: false);
  await for (final chunk
      in response.stream.timeout(const Duration(seconds: 8))) {
    if (bytes.length + chunk.length > 1024 * 1024) {
      throw const FormatException();
    }
    bytes.add(chunk);
  }
  final data = bytes.takeBytes();
  if (data.length < 12 || String.fromCharCodes(data, 4, 8) != 'ftyp') {
    throw const FormatException();
  }
  final dir = await Directory.systemTemp.createTemp('r27-');
  try {
    final file =
        await File('${dir.path}/clip.mp4').writeAsBytes(data, flush: true);
    if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
      await open(context, Media(file.uri.toString()));
    }
  } finally {
    await dir.delete(recursive: true);
  }
}

Future<void> openClip(BuildContext context, Media media) async {
  MediaKit.ensureInitialized();
  final player = Player();
  try {
    final video = VideoController(player);
    await player.open(media);
    if (!context.mounted) return;
    await Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (ctx) => Scaffold(
                appBar: AppBar(
                    title: const Text('معاينة داخلية · فيديو اختبار صامت')),
                body: StreamBuilder<String>(
                    stream: player.stream.error,
                    builder: (_, snapshot) => snapshot.hasData
                        ? const Center(child: Text('تعذّر تشغيل الفيديو'))
                        : Video(controller: video)))));
  } finally {
    await player.dispose();
  }
}
