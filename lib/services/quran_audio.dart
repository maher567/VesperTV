// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:video_player_hdr/video_player_hdr.dart';

import '../utils/desktop_platform.dart';
import 'music/music_player.dart';

/// Each selection owns its engine, so a late event from the previous surah
/// cannot advance or interrupt the current recitation.
class QuranAudio extends ChangeNotifier {
  QuranAudio(this.next);
  final VoidCallback next;
  Player? _desktop;
  VideoPlayerHdrController? _mobile;
  int _generation = 0;
  bool loading = false, playing = false, failed = false;
  Duration position = Duration.zero, duration = Duration.zero;
  Timer? _timer;
  Future<void> _release() async {
    _timer?.cancel();
    final player = _desktop, mobile = _mobile;
    _desktop = null;
    _mobile = null;
    await player?.dispose();
    await mobile?.dispose();
  }

  Future<void> open(Uri uri, {Duration start = Duration.zero}) async {
    final generation = ++_generation;
    bool active() => generation == _generation;
    loading = true;
    playing = failed = false;
    position = duration = Duration.zero;
    notifyListeners();
    void fail() {
      if (!active()) return;
      ++_generation;
      failed = true;
      loading = playing = false;
      unawaited(_release());
      notifyListeners();
    }

    void complete() {
      if (!active() || failed) return;
      ++_generation;
      _timer?.cancel();
      playing = loading = false;
      position = duration;
      notifyListeners();
      next();
    }

    try {
      await _release();
      await MusicPlayer.instance.pauseForVideo();
      if (!active()) return;
      _timer = Timer(const Duration(seconds: 35), fail);
      if (usesMediaKit) {
        final player = _desktop = Player();
        player.stream.duration.listen((d) {
          if (!active()) return;
          duration = d;
          notifyListeners();
        });
        player.stream.position.listen((p) {
          if (!active()) return;
          if (p > Duration.zero) {
            _timer?.cancel();
            loading = false;
          }
          position = p;
          notifyListeners();
        });
        player.stream.playing.listen((value) {
          if (!active()) return;
          playing = value;
          notifyListeners();
        });
        player.stream.completed.listen((value) {
          if (value) complete();
        });
        player.stream.error.listen((_) {
          if (active() && position == Duration.zero) fail();
        });
        await player.open(
          Media(uri.toString(), start: start > Duration.zero ? start : null),
        );
      } else {
        final mobile = _mobile = uri.scheme == 'file'
            ? VideoPlayerHdrController.file(File.fromUri(uri))
            : VideoPlayerHdrController.networkUrl(uri);
        await mobile.initialize();
        if (!active()) return;
        if (start > Duration.zero) await mobile.seekTo(start);
        if (!active()) return;
        mobile.addListener(() {
          if (!active()) return;
          final value = mobile.value;
          if (value.hasError) return fail();
          if (value.isCompleted) return complete();
          position = value.position;
          duration = value.duration;
          playing = value.isPlaying;
          if (position > Duration.zero) {
            loading = false;
            _timer?.cancel();
          }
          notifyListeners();
        });
        await mobile.play();
      }
    } catch (_) {
      fail();
    }
  }

  void stop() {
    ++_generation;
    loading = playing = failed = false;
    position = duration = Duration.zero;
    unawaited(_release());
    notifyListeners();
  }

  Future<void> toggle() async {
    if (playing) _timer?.cancel();
    if (_desktop != null) {
      await _desktop!.playOrPause();
    } else if (playing) {
      await _mobile?.pause();
    } else {
      await _mobile?.play();
    }
  }

  Future<void> seek(Duration d) async {
    await _desktop?.seek(d);
    await _mobile?.seekTo(d);
  }

  @override
  void dispose() {
    ++_generation;
    unawaited(_release());
    super.dispose();
  }
}
