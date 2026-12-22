import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/services/playback_service.dart';
import 'package:video_player_hdr/video_player_hdr.dart';

void main() {
  test('VesperTV passes the local master and explicit HLS hint', () {
    const url = String.fromEnvironment('LOCAL_MASTER');
    expect(Uri.parse(url).host, '127.0.0.1');
    final controller = streamController(url);
    expect(controller.dataSource, url);
    expect(controller.formatHint, VideoFormat.hls);
  });
}
