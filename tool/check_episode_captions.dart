// SPDX-License-Identifier: GPL-3.0-only
import '../lib/models/episode_captions.dart';

void main() {
  final srt = parseEpisodeCaptions(
    '\uFEFF1\r\n00:00:00,800 --> 00:01:20,920\r\nمرحبا\r\n<i>أيلول</i>\r\n\r\n2\r\n00:00:09,000 --> 00:00:08,000\r\ninvalid',
  );
  if (srt.length != 1 ||
      srt.single[0] != .8 ||
      srt.single[1] != 80.92 ||
      srt.single[2] != 'مرحبا\nأيلول')
    throw StateError('SRT');
  final vtt = parseEpisodeCaptions(
    'WEBVTT\n\nNOTE test\n\n00:02.000 --> 00:03.123 align:start\nHello',
  );
  if (vtt.single[1] != 3.123 || vtt.single[2] != 'Hello')
    throw StateError('WebVTT');
  try {
    parseEpisodeCaptions('bad');
    throw StateError('Invalid file');
  } on FormatException {}
  print('Passed Arabic SRT, WebVTT, invalid cue and file checks.');
}
