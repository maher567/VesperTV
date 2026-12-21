// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';
import 'dart:collection';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/shahid_catalog.dart';

Future<void> playShahid(
  BuildContext context,
  ShahidSeries series,
  int index,
) async {
  Future<void> external(BuildContext ctx) async {
    try {
      if (await launchUrl(
        series.player(index, embed: false),
        mode: LaunchMode.externalApplication,
      ))
        return;
    } catch (_) {}
    if (ctx.mounted)
      ScaffoldMessenger.of(ctx)
          .showSnackBar(const SnackBar(content: Text('تعذّر فتح صفحة الحلقة')));
  }

  if (!Platform.isWindows && !Platform.isAndroid && !Platform.isIOS)
    return external(context);
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (ctx) => Scaffold(
        appBar: AppBar(
          title: Text('${series.name} · الحلقة ${index + 1}'),
          actions: [
            TextButton.icon(
              onPressed: () => external(ctx),
              icon: const Icon(Icons.open_in_new),
              label: const Text('فتح في شاهد'),
            ),
          ],
        ),
        body: _PublisherEmbed(series.player(index)),
      ),
    ),
  );
}

// Preserve the publisher's iframe, origin, controls and in-player ads.
const _videoOnly = r'''(() => {
 if(window!==window.top || location.hostname!=='www.btolat.com')return;
 function apply(){
 if(!document.documentElement||document.getElementById('maher-clip-layout'))return;
 const style=document.createElement('style');
 style.id='maher-clip-layout';
 style.textContent=`
 html,body {overflow:hidden!important;background:#000!important;margin:0!important;}
 body *:not(:has(.vbox iframe)):not(.vbox):not(.vbox iframe){display:none!important}
 body *:has(.vbox iframe),body .vbox{display:contents!important}
 body .vbox iframe{display:block!important;position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;max-width:none!important;max-height:none!important;border:none!important;z-index:2147483647!important}
 `;
 document.documentElement.appendChild(style);
 }
 if(document.documentElement)apply();else {const observer=new MutationObserver(()=>{if(document.documentElement){observer.disconnect();apply()}});observer.observe(document,{childList:true});}
})();
''';

Future<void> playBtolat(BuildContext context, Uri page) async {
  if (page.origin != 'https://www.btolat.com' ||
      page.userInfo.isNotEmpty ||
      !RegExp(r'^/video/\d+$').hasMatch(page.path))
    return;
  if (!Platform.isWindows &&
      !Platform.isAndroid &&
      !Platform.isIOS &&
      !Platform.isMacOS) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('المشغل المدمج غير متاح على هذا النظام')),
    );
    return;
  }
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (ctx) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _PublisherEmbed(page),
              const PositionedDirectional(
                top: 6,
                start: 8,
                child: Material(
                  color: Colors.black54,
                  shape: CircleBorder(),
                  child: BackButton(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PublisherEmbed extends StatefulWidget {
  const _PublisherEmbed(this.uri);
  final Uri uri;
  @override
  State<_PublisherEmbed> createState() => _EmbedState();
}

class _EmbedState extends State<_PublisherEmbed> {
  static Future<WebViewEnvironment>? environment;
  static Future<WebViewEnvironment> create() async {
    final dir = await getApplicationSupportDirectory();
    return WebViewEnvironment.create(
      settings: WebViewEnvironmentSettings(
        userDataFolder: '${dir.path}/PublisherWebView',
      ),
    );
  }

  bool get clip => widget.uri.host == 'www.btolat.com';
  Timer? timeout;
  @override
  void initState() {
    super.initState();
    arm();
  }

  void arm() {
    timeout?.cancel();
    timeout = Timer(const Duration(seconds: 35), () {
      if (mounted && loading) setState(() => failed = true);
    });
  }

  @override
  void dispose() {
    timeout?.cancel();
    super.dispose();
  }

  bool failed = false;
  bool loading = true;
  @override
  Widget build(BuildContext context) => FutureBuilder<WebViewEnvironment>(
    future: Platform.isWindows ? (environment ??= create()) : null,
    builder: (context, snapshot) {
      if (snapshot.hasError || failed)
        return Center(
          child: FilledButton.icon(
            onPressed: () {
              if (snapshot.hasError) environment = null;
              setState(() {
                loading = true;
                failed = false;
              });
              arm();
            },
            icon: const Icon(Icons.refresh),
            label: const Text('تعذر تحميل المشغل · إعادة المحاولة'),
          ),
        );
      if (snapshot.connectionState == ConnectionState.waiting)
        return const Center(child: CircularProgressIndicator());
      return Stack(
        fit: StackFit.expand,
        children: [
          InAppWebView(
            webViewEnvironment: snapshot.data,
            initialUrlRequest: URLRequest(url: WebUri(widget.uri.toString())),
            initialUserScripts: clip
                ? UnmodifiableListView([
                    UserScript(
                      source: _videoOnly,
                      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                    ),
                  ])
                : null,
            shouldOverrideUrlLoading: (_, action) async {
              if (!clip || !action.isForMainFrame)
                return NavigationActionPolicy.ALLOW;
              return action.request.url?.toString() == widget.uri.toString()
                  ? NavigationActionPolicy.ALLOW
                  : NavigationActionPolicy.CANCEL;
            },
            initialSettings: InAppWebViewSettings(
              useShouldOverrideUrlLoading: clip,
              mediaPlaybackRequiresUserGesture: false,
              allowFileAccess: false,
              allowContentAccess: false,
              allowsInlineMediaPlayback: true,
            ),
            onLoadStop: (controller, url) async {
              if (clip) {
                if (url?.scheme == 'about') return;
                try {
                  await controller.evaluateJavascript(source: _videoOnly);
                  final ready = await controller.evaluateJavascript(
                    source: "!!document.querySelector('.vbox iframe')",
                  );
                  if (ready != true) {
                    if (mounted) setState(() => failed = true);
                    return;
                  }
                } catch (_) {
                  if (mounted) setState(() => failed = true);
                  return;
                }
              }

              if (mounted) setState(() => loading = false);
            },
            onReceivedError: (_, request, error) {
              if (mounted && request.isForMainFrame == true)
                setState(() => failed = true);
            },
          ),
          if (loading)
            const Align(
              alignment: Alignment.topCenter,
              child: LinearProgressIndicator(),
            ),
        ],
      );
    },
  );
}
