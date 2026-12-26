import 'package:flutter/material.dart';
import '../l10n/l10n.dart';
import '../models/media_file_info.dart';

Future<void> playYouTubeVideo(BuildContext context, String id, String title,
    {MediaFileInfo? mediaFileInfo}) async {
  if (!context.mounted) return;
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(content: Text(tr('No authorized video available in the app'))),
  );
}
