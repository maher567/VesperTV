import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nox_iptv/l10n/l10n.dart';
import 'package:nox_iptv/models/archive_models.dart';
import 'package:nox_iptv/screens/archive_playback.dart';
import 'package:nox_iptv/screens/vesper_ai/vesper_hub.dart';
import 'package:nox_iptv/services/archive_resume_source.dart';
import 'package:nox_iptv/services/archive_service.dart';
import 'package:nox_iptv/services/archive_stream_session.dart';
import 'package:nox_iptv/services/external_player.dart';
import 'package:nox_iptv/services/storage_service.dart';
import 'package:nox_iptv/services/stream_resolver.dart';
import 'package:nox_iptv/services/vesper_ai/vesper_tools.dart';
import 'package:nox_iptv/services/vesper_ai/watch_list.dart';
import 'package:nox_iptv/widgets/top_notice_overlay.dart';

const source = ArchiveSource(
    manifestUrl: 'https://media.invalid',
    name: 'Fixture',
    server: MediaServerLogin(
        kind: MediaServerKind.jellyfin,
        userId: 'test',
        token: '',
        deviceId: 'test'));
const meta = ArchiveMeta(id: 'one', name: 'تجربة', type: ArchiveType.movie);
const direct = ArchiveStreamOption(
    source: source,
    stream: ArchiveStream(
        url: 'https://media.invalid/Videos/one/stream?variant=test'));
const blocked = ArchiveStreamOption(
    source: source, stream: ArchiveStream(ytId: 'abcdefghijk'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late StorageService storage;
  late ArchiveService service;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = StorageService();
    await storage.init();
    service = ArchiveService(storage);
  });
  tearDown(() => service.dispose());
  test('Filter before selection and preserve server route and resume',
      () async {
    final session = ArchiveStreamSession(isCurrent: () => true);
    addTearDown(session.dispose);
    session.addSource(source.key, source.name);
    session.finish(source.key, [
      blocked,
      for (final url in [
        'https://youtu.be/abcdefghijk',
        'https://www.youtube-nocookie.com/embed/abcdefghijk',
        'https://music.youtube.com/',
        'intent://video'
      ])
        ArchiveStreamOption(source: source, stream: ArchiveStream(url: url)),
      direct
    ]);
    expect(session.options, [direct]);
    final link = await resolveArchiveOption(service, session.options.single);
    expect(link.url, direct.stream.url);
    final channel = service.channelFor(source, meta, direct.stream);
    expect(ExternalPlayer.kindOf(channel), isNull);
    await storage.setLastPosition(channel.id, 30000);
    final resume =
        ArchiveResumeSource(storage, channel.id, probe: (url) async => url);
    await resume.remember(direct);
    expect((await resume.restore(session.options)).picked, same(direct));
    await expectLater(
        resolveArchiveOption(service, blocked), throwsA(isA<LinkOpenFailed>()));
  });
  test('AI cannot route an unsupported selection to the navigator', () async {
    final hub = AppVesperHub(
        navigatorKey: GlobalKey<NavigatorState>(), archive: service);
    await expectLater(
        hub.play(HubTitle(source.manifestUrl, meta), option: blocked),
        throwsA(isA<VesperToolError>().having(
            (e) => e.toString(), 'reason', contains('No playable stream'))));
  });
  testWidgets(
      'Arabic notice for a stale preselected video without opening a route',
      (t) async {
    await L10n.apply('ar');
    addTearDown(() async {
      TopNotice.current.value = null;
      await L10n.apply('en');
    });
    await t.pumpWidget(const MaterialApp(home: Scaffold()));
    await playArchiveTitle(t.element(find.byType(Scaffold)),
        source: source, meta: meta, chosen: blocked);
    expect(TopNotice.current.value?.text,
        'لا يتوفر بث قابل للتشغيل لهذا العنوان.');
    expect(find.byType(Scaffold), findsOneWidget);
  });
}
