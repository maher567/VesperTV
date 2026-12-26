// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/free_catalog.dart';

import '../services/public_download.dart';

// Only the curated library can supply a file. Never accept a page URL here.
Future<void> downloadVideo(BuildContext context, ArchiveVideo video) async {
  final name = video.file;
  if ([name, video.item].any((part) =>
          part.isEmpty ||
          part == '.' ||
          part == '..' ||
          part.contains(RegExp(r'[/\\:\x00-\x1f]'))) ||
      !name.toLowerCase().endsWith('.mp4')) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('لا يتوفر ملف مباشر مصرّح بتنزيله.')),
    );
    return;
  }
  final uri = Uri.parse(video.url).replace(queryParameters: {'download': '1'});
  final mobile = defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  final String path;
  bool overwriteConfirmed = false;
  if (mobile) {
    final root = await getApplicationDocumentsDirectory();
    final dir =
        await Directory('${root.path}/VesperDownloads').create(recursive: true);
    path = '${dir.path}/$name';
  } else {
    final location = await getSaveLocation(
      suggestedName: name,
      acceptedTypeGroups: const [
        XTypeGroup(label: 'MP4', extensions: ['mp4']),
      ],
    );
    if (location == null || !context.mounted) return;
    path = location.path.toLowerCase().endsWith('.mp4')
        ? location.path
        : '${location.path}.mp4';
    overwriteConfirmed = path == location.path;
  }
  if (!overwriteConfirmed && await File(path).exists()) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الملف موجود بالفعل.')),
      );
    }
    return;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SaveVideo(uri, File(path)),
  );
}

class _SaveVideo extends StatefulWidget {
  const _SaveVideo(this.uri, this.file);
  final Uri uri;
  final File file;
  @override
  State<_SaveVideo> createState() => _SaveVideoState();
}

class _SaveVideoState extends State<_SaveVideo> {
  http.Client? client;
  String? status;
  bool done = false;
  int loaded = 0;
  int? size;
  @override
  void initState() {
    super.initState();
    start();
  }

  @override
  void dispose() {
    client?.close();
    super.dispose();
  }

  Future<void> start() async {
    final httpClient = http.Client();
    setState(() {
      client = httpClient;
      status = null;
    });
    try {
      await savePublicMp4(httpClient, widget.uri, widget.file, (bytes, total) {
        if (mounted)
          setState(() {
            loaded = bytes;
            size = total;
          });
      });
      if (mounted)
        setState(() {
          done = true;
          status = 'تم الحفظ في ${widget.file.path}';
        });
    } catch (e) {
      if (mounted)
        setState(
          () => status = e is FileSystemException
              ? 'تعذّر الحفظ. تحقق من المساحة أو اختر اسمًا آخر.'
              : 'انقطع التنزيل. أعد المحاولة لاستئنافه إذا كان الخادم يدعم ذلك.',
        );
    } finally {
      httpClient.close();
      client = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fraction =
        size != null && size! > 0 ? (loaded / size!).clamp(0.0, 1.0) : null;
    return AlertDialog(
      title: Text(done ? 'اكتمل التنزيل' : 'تنزيل الفيديو'),
      content: SizedBox(
        width: 360,
        child: status == null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LinearProgressIndicator(value: fraction),
                  const SizedBox(height: 12),
                  Text(
                    '${(loaded / 1048576).toStringAsFixed(1)} MB  ${fraction == null ? "" : "${(fraction * 100).floor()}%"}',
                    textDirection: TextDirection.ltr,
                  ),
                  const Text(
                    'يمكنك اختيار الملف نفسه لاحقًا لاستئناف التنزيل.',
                  ),
                ],
              )
            : SelectableText(status!),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(status == null ? 'إيقاف مؤقت' : 'إغلاق'),
        ),
        if (status != null && !done)
          FilledButton(onPressed: start, child: const Text('إعادة المحاولة')),
      ],
    );
  }
}
