// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../models/sports.dart';
import '../utils/time_format.dart';
import 'team_match_card.dart';

class SeriesTile extends StatelessWidget {
  const SeriesTile(
    this.name,
    this.cover,
    this.info,
    this.plot,
    this.onTap, {
    super.key,
  });
  final String name, cover, info, plot;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xff211e2c),
    clipBehavior: Clip.antiAlias,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                CachedNetworkImage(
                  imageUrl: cover,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -.28),
                  memCacheWidth: 640,
                  placeholder: (_, __) =>
                      const Icon(Icons.movie_outlined, color: Colors.white38),
                  errorWidget: (_, __, ___) =>
                      const Icon(Icons.movie_outlined, color: Colors.white38),
                ),
                const PositionedDirectional(
                  bottom: 7,
                  end: 7,
                  child: CircleAvatar(
                    radius: 15,
                    backgroundColor: Colors.black54,
                    child: Icon(Icons.play_arrow_rounded, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    height: 1.28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  info,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xffcfbaff),
                    height: 1.3,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  plot,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    height: 1.36,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class MatchTile extends StatelessWidget {
  const MatchTile(
    this.game, {
    super.key,
    required this.focusNode,
    required this.hideScores,
    required this.open,
    required this.options,
    required this.highlights,
  });
  final SportsGame game;
  final FocusNode focusNode;
  final bool hideScores;
  final VoidCallback open, options, highlights;

  // The two-column grid supplies the width. Keep the original Sports
  // face, glass and team colours, scaling the crests with the available space.
  Widget _matchup(TeamCardColors colors) {
    final first = game.first.score;
    final second = game.second.score;
    final hasScore =
        !hideScores &&
        game.state != GameState.pre &&
        first != null &&
        first.isNotEmpty &&
        second != null &&
        second.isNotEmpty;
    final status = switch (game.state) {
      GameState.pre => TimeFormat.hm.format(game.start.toLocal()),
      GameState.live => game.statusText.isEmpty ? 'مباشر' : game.statusText,
      GameState.post => 'انتهت المباراة',
    };
    return LayoutBuilder(
      builder: (context, box) {
        final logo = (box.maxWidth * .21).clamp(34.0, 86.0);
        final code = (box.maxWidth * .047).clamp(10.0, 16.0);
        // The background paints game.first on the physical left, even in RTL.
        return Directionality(
          textDirection: TextDirection.ltr,
          child: TeamCardFace(
            game: game,
            colors: colors,
            middle: hasScore ? '$first – $second' : status,
            sub: hasScore ? status : null,
            logoSize: logo,
            codeSize: code,
            middleSize: (box.maxWidth * .094).clamp(17.0, 36.0),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final live = game.state == GameState.live;
    final recap = game.state == GameState.post && game.league.soccer;
    final colors = TeamCardColors.of(game) ?? TeamCardColors.plain;
    final face = Material(
      color: const Color(0xff162329),
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          Positioned.fill(
            child: TeamMatchBackground(
              colors: colors,
              game: game.isEventOnly ? null : game,
              bands: true,
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              focusNode: focusNode,
              onTap: open,
              onLongPress: options,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 10, 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            game.league.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (live)
                          const Padding(
                            padding: EdgeInsetsDirectional.only(start: 4),
                            child: Icon(
                              Icons.circle,
                              size: 8,
                              color: Colors.redAccent,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (game.isEventOnly) ...[
                      Text(
                        game.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        game.state == GameState.pre
                            ? TimeFormat.hm.format(game.start.toLocal())
                            : live
                            ? 'مباشر · ${game.statusText}'
                            : 'انتهت المباراة',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ] else
                      Tooltip(
                        message: '${game.first.name} · ${game.second.name}',
                        triggerMode: TooltipTriggerMode.manual,
                        child: _matchup(colors),
                      ),
                    TextButton(
                      onPressed: recap ? highlights : options,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.zero,
                      ),
                      child: Text(
                        recap ? 'عرض الملخص' : 'التفاصيل',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return ListenableBuilder(
      listenable: focusNode,
      child: face,
      builder: (context, child) {
        final focused = focusNode.hasFocus;
        return TeamCardSweep(
          focused: focused,
          radius: 16,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: focused
                    ? Theme.of(context).colorScheme.primary
                    : Colors.white.withValues(alpha: .14),
                width: focused ? 1.5 : 1,
              ),
            ),
            child: child,
          ),
        );
      },
    );
  }
}
