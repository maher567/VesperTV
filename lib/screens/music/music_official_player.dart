// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/music/music_player.dart';
import '../youtube_playback.dart';

Future<void> offerOfficialMusic(
  BuildContext context,
  String id,
  String title,
) async {
  final action = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      content: const Text(
        'طلبت خدمة الموسيقى التحقق من الاتصال. يمكنك تشغيل الأغنية بمشغّل يوتيوب الرسمي، أو إكمال التحقق في المتصفح.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, 2),
          child: const Text('فتح في المتصفح'),
        ),
        FilledButton(
          autofocus: true,
          onPressed: () => Navigator.pop(ctx, 1),
          child: const Text('تشغيل داخل التطبيق'),
        ),
      ],
    ),
  );
  if (!context.mounted ||
      action == null ||
      MusicPlayer.instance.current?.videoId != id)
    return;
  if (action == 1) {
    await playYouTubeVideo(context, id, title);
    return;
  }
  try {
    if (await launchUrl(
      Uri.https('music.youtube.com', '/watch', {'v': id}),
      mode: LaunchMode.externalApplication,
    ))
      return;
  } catch (_) {}
  MusicPlayer.notice?.call('تعذّر فتح يوتيوب في المتصفح.');
}
