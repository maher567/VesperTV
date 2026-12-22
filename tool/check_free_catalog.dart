// SPDX-License-Identifier: GPL-3.0-only
// Run with dart tool/check_free_catalog.dart. No network required.
import '../lib/models/free_catalog.dart';
import '../lib/models/football_clip.dart';

void main() {
  final urls = <String>{};
  for (final title in [...freeMovies, ...freeSeries]) {
    for (final video in title.videos) {
      final uri = Uri.parse(video.url);
      if (uri.scheme != 'https' ||
          uri.host != 'archive.org' ||
          uri.pathSegments.length != 3 ||
          uri.pathSegments.last != video.file ||
          !video.file.endsWith('.mp4') ||
          !urls.add(video.url)) {
        throw StateError(video.url);
      }
    }
  }
  if (freeMovies.length != 6 ||
      freeSeries.length != 2 ||
      freeSeries.any((t) => t.videos.length != 39) ||
      urls.length != 84) {
    throw StateError('Incomplete catalogue');
  }
  final clips = FootballClip.parse('''{"tvhighlights":[
    {"strSport":"Soccer","strEvent":"Bournemouth vs Leicester City","strVideo":"https://www.youtube.com/watch?v=TL_E--k9Bak"},
    {"strSport":"Soccer","strEvent":"Duplicate","strVideo":"https://youtu.be/TL_E--k9Bak"},
    {"strSport":"Soccer","strEvent":"Invalid","strVideo":"https://bad.example/watch?v=TL_E--k9Bak"}
  ]}''');
  if (!clips.single.matches('AFC Bournemouth', 'Leicester City') ||
      clips.single.matches('Bournemouth', 'Manchester City') ||
      FootballClip.parse('{"tvhighlights":null}').isNotEmpty) {
    throw StateError('Invalid clip match');
  }
  print('Verified 84 unique URLs, team matching and clip validation.');
}
