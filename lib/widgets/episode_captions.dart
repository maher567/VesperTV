// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../models/episode_captions.dart';

class CaptionButton extends StatelessWidget {
  const CaptionButton(this.controller, {super.key});
  final InAppWebViewController? Function() controller;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'الترجمة',
    icon: const Icon(Icons.subtitles_outlined),
    onPressed: () async {
      void message(String text) {
        if (context.mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(text)));
      }

      try {
        final web = controller();
        final raw = await web?.evaluateJavascript(source: captionTracks);
        if (web == null || raw is! String) {
          message(
            'ابدأ تشغيل الحلقة أولًا. إذا كان المشغّل منفصلًا، استخدم زر الترجمة الخاص به.',
          );
          return;
        }
        final tracks = jsonDecode(raw) as List;
        if (!context.mounted) return;
        final choice = await showDialog<int>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: const Text('الترجمة'),
            children: [
              for (final t in tracks)
                ListTile(
                  leading: Icon(
                    t['active'] == true ? Icons.check : Icons.subtitles,
                  ),
                  title: Text(t['label'] as String),
                  onTap: () => Navigator.pop(ctx, t['i'] as int),
                ),
              if (tracks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  child: Text(
                    'لم يعرض المشغّل مسارات ترجمة. يمكنك اختيار ملف من جهازك.',
                  ),
                ),
              ListTile(
                leading: const Icon(Icons.folder_open),
                title: const Text('اختيار ملف SRT أو VTT'),
                subtitle: const Text(
                  'يستطيع مشغّل الموقع قراءة نص الترجمة الذي تختاره.',
                ),
                onTap: () => Navigator.pop(ctx, -2),
              ),
              ListTile(
                leading: const Icon(Icons.subtitles_off_outlined),
                title: const Text('إيقاف الترجمة'),
                onTap: () => Navigator.pop(ctx, -1),
              ),
            ],
          ),
        );
        if (choice == null || !context.mounted) return;
        List<List<Object>>? cues;
        if (choice == -2) {
          final file = await openFile(
            acceptedTypeGroups: const [
              XTypeGroup(
                label: 'Subtitles',
                extensions: ['srt', 'vtt'],
                uniformTypeIdentifiers: ['public.text'],
                mimeTypes: ['text/vtt', 'application/x-subrip', 'text/plain'],
              ),
            ],
          );
          if (file == null) return;
          if (await file.length() > 2 * 1024 * 1024) {
            message('حجم ملف الترجمة يتجاوز ٢ ميغابايت');
            return;
          }
          cues = parseEpisodeCaptions(utf8.decode(await file.readAsBytes()));
        }
        if (!context.mounted || web != controller()) return;
        final ok = await web.evaluateJavascript(
          source: applyCaptions(choice, local: cues),
        );
        message(
          ok != true
              ? 'تعذّر تغيير الترجمة'
              : choice == -1
              ? 'أُوقفت الترجمة'
              : 'فُعّلت الترجمة',
        );
      } on FormatException {
        message('اختر ملف SRT أو VTT صالحًا بترميز UTF-8');
      } catch (_) {
        message('تعذّر تحميل الترجمة في هذا المشغّل');
      }
    },
  );
}
