// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

typedef SeriesEntry = ({String name, String? art, String? subtitle});

/// Physical left edge in Arabic and English. Route focus stays in the panel
/// while the remote browses its results.
Future<int?> showSeriesPanel(BuildContext context, List<SeriesEntry> items) {
  final ar = L10n.code == 'ar';
  var query = '';
  return showGeneralDialog<int>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 230),
    transitionBuilder: (_, a, __, child) => SlideTransition(
      position: Tween(
        begin: const Offset(-1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
      child: child,
    ),
    pageBuilder: (context, _, __) => Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: 380,
        child: Material(
          color: const Color(0xff101823),
          elevation: 18,
          child: SafeArea(
            child: StatefulBuilder(
              builder: (context, refresh) {
                final hits = items.indexed
                    .where((pair) => pair.$2.name.toLowerCase().contains(query))
                    .toList();
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 12, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              ar ? 'المسلسلات' : 'Series',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 23,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: TextField(
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: ar ? 'ابحث عن مسلسل' : 'Find a series',
                          filled: true,
                          fillColor: Colors.white10,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (s) =>
                            refresh(() => query = s.trim().toLowerCase()),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (hits.isEmpty) Text(ar ? 'لا توجد نتائج' : 'No results'),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        itemCount: hits.length,
                        itemBuilder: (context, i) {
                          final (idx, t) = hits[i];
                          return ListTile(
                            autofocus: i == 0,
                            focusColor: Colors.white12,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 90,
                                height: 51,
                                child: t.art == null
                                    ? const Icon(Icons.tv)
                                    : Image.network(
                                        t.art!,
                                        cacheWidth: 180,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(Icons.tv),
                                      ),
                              ),
                            ),
                            title: Text(
                              t.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: t.subtitle == null
                                ? null
                                : Text(
                                    t.subtitle!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white60,
                                    ),
                                  ),
                            onTap: () => Navigator.pop(context, idx),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}
