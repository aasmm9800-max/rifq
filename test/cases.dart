import 'dart:typed_data';
import '../lib/recitation/aligner.dart';
import '../lib/recitation/segmenter.dart';

const w = ['ٱلْحَمْدُ', 'لِلَّهِ', 'رَبِّ', 'ٱلْعَٰلَمِينَ', 'ٱلرَّحْمَٰنِ', 'ٱلرَّحِيمِ'];
const c = Mark.correct, h = Mark.hidden, x = Mark.skipped, u = Mark.uncertain;

Uint8List pcm(int blocks, int amp) => Int16List.fromList(List.generate(blocks * 1600, (i) => i.isEven ? amp : -amp)).buffer.asUint8List();

Map<String, bool Function()> cases = {
  'تكرار كلمة وعبارة': () {
    final s = Session(w)..hear('الحمد الحمد لله رب')..hear('الحمد لله رب العالمين');
    return s.cursor == 4 && s.repeats == 4 && !s.marks.contains(x);
  },
  'كلمات متشابهة': () {
    final s = Session(w)..hear('الحمد لله رب العالمين الرحيم');
    return s.marks[4] == x && s.marks[5] == c;
  },
  'تجاوز': () => (Session(w)..hear('الحمد رب العالمين')).marks[1] == x,
  'كلمة قصيرة منفردة لا تسبب قفزاً': () => (Session(w)..hear('رب')).cursor == 0,
  'توقف ثم عودة': () {
    final s = Session(w)..hear('الحمد لله')..hear('')..hear('لله رب العالمين');
    return s.cursor == 4 && !s.marks.contains(x);
  },
  'كلمة غير واضحة لا تظهر': () {
    final s = Session(w)..hear('الحمذ');
    return s.marks[0] == u && s.marks[1] == h && s.cursor == 0;
  },
  'ضجيج': () => (Session(w)..hear('شيء آخر')).cursor == 0,
  'المقطّع: صمت': () {
    final g = Segmenter();
    return g.add(pcm(50, 0)).isEmpty && g.flush() == null;
  },
  'المقطّع: وقفة': () {
    final g = Segmenter();
    return g.add(pcm(10, 3000)).isEmpty && g.add(pcm(6, 0)).length == 1;
  },
  'المقطّع: القطع الطويل لا يفقد عينات': () {
    final g = Segmenter();
    final out = g.add(pcm(450, 3000));
    final rest = g.flush()!;
    return out.fold(rest.length, (n, s) => n + s.length) == 450 * 1600;
  },
};
