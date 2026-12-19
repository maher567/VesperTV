// SPDX-License-Identifier: GPL-3.0-only
import 'package:http/http.dart' as http;

/// Credential-bearing relay and sync requests must not be redirected.
/// The configured shared relay is HTTPS-only; explicit viewer sync servers
/// and local test fixtures may use HTTP. Never contact an upstream relay.
class MaherRelayTransport extends http.BaseClient {
  MaherRelayTransport([http.Client? inner]) : _inner = inner ?? http.Client();

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final uri = request.url;
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    if ((uri.scheme != 'https' && uri.scheme != 'http') ||
        host.isEmpty || uri.userInfo.isNotEmpty ||
        host == 'vespertv.app' || host.endsWith('.vespertv.app')) {
      throw http.ClientException('Invalid independent relay endpoint');
    }
    request.followRedirects = false;
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

/// One-shot requests own their client and close it even on timeout/error.
Future<T> withMaherRelayTransport<T>(
    Future<T> Function(http.Client) run) async {
  final client = MaherRelayTransport();
  try {
    return await run(client);
  } finally {
    client.close();
  }
}
