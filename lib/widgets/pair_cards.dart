// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../models/sports.dart';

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

  Widget team(SportsTeam t) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        if (t.logoUrl case final url?)
          CachedNetworkImage(
            imageUrl: url,
            width: 24,
            height: 24,
            memCacheWidth: 72,
            fit: BoxFit.contain,
            errorWidget: (_, __, ___) => const Icon(
              Icons.shield_outlined,
              size: 22,
              color: Colors.white60,
            ),
          ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            t.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
        if (!hideScores && game.state != GameState.pre && t.score != null)
          Text(
            ' ${t.score}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final live = game.state == GameState.live;
    final recap = game.state == GameState.post && game.league.soccer;
    final color = live ? const Color(0xffff8597) : const Color(0xff89e4c8);
    return Material(
      color: const Color(0xff162329),
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        focusNode: focusNode,
        onTap: open,
        onLongPress: options,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 10, 9, 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                game.league.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              if (game.isEventOnly)
                Text(game.title, maxLines: 3, overflow: TextOverflow.ellipsis)
              else ...[
                team(game.first),
                team(game.second),
              ],
              const Divider(color: Colors.white12, height: 10),
              Text(
                game.state == GameState.pre
                    ? TimeOfDay.fromDateTime(game.start.toLocal())
                          .format(context)
                    : live
                    ? 'مباشر · ${game.statusText}'
                    : 'انتهت المباراة',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              TextButton(
                onPressed: recap ? highlights : options,
                style: TextButton.styleFrom(
                  foregroundColor: color,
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
    );
  }
}
