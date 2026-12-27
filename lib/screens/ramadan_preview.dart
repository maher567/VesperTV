// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:media_kit_video/media_kit_video.dart' as mv;
import 'package:video_player_hdr/video_player_hdr.dart';
import '../services/desktop_stream_setup.dart';
import '../utils/desktop_platform.dart';
import '../utils/alpha_build.dart';
import 'ramadan/reader.dart';
import 'ramadan/offline.dart';
import 'preview_scene.dart';

bool get previewEnabled => kAlphaBuild && kAndroidDebugBuild;
bool get cmsPreviewEnabled =>
    previewEnabled &&
    !kOfflineP2 &&
    const bool.fromEnvironment('VESPER_LOCAL_CMS');

// Separate debug launcher. Never boot storage, updater, sync or account flows.
class OfflinePreviewApp extends StatelessWidget {
  const OfflinePreviewApp({super.key, this.controllerForTest});
  final VideoPlayerHdrController Function(File)? controllerForTest;

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark().copyWith(
            textTheme: ThemeData.dark().textTheme.apply(
                fontFamily: controllerForTest == null ? null : 'Arabic',
                fontFamilyFallback:
                    controllerForTest == null ? null : const ['Latin'])),
        builder: (_, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        onGenerateInitialRoutes: (_) =>
            [previewRoute(controllerForTest: controllerForTest)],
        onGenerateRoute: (_) => null,
      );
}

MaterialPageRoute<void> previewRoute(
    {int port = 8765,
    VideoPlayerHdrController Function(File)? controllerForTest}) {
  if (!previewEnabled) throw StateError('Preview disabled');
  return MaterialPageRoute<void>(
      builder: (_) =>
          RamadanPreview(port: port, controllerForTest: controllerForTest));
}

class RamadanPreview extends StatefulWidget {
  const RamadanPreview({super.key, this.controllerForTest, this.port = 8765});
  final int port;
  @visibleForTesting
  final VideoPlayerHdrController Function(File)? controllerForTest;

  @override
  State<RamadanPreview> createState() => _RamadanPreviewState();
}

class _RamadanPreviewState extends State<RamadanPreview> {
  bool busy = false;

  Future<void> play() async {
    if (busy) return;
    setState(() => busy = true);
    Directory? scratch;
    try {
      final bytes = await rootBundle.load('assets/preview/harbor.mp4');
      scratch = await (await getTemporaryDirectory()).createTemp('vesper-p1-');
      final file = File('${scratch.path}/harbor.mp4');
      await file.writeAsBytes(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          flush: true);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        await _showClip(context, file, widget.controllerForTest);
      }
    } catch (_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذّر تشغيل فيديو المعاينة المحلي')));
      }
    } finally {
      try {
        await scratch?.delete(recursive: true);
      } on FileSystemException {
        // The OS may purge temporary storage or still hold the file.
      }
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => kOfflineP2 && previewEnabled
      ? OfflineShelf(play: play, busy: busy)
      : _original(context);

  Widget _original(BuildContext context) => Directionality(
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
          if (cmsPreviewEnabled)
            TextButton.icon(
                icon: const Icon(Icons.developer_mode),
                label: const Text('فهرس المطوّر المحلي'),
                onPressed: busy
                    ? null
                    : () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                            builder: (_) => Directionality(
                                textDirection: TextDirection.rtl,
                                child: Scaffold(
                                    backgroundColor: const Color(0xff080b14),
                                    appBar: AppBar(
                                        title:
                                            const Text('معاينة رمضان · محلي')),
                                    body: SafeArea(
                                        child: ReaderScreen(
                                            port: widget.port,
                                            open: (ctx, file) => _showClip(
                                                ctx,
                                                file,
                                                widget
                                                    .controllerForTest)))))))),
          TextButton(
              onPressed: () => Navigator.maybePop(context),
              child: const Text('العودة إلى التطبيق')),
        ])),
      ));
}

// Never create a Channel or enter the shared queue, history or sync paths.
Future<void> _showClip(BuildContext context, File file,
    VideoPlayerHdrController Function(File)? controllerForTest) async {
  VideoPlayerHdrController? android;
  mk.Player? desktop;
  StreamSubscription<bool>? completed;
  StreamSubscription<String>? errors;
  MaterialPageRoute<void>? route;
  var failed = false;
  var ended = false;
  void finish({bool error = false}) {
    if (ended) return;
    ended = true;
    failed = error;
    final page = route;
    if (page != null && page.isCurrent) page.navigator?.pop();
  }

  try {
    final Widget video;
    if (usesMediaKitTarget) {
      final player = desktop = newDesktopPlayer();
      final controller = desktopVideoController(player, tag: 'preview');
      completed = player.stream.completed.listen((done) {
        if (done) finish();
      });
      errors = player.stream.error.listen((_) => finish(error: true));
      await player.open(mk.Media(file.uri.toString()));
      video = mv.Video(controller: controller, controls: mv.NoVideoControls);
    } else {
      final player = android = controllerForTest?.call(file) ??
          VideoPlayerHdrController.file(file,
              videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
      await player.initialize();
      if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
      player.addListener(() {
        if (player.value.hasError || player.value.isCompleted) {
          finish(error: player.value.hasError);
        }
      });
      await player.play();
      video = AspectRatio(
          aspectRatio: player.value.aspectRatio, child: VideoPlayerHdr(player));
    }
    if (!ended &&
        context.mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      final page = route = MaterialPageRoute<void>(
          builder: (context) => Scaffold(
              backgroundColor: Colors.black,
              appBar: AppBar(
                  leading: const BackButton(),
                  title: const Text('معاينة رمضان')),
              body: Center(child: video)));
      await Navigator.of(context).push(page);
      ended = true;
      await page.completed;
    }
    if (failed) throw StateError('Preview failed');
  } finally {
    ended = true;
    await completed?.cancel();
    await errors?.cancel();
    await android?.dispose();
    if (desktop != null) await disposeDesktopPlayer(desktop);
  }
}
