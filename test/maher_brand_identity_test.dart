import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/utils/alpha_build.dart';

void main() {
  test('Android release, alpha and debug variants have distinct identities', () {
    final packages = <String>{};
    final schemes = <String>{};
    for (final alpha in [false, true]) {
      for (final debug in [false, true]) {
        final package = maherAndroidApplicationId(alpha: alpha, debug: debug);
        final scheme = maherAppLinkScheme(alpha: alpha, debug: debug);
        expect(package, startsWith('io.github.maher567.streampro'));
        expect(isMaherAppLinkScheme(scheme), isTrue);
        packages.add(package);
        schemes.add(scheme);
      }
    }
    expect(packages.length, 4);
    expect(schemes.length, 4);
    expect(kAndroidApplicationId, maherAndroidApplicationId(
        alpha: kAlphaBuild, debug: kAndroidDebugBuild));
    expect(kAppLinkScheme, maherAppLinkScheme(
        alpha: kAlphaBuild, debug: kAndroidDebugBuild));
    expect(isMaherAppLinkScheme('vespertv'), isFalse);
    expect(isMaherAppLinkScheme('vespertv-alpha'), isFalse);
  });

  test('display name identifies the independent fork', () {
    expect(kAppDisplayName,
        kAlphaBuild ? 'Maher Stream Pro Alpha' : 'Maher Stream Pro');
  });
}
