import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/utils/alpha_build.dart';

void main() {
  test('display name identifies the independent fork', () {
    expect(kAppDisplayName,
        kAlphaBuild ? 'Maher Stream Pro Alpha' : 'Maher Stream Pro');
  });
}
