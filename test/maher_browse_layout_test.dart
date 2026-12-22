// SPDX-License-Identifier: GPL-3.0-only
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/models/sports.dart';
import 'package:nox_iptv/screens/quran_screen.dart';
import 'package:nox_iptv/services/storage_service.dart';
import 'package:nox_iptv/widgets/maher_showcase.dart';
import 'package:nox_iptv/widgets/pair_cards.dart';
import 'package:nox_iptv/widgets/team_match_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

SportsGame _game(GameState state) => SportsGame(
  id: state.name,
  league: kSportsLeagues.firstWhere((l) => l.id == 'eng.1'),
  start: DateTime(2026, 12, 21, 21, 30).toUtc(),
  state: state,
  statusText: state == GameState.live ? "70'" : '',
  home: const SportsTeam(
    id: 'chelsea',
    name: 'Chelsea',
    shortName: 'Chelsea',
    abbreviation: 'CHE',
    color: '034694',
    score: '2',
  ),
  away: const SportsTeam(
    id: 'villa',
    name: 'Aston Villa',
    shortName: 'Villa',
    abbreviation: 'AVL',
    color: '670e36',
    score: '1',
  ),
);

void main() {
  testWidgets('paired RTL cards keep team colours, score order and actions', (
    tester,
  ) async {
    final nodes = [FocusNode(), FocusNode()];
    addTearDown(() {
      for (final node in nodes) {
        node.dispose();
      }
    });
    final actions = <String>[];
    Future<void> draw(double width, {bool hide = false}) async {
      tester.view.physicalSize = Size(width, 600);
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final (i, state) in [
                    hide ? GameState.live : GameState.pre,
                    GameState.post,
                  ].indexed)
                    SizedBox(
                      width: (width - 10) / 2,
                      child: MatchTile(
                        _game(state),
                        focusNode: nodes[i],
                        hideScores: hide,
                        open: () => actions.add('open$i'),
                        options: () => actions.add('details$i'),
                        highlights: () => actions.add('recap$i'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(TeamMatchBackground), findsNWidgets(2));
      expect(find.byType(TeamLogoHalo), findsNWidgets(4));
      final faces = tester
          .widgetList<TeamCardFace>(find.byType(TeamCardFace))
          .toList();
      expect(faces.first.colors.away, const Color(0xff034694));
      expect(faces.first.middle, hide ? "70'" : '21:30');
      expect(faces.last.middle, hide ? 'انتهت المباراة' : '2 – 1');
      expect(
        tester.getCenter(find.text('CHE').first).dx,
        lessThan(tester.getCenter(find.text('AVL').first).dx),
      );
      final tiles = find.byType(MatchTile);
      expect(
        tester.getTopLeft(tiles.first).dy,
        tester.getTopLeft(tiles.last).dy,
      );
      expect(
        tester.getTopLeft(tiles.first).dx,
        greaterThan(tester.getTopRight(tiles.last).dx),
      );
    }

    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await draw(294);
    await draw(390, hide: true);
    await draw(1260);
    await tester.tap(find.text('التفاصيل'));
    await tester.tap(find.text('عرض الملخص'));
    await tester.tap(find.byType(TeamCardFace).first);
    await tester.longPress(find.byType(TeamCardFace).last);
    expect(actions, ['details0', 'recap1', 'open0', 'details1']);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Quran starts with the reader selector and keeps phone navigation',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final phone in [true, false]) {
        tester.view.physicalSize = phone
            ? const Size(390, 844)
            : const Size(1280, 720);
        await tester.pumpWidget(
          Provider.value(
            value: storage,
            child: MaterialApp(
              home: QuranScreen(
                phoneBar: phone ? const Text('phone-bar') : null,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(MaherShowcase), findsNothing);
        expect(find.text('اختر المصحف'), findsOneWidget);
        expect(tester.getTopLeft(find.text('اختر المصحف')).dy, lessThan(140));
        expect(find.text('phone-bar'), phone ? findsOneWidget : findsNothing);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
