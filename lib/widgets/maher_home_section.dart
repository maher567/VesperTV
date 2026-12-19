// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

/// Maps a physical arrow to the visual order of the horizontal list.
/// An empty list or an edge never requests a new focus node.
int maherHomeNextIndex({
  required int index,
  required int count,
  required bool towardRight,
  required TextDirection direction,
}) {
  if (count <= 0) return index;
  final forward = towardRight == (direction == TextDirection.ltr);
  return (index + (forward ? 1 : -1)).clamp(0, count - 1);
}

/// A compact section title for the cinema palettes. No new focus target,
/// animation, network request or media source is introduced.
class MaherHomeSection extends StatelessWidget {
  const MaherHomeSection({
    super.key,
    required this.title,
    required this.count,
  });

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      header: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Leave room for long Arabic titles and larger text sizes.
          final showCount = constraints.maxWidth >= 280 &&
              MediaQuery.textScalerOf(context).scale(12) <= 18;
          return Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 3,
                  height: 18,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (showCount) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    tr('Items: {n}', {'n': count}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
