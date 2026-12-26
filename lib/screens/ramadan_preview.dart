// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../models/channel.dart';
import '../widgets/game_highlights_sheet.dart' show playTransientChannels;
import 'preview_scene.dart';

class RamadanPreview extends StatefulWidget {
  const RamadanPreview({super.key, this.open});
  final Future<void> Function(BuildContext, Channel)? open;

  @override
  State<RamadanPreview> createState() => _RamadanPreviewState();
}

class _RamadanPreviewState extends State<RamadanPreview> {
  bool busy = false;

  Future<void> play() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final bytes = await rootBundle.load('assets/preview/harbor.mp4');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/vesper-preview-p1.mp4');
      await file.writeAsBytes(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          flush: true);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final episode = Channel(
          id: 'preview::arc_ep_p1',
          rawId: 'arc_ep_p1',
          playlistId: 'preview',
          name: 'سرّ الميناء · المفتاح',
          group: 'معاينة رمضان',
          url: file.path,
          onDemand: true);
      if (widget.open case final open?) {
        await open(context, episode);
      } else {
        await playTransientChannels(context, [episode], 0);
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذّر تشغيل فيديو المعاينة المحلي')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xff080b14),
        appBar: AppBar(title: const Text('معاينة رمضان ٢٠٢٧ · P1')),
        body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(20), children: [
          SizedBox(
              height: MediaQuery.sizeOf(context).height * .38,
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: const CustomPaint(painter: RiverNight(1)))),
          const SizedBox(height: 16),
          const Text('سرّ الميناء',
              style: TextStyle(
                  color: Color(0xffffe6b4),
                  fontSize: 30,
                  fontWeight: FontWeight.bold)),
          const Text('الموسم الأول · فيديو اختبار صامت مولّد محليًا · ٢٠ ثانية',
              style: TextStyle(color: Colors.white)),
          const SizedBox(height: 16),
          FilledButton.icon(
              autofocus: true,
              onPressed: busy ? null : play,
              icon: const Icon(Icons.play_arrow),
              label: Text(busy ? 'جارٍ التحضير…' : 'الحلقة ١ · المفتاح')),
          TextButton(
              onPressed: () => Navigator.maybePop(context),
              child: const Text('العودة إلى التطبيق')),
        ])),
      ));
}
