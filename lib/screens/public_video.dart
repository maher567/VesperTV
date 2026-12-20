// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';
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
      uri.host == 'roya.tv' &&
      RegExp(r'^/(videos|program)/[0-9]+$').hasMatch(uri.path);
  if (uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443 ||
      !(archive || roya))
    return;
  if (!Platform.isWindows && !Platform.isAndroid) {
    if (native != null) return native();
    await launchUrl(uri, mode: LaunchMode.externalApplication);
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
  bool get ar => L10n.code == 'ar';
  @override
  void initState() {
    super.initState();
    prepare();
  }

  Future<void> prepare() async {
    final seq = ++attempt;
    timer?.cancel();
    timer = Timer(const Duration(seconds: 20), () {
      if (mounted && waiting) setState(() => slow = true);
    });
    try {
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
            if (slow || failed)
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
                child: InAppWebView(
                  key: ValueKey(seq),
                  webViewEnvironment: environment,
                  initialData: widget.archive
                      ? InAppWebViewInitialData(data: html)
                      : null,
                  initialUrlRequest: widget.archive
                      ? null
                      : URLRequest(url: WebUri(widget.uri.toString())),
                  initialSettings: InAppWebViewSettings(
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
                  onPermissionRequest: (_, req) async => PermissionResponse(
                    resources: req.resources,
                    action: PermissionResponseAction.DENY,
                  ),
                  onLoadStop: (_, __) {
                    if (!failed) finish(seq, false);
                  },
                  onReceivedHttpError: (_, req, res) {
                    if (req.isForMainFrame == true) finish(seq, true);
                  },
                  onReceivedError: (_, req, err) {
                    if (req.isForMainFrame == true) finish(seq, true);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
