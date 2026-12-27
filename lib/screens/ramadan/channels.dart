// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';
import 'dart:async';
import 'channel_hls.dart';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'clip_player.dart';
import 'connected.dart' show RemoteTile, ivory, muted;

final _channelId = RegExp(r'^r27-c[1-9][0-9]*$');

Future<Map<String, dynamic>> _read(http.Client client, Uri uri) async {
  final response = await client.get(uri).timeout(const Duration(seconds: 8));
  if (response.statusCode != 200 ||
      response.headers['content-type'] != 'application/json') {
    throw const FormatException();
  }
  return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
}

Future<void> deliverChannel(BuildContext context, http.Client client, Uri base,
    String id, OpenClip open) async {
  if (!_channelId.hasMatch(id)) throw const FormatException();
  final source = await _read(client, base.resolve('/live/v1/$id/source.json'));
  final path = '/live/v1/$id.mp4';
  if (source['kind'] != 'synthetic-mp4' || source['path'] != path) {
    throw const FormatException();
  }
  if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
    await openPreviewFile(context, client, base.resolve(path), open);
  }
}

typedef _Channel = ({String id, String name, String group, int position});

class PreviewChannels extends StatefulWidget {
  const PreviewChannels(
      {super.key,
      required this.client,
      required this.base,
      required this.probe,
      required this.play});
  final http.Client client;
  final Uri base;
  final WindowProbe Function(String) probe;
  final Future<void> Function(String, bool) play;
  @override
  State<PreviewChannels> createState() => _PreviewChannelsState();
}

class _PreviewChannelsState extends State<PreviewChannels> {
  late Future<List<_Channel>> listing = load();
  String? group;
  bool unavailable = false;
  bool hls = false, rolling = false;
  WindowProbe? probe;
  Timer? timer;
  String? status;

  void stop() {
    timer?.cancel();
    probe?.close();
    probe = null;
    status = null;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  Future<void> updateWindow(WindowProbe current, String name) async {
    try {
      final number = await current.poll();
      if (!mounted || current != probe) return;
      setState(() => status = '$name · وصل المقطع $number');
      timer =
          Timer(const Duration(seconds: 2), () => updateWindow(current, name));
    } catch (_) {
      if (!mounted || current != probe) return;
      // A fresh manifest or segment can fail after the channel expires.
      refresh(probeStopped: true);
    }
  }

  Future<List<_Channel>> load() async {
    final data = await _read(
        widget.client, widget.base.resolve('/live/v1/channels.json'));
    final ids = <String>{};
    return (data['channels'] as List).map((row) {
      final id = row['id'] as String;
      if (!_channelId.hasMatch(id) || !ids.add(id)) {
        throw const FormatException();
      }
      return (
        id: id,
        name: row['name'] as String,
        group: row['group'] as String,
        position: row['position'] as int
      );
    }).toList();
  }

  void refresh({bool failed = false, bool probeStopped = false}) {
    stop();
    setState(() {
      if (probeStopped) status = 'توقّف الفحص. تحقّق من إتاحة القناة.';
      unavailable = failed;
      group = null;
      listing = load();
    });
  }

  Future<void> choose(_Channel row, FocusNode node) async {
    final id = row.id;
    try {
      if (rolling) {
        stop();
        final current = probe = widget.probe(id);
        setState(() => status = 'جارٍ فحص النافذة…');
        await updateWindow(current, row.name);
        return;
      }
      await widget.play(id, hls);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && node.context != null && node.canRequestFocus) {
          node.requestFocus();
        }
      });
    } catch (_) {
      if (mounted) refresh(failed: true);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<_Channel>>(
      future: listing,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snapshot.data ?? const <_Channel>[];
        return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            children: [
              const Text('قنوات تجريبية',
                  style: TextStyle(
                      color: ivory, fontSize: 24, fontWeight: FontWeight.bold)),
              const Text('مقطع اختبار محلي صامت لكل القنوات · لا يوجد بث حي',
                  style: TextStyle(color: muted)),
              if (unavailable)
                const Text('تعذّر تشغيل القناة. تحقّق من الإتاحة.',
                    style: TextStyle(color: ivory)),
              if (snapshot.hasError)
                const Text('تعذّر تحميل القنوات')
              else if (rows.isEmpty)
                const Text('لا توجد قنوات منشورة'),
              Wrap(spacing: 10, children: [
                FilterChip(
                    label: const Text('تجربة HLS'),
                    selected: hls,
                    onSelected: (v) => setState(() {
                          stop();
                          rolling = false;
                          hls = v;
                        })),
                FilterChip(
                    label: const Text('بث متجدد تجريبي · فحص فقط'),
                    selected: rolling,
                    onSelected: (v) => setState(() {
                          stop();
                          hls = false;
                          rolling = v;
                        })),
                TextButton.icon(
                    autofocus: rows.isEmpty,
                    onPressed: refresh,
                    icon: const Icon(Icons.refresh),
                    label: Text(snapshot.hasError
                        ? 'المحاولة مجددًا'
                        : 'تحديث القنوات')),
                if (rows.isNotEmpty)
                  for (final name in <String?>{
                    null,
                    ...rows.map((c) => c.group)
                  })
                    ChoiceChip(
                        label: Text(name ?? 'الكل'),
                        selected: group == name,
                        onSelected: (_) => setState(() {
                              stop();
                              group = name;
                            })),
              ]),
              if (rolling)
                Text(status ?? 'اختر قناة لفحص وصول المقاطع دون تشغيل فيديو.',
                    style: const TextStyle(color: ivory)),
              if (probe != null)
                TextButton(
                    onPressed: () => setState(stop),
                    child: const Text('إيقاف الفحص')),
              for (final row
                  in rows.where((c) => group == null || c.group == group))
                Padding(
                    key: ValueKey("channel-${row.id}"),
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: RemoteTile(
                        id: row.id,
                        initial: row == rows.first,
                        onOpen: (node) => choose(row, node),
                        child: ListTile(
                            leading: Text('${row.position}',
                                style: const TextStyle(color: ivory)),
                            title: Text(row.name),
                            subtitle: Text(row.group),
                            trailing: Icon(rolling
                                ? Icons.network_check
                                : Icons.play_circle_outline)))),
            ]);
      });
}
