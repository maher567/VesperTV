// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class ReleaseSchedule extends StatefulWidget {
  const ReleaseSchedule({super.key, required this.client, required this.base});
  final http.Client client;
  final Uri base;

  @override
  State<ReleaseSchedule> createState() => _ReleaseScheduleState();
}

typedef _Slot = ({String label, DateTime local, bool available});

class _ReleaseScheduleState extends State<ReleaseSchedule> {
  final refresh = FocusNode();

  @override
  void initState() {
    super.initState();
    refresh.requestFocus();
  }

  @override
  void dispose() {
    refresh.dispose();
    super.dispose();
  }

  late Future<List<_Slot>> slots = fetch();

  Future<List<_Slot>> fetch() async {
    final response =
        await widget.client.get(widget.base.resolve('/schedule.json'));
    if (response.statusCode != 200) throw const FormatException();
    final rows = jsonDecode(utf8.decode(response.bodyBytes))['slots'] as List;
    return rows.map((row) {
      final instant = DateTime.parse(row['utc'] as String);
      if (!instant.isUtc) throw const FormatException();
      return (
        label:
            '${row['series']} · الموسم ${row['season']} · الحلقة ${row['episode']}',
        local: instant.toLocal(),
        available: row['available'] as bool,
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<_Slot>>(
      future: slots,
      builder: (context, snapshot) {
        final busy = snapshot.connectionState != ConnectionState.done;
        final rows = snapshot.data ?? const <_Slot>[];
        return Column(children: [
          const Text('جدول العرض · بالتوقيت المحلي'),
          TextButton.icon(
            focusNode: refresh,
            onPressed: () {
              if (!busy) {
                setState(() {
                  slots = fetch();
                });
              }
            },
            icon: const Icon(Icons.refresh),
            label: const Text('تحديث المواعيد'),
          ),
          Expanded(
              child: busy
                  ? const Center(child: CircularProgressIndicator())
                  : snapshot.hasError
                      ? const Center(child: Text('تعذّر تحديث الجدول'))
                      : rows.isEmpty
                          ? const Center(child: Text('لا توجد مواعيد معلنة'))
                          : ListView.builder(
                              itemCount: rows.length,
                              itemBuilder: (context, i) {
                                final slot = rows[i];
                                final color = slot.available
                                    ? Colors.tealAccent
                                    : Colors.amberAccent;
                                return Card(
                                  color: const Color(0xff171e30),
                                  child: ListTile(
                                    leading: Icon(
                                        slot.available
                                            ? Icons.check_circle_outline
                                            : Icons.schedule,
                                        color: color),
                                    title: Text(slot.label),
                                    subtitle: Text(
                                        slot.local
                                            .toIso8601String()
                                            .substring(0, 16)
                                            .replaceFirst('T', ' '),
                                        textDirection: TextDirection.ltr),
                                    trailing: Text(
                                        slot.available ? 'متاحة الآن' : 'قادمة',
                                        style: TextStyle(color: color)),
                                  ),
                                );
                              })),
        ]);
      });
}
