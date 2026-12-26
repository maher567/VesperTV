// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/material.dart';

import '../../widgets/top_notice_overlay.dart';
import '../public_video.dart';

/// A failed audio request must never escalate to an external watch page.
Future<void> offerOfficialMusic(
  BuildContext context,
  String id,
  String title,
) async {
  if (context.mounted) TopNotice.show(publisherUnavailable);
}
