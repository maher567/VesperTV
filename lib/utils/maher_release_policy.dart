// SPDX-License-Identifier: GPL-3.0-only

/// Fork-owned release feed. Disabled in normal builds until independent
/// signing, package IDs and release provenance have been verified.
const maherUpdatesEnabled = bool.fromEnvironment('MAHER_ENABLE_UPDATES');
const maherReleaseRepository = 'maher567/VesperTV';

bool isMaherReleaseAsset(String value) {
  final uri = Uri.tryParse(value);
  if (uri == null || uri.scheme != 'https' || uri.host != 'github.com' ||
      uri.userInfo.isNotEmpty || uri.hasPort || uri.hasQuery ||
      uri.hasFragment) return false;
  final parts = uri.pathSegments;
  return parts.length == 6 &&
      parts[0] == 'maher567' && parts[1] == 'VesperTV' &&
      parts[2] == 'releases' && parts[3] == 'download' &&
      parts[4].isNotEmpty && parts[5].isNotEmpty &&
      !parts.any((p) => p == '.' || p == '..' || p.contains('/'));
}

/// Remote pairing requires an explicitly configured, independent HTTPS root.
/// A local LAN pairing session does not depend on this configuration.
bool isIndependentRelay(String value) {
  final uri = Uri.tryParse(value);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty ||
      uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment ||
      (uri.path.isNotEmpty && uri.path != '/')) return false;
  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
  return host != 'vespertv.app' && !host.endsWith('.vespertv.app');
}

/// Effective runtime root, never the unvalidated build-time string.
/// Empty disables the shared relay; strip the optional trailing slash so
/// all callers construct the same API paths.
String independentRelayRoot(String value) =>
    isIndependentRelay(value) ? Uri.parse(value).origin : '';
