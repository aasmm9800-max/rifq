// dart run tool/e2e.dart segment in.pcm outDir | align words.txt heard.txt
import 'dart:io';
import '../lib/recitation/aligner.dart';
import '../lib/recitation/segmenter.dart';

void main(List<String> a) {
  if (a[0] == 'segment') {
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
