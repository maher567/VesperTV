// SPDX-License-Identifier: GPL-3.0-only

/// Single-flight polling for a diagnostic panel. Invalidation discards a
/// pending sample but does not start a second platform call alongside it.
class PlaybackSampleGate {
  int _generation = 0;
  int? _active;
  bool _closed = false;

  int? begin() {
    if (_closed || _active != null) return null;
    return _active = ++_generation;
  }

  bool accepts(int token) =>
      !_closed && _active == token && _generation == token;

  void invalidate() => _generation++;

  void finish(int token) {
    if (_active == token) _active = null;
  }

  void close() {
    _closed = true;
    invalidate();
  }
}

/// Diagnostic hints describe the observed buffer, not the cause of a stall.
/// No automatic quality, speed, reconnect or network changes.
String playbackBufferHint({
  required bool buffering,
  required double? seconds,
}) {
  if (!buffering) return 'No buffering reported now';
  if (seconds == null || !seconds.isFinite || seconds < 0) {
    return 'Buffering; reserve unknown';
  }
  if (seconds < 1) return 'Buffering; little reserve remains';
  return 'Buffering; reserve still reported';
}

/// Explain the existing live-buffer choices without changing their values.
String liveBufferTradeoff(int ms) => switch (ms) {
      < 0 => 'Builds reserve gradually; may briefly slow playback',
      0 => 'Lowest added delay; less reserve for interruptions',
      <= 1500 => 'Small reserve; limited added delay',
      <= 4000 => 'More reserve for short interruptions',
      _ => 'Larger reserve; longer delay behind live',
    };
