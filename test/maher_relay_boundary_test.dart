import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:nox_iptv/services/remote_assist/assist_relay.dart';

void main() {
  test('disabled assist relay never calls the HTTP client', () async {
    var requests = 0;
    final client = MockClient((_) async {
      requests++;
      throw StateError('Unexpected HTTP request');
    });
    addTearDown(client.close);
    final relay = AssistRelay(client: client, base: '');
    await expectLater(relay.open(List<int>.filled(32, 0)),
        throwsA(isA<AssistRelayException>()));
    expect(requests, 0);
  });
}
