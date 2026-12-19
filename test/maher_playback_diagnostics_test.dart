import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/services/maher_playback_diagnostics.dart';

void main() {
  test('one platform sample at a time', () {
    final gate = PlaybackSampleGate();
    final first = gate.begin()!;
    expect(gate.begin(), isNull);
    expect(gate.accepts(first), isTrue);
    gate.finish(first);
    final second = gate.begin()!;
    expect(gate.accepts(first), isFalse);
    expect(gate.accepts(second), isTrue);
    gate.finish(first);
    expect(gate.begin(), isNull);
  });

  test('session invalidation discards old samples without overlap', () {
    final gate = PlaybackSampleGate();
    final first = gate.begin()!;
    gate.invalidate();
    expect(gate.accepts(first), isFalse);
    expect(gate.begin(), isNull);
    gate.finish(first);
    final second = gate.begin()!;
    expect(gate.accepts(second), isTrue);
    gate.close();
    expect(gate.accepts(second), isFalse);
    gate.finish(second);
    expect(gate.begin(), isNull);
  });

  test('buffer observation never infers a network cause', () {
    String hint(double? seconds, {bool buffering = true}) =>
        playbackBufferHint(buffering: buffering, seconds: seconds);
    expect(hint(0, buffering: false), 'No buffering reported now');
    for (final invalid in [null, -1.0, double.nan, double.infinity]) {
      expect(hint(invalid), 'Buffering; reserve unknown');
    }
    expect(hint(0.5), 'Buffering; little reserve remains');
    expect(hint(1), 'Buffering; reserve still reported');
  });

  test('live buffer choices retain their delay tradeoffs', () {
    expect(liveBufferTradeoff(-1),
        'Builds reserve gradually; may briefly slow playback');
    expect(liveBufferTradeoff(0),
        'Lowest added delay; less reserve for interruptions');
    expect(liveBufferTradeoff(1500), 'Small reserve; limited added delay');
    expect(liveBufferTradeoff(4000), 'More reserve for short interruptions');
    expect(liveBufferTradeoff(8000), 'Larger reserve; longer delay behind live');
    expect(liveBufferTradeoff(12000), liveBufferTradeoff(8000));
  });
}
