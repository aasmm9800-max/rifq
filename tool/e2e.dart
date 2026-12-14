// dart run tool/e2e.dart segment in.pcm outDir | align words.txt heard.txt
import 'dart:io';
import '../lib/recitation/aligner.dart';
import '../lib/recitation/segmenter.dart';

void main(List<String> a) {
  if (a[0] == 'stream') {
    final g = Segmenter();
    final bytes = File(a[1]).readAsBytesSync();
    var n = 1000;
    for (var i = 0; i + 3200 <= bytes.length; i += 3200) {
      for (final f in g.add(bytes.sublist(i, i + 3200))) {
        File('${a[2]}/${n++}_${(i + 3200) / 32000}_F.f32').writeAsBytesSync(f.buffer.asUint8List());
      }
      final live = g.partial();
      if (live != null) File('${a[2]}/${n++}_${(i + 3200) / 32000}_P.f32').writeAsBytesSync(live.buffer.asUint8List());
    }
    final rest = g.flush();
    if (rest != null) File('${a[2]}/${n}_${bytes.length / 32000}_F.f32').writeAsBytesSync(rest.buffer.asUint8List());
  } else if (a[0] == 'live') {
    final s = Session(File(a[1]).readAsStringSync().trim().split(' '));
    final seen = <int, String>{};
    for (final l in File(a[2]).readAsLinesSync()) {
      final p = l.split('|');
      final v = p[1] == 'P' ? (s.copy()..hear(p[2], partial: true)) : (s..hear(p[2]));
      for (var i = 0; i < v.marks.length; i++) {
        if (v.marks[i] == Mark.correct) seen.putIfAbsent(i, () => p[0]);
      }
    }
    print([for (var i = 0; i < s.words.length; i++) seen[i] ?? '-'].join(','));
  } else if (a[0] == 'segment') {
    final g = Segmenter();
    final bytes = File(a[1]).readAsBytesSync();
    final out = [for (var i = 0; i < bytes.length; i += 3333) ...g.add(bytes.sublist(i, i + 3333 > bytes.length ? bytes.length : i + 3333))];
    final rest = g.flush();
    if (rest != null) out.add(rest);
    for (var i = 0; i < out.length; i++) {
      File('${a[2]}/${100 + i}.f32').writeAsBytesSync(out[i].buffer.asUint8List());
    }
  } else {
    final s = Session(File(a[1]).readAsStringSync().trim().split(' '));
    File(a[2]).readAsLinesSync().forEach(s.hear);
    print('correct ${s.count(Mark.correct)}, wrong ${s.count(Mark.wrong)} [${s.spoken.entries.map((e) => '${s.words[e.key]}<-${e.value}').join(',')}], skipped ${s.count(Mark.skipped)}, uncertain ${s.count(Mark.uncertain)}, repeats ${s.repeats}, unmatched ${s.unmatched}, cursor ${s.cursor}/${s.words.length}');
  }
}
