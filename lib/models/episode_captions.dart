// SPDX-License-Identifier: GPL-3.0-only
import 'dart:convert';

// Parse local UTF-8 SRT and WebVTT cues. Ignore comments, CSS and positioning.
List<List<Object>> parseEpisodeCaptions(String text) {
  final cues = <List<Object>>[];
  final timing = RegExp(
    r'^(?:(\d{1,3}):)?([0-5]\d):([0-5]\d)[.,](\d{3})\s+-->\s+(?:(\d{1,3}):)?([0-5]\d):([0-5]\d)[.,](\d{3})(?:\s.*)?$',
  );
  for (final block
      in text
          .replaceFirst('\uFEFF', '')
          .replaceAll(RegExp(r'\r\n?'), '\n')
          .split(RegExp(r'\n[ \t]*\n+'))) {
    final lines = block.trim().split('\n');
    if (lines.length < 2 ||
        lines.first.startsWith('NOTE') ||
        lines.first == 'STYLE' ||
        lines.first == 'REGION')
      continue;
    final i = lines.first.contains('-->') ? 0 : 1;
    final m = timing.firstMatch(lines[i].trim());
    if (m == null) continue;
    double seconds(int base) =>
        (int.tryParse(m[base] ?? '') ?? 0) * 3600 +
        int.parse(m[base + 1]!) * 60 +
        int.parse(m[base + 2]!) +
        int.parse(m[base + 3]!) / 1000;
    final begin = seconds(1), end = seconds(5);
    final value = lines
        .skip(i + 1)
        .join('\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .trim();
    if (end > begin && value.isNotEmpty) cues.add([begin, end, value]);
    if (cues.length > 15000) throw const FormatException();
  }
  if (cues.isEmpty) throw const FormatException();
  return cues;
}

const _target =
    "const v=document.querySelector('[data-maher-player] video')||document.querySelector('video');";
const captionTracks = """(()=>{$_target
 if(!v)return null;
 return JSON.stringify([...v.textTracks].map((t,i)=>({i,label:t.label||t.language||('#'+(i+1)),kind:t.kind,active:t.mode==='showing'})).filter(t=>['subtitles','captions'].includes(t.kind)));
})()""";

String applyCaptions(int index, {List<List<Object>>? local}) =>
    """(()=>{$_target
if(!v)return false;
let chosen=v.textTracks[$index];
if(${local != null}){
 chosen=v.__maherCC??=v.addTextTrack('subtitles','ترجمة محلية','und');
 chosen.mode='hidden';
 for(const cue of Array.from(chosen.cues||[]))chosen.removeCue(cue);
 for(const [a,b,t] of ${jsonEncode(local ?? [])})chosen.addCue(new VTTCue(a,b,t));
}
if(!chosen && $index>=0)return false;
for(const t of v.textTracks)if(['subtitles','captions'].includes(t.kind))t.mode=t===chosen?'showing':'disabled';
return true;
})()""";
