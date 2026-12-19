import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/utils/alpha_build.dart';

void main() {
  test('Android package and link scheme belong to the fork', () {
    expect(kAndroidApplicationId, kAlphaBuild
        ? 'io.github.maher567.streampro.alpha'
        : 'io.github.maher567.streampro');
    expect(kAppLinkScheme, kAlphaBuild ? 'maherstream-alpha' : 'maherstream');
  });

  test('display name identifies the independent fork', () {
    expect(kAppDisplayName,
        kAlphaBuild ? 'Maher Stream Pro Alpha' : 'Maher Stream Pro');
  });
}
