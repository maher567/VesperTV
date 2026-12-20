// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/viewer_quality.dart';

import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n.dart';

Future<void> openPublicVideo(
  BuildContext context,
  String title,
  Uri uri, {
  Future<void> Function()? native,
}) async {
  final archive =
      uri.host == 'archive.org' && uri.path.startsWith('/download/');
  final roya =
      uri.host == 'roya.tv' && RegExp(r'^/videos/[0-9]+$').hasMatch(uri.path);
  if (uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443 ||
      !(archive || roya))
    return;
  if (!Platform.isWindows && !Platform.isAndroid) {
    if (native != null) return native();
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            L10n.code == 'ar'
                ? 'المشغل متاح على ويندوز وأندرويد'
                : 'Available on Windows and Android',
          ),
        ),
      );
    return;
  }
  final useNative = await Navigator.push<bool>(
    context,
    MaterialPageRoute(
      builder: (_) => _VideoPage(title, uri, archive, native != null),
    ),
  );
  if (useNative == true && native != null && context.mounted) await native();
}

class _VideoPage extends StatefulWidget {
  const _VideoPage(this.title, this.uri, this.archive, this.canSwitch);
  final String title;
  final Uri uri;
  final bool archive, canSwitch;
  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> {
  static Future<WebViewEnvironment>? _windows;
  WebViewEnvironment? environment;
  bool ready = false, waiting = true, failed = false, slow = false;
  Timer? timer;
  int attempt = 0;
  int height = 0;
  int? applied;
  Timer? poll;
  InAppWebViewController? web;
  bool checking = false;
  bool get masked => !widget.archive && applied == null;

  Future<void> checkPlayer(int seq) async {
    if (!mounted || seq != attempt || checking || widget.archive || web == null)
      return;
    checking = true;
    try {
      final requested = height;
      final value = await web!
          .evaluateJavascript(source: playerViewport(requested))
          .timeout(const Duration(seconds: 4));
      if (!mounted || seq != attempt || requested != height) return;
      final result = value is num
          ? value.toInt()
          : int.tryParse(value.toString());
      if (result == -3) {
        finish(seq, true);
        return;
      }
      if (result == null || result == -1) {
        return;
      }
      if (applied != result || waiting || failed) {
        applied = result;
        finish(seq, false);
      }
    } catch (_) {
      // A redirect may discard the JS context. Retry on the next tick.
    } finally {
      checking = false;
    }
  }

  Future<void> chooseHeight(int value) async {
    setState(() => height = value);
    unawaited(checkPlayer(attempt));
    try {
      final prefs = await SharedPreferences.getInstance();
      if (height != value) return;
      if (await prefs.setInt(qualityPreference, value)) return;
    } catch (_) {}
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ar
                ? 'تعذر حفظ الدقة للمرة المقبلة'
                : 'Could not save your preference',
          ),
        ),
      );
  }

  String qualityLabel(int h) => h == 0 ? (ar ? 'تلقائي' : 'Auto') : '${h}p';

  bool get ar => L10n.code == 'ar';
  @override
  void initState() {
    super.initState();
    prepare();
  }

  Future<void> prepare() async {
    final seq = ++attempt;
    poll?.cancel();
    web = null;
    applied = null;
    timer?.cancel();
    timer = Timer(const Duration(seconds: 35), () {
      if (mounted && waiting && seq == attempt) {
        setState(() {
          slow = true;
          waiting = false;
        });
      }
    });
    try {
      if (!widget.archive) {
        int? saved;
        try {
          saved = (await SharedPreferences.getInstance()).getInt(
            qualityPreference,
          );
        } catch (_) {
          // Preference storage must not block playback.
        }
        if (!mounted || seq != attempt) return;
        if (saved != null && preferredHeights.contains(saved)) height = saved;
      }
      if (Platform.isWindows) {
        _windows ??= (() async {
          final dir = await getApplicationSupportDirectory();
          return WebViewEnvironment.create(
            settings: WebViewEnvironmentSettings(
              userDataFolder:
                  '${dir.path}${Platform.pathSeparator}public_video',
            ),
          );
        })();
        environment = await _windows;
      }
      if (mounted && seq == attempt) setState(() => ready = true);
    } catch (_) {
      _windows = null;
      finish(seq, true);
    }
  }

  void finish(int seq, bool error) {
    if (!mounted || seq != attempt) return;
    timer?.cancel();
    setState(() {
      waiting = false;
      failed = error;
      slow = false;
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    poll?.cancel();
    super.dispose();
  }

  Future<void> external() async {
    try {
      if (await launchUrl(widget.uri, mode: LaunchMode.externalApplication))
        return;
    } catch (_) {}
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ar ? 'تعذر فتح المتصفح' : 'Could not open browser'),
        ),
      );
  }

  String get html {
    final url = const HtmlEscape().convert(widget.uri.toString());
    return '''<!doctype html><html dir="${ar ? 'rtl' : 'ltr'}"><meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <style>body{margin:0;background:#090c12;color:white;font:16px sans-serif}
  video{width:100%;height:100vh}p{position:absolute;top:8%;width:100%;text-align:center;pointer-events:none}</style>
  <video controls playsinline autoplay src="$url"></video><p>${ar ? 'جارٍ الاتصال بالأرشيف…' : 'Connecting to Internet Archive…'}</p>
  <script>
  const v=document.querySelector('video'),msg=document.querySelector('p');
  function report(){if(v.error)msg.textContent="${ar ? 'تعذر تشغيل الملف. جرّب المشغّل الآخر أو المتصفح.' : 'Playback failed. Try the other player or browser.'} ("+v.error.code+")";
  else if(v.readyState>=2)msg.textContent="";}
  v.onloadeddata=v.onplaying=v.onerror=report;report();
  setTimeout(()=>{if(!v.error && v.readyState<2)msg.textContent="${ar ? 'الاتصال بطيء. انتظر أو جرّب المشغّل الآخر.' : 'Slow connection. Wait or switch player.'}";},20000);
  </script></html>''';
  }

  @override
  Widget build(BuildContext context) {
    final seq = attempt;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (!widget.archive)
            PopupMenuButton<int>(
              tooltip: ar ? 'دقة المشاهدة' : 'Playback quality',
              initialValue: height,
              onSelected: chooseHeight,
              itemBuilder: (_) => [
                PopupMenuItem<int>(
                  enabled: false,
                  child: Text(
                    ar
                        ? 'الحد الأعلى للدقة حسب المتاح'
                        : 'Preferred maximum quality',
                  ),
                ),
                for (final h in preferredHeights)
                  CheckedPopupMenuItem<int>(
                    value: h,
                    checked: height == h,
                    child: Text(
                      h == 360 && ar
                          ? '360p · توفير البيانات'
                          : qualityLabel(h),
                    ),
                  ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  child: Text(
                    '${ar ? 'الدقة' : 'Quality'} · ${qualityLabel(height)}',
                  ),
                ),
              ),
            ),
          if (widget.canSwitch)
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(ar ? 'مشغّل آخر' : 'Switch player'),
            ),
          IconButton(
            tooltip: ar ? 'إعادة المحاولة' : 'Retry',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                ready = false;
                failed = false;
                slow = false;
                waiting = true;
              });
              prepare();
            },
          ),
          if (widget.archive)
            IconButton(
              tooltip: ar ? 'فتح في المتصفح' : 'Open in browser',
              icon: const Icon(Icons.open_in_new),
              onPressed: external,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (waiting) const LinearProgressIndicator(),
            if (!widget.archive && height != 0 && applied != null)
              Text(
                applied == -2
                    ? (ar
                          ? 'لم يوفّر المصدر تحكماً بالدقة حالياً'
                          : 'Quality controlled by provider')
                    : (ar
                          ? 'حد الدقة المتاح: ${qualityLabel(applied!)}'
                          : 'Available cap: ${qualityLabel(applied!)}'),
              ),
            if ((slow || failed) && !widget.archive)
              Text(
                ar
                    ? 'تعذر تحميل المشغل حتى الآن. اضغط زر التحديث لإعادة المحاولة.'
                    : 'Player unavailable. Use refresh to retry.',
              ),
            if (widget.archive && (slow || failed))
              TextButton(
                onPressed: external,
                child: Text(
                  ar
                      ? 'تعذر التحميل حتى الآن. افتح المصدر في المتصفح'
                      : 'Still unavailable. Open in browser',
                ),
              ),
            if (ready)
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    IgnorePointer(
                      ignoring: masked,
                      child: Opacity(
                        opacity: masked ? 0.01 : 1,
                        child: InAppWebView(
                          initialUserScripts: widget.archive
                              ? null
                              : UnmodifiableListView([
                                  UserScript(
                                    source: bootstrapPlayer(height),
                                    injectionTime: UserScriptInjectionTime
                                        .AT_DOCUMENT_START,
                                  ),
                                ]),
                          onTitleChanged: (_, title) {
                            if (widget.archive ||
                                !mounted ||
                                seq != attempt ||
                                !(title ?? '').startsWith('maher-player:'))
                              return;
                            final status = int.tryParse(title!.split(':').last);
                            if (status == null || status == -1) return;
                            if (status != -3) applied = status;
                            finish(seq, status == -3);
                          },
                          onWebViewCreated: (controller) {
                            web = controller;
                            if (!widget.archive) {
                              poll?.cancel();
                              poll = Timer.periodic(
                                const Duration(seconds: 2),
                                (_) => checkPlayer(seq),
                              );
                            }
                          },
                          key: ValueKey(seq),
                          webViewEnvironment: environment,
                          initialData: widget.archive
                              ? InAppWebViewInitialData(data: html)
                              : null,
                          initialUrlRequest: widget.archive
                              ? null
                              : URLRequest(url: WebUri(widget.uri.toString())),
                          initialSettings: InAppWebViewSettings(
                            javaScriptEnabled: true,
                            domStorageEnabled: true,
                            mediaPlaybackRequiresUserGesture: false,
                            allowsInlineMediaPlayback: true,
                            allowFileAccess: false,
                            allowContentAccess: false,
                            useShouldOverrideUrlLoading: true,
                          ),
                          shouldOverrideUrlLoading: (_, action) async {
                            final url = action.request.url;
                            if (action.isForMainFrame == false ||
                                url?.scheme == 'about' ||
                                (widget.archive && url?.scheme == 'data'))
                              return NavigationActionPolicy.ALLOW;
                            if (url != null &&
                                url.scheme == 'https' &&
                                (url.host == 'roya.tv' ||
                                    url.host.endsWith('.roya.tv')))
                              return NavigationActionPolicy.ALLOW;
                            return NavigationActionPolicy.CANCEL;
                          },
                          onPermissionRequest: (_, req) async =>
                              PermissionResponse(
                                resources: req.resources,
                                action: PermissionResponseAction.DENY,
                              ),
                          onLoadStart: (_, __) {
                            if (!widget.archive &&
                                mounted &&
                                seq == attempt &&
                                applied != null)
                              setState(() => applied = null);
                          },
                          onLoadStop: (_, __) {
                            if (!widget.archive) {
                              unawaited(checkPlayer(seq));
                              return;
                            }
                            if (!failed) finish(seq, false);
                          },
                          onReceivedHttpError: (_, req, res) {
                            if (req.isForMainFrame == true && applied == null)
                              finish(seq, true);
                          },
                          onReceivedError: (_, req, err) {
                            if (req.isForMainFrame == true && applied == null)
                              finish(seq, true);
                          },
                        ),
                      ),
                    ),
                    if (masked)
                      ColoredBox(
                        color: Colors.black,
                        child: Center(
                          child: Text(
                            failed || slow
                                ? (ar
                                      ? 'تعذّر بدء الفيديو. تحقّق من الاتصال ثم أعد المحاولة.'
                                      : 'Video unavailable. Check your connection and retry.')
                                : (ar
                                      ? 'جارٍ تجهيز المشغّل…'
                                      : 'Loading player…'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
