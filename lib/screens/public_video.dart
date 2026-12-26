// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/material.dart';

const publisherUnavailable = 'لا يتوفر فيديو مباشر مصرّح به داخل التطبيق';

Future<void> unavailableVideo(BuildContext context) async {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(
        content: Text(publisherUnavailable, textDirection: TextDirection.rtl)));
}

// Only a catalogued ArchiveVideo supplies a native callback. Never load a
// publisher page, even if it looks like a file or has an external handler.
Future<void> openPublicVideo(BuildContext context, String title, Uri uri,
    {Future<void> Function()? native}) async {
  if (native == null ||
      uri.scheme != 'https' ||
      uri.host != 'archive.org' ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443 ||
      !uri.path.startsWith('/download/')) {
    return unavailableVideo(context);
  }
  await native();
}
