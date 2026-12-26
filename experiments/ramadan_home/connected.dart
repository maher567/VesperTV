import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:nox_iptv/models/archive_models.dart';
import 'package:nox_iptv/services/archive_api_service.dart';
import 'main.dart' show RamadanApp, RemoteTile, ink, rose, ivory, muted, label;
import 'scene.dart';

void main() => runApp(connectedApp(8765));

Widget connectedApp(int port, {String? family}) =>
    RamadanApp(family: family, content: ConnectedShelf(port: port));

// This fixture-only identity is accepted by adapter.py, never by a real service.
class _Viewer extends http.BaseClient {
  _Viewer(this.port);
  final int port;
  final _client = IOClient(HttpClient()..findProxy = (_) => 'DIRECT');
  @override
  Future<http.StreamedResponse> send(http.BaseRequest req) {
    final url = req.url;
    if (req.method != 'GET' ||
        url.scheme != 'http' ||
        url.host != '127.0.0.1' ||
        url.port != port ||
        url.userInfo.isNotEmpty) {
      throw StateError('Local fixture only');
    }
    req.followRedirects = false;
    req.headers['Authorization'] = 'Bearer fixture-watch';
    return _client.send(req);
  }

  @override
  void close() => _client.close();
}

class ConnectedShelf extends StatefulWidget {
  const ConnectedShelf({super.key, required this.port, this.client, this.play});
  final Future<void> Function(ArchiveApiService, ArchiveVideo)? play;
  final http.Client? client;
  final int port;
  @override
  State<ConnectedShelf> createState() => _ConnectedShelfState();
}

class _ConnectedShelfState extends State<ConnectedShelf> {
  late final api =
      ArchiveApiService(client: widget.client ?? _Viewer(widget.port));
  late Future<ArchiveMeta?> load = fetch();
  Future<ArchiveMeta?> fetch() async {
    final source = await api
        .fetchManifest('http://127.0.0.1:${widget.port}/manifest.json');
    final rows = await api.fetchCatalog(source.baseUrl, source.catalogs.single);
    if (rows.isEmpty) return null;
    final show = rows.first;
    final full = await api.fetchMeta(source.baseUrl, show.type, show.id);
    if (full == null || full.id != show.id || full.type != ArchiveType.series) {
      throw const FormatException('Unexpected series');
    }
    return full.videos.isEmpty ? null : full;
  }

  @override
  void dispose() {
    api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ArchiveMeta?>(
      future: load,
      builder: (context, snapshot) {
        final busy = snapshot.connectionState != ConnectionState.done;
        // FutureBuilder retains previous data while a new request is pending.
        final show = busy ? null : snapshot.data;
        final phone = MediaQuery.sizeOf(context).width < 760;
        final pad = phone ? 18.0 : 52.0;
        return SingleChildScrollView(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              SizedBox(
                  height: phone ? 325 : 360,
                  child: Stack(children: [
                    Positioned(
                        top: 0,
                        left: 0,
                        right:
                            phone ? 0 : MediaQuery.sizeOf(context).width * .30,
                        height: phone ? 225 : 360,
                        child: const CustomPaint(painter: RiverNight(0))),
                    Positioned.fill(
                        child: DecoratedBox(
                            decoration: BoxDecoration(
                                gradient: LinearGradient(
                                    begin: phone
                                        ? Alignment.topCenter
                                        : Alignment.centerLeft,
                                    end: phone
                                        ? Alignment.bottomCenter
                                        : Alignment.centerRight,
                                    colors: [ink.withAlpha(0), ink],
                                    stops: phone
                                        ? const [.35, .69]
                                        : const [.3, .7])))),
                    Positioned(
                        right: pad,
                        bottom: phone ? 4 : 55,
                        left: pad,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              label('VesperTV  •  رمضان ٢٠٢٧', phone ? 16 : 20,
                                  color: ivory, bold: true),
                              label(show?.name ?? 'مسلسلات رمضان',
                                  phone ? 34 : 54,
                                  bold: true),
                              if (show != null)
                                label(
                                    'الموسم ${show.videos.first.season}  •  معاينة محلية',
                                    phone ? 15 : 18,
                                    color: muted)
                            ]))
                  ])),
              Padding(
                  padding: EdgeInsets.fromLTRB(pad, 12, pad, 18),
                  child: Row(children: [
                    Expanded(
                        child: label('الحلقات المتاحة', phone ? 19 : 26,
                            bold: true)),
                    if (!busy)
                      RemoteTile(
                          id: 'reload',
                          initial: show == null,
                          onOpen: () => setState(() {
                                load = fetch();
                              }),
                          child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                  color: rose,
                                  borderRadius: BorderRadius.circular(12)),
                              child: Row(children: [
                                const Icon(Icons.refresh, color: ink),
                                label('تحديث', 16, color: ink, bold: true)
                              ])))
                  ])),
              if (busy)
                const Center(child: CircularProgressIndicator(color: rose))
              else if (show == null)
                Center(
                    child: label(
                        snapshot.hasError
                            ? 'تعذر تحميل الحلقات'
                            : 'لا توجد حلقات متاحة حاليًا',
                        16,
                        color: muted))
              else
                Padding(
                    padding: EdgeInsets.symmetric(horizontal: pad),
                    child: Wrap(spacing: 22, runSpacing: 16, children: [
                      for (final v in show.videos)
                        SizedBox(
                            width: phone ? double.infinity : 310,
                            child: RemoteTile(
                                id: v.id,
                                initial: v == show.videos.first,
                                onOpen: () => details(context, v),
                                child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: ColoredBox(
                                        color: const Color(0xff151d2c),
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              AspectRatio(
                                                  aspectRatio: phone ? 2.7 : 2,
                                                  child: CustomPaint(
                                                      painter: RiverNight(1 +
                                                          (v.episode - 1) %
                                                              4))),
                                              Padding(
                                                  padding:
                                                      const EdgeInsets.all(14),
                                                  child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        label(
                                                            'الحلقة ${v.episode}  •  ${v.title}',
                                                            19,
                                                            bold: true),
                                                        label(
                                                            'تاريخ العرض  ${v.released?.split("T").first ?? "—"}',
                                                            14,
                                                            color: muted)
                                                      ]))
                                            ])))))
                    ])),
              const SizedBox(height: 24)
            ]));
      });
  void details(BuildContext context, ArchiveVideo v) async {
    final play = widget.play;
    final selected = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                key: const Key('episode-details'),
                title: Text(v.title),
                content: play != null
                    ? const Text('فيديو اختبار صامت · ٤ ثوانٍ')
                    : const Text(
                        'معاينة بيانات الحلقة فقط. لا يتوفر تشغيل فيديو.'),
                actions: [
                  if (play != null)
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('تشغيل داخل التطبيق')),
                  TextButton(
                      autofocus: true,
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('رجوع'))
                ]));
    if (mounted && selected == true && play != null) {
      await play(api, v);
    }
  }
}
