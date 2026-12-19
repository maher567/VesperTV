import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/utils/maher_release_policy.dart';
import 'package:nox_iptv/services/app_update_service.dart';

void main() {
  test('release URL allows only the fork HTTPS repository', () {
    const base = 'https://github.com/maher567/VesperTV/releases/download/v1/';
    expect(isMaherReleaseAsset('${base}app.apk'), isTrue);
    for (final bad in [
      'https://github.com/NoXqc/VesperTV/releases/download/v1/app.apk',
      'https://github.com.evil.test/maher567/VesperTV/releases/download/v1/app.apk',
      '${base}app.apk?token=secret',
      '${base}app.apk#x',
      'http://github.com/maher567/VesperTV/releases/download/v1/app.apk',
      'https://user@github.com/maher567/VesperTV/releases/download/v1/app.apk',
    ]) {
      expect(isMaherReleaseAsset(bad), isFalse, reason: bad);
    }
  });

  test('independent relay must be explicitly configured and not upstream', () {
    for (final bad in [
      '', 'http://relay.example.test', 'https://pair.vespertv.app',
      'https://vespertv.app', 'https://pair.vespertv.app.',
      'https://relay.example.test/path', 'https://user@relay.example.test',
    ]) {
      expect(isIndependentRelay(bad), isFalse, reason: bad);
    }
    expect(isIndependentRelay('https://relay.example.test'), isTrue);
  });

  test('shared relay root is normalized or disabled', () {
    expect(independentRelayRoot('https://relay.example.test/'),
        'https://relay.example.test');
    expect(independentRelayRoot('https://relay.example.test:8443/'),
        'https://relay.example.test:8443');
    for (final bad in ['', 'http://relay.example.test',
      'https://pair.vespertv.app/', 'https://relay.example.test/path',
      'https://relay.example.test/?token=secret']) {
      expect(independentRelayRoot(bad), isEmpty, reason: bad);
    }
  });

  test('default build blocks release history before network access', () async {
    if (maherUpdatesEnabled) return;
    await expectLater(AppUpdateService().releaseHistory(),
        throwsA(isA<UpdateDownloadException>()));
  });
}
