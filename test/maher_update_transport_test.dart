import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nox_iptv/services/maher_update_transport.dart';

const release = 'https://github.com/maher567/VesperTV/releases/download/v1/app.apk';
class _RecordingClient extends http.BaseClient {
  _RecordingClient(this.respond);
  final http.StreamedResponse Function(http.BaseRequest) respond;
  final requests = <Uri>[];
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    expect(request.followRedirects, false);
    expect(request.headers.containsKey('Authorization'), false);
    requests.add(request.url);
    return respond(request);
  }
}
http.StreamedResponse redirect(String location) =>
    http.StreamedResponse(const Stream.empty(), 302, headers: {'location': location});

void main() {
  test('release digest parsing requires full SHA-256', () {
    final hex = List.filled(64, 'A').join();
    expect(parseMaherAssetDigest('sha256:$hex'), hex.toLowerCase());
    expect(parseMaherAssetDigest('sha256:abc'), isNull);
    expect(parseMaherAssetDigest(null), isNull);
  });
  test('only an exact HTTPS GitHub asset host is followed', () async {
    const cdn = 'https://release-assets.githubusercontent.com/object?sig=example';
    final c = _RecordingClient((r) => r.url.toString() == release
        ? redirect(cdn)
        : http.StreamedResponse(Stream.value([1, 2]), 200));
    addTearDown(c.close);
    final res = await sendMaherReleaseAsset(c, release);
    expect(await res.stream.toBytes(), [1, 2]);
    expect(c.requests, [Uri.parse(release), Uri.parse(cdn)]);
  });
  for (final bad in [
    'http://release-assets.githubusercontent.com/object',
    'https://release-assets.githubusercontent.com.evil.test/object',
    'https://github.com/NoXqc/VesperTV/releases/download/v1/app.apk',
    'https://user@release-assets.githubusercontent.com/object',
    'https://example.test/evil.apk',
  ]) {
    test('rejects redirect to $bad before contacting it', () async {
      final c = _RecordingClient((_) => redirect(bad));
      addTearDown(c.close);
      await expectLater(sendMaherReleaseAsset(c, release),
          throwsA(isA<http.ClientException>()));
      expect(c.requests, [Uri.parse(release)]);
    });
  }
  test('redirect loop is bounded', () async {
    final c = _RecordingClient((_) => redirect(release));
    addTearDown(c.close);
    await expectLater(sendMaherReleaseAsset(c, release),
        throwsA(isA<http.ClientException>()));
    expect(c.requests.length, 5);
  });
}
