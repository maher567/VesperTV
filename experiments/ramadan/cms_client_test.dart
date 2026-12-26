// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nox_iptv/services/archive_api_service.dart';

void main() {
  test('Media Hub parses the authenticated CMS acceptance responses', () async {
    final sample = File(Platform.environment['R27_SAMPLE']!);
    final bodies = jsonDecode(await sample.readAsString()) as Map;
    final api = ArchiveApiService(client: MockClient((request) async {
      expect(request.url.host, '127.0.0.1');
      expect(bodies.containsKey(request.url.path), isTrue);
      return http.Response.bytes(
          utf8.encode(jsonEncode(bodies[request.url.path])), 200);
    }));
    addTearDown(api.close);
    final source =
        await api.fetchManifest('http://127.0.0.1:8765/manifest.json');
    final show =
        (await api.fetchCatalog(source.baseUrl, source.catalogs.single)).single;
    expect(show.name, 'سر الميناء');
    final meta = await api.fetchMeta(source.baseUrl, show.type, show.id);
    final ep = meta!.videos.single;
    expect([ep.season, ep.episode, ep.title], [1, 1, 'المفتاح']);
    final stream =
        (await api.fetchStreams(source.baseUrl, show.type, ep.id)).single;
    expect(Uri.parse(stream.url).path, '/media/r27-e1.wav');
  });
}
