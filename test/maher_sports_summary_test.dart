import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/l10n/l10n.dart';
import 'package:nox_iptv/models/sports.dart';
import 'package:nox_iptv/widgets/maher_sports_summary.dart';

const league = SportsLeague(
    id: 'test', espnPath: 'soccer/test', name: 'Test',
    shortName: 'T', logoUrl: '');
const other = SportsLeague(
    id: 'other', espnPath: 'soccer/other', name: 'Other',
    shortName: 'O', logoUrl: '');
const team = SportsTeam(
    id: 't', name: 'Team', shortName: 'T', abbreviation: 'T', score: '9');

SportsGame event(String id, GameState state, {SportsLeague inLeague = league}) =>
    SportsGame(id: id, league: inLeague, start: DateTime.utc(2026, 12, 19),
        state: state, statusText: 'test', home: team, away: team);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() async => L10n.apply('en'));

  test('counts events once, keeps league identities and latest occurrence', () {
    final summary = SportsDaySummary.fromGames([
      event('1', GameState.pre),
      event('1', GameState.live),
      event('1', GameState.pre, inLeague: other),
      event('2', GameState.post),
    ]);
    expect(summary.live, 1);
    expect(summary.upcoming, 1);
    expect(summary.finished, 1);
    expect(summary.total, 3);
    expect(SportsDaySummary.fromGames([]).total, 0);
  });

  testWidgets('Arabic summary fits a scrolling narrow toolbar', (tester) async {
    await L10n.apply('ar');
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Center(child: SizedBox(
          width: 220,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: MaherSportsSummary(
              summary: SportsDaySummary.fromGames([event('1', GameState.live)]),
              loading: false, unavailable: false),
          ),
        )),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.text('مباشر: 1'), findsOneWidget);
    expect(find.text('9'), findsNothing);
  });

  testWidgets('loading and unavailable never display stale counts', (tester) async {
    Future<void> show(bool loading, bool unavailable) => tester.pumpWidget(
      MaterialApp(home: MaherSportsSummary(
        summary: const SportsDaySummary(live: 9, upcoming: 2, finished: 3),
        loading: loading, unavailable: unavailable,
      )),
    );
    await show(true, false);
    expect(find.text('Updating schedule…'), findsOneWidget);
    expect(find.text('Live: 9'), findsNothing);
    await show(false, true);
    expect(find.text('Schedule unavailable'), findsOneWidget);
    expect(find.text('Live: 9'), findsNothing);
  });
}
