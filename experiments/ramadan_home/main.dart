import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'scene.dart';

const ink = Color(0xff080b14),
    rose = Color(0xffff8098),
    muted = Color(0xffb8c2d5),
    ivory = Color(0xffffe6b4);
const titles = ['المفتاح', 'على الضفة', 'رسالة في الليل', 'عودة الغريب'];

enum ShelfState { ready, loading, empty }

void main() => runApp(const RamadanApp());

class RamadanApp extends StatelessWidget {
  const RamadanApp(
      {super.key, this.state = ShelfState.ready, this.family, this.content});
  final ShelfState state;
  final String? family;
  final Widget? content;
  @override
  Widget build(BuildContext context) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData.dark().copyWith(
          scaffoldBackgroundColor: ink,
          textTheme: ThemeData.dark().textTheme.apply(
              fontFamily: family,
              fontFamilyFallback: family == null ? null : const ['Latin'],
              bodyColor: Colors.white,
              displayColor: Colors.white)),
      home: Scaffold(
          body: SafeArea(child: content ?? RamadanHome(state: state))));
}

Text label(String value, double size,
        {Color color = Colors.white, bool bold = false}) =>
    Text(value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            fontSize: size,
            color: color,
            height: 1.5,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal));

class RamadanHome extends StatelessWidget {
  const RamadanHome({super.key, required this.state});
  final ShelfState state;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final phone = box.maxWidth < 760;
        final inset = phone ? 20.0 : box.maxWidth * .05;
        final height =
            phone ? 443.0 : (box.maxHeight * .58).clamp(406.0, 660.0);
        final width = phone
            ? box.maxWidth - 2 * inset
            : (box.maxWidth - 2 * inset - 54) / 4;
        return SingleChildScrollView(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              SizedBox(
                  height: height,
                  child: Stack(children: [
                    Positioned(
                        left: 0,
                        top: 0,
                        width: phone ? box.maxWidth : box.maxWidth * .72,
                        height: phone ? 238 : height,
                        child: CustomPaint(
                            painter: const RiverNight(0),
                            child: DecoratedBox(
                                decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                  ink.withAlpha(190),
                                  Colors.transparent,
                                  Colors.transparent,
                                  ink
                                ],
                                        stops: const [
                                  0,
                                  .33,
                                  .71,
                                  1
                                ]))))),
                    if (!phone)
                      Positioned.fill(
                          child: DecoratedBox(
                              decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                      colors: [ink.withAlpha(0), ink],
                                      stops: const [.32, .705])))),
                    Positioned(
                        top: phone ? 15 : 30,
                        left: inset,
                        right: inset,
                        child: Row(children: [
                          const Icon(Icons.play_circle_fill_rounded,
                              color: rose, size: 28),
                          const SizedBox(width: 7),
                          Expanded(
                              child: label('VesperTV', phone ? 18 : 22,
                                  bold: true)),
                          label('رمضان ٢٠٢٧', phone ? 14 : 18,
                              color: ivory, bold: true),
                          const SizedBox(width: 9),
                          const Icon(Icons.nightlight_round,
                              color: ivory, size: 21)
                        ])),
                    Positioned(
                        right: inset,
                        left: phone ? inset : box.maxWidth * .56,
                        bottom: phone ? 16 : 29,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              label('مسلسل  •  غموض  •  الموسم الأول',
                                  phone ? 13 : 17,
                                  color: ivory, bold: true),
                              label('سرّ الميناء', phone ? 38 : 60, bold: true),
                              Text(
                                  'يعود يونس إلى مدينته بعد عشرين عامًا، فيجد على عتبة بيته مفتاحًا لقارب اختفى ليلة رحيله.',
                                  style: TextStyle(
                                      fontSize: phone ? 15 : 19,
                                      height: 1.65,
                                      color: const Color(0xffe2e7f0))),
                              SizedBox(height: phone ? 13 : 23),
                              if (state == ShelfState.ready)
                                Row(children: [
                                  RemoteTile(
                                      id: 'continue',
                                      initial: true,
                                      onOpen: () => showEpisode(context, 1),
                                      child: Container(
                                          height: phone ? 47 : 56,
                                          padding: EdgeInsets.symmetric(
                                              horizontal: phone ? 14 : 23),
                                          decoration: BoxDecoration(
                                              color: rose,
                                              borderRadius:
                                                  BorderRadius.circular(12)),
                                          child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                    Icons.play_arrow_rounded,
                                                    color: ink,
                                                    size: 27),
                                                label('متابعة المشاهدة',
                                                    phone ? 14 : 18,
                                                    color: ink, bold: true)
                                              ]))),
                                  SizedBox(width: phone ? 12 : 22),
                                  Expanded(
                                      child: label(
                                          'ح٢  •  تبقّى ١٨ د', phone ? 13 : 17,
                                          color: muted))
                                ])
                            ]))
                  ])),
              Padding(
                  padding: EdgeInsets.fromLTRB(
                      inset, phone ? 9 : 0, inset, phone ? 10 : 13),
                  child: Row(children: [
                    label('الحلقات', phone ? 22 : 27, bold: true),
                    Expanded(
                        child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.schedule_rounded,
                                          size: 17, color: ivory),
                                      const SizedBox(width: 6),
                                      label('يوميًا ٩ مساءً بتوقيت مكة',
                                          phone ? 12 : 16,
                                          color: ivory)
                                    ]))))
                  ])),
              Padding(
                  padding: EdgeInsets.symmetric(horizontal: inset),
                  child: switch (state) {
                    ShelfState.empty => Center(
                        child: label('لا توجد حلقات متاحة حاليًا', 17,
                            color: muted)),
                    ShelfState.loading => const Center(
                        child: CircularProgressIndicator(color: rose)),
                    ShelfState.ready =>
                      Wrap(spacing: 18, runSpacing: 10, children: [
                        for (int i = 0; i < 4; i++)
                          SizedBox(
                              width: width,
                              child: EpisodeCard(index: i, compact: phone))
                      ])
                  }),
              const SizedBox(height: 28)
            ]));
      });
}

class EpisodeCard extends StatelessWidget {
  const EpisodeCard({super.key, required this.index, required this.compact});
  final int index;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final i = index;
    final image = RemoteTile(
        id: 'episode-$i',
        onOpen: () => showEpisode(context, i),
        child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
                aspectRatio: 1.88,
                child: Stack(fit: StackFit.expand, children: [
                  CustomPaint(painter: RiverNight(i + 1)),
                  if (i == 3) const ColoredBox(color: Colors.black38),
                  Positioned(
                      bottom: 9,
                      left: 9,
                      child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                              color: Colors.black87,
                              borderRadius: BorderRadius.circular(6)),
                          child: label(
                              ['٤١ د', '٣٩ د', '٤٢ د', 'الليلة ٩ م'][i], 12,
                              bold: true))),
                  if (i < 2)
                    Align(
                        alignment: Alignment.bottomCenter,
                        child: LinearProgressIndicator(
                            value: i == 0 ? 1 : .54,
                            minHeight: 4,
                            color: rose,
                            backgroundColor: Colors.white24))
                ]))));
    final text =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      label('${['١', '٢', '٣', '٤'][i]}. ${titles[i]}', compact ? 16 : 18,
          bold: true),
      label(['تمت المشاهدة', 'تبقّى ١٨ دقيقة', 'متاحة الآن', 'تُعرض الليلة'][i],
          compact ? 13 : 14,
          color: i == 1 ? rose : muted)
    ]);
    return compact
        ? Row(children: [
            Expanded(flex: 5, child: image),
            const SizedBox(width: 14),
            Expanded(
                flex: 7,
                child: GestureDetector(
                    onTap: () => showEpisode(context, i), child: text))
          ])
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [image, const SizedBox(height: 8), text]);
  }
}

Future<void> showEpisode(BuildContext context, int i) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
            key: const Key('details'),
            title: Text(titles[i]),
            content: Text(i == 3
                ? 'تُعرض الليلة الساعة ٩ بتوقيت مكة'
                : 'معاينة الحلقة فقط، لا يتوفر بث في هذا النموذج.'),
            actions: [
              TextButton(
                  autofocus: true,
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('رجوع'))
            ]));

class RemoteTile extends StatefulWidget {
  const RemoteTile(
      {super.key,
      required this.id,
      required this.onOpen,
      required this.child,
      this.initial = false});
  final String id;
  final VoidCallback onOpen;
  final Widget child;
  final bool initial;
  @override
  State<RemoteTile> createState() => _RemoteTileState();
}

class _RemoteTileState extends State<RemoteTile> {
  bool active = false;
  @override
  Widget build(BuildContext context) => Focus(
      autofocus: widget.initial,
      debugLabel: widget.id,
      onFocusChange: (v) {
        setState(() => active = v);
        if (v) {
          Scrollable.ensureVisible(context,
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
        }
      },
      onKeyEvent: (_, e) {
        if (![LogicalKeyboardKey.select, LogicalKeyboardKey.enter]
            .contains(e.logicalKey)) {
          return KeyEventResult.ignored;
        }
        if (e is KeyDownEvent) widget.onOpen();
        return KeyEventResult.handled;
      },
      child: Semantics(
          button: true,
          label: widget.id.startsWith('episode-')
              ? titles[int.parse(widget.id.split('-').last)]
              : null,
          child: GestureDetector(
              key: ValueKey(widget.id),
              onTap: widget.onOpen,
              child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: active ? Colors.white : Colors.transparent,
                          width: 3)),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: active
                          ? [
                              const BoxShadow(
                                  color: Color(0x66ff8098), blurRadius: 19)
                            ]
                          : []),
                  child: widget.child))));
}
