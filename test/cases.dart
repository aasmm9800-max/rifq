import 'dart:io';
import 'dart:typed_data';
import '../lib/tajweed/judge.dart';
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
  'تجاوز بلا سياق كافٍ': () => (Session(w)..hear('الحمد العالمين')).marks[1] == x,
  'كلمة قصيرة منفردة لا تسبب قفزاً': () => (Session(w)..hear('رب')).cursor == 0,
  'توقف ثم عودة': () {
    final s = Session(w)..hear('الحمد لله')..hear('')..hear('لله رب العالمين');
    return s.cursor == 4 && !s.marks.contains(x);
  },
  'كلمة غير واضحة لا تظهر': () {
    final s = Session(w)..hear('الحمذ');
    return s.marks[0] == u && s.marks[1] == h && s.cursor == 0;
  },
  'استبدال كلمة: أحمر وتُعرف المسموعة': () {
    final s = Session(w)..hear('الحمد لله مالك العالمين');
    return s.marks[2] == Mark.wrong && s.spoken[2] == 'مالك' && s.marks[3] == c;
  },
  'خطآن متتاليان ثم عودة': () {
    final s = Session(w)..hear('الحمد قمر شجر العالمين الرحمن الرحيم');
    return s.marks[1] == Mark.wrong && s.marks[2] == Mark.wrong && s.marks[5] == c;
  },
  'حذف كلمة مع سياق': () => (Session(w)..hear('الحمد رب العالمين')).marks[1] == Mark.wrong,
  'تشويه قريب ليس خطأ مؤكداً': () => !(Session(w)..hear('الحمد لله ربي العالمين')).marks.contains(Mark.wrong),
  'النتيجة الجزئية لا تحكم بخطأ': () {
    final s = Session(w)..hear('الحمد قمر العالمين الرحمن', partial: true);
    return !s.marks.contains(Mark.wrong);
  },
  'حدود المقاطع': () {
    final s = Session(w)..hear('الحمد لله')..hear('رب العالمين')..hear('الرحمن الرحيم');
    return s.marks.every((m) => m == c);
  },
  'مقطع ضائع لا يُتهم به القارئ': () {
    final s = Session(w)..hear('الحمد')..hear('العالمين الرحمن');
    return !s.marks.contains(Mark.wrong) && s.marks[1] == x && s.marks[3] == c;
  },
  'إبدال بكلمة سابقة': () {
    final s = Session(w)..hear('الحمد لله الحمد العالمين');
    return s.marks[2] == Mark.wrong;
  },
  'البسملة في أول السورة ليست خطأ': () {
    final s = Session(w.sublist(2), starts: {0})..hear('بسم الله الرحمن الرحيم رب العالمين');
    return s.cursor == 2 && s.unmatched == 0 && !s.marks.contains(Mark.wrong);
  },
  'البدء من وسط الصفحة': () {
    final s = Session(w)..hear('العالمين الرحمن الرحيم');
    return s.marks[3] == c && s.marks[5] == c && !s.marks.contains(Mark.wrong) && s.marks[0] == h;
  },
  'الجزئية تتابع بعد كلمة غير مطابقة': () => (Session(w)..hear('الحمد قمر رب العالمين', partial: true)).marks[3] == c,
  'نسيان آية طويلة': () {
    const long = ['قل', 'هو', 'الله', 'احد', 'الله', 'الصمد', 'لم', 'يلد', 'ولم', 'يولد', 'ولم', 'يكن', 'له', 'كفوا', 'احد'];
    final s = Session(long)..hear('قل')..hear('ولم يكن له');
    return s.marks[1] == x && s.marks[9] == x && s.marks[12] == c && !s.marks.contains(Mark.wrong);
  },
  'الرنين يستمر ما دام خارج النص ثم يتوقف': () {
    final s = Session(w)..hear('الحمد لله');
    bool ring(String t) {
      final (u, at) = (s.unmatched, s.cursor);
      s.hear(t);
      return s.strayed(u, at);
    }

    return ring('قمر شجر') && ring('باب نهر') && !ring('رب العالمين');
  },
  'الرسم العثماني والإملاء العادي': () => const [
        ['شَيْـًٔا', 'شيئا'],
        ['إِسْرَٰٓءِيلَ', 'إسرائيل'],
        ['ٱلَّيْلِ', 'الليل'],
        ['يَسْتَهْزِءُونَ', 'يستهزئون'],
        ['أَرَءَيْتُمْ', 'أرأيتم'],
        ['ٱلسَّيِّـَٔاتِ', 'السيئات'],
      ].every((p) => similarity(p[0], p[1]) == 1),
  'كلمة مقطوعة لا ترن': () {
    final s = Session(w)..hear('الحمد ل رب العالمين');
    return s.marks[1] == u;
  },
  'التجويد: قراءة سليمة بلا ملاحظات ثم مد قصير وإخفاء ناقص': () {
    // يس 5: المرجع، ثم المسموع معدلاً.
    final line = File('assets/tajweed/ref.txt').readAsLinesSync().firstWhere((l) => l.startsWith('تَںںںزِۦۦلَلعَزِ'));
    final good = line.split('|')[0];
    final n = line.split('|')[1].split(';').length;
    Map<int, String> run(String t) => judge([line], [n], 0, n, Heard(t, List.filled(t.length, 1.0)));
    return run(good).isEmpty && run(good.replaceFirst('ںںں', 'ن')).values.contains('الإخفاء') && run(good.replaceFirst('ۦۦ', '')).values.any((v) => v.startsWith('المد'));
  },
  'الحركة: ضمة بدل فتحة تُلتقط': () {
    final line = File('assets/tajweed/ref.txt').readAsLinesSync().firstWhere((l) => l.startsWith('تَںںںزِۦۦلَلعَزِ'));
    final good = line.split('|')[0];
    final n = line.split('|')[1].split(';').length;
    final at = good.indexOf('عَ') + 1;
    final bad = good.replaceRange(at, at + 1, 'ُ');
    final notes = judge([line], [n], 0, n, Heard(bad, List.filled(bad.length, 1.0)));
    return notes.values.single.startsWith('الحركة');
  },
  'ضجيج': () => (Session(w)..hear('شيء آخر')).cursor == 0,
  'المقطّع: صمت': () {
    final g = Segmenter();
    return g.add(pcm(50, 0)).isEmpty && g.flush() == null;
  },
  'المقطّع: وقفة': () {
    final g = Segmenter();
    return g.add(pcm(15, 3000)).isEmpty && g.add(pcm(6, 0)).length == 1;
  },
  'المقطّع: القطع الطويل لا يفقد عينات': () {
    final g = Segmenter();
    final out = g.add(pcm(450, 3000));
    final rest = g.flush()!;
    return out.fold(rest.length, (n, s) => n + s.length) == 450 * 1600;
  },
};
