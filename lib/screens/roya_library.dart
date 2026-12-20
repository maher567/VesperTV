// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/roya_catalog.dart';
import 'public_video.dart';

Future<void> openRoyaTitle(BuildContext context, RoyaTitle title) async {
  if (title.episodes.length == 1)
    return openPublicVideo(
      context,
      title.name,
      royaVideo(title.episodes.keys.first),
    );
  final ar = L10n.code == 'ar';
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (ctx) => Scaffold(
        appBar: AppBar(title: Text(title.name)),
        body: SafeArea(
          child: ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.video_library),
                title: Text(
                  ar
                      ? 'صفحة المسلسل وكل الحلقات المتاحة على رؤيا'
                      : 'All available episodes on Roya',
                ),
                onTap: () => openPublicVideo(ctx, title.name, title.program),
              ),
              for (final entry in title.episodes.entries)
                ListTile(
                  leading: const Icon(Icons.play_circle_outline),
                  title: Text(entry.value),
                  onTap: () =>
                      openPublicVideo(ctx, entry.value, royaVideo(entry.key)),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> openRoyaHighlights(BuildContext context) async {
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (ctx) => Scaffold(
        appBar: AppBar(
          title: const Text('ملخصات كأس الأردن للناشئين 2026 · رؤيا'),
        ),
        body: SafeArea(
          child: ListView(
            children: [
              for (final entry in royaHighlights.entries)
                ListTile(
                  leading: const Icon(Icons.play_circle_outline),
                  title: Text(entry.value),
                  onTap: () =>
                      openPublicVideo(ctx, entry.value, royaVideo(entry.key)),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
