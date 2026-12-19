// SPDX-License-Identifier: GPL-3.0-only
import 'package:http/http.dart' as http;

import '../utils/maher_release_policy.dart';

/// GitHub release downloads can redirect to a short-lived signed CDN URL.
/// Follow only explicit HTTPS destinations, without forwarding credentials.
Future<http.StreamedResponse> sendMaherReleaseAsset(
    http.Client client, String url) async {
  if (!isMaherReleaseAsset(url)) {
    throw http.ClientException('Invalid independent release asset');
  }
  var target = Uri.parse(url);
  for (var hop = 0; hop <= 4; hop++) {
    final request = http.Request('GET', target)..followRedirects = false;
    final response = await client.send(request).timeout(const Duration(seconds: 30));
    if (!const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
      return response;
    }
    final location = response.headers['location'];
    // Do not download a redirect's body, which could be arbitrarily large.
    await response.stream.listen((_) {}).cancel();
    if (location == null || hop == 4) {
      throw http.ClientException('Invalid release redirect');
    }
    final next = target.resolve(location);
    if (!isMaherReleaseRedirect(next)) {
      throw http.ClientException('Release redirect outside trusted hosts');
    }
    target = next;
  }
  throw http.ClientException('Too many release redirects');
}

bool isMaherReleaseRedirect(Uri uri) {
  if (uri.scheme != 'https' || uri.userInfo.isNotEmpty ||
      uri.hasPort || uri.hasFragment || uri.host.isEmpty) return false;
  if (uri.host == 'github.com') return isMaherReleaseAsset(uri.toString());
  return const {'release-assets.githubusercontent.com',
    'objects.githubusercontent.com'}.contains(uri.host);
}

/// A digest is useful only when associated with the validated release asset.
/// Reject missing or malformed production digests.
String? parseMaherAssetDigest(Object? value) {
  if (value is! String || !RegExp(r'^sha256:[0-9a-fA-F]{64}$').hasMatch(value)) {
    return null;
  }
  return value.substring(7).toLowerCase();
}
