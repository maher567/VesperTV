import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:nox_iptv/l10n/l10n.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nox_iptv/models/channel.dart';
import 'package:nox_iptv/screens/player_screen.dart';
import 'package:nox_iptv/services/app_preferences.dart';
import 'package:nox_iptv/services/epg_service.dart';
import 'package:nox_iptv/services/playback_service.dart';
import 'package:nox_iptv/services/playlist_manager.dart';
import 'package:nox_iptv/services/storage_service.dart';
import 'package:nox_iptv/utils/route_observer.dart';
import 'native_live_zap_test.dart' show ZapController, ZapStorage, ZapPlaylist;

class _VideoPlatform extends VideoPlayerPlatform {
  @override
  Future<void> init() async {}
  @override
  Widget buildView(int textureId) => const SizedBox();
  @override
  Future<void> dispose(int textureId) async {}
}

class _Controller extends ZapController {
  @override
  bool isVideoTrackSupportAvailable() => false;
  @override
  bool isAudioTrackSupportAvailable() => false;
}

class _Playlist extends ZapPlaylist {
  _Playlist(super.storage);
  bool linked = false;
  final other = Channel(
      id: 'q::two',
      rawId: 'two',
      playlistId: 'q',
      name: 'البديلة',
      group: '',
      url: 'https://example.invalid/two');
  @override
  ChannelLink? channelLinkFor(Channel channel) =>
      linked && channel == live ? (playlistId: 'q', rawId: 'two') : null;
  @override
  Channel? resolveChannelLink(ChannelLink link) => other;
}

class _Playback extends PlaybackService {
  _Playback(super.storage, super.playlist);
  final requests = <Channel>[];
  final opened = <Channel>[];
  Completer<String?> pending = Completer();
  @override
  Future<void> play(Channel channel,
      {bool recordHistory = true, bool switchSource = false}) async {
    opened.add(channel);
  }

  void report(String? message) {
    error = message;
    notifyListeners();
  }

  @override
  Future<void> reloadCurrentChannel() async {
    requests.add(currentChannel!);
    report(null);
    report(await pending.future);
  }
}

void main() {
  for (final tv in [true, false]) {
    testWidgets('Arabic live retry, TV=$tv', (tester) async {
      await L10n.apply('ar');
      addTearDown(() => L10n.apply('en'));
      final previousPlatform = VideoPlayerPlatform.instance;
      VideoPlayerPlatform.instance = _VideoPlatform();
      addTearDown(() => VideoPlayerPlatform.instance = previousPlatform);
      tester.view.physicalSize =
          tv ? const Size(960, 540) : const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final storage = ZapStorage();
      await storage.init();
      final prefs = AppPreferences(storage);
      await prefs.init();
      prefs.isTelevision = tv;
      await storage.setSportsOff(true);
      final playlist = _Playlist(storage)..linked = tv;
      final controller = _Controller();

      final channel = playlist.live;
      final playback = _Playback(storage, playlist)
        ..controller = controller
        ..currentChannel = channel;
      final epg = EpgService(storage);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
              'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
              (_) async => const StandardMessageCodec().encodeMessage([null]));
      await tester.pumpWidget(MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage),
            ChangeNotifierProvider<AppPreferences>.value(value: prefs),
            ChangeNotifierProvider<PlaylistManager>.value(value: playlist),
            ChangeNotifierProvider<PlaybackService>.value(value: playback),
            ChangeNotifierProvider<EpgService>.value(value: epg),
          ],
          child: MaterialApp(
              locale: L10n.locale,
              supportedLocales: L10n.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              navigatorObservers: [appRouteObserver],
              home: Builder(
                  builder: (context) => Scaffold(
                      body: TextButton(
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) =>
                                      PlayerScreen(channel: channel))),
                          child: const Text('Open player')))))));
      await tester.tap(find.text('Open player'));
      await tester.pumpAndSettle();

      final retry = find.text('المحاولة مجددًا');
      playback.reconnectStatus = 'Reconnecting';
      playback.report('[HTTP 503]');
      await tester.pump();
      expect(retry, findsNothing);
      playback.reconnectStatus = null;
      playback.currentChannel = channel.copyWith(onDemand: true);
      playback.report('[HTTP 503]');
      await tester.pump();
      expect(retry, findsNothing);
      playback.currentChannel = channel;
      for (final error in [
        '[HTTP 403]',
        '[HTTP 404]',
        '[HTTP 500]',
        'ERROR_CODE_IO_NETWORK_CONNECTION_FAILED'
      ]) {
        playback.report(error);
        await tester.pump();
        expect(retry, findsNothing);
      }
      const timeout = '[ERROR_CODE_IO_NETWORK_CONNECTION_TIMEOUT]';
      playback.report(tv ? '[HTTP 503]' : timeout);
      await tester.pumpAndSettle();
      expect(retry, findsOneWidget);
      expect(Directionality.of(tester.element(retry)), TextDirection.rtl);
      playback.report(playback.error);
      await tester.pump();
      expect(playback.requests, isEmpty);
      Future<void> activate() async {
        if (tv) {
          expect(
              FocusManager.instance.primaryFocus?.debugLabel, 'player-retry');
          await tester.sendKeyEvent(LogicalKeyboardKey.select);
        } else {
          await tester.tap(retry);
        }
      }

      await activate();
      await activate();
      await tester.pump();
      expect(retry, findsNothing);
      expect(playback.requests, [channel]);
      playback.pending.complete('[HTTP 503]');
      await tester.pumpAndSettle();
      expect(find.textContaining('خطأ الخادم 503'), findsOneWidget);
      expect(retry, findsOneWidget);
      expect(playback.requests, [channel]);
      if (tv) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(FocusManager.instance.primaryFocus?.debugLabel,
            'player-switch-button');
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
      }
      playback.pending = Completer();
      await activate();
      playback.pending.complete(null);
      await tester.pumpAndSettle();
      expect(retry, findsNothing);
      expect(playback.requests, [channel, channel]);
      if (tv) {
        playback.report(timeout);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pumpAndSettle();
        expect(playback.opened, [channel, playlist.other]);
      }
      playback.report('[HTTP 503]');
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Open player'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      playback.dispose();
      playlist.dispose();
      epg.dispose();
      prefs.dispose();
    });
  }
}
