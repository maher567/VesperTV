// SPDX-License-Identifier: GPL-3.0-only
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'clip_player.dart';
import 'reader_art.dart';
import 'channels.dart';
import 'channel_hls.dart';
import 'schedule.dart';
import 'connected.dart' show ConnectedShelf;

/// Private cookie jar for exactly one loopback origin. Never follow redirects.
class ReaderSession extends http.BaseClient {
  ReaderSession(int port, this.expired)
      : base = Uri(scheme: 'http', host: '127.0.0.1', port: port);
  final Uri base;
  late final art = ReaderArt(this, base);
  final VoidCallback expired;
  final _io = HttpClient()
    ..connectionTimeout = const Duration(seconds: 5)
    ..findProxy = (_) => 'DIRECT';
  final _jar = <String, String>{};
  bool closed = false;

  Future<HttpClientResponse> _request(Uri uri,
      [Map<String, String>? form, String? range]) async {
    if (closed || uri.origin != base.origin || uri.userInfo.isNotEmpty) {
      throw StateError('Unexpected origin');
    }
    final req = await _io.openUrl(form == null ? 'GET' : 'POST', uri);
    req.followRedirects = false;
    if (range != null) {
      req.headers.set('Range', range);
      req.headers.set('Accept-Encoding', 'identity');
    }
    for (final c in _jar.entries) {
      req.cookies.add(Cookie(c.key, c.value));
    }
    if (form != null) {
      req.headers.contentType =
          ContentType('application', 'x-www-form-urlencoded');
      req.headers.set('X-CSRFToken', _jar['r27csrf']!);
      // wsgiref reads the declared body length. URI form encoding is ASCII.
      final body = Uri(queryParameters: form).query;
      req.contentLength = body.length;
      req.add(body.codeUnits);
    }
    final res = await req.close().timeout(const Duration(seconds: 8));
    if (!closed && uri.path == '/login/') {
      for (final c in res.cookies) {
        if (c.domain == null &&
            c.path == '/' &&
            !c.secure &&
            const {'r27session', 'r27csrf'}.contains(c.name)) {
          _jar[c.name] = c.value;
        }
      }
    }
    return res;
  }

  Future<void> login(String password) async {
    final uri = base.resolve('/login/');
    final page = await _request(uri);
    await page.drain<void>();
    if (page.statusCode != 200 || !_jar.containsKey('r27csrf')) {
      throw StateError('Login unavailable');
    }
    final res =
        await _request(uri, {'username': 'reader', 'password': password});
    await res.drain<void>();
    if (res.statusCode != 302 ||
        res.headers.value('location') != '/manifest.json' ||
        !_jar.containsKey('r27session')) {
      throw StateError('Login failed');
    }
  }

  ReaderSession? _probeClient;

  WindowProbe probe(String id) {
    if (closed || !_jar.containsKey('r27session')) {
      throw StateError('Session ended');
    }
    _probeClient?.close();
    final child = ReaderSession(base.port, () {
      if (!closed) {
        close();
        expired();
      }
    });
    _probeClient = child;
    child._jar['r27session'] = _jar['r27session']!;
    return WindowProbe(child, base, id);
  }

  Future<void> logout() async {
    _probeClient?.close();
    try {
      final res = await _request(base.resolve('/logout/'), {});
      await res.drain<void>();
      if (res.statusCode != 302 || res.headers.value('location') != '/login/') {
        throw StateError('Logout failed');
      }
    } finally {
      close();
    }
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.method != 'GET') throw StateError('Read only');
    final res = await _request(request.url, null, request.headers['range']);
    if (res.statusCode == 401 || res.statusCode == 403 || res.isRedirect) {
      await res.drain<void>();
      if (!closed) {
        close();
        expired();
      }
      throw StateError('Session ended');
    }
    return http.StreamedResponse(res, res.statusCode,
        request: request,
        contentLength: res.contentLength < 0 ? null : res.contentLength,
        headers: {
          'content-type': res.headers.contentType?.mimeType ?? '',
          'content-range': res.headers.value('content-range') ?? '',
        });
  }

  @override
  void close() {
    _probeClient?.close();
    closed = true;
    _jar.clear();
    _io.close(force: true);
  }
}

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.port, this.open});
  final OpenClip? open;
  final int port;
  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final password = TextEditingController();
  ReaderSession? session;
  bool busy = false;
  bool signingOut = false;
  bool opening = false;
  int shelfRevision = 0;
  bool schedule = false;
  bool channels = false;
  String error = '';

  Future<void> change() async {
    if (busy || opening) return;
    final current = session;
    setState(() {
      busy = true;
      signingOut = current != null;
      error = '';
    });
    try {
      if (current != null) {
        await current.logout();
        session = null;
      } else {
        schedule = false;
        channels = false;
        final value = password.text;
        password.clear();
        final next = ReaderSession(widget.port, () {
          if (mounted) {
            setState(() {
              session = null;
              error = 'انتهت الجلسة أو سُحبت الصلاحية';
            });
          }
        });
        session = next;
        await next.login(value);
      }
    } catch (_) {
      session?.close();
      session = null;
      error = current == null
          ? 'تعذّر الدخول'
          : 'خرجت محليًا وتعذّر تأكيد الخروج على الخادم';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    password.dispose();
    session?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep the shelf mounted but hidden until the CSRF logout finishes.
    if (session != null && (!busy || signingOut)) {
      return Offstage(
          offstage: busy,
          child: Stack(children: [
            ExcludeFocus(
                excluding: opening,
                child: AbsorbPointer(
                    absorbing: opening,
                    child: Column(children: [
                      Wrap(alignment: WrapAlignment.spaceBetween, children: [
                        if (!channels)
                          TextButton.icon(
                              onPressed: () =>
                                  setState(() => schedule = !schedule),
                              icon: Icon(schedule
                                  ? Icons.grid_view
                                  : Icons.calendar_month),
                              label: Text(
                                  schedule ? 'العودة للفهرس' : 'جدول العرض')),
                        if (!schedule && widget.open != null)
                          TextButton(
                              onPressed: () =>
                                  setState(() => channels = !channels),
                              child:
                                  Text(channels ? 'العودة للفهرس' : 'القنوات')),
                        TextButton(
                            onPressed: change, child: const Text('خروج')),
                      ]),
                      Expanded(
                          child: channels
                              ? PreviewChannels(
                                  client: session!,
                                  base: session!.base,
                                  probe: session!.probe,
                                  play: (id, hls) async {
                                    if (busy || opening || session == null) {
                                      return;
                                    }
                                    final current = session!;
                                    setState(() => opening = true);
                                    try {
                                      final deliver = hls
                                          ? stageChannelHls
                                          : deliverChannel;
                                      await deliver(context, current,
                                          current.base, id, widget.open!);
                                    } finally {
                                      if (mounted) {
                                        setState(() => opening = false);
                                      }
                                    }
                                  })
                              : schedule
                                  ? ReleaseSchedule(
                                      client: session!, base: session!.base)
                                  : ConnectedShelf(
                                      key: ValueKey(shelfRevision),
                                      art: session!.art,
                                      port: widget.port,
                                      client: session!,
                                      play: widget.open == null
                                          ? null
                                          : (api, episode) async {
                                              if (busy ||
                                                  opening ||
                                                  session == null) {
                                                return;
                                              }
                                              final current = session!;
                                              setState(() => opening = true);
                                              try {
                                                await deliverClip(
                                                    context,
                                                    current.base,
                                                    current,
                                                    api,
                                                    episode,
                                                    widget.open!);
                                              } catch (_) {
                                                if (context.mounted &&
                                                    session == current) {
                                                  // Discard stale metadata and artwork on denial.
                                                  shelfRevision++;
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(const SnackBar(
                                                          content: Text(
                                                              'تعذّر تشغيل الحلقة. تحقّق من الإتاحة.')));
                                                }
                                              } finally {
                                                if (mounted) {
                                                  setState(
                                                      () => opening = false);
                                                }
                                              }
                                            })),
                    ]))),
            if (opening) const Center(child: CircularProgressIndicator()),
          ]));
    }
    if (busy) return const Center(child: CircularProgressIndicator());
    return Center(
        child: SingleChildScrollView(
            child: SizedBox(
                width: 320,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('معاينة رمضان · دخول القارئ'),
                  TextField(
                      controller: password,
                      obscureText: true,
                      autofillHints: null,
                      enableIMEPersonalizedLearning: false,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: const InputDecoration(
                          labelText: 'كلمة المرور المحلية'),
                      onSubmitted: (_) => change()),
                  if (error.isNotEmpty) Text(error),
                  FilledButton(onPressed: change, child: const Text('دخول')),
                ]))));
  }
}
