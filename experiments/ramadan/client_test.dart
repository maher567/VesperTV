import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nox_iptv/services/archive_api_service.dart';

void main() {
  test('Media Hub parses scheduled Arabic episode from the local adapter',
      () async {
    final sample = await Process.run(
        'python3', ['-B', 'experiments/ramadan/adapter.py', 'sample']);
    expect(sample.exitCode, 0, reason: sample.stderr.toString());
    final bodies = jsonDecode(sample.stdout as String) as Map;
    final api = ArchiveApiService(client: MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.host, '127.0.0.1');
      expect(bodies.containsKey(request.url.path), isTrue);
      return http.Response.bytes(
          utf8.encode(jsonEncode(bodies[request.url.path])), 200);
    }));
    addTearDown(api.close);
    final source =
        await api.fetchManifest('http://127.0.0.1:8765/manifest.json');
    final catalog = source.catalogs.single;
    final show = (await api.fetchCatalog(source.baseUrl, catalog)).single;
    expect(show.name, 'حكايات المساء');
    final full = await api.fetchMeta(source.baseUrl, show.type, show.id);
    final episode = full!.videos.last;
    expect(full.videos.length, 2);
    expect([episode.season, episode.episode, episode.title], [1, 2, 'اللقاء']);
    final streams =
        await api.fetchStreams(source.baseUrl, show.type, episode.id);
    expect(streams.single.url, 'http://127.0.0.1:8765/media/r27-e2.wav');
  });
}
