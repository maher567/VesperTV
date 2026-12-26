import 'package:nox_iptv/models/shahid_catalog.dart';
import 'package:nox_iptv/models/series_shelf.dart';
import 'package:nox_iptv/models/roya_catalog.dart';
import 'package:nox_iptv/screens/public_video.dart';
import 'package:nox_iptv/screens/roya_library.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/models/channel.dart';
import 'package:nox_iptv/models/sports.dart';
import 'package:nox_iptv/screens/home_screen.dart';
import 'package:nox_iptv/screens/tv_home_screen.dart';
import 'package:nox_iptv/services/app_preferences.dart';
import 'package:nox_iptv/services/archive_service.dart';
import 'package:nox_iptv/services/epg_service.dart';
import 'package:nox_iptv/services/home_rows.dart';
import 'package:nox_iptv/services/launch_update.dart';
import 'package:nox_iptv/services/multiview_sports.dart';
import 'package:nox_iptv/services/playback_service.dart';
import 'package:nox_iptv/services/playlist_manager.dart';
import 'package:nox_iptv/services/sports_channel_matcher.dart';
import 'package:nox_iptv/services/startup_jobs.dart';
import 'package:nox_iptv/services/storage_service.dart';
import 'package:nox_iptv/services/viewer_profile_service.dart';
import 'package:nox_iptv/utils/route_observer.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'native_live_zap_test.dart' show ZapStorage;
import 'wide_guide_back_test.dart' show GuidePlaylist;

class _Playback extends PlaybackService {
  _Playback(super.storage, super.playlist);
  final plays = <String>[];

  @override
  Future<void> play(Channel channel,
      {bool recordHistory = true, bool switchSource = false}) async {
    plays.add(channel.id);
    currentChannel = channel;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    currentChannel = null;
    notifyListeners();
  }
}

SportsTeam _team(String name) =>
    SportsTeam(id: name, name: name, shortName: name, abbreviation: name);

SportsGame _game(String id, int minutesAgo) => SportsGame(
      id: id,
      league: sportsLeagueById('nhl')!,
      start: DateTime.now().subtract(Duration(minutes: minutesAgo)),
      state: GameState.live,
      statusText: '2nd',
      home: _team('H$id'),
      away: _team('A$id'),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Home with only Today's games: two live games on [GuidePlaylist]'s
  /// channel, which the stand-in knows only when asked to match.
  Future<({_Playback playback, List<bool> asks, Future<void> Function() close})>
      home(WidgetTester tester,
          {bool phone = false, bool library = false}) async {
    if (phone) {
      final previous = LaunchUpdate.debugCheck;
      LaunchUpdate.debugCheck = () async => null;
      addTearDown(() => LaunchUpdate.debugCheck = previous);
    }
    tester.view.physicalSize =
        phone ? const Size(420, 900) : const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final storage = ZapStorage();
    await storage.init();
    if (library) {
      await storage.writeLibraryShelf(['-710', '-711'], saved: true);
      await storage.writeLibraryShelf(['-710:12'], saved: false);
    }
    await storage.setHomeRows([
      for (final kind in HomeRowKind.values)
        kind == (library ? HomeRowKind.newShows : HomeRowKind.games)
            ? kind.id
            : '-${kind.id}',
    ]);
    final playlist = GuidePlaylist(storage);
    final playback = _Playback(storage, playlist);
    final prefs = AppPreferences(storage);
    await prefs.init();
    final viewers = ViewerProfileService(storage, playlist, playback);
    final epg = EpgService(storage);
    final archive = ArchiveService(storage);
    final asks = <bool>[];
    final games = [_game('1', 40), _game('2', 20)];
    MultiviewSports.debugGames = (match) async {
      asks.add(match);
      return [
        for (final g in games)
          (
            game: g,
            matches: match
                ? [ChannelMatch(playlist.live, MatchReason.guide, 100)]
                : const <ChannelMatch>[],
          )
      ];
    };
    addTearDown(() => MultiviewSports.debugGames = null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(
            'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
            (_) async => const StandardMessageCodec().encodeMessage([null]));
    StartupJobs.begin();
    await tester.pumpWidget(MultiProvider(
        providers: [
          Provider<StorageService>.value(value: storage),
          ChangeNotifierProvider<PlaylistManager>.value(value: playlist),
          ChangeNotifierProvider<PlaybackService>.value(value: playback),
          ChangeNotifierProvider<AppPreferences>.value(value: prefs),
          ChangeNotifierProvider<ViewerProfileService>.value(value: viewers),
          ChangeNotifierProvider<EpgService>.value(value: epg),
          ChangeNotifierProvider<ArchiveService>.value(value: archive),
        ],
        child: phone
            ? MaterialApp(
                navigatorObservers: [appRouteObserver],
                home: const TvHomeScreen())
            : const MaterialApp(home: HomeScreen())));
    await tester.pumpAndSettle();
    Future<void> close() async {
      await tester.pumpWidget(const SizedBox.shrink());
      // Landscape mounts _TvClockText, which checks mounted after 30s.
      await tester.pump(Duration(seconds: phone ? 30 : 11));
      viewers.dispose();
      playback.dispose();
      playlist.dispose();
      epg.dispose();
      archive.dispose();
      prefs.dispose();
      StartupJobs.reset();
    }

    return (playback: playback, asks: asks, close: close);
  }

  testWidgets(
      'Home library and Recents refuse publisher pages without progress',
      (tester) async {
    LibrarySeries.all[-710] = LibrarySeries.roya(const RoyaTitle(
        -710, 'سلسلة اختبار', '', {11: 'تجربة أولى', 12: 'تجربة ثانية'}));
    LibrarySeries.all[-711] = LibrarySeries.shahid(
        const ShahidSeries('تجربة', 1, [(-711, 20, 'fixture.jpg')]));
    addTearDown(() => LibrarySeries.all.remove(-711));
    addTearDown(() => LibrarySeries.all.remove(-710));
    final h = await home(tester, library: true);
    final storage =
        tester.element(find.byType(HomeScreen)).read<StorageService>();
    Future<void> choose(String id) async {
      final card = find.byKey(ValueKey(id));
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();
    }

    for (final (series, episode) in [(-710, 11), (-711, 0)]) {
      await choose('saved:$series');
      expect(find.byType(SaveSeriesButton), findsOneWidget);
      expect(find.byTooltip('التحقق من توفر التنزيل الرسمي'), findsNothing);
      expect(find.byTooltip('تنزيل الحلقة'), findsNothing);
      await choose('library-episode-$episode');
      expect(
          find.descendant(
              of: find.byType(SnackBar),
              matching: find.text(publisherUnavailable)),
          findsOneWidget);
      expect(storage.libraryShelf(saved: false), ['-710:12']);
      await tester.pump(const Duration(seconds: 5));
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await choose('recent-series:-710');
    expect(
        find.descendant(
            of: find.byType(SnackBar),
            matching: find.text(publisherUnavailable)),
        findsOneWidget);
    expect(storage.libraryShelf(saved: false), ['-710:12']);
    expect(h.playback.plays, isEmpty);
    await h.close();
  });

  testWidgets('phone rotation keeps both Home games selectable',
      (tester) async {
    final h = await home(tester, phone: true);
    final screen = find.byType(HomeScreen);
    // The card's event ID is in its model, not in its visible label.
    Finder card(String id) => find.descendant(
        of: screen,
        matching: find.byWidgetPredicate(
            (w) =>
                w.runtimeType.toString() == '_GameCardFace' &&
                (w as dynamic).game.id == id,
            description: 'game $id'));

    Future<void> checkGames() async {
      expect(screen.hitTestable(), findsOneWidget);
      for (final id in ['1', '2']) {
        final face = card(id);
        expect(face, findsOneWidget);
        // The horizontal shelf is wider than the portrait viewport.
        await tester.ensureVisible(face);
        await tester.pumpAndSettle();
        expect(face.hitTestable(), findsOneWidget);
        for (final team in ['A$id', 'H$id']) {
          expect(find.descendant(of: face, matching: find.text(team)),
              findsOneWidget);
        }
      }
    }

    try {
      // Drain the root's delayed launch update check.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Home').hitTestable().last);
      await tester.pumpAndSettle();
      await checkGames();
      for (final size in [const Size(900, 420), const Size(420, 900)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await checkGames();
      }

      final context = tester.element(screen);
      final storage = context.read<StorageService>();
      final channel = context.read<PlaylistManager>().channels.single;
      await tester.tap(card('2'));
      await tester.idle();
      final picks = SportsChannelPicks.load(storage);
      expect(picks.channelIdFor(_game('2', 20)), channel.id);
      expect(picks.channelIdFor(_game('1', 40)), isNull);
      expect(tester.takeException(), isNull);
    } finally {
      await h.close();
    }
  });

  testWidgets('right after a launch the cards show without a channel match',
      (tester) async {
    final h = await home(tester);
    await tester.pump(const Duration(seconds: 30));
    expect(h.asks, [false]);
    await h.close();
  });

  testWidgets('the remote resting on a game asks for the channels once',
      (tester) async {
    final h = await home(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump(const Duration(milliseconds: 300));
    expect(h.asks, [false], reason: 'passing over it asks nothing');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(h.asks, [false, true]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump(const Duration(seconds: 2));
    expect(h.asks, [false, true]);
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('OK before the match finds the channel, then plays it',
      (tester) async {
    final h = await home(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(h.asks.where((m) => m), hasLength(1));
    expect(h.playback.plays, hasLength(1));
    await h.close();
  });

  testWidgets('once the launch has settled the channels come by themselves',
      (tester) async {
    final h = await home(tester);
    await tester.pump(StartupJobs.settleAfter);
    await tester.pumpAndSettle();
    expect(h.asks, [false, true]);
    await h.close();
  });
}
