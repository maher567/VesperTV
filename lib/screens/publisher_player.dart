// SPDX-License-Identifier: GPL-3.0-only
import '../widgets/episode_captions.dart';
import '../widgets/maher_brand.dart';

import 'dart:io';
import 'dart:collection';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/shahid_catalog.dart';
import '../models/shahid_playback.dart';
import 'public_video.dart';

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
  InAppWebViewController? currentWeb;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (ctx) => Scaffold(
        appBar: AppBar(
          title: Text('${series.name} · الحلقة ${index + 1}'),
          actions: [
            CaptionButton(() => currentWeb),
            TextButton.icon(
              onPressed: () => external(ctx),
              icon: const Icon(Icons.open_in_new),
              label: const Text('فتح في شاهد'),
            ),
          ],
        ),
        body: _ShahidSession(series, index, (web) => currentWeb = web),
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

class _ShahidSession extends StatefulWidget {
  const _ShahidSession(this.series, this.index, this.bind);
  final void Function(InAppWebViewController?) bind;
  final ShahidSeries series;
  final int index;
  @override
  State<_ShahidSession> createState() => _ShahidSessionState();
}

class _ShahidSessionState extends State<_ShahidSession> {
  int attempt = 0;
  bool direct = false;
  bool blocked = false;
  void retry({bool withoutProxy = false}) {
    setState(() {
      attempt++;
      direct = withoutProxy;
      blocked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final series = widget.series;
    final index = widget.index;
    final current = attempt;
    if (!blocked)
      return _PublisherEmbed(
        series.player(index),
        key: ValueKey(current),
        direct: direct,
        bind: widget.bind,
        onNetworkDenied: () {
          if (mounted && current == attempt) {
            widget.bind(null);
            setState(() => blocked = true);
          }
        },
      );
    final alternative = royaAlternative(series, index);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 48),
              const SizedBox(height: 18),
              Text(
                'رفض شاهد تشغيل الحلقة على هذا الاتصال',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              const Text(
                'صنّف شاهد الاتصال على أنه VPN أو بروكسي. إذا كنت تستخدم أحدهما فأوقفه ثم أعد المحاولة. قد يحدث ذلك أيضًا على شبكة عادية. جرّب نقطة اتصال الهاتف إن أمكن.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (alternative != null)
                    FilledButton.icon(
                      onPressed: () => openPublicVideo(
                        context,
                        '${series.name} · الحلقة ${index + 1}',
                        alternative,
                      ),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('تشغيل الحلقة من رؤيا'),
                    ),
                  FilledButton.icon(
                    onPressed: () => retry(withoutProxy: direct),
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة المحاولة'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => Scaffold(
                          appBar: AppBar(
                            title: const Text('البحث عن الحلقة على يوتيوب'),
                          ),
                          body: _PublisherEmbed(episodeSearch(series, index)),
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.search),
                    label: const Text('البحث في يوتيوب داخل التطبيق'),
                  ),
                ],
              ),
              if (Platform.isWindows && !direct) ...[
                const Divider(height: 32),
                const Text(
                  'إذا كنت تستخدم بروكسي ويندوز، يمكنك الاتصال بشاهد مباشرة لهذه الحلقة فقط. سيرى الموقع عنوان اتصالك المباشر. لا يغيّر هذا إعدادات ويندوز ولا يوقف VPN.',
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: () => retry(withoutProxy: true),
                  child: const Text('تجربة اتصال مباشر دون بروكسي ويندوز'),
                ),
              ],
              if (direct)
                TextButton(
                  onPressed: () => retry(),
                  child: const Text('العودة لاتصال النظام'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PublisherEmbed extends StatefulWidget {
  const _PublisherEmbed(
    this.uri, {
    super.key,
    this.direct = false,
    this.onNetworkDenied,
    this.bind,
  });
  final void Function(InAppWebViewController?)? bind;
  final bool direct;
  final VoidCallback? onNetworkDenied;
  final Uri uri;
  @override
  State<_PublisherEmbed> createState() => _EmbedState();
}

class _EmbedState extends State<_PublisherEmbed> {
  static final environments = <bool, Future<WebViewEnvironment>>{};
  Timer? probe;
  int generation = 0;
  void checkPlayer(InAppWebViewController controller) {
    probe?.cancel();
    final seq = ++generation;
    Future<void> check() async {
      if (!mounted || seq != generation || failed) return;
      try {
        final status = await controller.evaluateJavascript(source: shahidProbe);
        if (!mounted || seq != generation || failed) return;
        if (status == 'network') {
          widget.onNetworkDenied?.call();
          return;
        }
        if (status == 'playing') {
          timeout?.cancel();
          if (loading) setState(() => loading = false);
          return;
        }
        if (status == 'other') return;
      } catch (_) {
        /* The provider may still be navigating. */
      }
      if (mounted && seq == generation && !failed)
        probe = Timer(const Duration(seconds: 2), check);
    }

    unawaited(check());
  }

  static Future<WebViewEnvironment> create(bool direct) async {
    final dir = await getApplicationSupportDirectory();
    return WebViewEnvironment.create(
      settings: WebViewEnvironmentSettings(
        additionalBrowserArguments: direct ? '--no-proxy-server' : null,
        userDataFolder: '${dir.path}/PublisherWebView${direct ? "Direct" : ""}',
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
      if (mounted && loading)
        setState(() {
          if (widget.onNetworkDenied == null)
            failed = true;
          else
            loading =
                false; // keep sign-in, consent and manual controls accessible.
        });
    });
  }

  @override
  void dispose() {
    timeout?.cancel();
    probe?.cancel();
    super.dispose();
  }

  bool failed = false;
  bool loading = true;
  @override
  Widget build(BuildContext context) => FutureBuilder<WebViewEnvironment>(
    future: Platform.isWindows
        ? (environments[widget.direct] ??= create(widget.direct))
        : null,
    builder: (context, snapshot) {
      if (snapshot.hasError || failed)
        return Center(
          child: FilledButton.icon(
            onPressed: () {
              if (snapshot.hasError) environments.remove(widget.direct);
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
            onWebViewCreated: (web) => widget.bind?.call(web),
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
            onLoadStart: (controller, url) {
              if (widget.onNetworkDenied != null) {
                generation++;
                probe?.cancel();
              }
            },
            onLoadStop: (controller, url) async {
              if (widget.onNetworkDenied != null &&
                  url?.host == 'shahid.mbc.net') {
                checkPlayer(controller);
                return;
              }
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
          if (clip || widget.uri.host == 'shahid.mbc.net') const MaherCorner(),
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
