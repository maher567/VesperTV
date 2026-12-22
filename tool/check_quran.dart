// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../lib/models/quran_catalog.dart';
import '../lib/services/public_download.dart';

Future<void> main() async {
  if (surahs.length != 114 ||
      surahs.first.$1 != 'الفاتحة' ||
      surahs.last.$1 != 'الناس' ||
      surahs.map((s) => s.$1).toSet().length != 114 ||
      !recitations.map((r) => r.id).toSet().containsAll([107, 102, 92]) ||
      recitations.map((r) => r.riwaya).toSet().length < 4)
    throw StateError('Catalog');
  final links = <Uri>{};
  for (final r in recitations) {
    if (r.sizes.length != 114 || r.sizes.any((s) => s <= 0))
      throw StateError(r.reader);
    for (int n = 1; n <= 114; n++) {
      final url = r.audio(n);
      if (!links.add(url) ||
          url.scheme != 'https' ||
          url.host != 'cdn.mp3quran.net' ||
          url.pathSegments.last != '${n.toString().padLeft(3, "0")}.mp3')
        throw StateError('$url');
    }
  }
  final root = await Directory.systemTemp.createTemp('quran-test-');
  try {
    final file = File('${root.path}/107-1.mp3');
    final client = MockClient(
      (_) async => http.Response.bytes(
        [73, 68, 51],
        200,
        headers: {'content-type': 'audio/mpeg'},
      ),
    );
    await savePublicMedia(client, links.first, file, (_, __) {}, audio: true);
    if (await file.length() != 3) throw StateError('Audio download');
    client.close();
  } finally {
    await root.delete(recursive: true);
  }
  print(
    'Verified ${links.length} audio URLs, 114 unique names, four riwayat and offline saving.',
  );
}
