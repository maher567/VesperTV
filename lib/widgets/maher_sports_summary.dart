// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/sports.dart';

/// Counts the selected day's loaded events, not future or team-specific rows.
/// IDs are scoped by league; repeated rows of the same event count once.
/// The last occurrence wins when a feed repeats an event with newer data.
class SportsDaySummary {
  const SportsDaySummary({
    required this.live,
    required this.upcoming,
    required this.finished,
  });

  factory SportsDaySummary.fromGames(Iterable<SportsGame> games) {
    final unique = <(String, String, int), SportsGame>{};
    for (final game in games) {
      unique[(game.league.id, game.id, game.start.millisecondsSinceEpoch)] =
          game;
    }
    var live = 0, upcoming = 0, finished = 0;
    for (final game in unique.values) {
      switch (game.state) {
        case GameState.live:
          live++;
        case GameState.pre:
          upcoming++;
        case GameState.post:
          finished++;
      }
    }
    return SportsDaySummary(live: live, upcoming: upcoming, finished: finished);
  }

  final int live;
  final int upcoming;
  final int finished;
  int get total => live + upcoming + finished;
}

/// Read-only overview; never includes team scores or creates focus targets.
/// It lives inside the existing horizontally scrolling tools row so it
/// does not reduce the video/player height.
class MaherSportsSummary extends StatelessWidget {
  const MaherSportsSummary({
    super.key,
    required this.summary,
    required this.loading,
    required this.unavailable,
  });

  final SportsDaySummary summary;
  final bool loading;
  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (loading || unavailable) {
      return Text(
        tr(loading ? 'Updating schedule…' : 'Schedule unavailable'),
        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _count(context, Icons.sensors, tr('Live'), summary.live),
        const SizedBox(width: 8),
        _count(context, Icons.schedule, tr('Upcoming'), summary.upcoming),
        const SizedBox(width: 8),
        _count(context, Icons.check_circle_outline, tr('Finished events'),
            summary.finished),
      ],
    );
  }

  Widget _count(BuildContext context, IconData icon, String label, int count) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '$label: $count',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: scheme.primary),
              const SizedBox(width: 5),
              Text('$label: $count',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}
