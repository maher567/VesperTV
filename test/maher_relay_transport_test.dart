// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nox_iptv/services/maher_relay_transport.dart';

void main() {
  test('invalid and upstream origins never reach the underlying client', () async {
    var requests = 0;
    final client = MaherRelayTransport(MockClient((_) async {
      requests++;
      return http.Response('', 204);
    }));
    addTearDown(client.close);
    for (final url in ['/api/sync', 'https://pair.vespertv.app/api/v/x',
      'https://vespertv.app./api/v/x', 'https://user@relay.example.test/api/v/x']) {
      await expectLater(client.get(Uri.parse(url)),
          throwsA(isA<http.ClientException>()));
    }
    expect(requests, 0);
  });

  test('a credential-bearing HTTP request never follows a redirect', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var forwarded = 0;
    server.listen((request) async {
      if (request.uri.path == '/start') {
        request.response.statusCode = 307;
        request.response.headers.set(HttpHeaders.locationHeader, '/redirected');
      } else {
        forwarded++;
        request.response.statusCode = 204;
      }
      await request.response.close();
    });
    final client = MaherRelayTransport();
    addTearDown(client.close);
    final res = await client.get(
        Uri.parse('http://127.0.0.1:${server.port}/start'),
        headers: {'X-Vault-Token': 'fixture-not-a-secret'});
    expect(res.statusCode, 307);
    expect(forwarded, 0);
  });
}
