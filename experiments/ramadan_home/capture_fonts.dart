import 'dart:io';
import 'package:flutter/services.dart';

Future<void> loadCaptureFonts(String? dir) async {
  if (dir == null) return;
  Future<ByteData> read(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  for (final entry in {
    'Arabic': [
      '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf',
      '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf',
    ],
    'Latin': ['/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'],
    'MaterialIcons': [
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ]
  }.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      loader.addFont(read(path));
    }
    await loader.load();
  }
}
