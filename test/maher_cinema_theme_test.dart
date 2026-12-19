import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/services/app_preferences.dart';
import 'package:nox_iptv/services/storage_service.dart';
import 'package:nox_iptv/utils/constants.dart';
import 'package:nox_iptv/utils/tv_theme.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
}

void main() {
  test('preferences expose a safe default palette before init', () {
    final prefs = AppPreferences(StorageService());
    addTearDown(prefs.dispose);
    expect(prefs.palette, same(AppConstants.cyberpunkPalettes.first));
    expect(prefs.palette.isCinema, isFalse);
  });

  test('cinema presets have unique IDs and preserve the original default', () {
    final palettes = AppConstants.cyberpunkPalettes;
    expect(palettes.map((p) => p.id).toSet().length, palettes.length);
    expect(palettes.first.id, 'minimal');
    expect(palettes.where((p) => p.isCinema).map((p) => p.id),
        unorderedEquals(['maher_cinema', 'maher_oled']));
  });

  for (final id in ['maher_cinema', 'maher_oled']) {
    test('$id dark color pairs meet 4.5:1 text contrast', () {
      final palette =
          AppConstants.cyberpunkPalettes.firstWhere((p) => p.id == id);
      final scheme = buildPaletteColorScheme(palette, Brightness.dark);
      expect(scheme.surface, palette.surface);
      expect(scheme.primary, palette.primary);
      expect(scheme.secondary, palette.secondary);
      for (final pair in [
        (scheme.primary, scheme.onPrimary),
        (scheme.secondary, scheme.onSecondary),
        (scheme.primaryContainer, scheme.onPrimaryContainer),
        (scheme.secondaryContainer, scheme.onSecondaryContainer),
        (scheme.surface, scheme.onSurface),
        (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
        (scheme.surfaceContainerHighest, scheme.primary),
        (scheme.surfaceContainerHighest, scheme.secondary),
      ]) {
        expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5),
            reason: '$id: ${pair.$1} vs ${pair.$2}');
      }
    });
  }

  test('OLED has a pure black base surface', () {
    final p = AppConstants.cyberpunkPalettes
        .firstWhere((p) => p.id == 'maher_oled');
    expect(buildPaletteColorScheme(p, Brightness.dark).surface, Colors.black);
    expect(buildPaletteColorScheme(p, Brightness.light).brightness,
        Brightness.light);
  });
}
