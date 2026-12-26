// Copyright (C) 2026 VesperTV contributors
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../l10n/l10n.dart';
import '../../services/trailer_service.dart';
import '../public_video.dart';
import '../../services/app_preferences.dart';
import '../../services/music/music_models.dart';
import '../../services/music/music_player.dart';
import '../../services/music/music_video.dart';
import 'music_widgets.dart' show musicClock;
import '../../utils/app_store.dart';
import '../../widgets/detail_trailer.dart';
import '../../widgets/top_notice_overlay.dart';

/// Opens a song's video and says where it was when it closed.
typedef MusicVideoShow = Future<MusicVideoResult?> Function(
    BuildContext context, String videoId, MusicTrack song);

/// A provider ID alone cannot authorize video or change the audio position.
/// Only a caller with an explicit internal player may hand off a song.
Future<void> watchMusicVideo(BuildContext context, MusicTrack song,
    {MusicPlayer? player, MusicVideoShow? show}) async {
  if (kAppStoreBinary || !MusicPlayer.supported) return;
  final videoId = MusicVideos.instance.known(song);
  if (videoId == null) return;
  if (show == null) {
    TopNotice.show(publisherUnavailable);
    return;
  }
  final music = player ?? MusicPlayer.instance;
  // The song loaded now (playing or paused on) follows the video's place;
  // another song's video leaves the music where it was.
  final same = music.current?.videoId == song.videoId;
  final wasPlaying = music.playWhenReady;
  await music.pauseForVideo();
  final songAt = music.position;
  final songLength = music.duration ?? music.current?.duration;
  if (!context.mounted) return;
  debugPrint('Music: watching video $videoId of ${song.videoId}');
  final result = await show(context, videoId, song);
  // Started again meanwhile (the notification, a headset's button): the
  // viewer chose the music, it plays on from there.
  if (music.playWhenReady) return;
  if (same && music.current?.videoId == song.videoId) {
    final to =
        musicResumePoint(songAt: songAt, songLength: songLength, video: result);
    if ((to - songAt).abs() >= const Duration(seconds: 1)) {
      await music.seek(to);
    }
  }
  if (wasPlaying) await music.play();
}

/// What [MusicVideoScreen] drives: [TrailerVideoState]'s controls (tests
/// pass their own).
abstract class MusicVideoControls {
  /// Null while unknown (before the first frame).
  Duration? get position;
  Duration? get duration;
  bool? get playing;
  Future<void> togglePlay();
  Future<void> pause();
  Future<void> seekBy(Duration delta);
  Future<void> seekTo(Duration to);
}

/// The video widget and its controls, made once per link.
typedef MusicVideoView = ({Widget view, MusicVideoControls controls});

typedef MusicVideoMaker = MusicVideoView Function(Uri uri,
    {required VoidCallback onPlaying,
    required VoidCallback onFinished,
    required VoidCallback onFailed});

/// Internal player for a supplied direct stream.
MusicVideoView _trailerVideo(Uri uri,
    {required VoidCallback onPlaying,
    required VoidCallback onFinished,
    required VoidCallback onFailed}) {
  final key = GlobalKey<TrailerVideoState>();
  return (
    view: TrailerVideo(
        key: key,
        uri: uri,
        fit: BoxFit.contain,
        onPlaying: onPlaying,
        onFinished: onFinished,
        onFailed: onFailed),
    controls: _TrailerControls(key),
  );
}

class _TrailerControls implements MusicVideoControls {
  _TrailerControls(this._key);

  final GlobalKey<TrailerVideoState> _key;

  TrailerVideoState? get _video => _key.currentState;

  @override
  Duration? get position => _video?.position;
  @override
  Duration? get duration => _video?.duration;
  @override
  bool? get playing => _video?.playing;
  @override
  Future<void> togglePlay() async => _video?.togglePlay();
  @override
  Future<void> pause() async => _video?.pause();
  @override
  Future<void> seekBy(Duration delta) async => _video?.seekBy(delta);
  @override
  Future<void> seekTo(Duration to) async => _video?.seekTo(to);
}

/// Only a direct source supplied by the caller can open this screen.
class MusicVideoScreen extends StatefulWidget {
  const MusicVideoScreen({
    super.key,
    required this.videoId,
    required this.song,
    this.stream,
    this.maker,
  });

  final String videoId;

  /// The song it is the video of (its title on the bar).
  final MusicTrack song;

  /// Caller must validate source rights before supplying a direct stream.
  final Future<Uri?> Function(String videoId)? stream;

  /// Tests: the video in place of [TrailerVideo].
  final MusicVideoMaker? maker;

  @override
  State<MusicVideoScreen> createState() => _MusicVideoScreenState();
}

class _MusicVideoScreenState extends State<MusicVideoScreen> {
  final _focus = FocusNode(debugLabel: 'music-video');
  final _music = MusicPlayer.instance;
  MusicVideoView? _video;

  /// The picture came.
  bool _started = false;
  bool _closing = false;
  bool _bar = true;
  double? _dragging;
  Timer? _hide, _tick;

  /// A phone: the video takes the whole screen, sideways.
  bool _phone = false;

  @override
  void initState() {
    super.initState();
    _music.addListener(_musicChanged);
    // A song-long video on a phone: the screen must not go dark midway.
    _keepAwake(true);
    // The bar's clock and seek bar, only while the bar shows (a hidden bar
    // follows nothing: CLAUDE.md §10 (12)).
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted && _bar && !_closing) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _phone = Platform.isAndroid &&
          !(context.read<AppPreferences?>()?.isTelevision ?? false);
      _fullScreen(true);
    });
    unawaited(_open());
  }

  @override
  void dispose() {
    _music.removeListener(_musicChanged);
    _hide?.cancel();
    _tick?.cancel();
    _focus.dispose();
    _keepAwake(false);
    _fullScreen(false);
    super.dispose();
  }

  void _keepAwake(bool on) =>
      unawaited((on ? WakelockPlus.enable() : WakelockPlus.disable())
          .catchError((Object _) {}));

  void _fullScreen(bool on) {
    if (!_phone) return;
    unawaited(SystemChrome.setEnabledSystemUIMode(
        on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge));
    // Released, not forced back to portrait: the phone's own rotation
    // decides again (as the player's full screen does).
    unawaited(SystemChrome.setPreferredOrientations(on
        ? const [
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight
          ]
        : const []));
  }

  Future<void> _open() async {
    Uri? file;
    try {
      if (!kAppStoreBinary) {
        file = await widget.stream?.call(widget.videoId);
      }
    } catch (_) {
      // A failed direct source has no web fallback.
    }
    if (!mounted || _closing) return;
    if (file == null || !TrailerService.isDirect(file)) {
      _cannotPlay();
      return;
    }
    final uri = file;
    setState(() {
      _started = false;
      _video = (widget.maker ?? _trailerVideo)(uri,
          onPlaying: _playing, onFinished: _finished, onFailed: _failed);
    });
  }

  void _cannotPlay() {
    if (_closing) return;
    TopNotice.show(publisherUnavailable);
    _close();
  }

  void _playing() {
    if (!mounted || _closing || _started) return;
    setState(() => _started = true);
    _hideSoon();
  }

  void _finished() {
    if (!_started) return _failed();
    _close(ended: true);
  }

  void _failed() {
    if (_closing) return;
    // A drop midway: back to the song, from this place.
    if (_started) return _close();
    _cannotPlay();
  }

  /// The music started again (the notification, a headset): never both.
  void _musicChanged() {
    if (_music.playWhenReady && !_closing) {
      unawaited(_video?.controls.pause());
    }
  }

  void _close({bool ended = false}) {
    if (_closing || !mounted) return;
    _closing = true;
    final controls = _started ? _video?.controls : null;
    final result = MusicVideoResult(
        position: controls?.position,
        duration: controls?.duration,
        ended: ended);
    debugPrint('Music: video ${widget.videoId} closed at '
        '${result.position?.inSeconds ?? '?'} of '
        '${result.duration?.inSeconds ?? '?'} s${ended ? ' (ended)' : ''}');
    unawaited(controls?.pause());
    _fullScreen(false);
    Navigator.of(context).pop(result);
  }

  void _showBar() {
    if (!_bar) setState(() => _bar = true);
    _hideSoon();
  }

  void _hideSoon() {
    _hide?.cancel();
    _hide = Timer(const Duration(milliseconds: 3500), () {
      if (!mounted || !_started || _dragging != null) return;
      if (_video?.controls.playing == false) return; // paused: stays
      setState(() => _bar = false);
    });
  }

  Future<void> _toggle() async {
    _showBar();
    await _video?.controls.togglePlay();
    if (mounted) setState(() {});
  }

  void _seek(int seconds) {
    _showBar();
    unawaited(_video?.controls.seekBy(Duration(seconds: seconds)));
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.gameButtonA ||
        key == LogicalKeyboardKey.mediaPlayPause) {
      if (event is KeyDownEvent) unawaited(_toggle());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.mediaPlay ||
        key == LogicalKeyboardKey.mediaPause) {
      final playing = _video?.controls.playing;
      if (event is KeyDownEvent &&
          (playing == null ||
              playing != (key == LogicalKeyboardKey.mediaPlay))) {
        unawaited(_toggle());
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.mediaStop) {
      if (event is KeyDownEvent) _close();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.mediaRewind) {
      _seek(-10);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.mediaFastForward) {
      _seek(10);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      _showBar();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    return PopScope(
      canPop: false,
      // Back (the remote, a phone's back gesture, Esc on a computer) closes
      // through here, so the song learns where the video was.
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _key,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: MouseRegion(
            onHover: (_) => _showBar(),
            child: Stack(fit: StackFit.expand, children: [
              if (video != null)
                Positioned.fill(
                    child:
                        KeyedSubtree(key: ValueKey(video), child: video.view)),
              if (!_started)
                const Center(
                    child: CircularProgressIndicator(color: Colors.white)),
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () {
                    if (_bar) {
                      _hide?.cancel();
                      setState(() => _bar = false);
                    } else {
                      _showBar();
                    }
                  },
                ),
              ),
              IgnorePointer(
                ignoring: !_bar,
                child: AnimatedOpacity(
                  opacity: _bar ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: _barView(),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// The song on top, the controls at the bottom, on plain dark strips (no
  /// gradient over a playing video: CLAUDE.md §10 (19)).
  Widget _barView() {
    final controls = _video?.controls;
    final at = controls?.position;
    final length = controls?.duration;
    final playing = controls?.playing ?? true;
    final song = widget.song;
    Widget button(IconData icon, String label, VoidCallback onTap,
            {double size = 34}) =>
        IconButton(
          tooltip: label,
          iconSize: size,
          color: Colors.white,
          onPressed: onTap,
          icon: Icon(icon),
        );
    return SafeArea(
      child: ExcludeFocus(
        child: Column(children: [
          Container(
            color: Colors.black54,
            padding: const EdgeInsets.fromLTRB(8, 8, 24, 8),
            child: Row(children: [
              button(Icons.arrow_back, tr('Close'), _close, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 20,
                            color: Colors.white,
                            fontWeight: FontWeight.w600)),
                    if (song.artistLine.isNotEmpty)
                      Text(song.artistLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15, color: Colors.white70)),
                  ],
                ),
              ),
            ]),
          ),
          const Spacer(),
          Container(
            color: Colors.black54,
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 10),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (at != null && length != null) ...[
                Row(children: [
                  Text(musicClock(_dragging == null ? at : length * _dragging!),
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13)),
                  Expanded(
                    child: Slider(
                      value: _dragging ??
                          (at.inMilliseconds / length.inMilliseconds)
                              .clamp(0.0, 1.0),
                      onChanged: (v) {
                        _hide?.cancel();
                        setState(() => _dragging = v);
                      },
                      onChangeEnd: (v) {
                        setState(() => _dragging = null);
                        unawaited(controls?.seekTo(length * v));
                        _hideSoon();
                      },
                    ),
                  ),
                  Text(musicClock(length),
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13)),
                ]),
              ],
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                button(
                    Icons.replay_10, tr('Back 10 seconds'), () => _seek(-10)),
                const SizedBox(width: 24),
                button(playing ? Icons.pause : Icons.play_arrow,
                    playing ? tr('Pause') : tr('Play'), () => _toggle(),
                    size: 48),
                const SizedBox(width: 24),
                button(Icons.forward_10, tr('Forward 10 seconds'),
                    () => _seek(10)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
