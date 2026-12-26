import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nox_iptv/l10n/l10n.dart';
import 'package:nox_iptv/screens/youtube_playback.dart';
import 'package:nox_iptv/services/trailer_service.dart';
import 'package:nox_iptv/widgets/detail_trailer.dart';
import 'package:nox_iptv/widgets/trailer_button.dart';

void main() {
  testWidgets(
    'YouTube-only button and legacy action report unavailable in Arabic',
    (tester) async {
      final previous = L10n.code;
      addTearDown(() => L10n.code = previous);
      L10n.code = 'ar';
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TrailerButton(
              focusNode: node,
              request: const TrailerRequest(
                title: 'Film',
                series: false,
                supplied: ['AbCdEfGhI12'],
              ),
              available: (_) async => true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      const message = 'لا يتوفر فيديو مباشر مصرّح به داخل التطبيق';
      expect(find.text(message), findsOneWidget);
      expect(find.byIcon(Icons.movie_outlined), findsNothing);
      await playYouTubeVideo(
        tester.element(find.byType(TrailerButton)),
        'AbCdEfGhI12',
        'Film',
      );
      await tester.pump();
      expect(find.text(message), findsNWidgets(2));
    },
  );

  testWidgets('slide video rejects embed before creating a platform view', (
    tester,
  ) async {
    var failed = false;
    await tester.pumpWidget(
      TrailerVideo(
        uri: Uri.parse('https://www.youtube-nocookie.com/embed/AbCdEfGhI12'),
        onFinished: () => failed = true,
        onPlaying: () => fail('unexpected playback'),
        youtubeBuilder: (_, __, ___) => throw StateError('unexpected embed'),
      ),
    );
    expect(failed, isTrue);
  });
}
