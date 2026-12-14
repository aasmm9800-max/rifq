import 'dart:math';

enum Mark { hidden, correct, uncertain, skipped, helped, wrong }

String _clean(String s) => s
    .replaceAll(RegExp('[\u0610-\u061A\u064B-\u065F\u06D6-\u06ED\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ءا', 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp('[^\u0621-\u064A]'), '');

/// نص مبسط للبحث.
String plain(String s, bool dagger) => s.split(' ').map((w) => _clean(dagger ? w.replaceAll(RegExp('[وىي]\u0670'), 'ا').replaceAll('\u0670', 'ا') : w.replaceAll('\u0670', ''))).where((w) => w.isNotEmpty).join(' ');

const _openers = {'اعوذ', 'بالله', 'من', 'الشيطان', 'الرجيم', 'بسم', 'الله', 'الرحمن', 'الرحيم'};

final _cache = <String, Set<String>>{};

/// كل الصيغ الإملائية المحتملة لكلمة (رسم عثماني أو إملاء عادي).
Set<String> variants(String w) => _cache[w] ??= _forms(w);

Set<String> _forms(String word) {
  // همزة فوق تطويلة في الرسم العثماني.
  final w = word.replaceAll(RegExp('\u0640[\u064B-\u0652]*\u0654'), 'ئ').replaceAll('\u0654', 'ء');
  final raw = {
    w,
    w.replaceAll(RegExp('[\u06E6\u06E7]'), 'ي').replaceAll('\u06E5', 'و'),
  };
  // «اليل» و«الذين»: لام واحدة أو اثنتان.
  raw.addAll([for (final r in raw) r.replaceFirst('ٱلَّ', 'ٱللَّ')]);
  final out = <String>{};
  for (final r in raw) {
    for (final d in [r.replaceAll('\u0670', ''), r.replaceAll(RegExp('[وىي]\u0670'), 'ا').replaceAll('\u0670', 'ا')]) {
      final c = _clean(d).replaceAll(RegExp('[ئؤ]'), 'ء');
      for (var f in [c, c.replaceAll('ء', 'ا'), c.replaceAll('ء', 'ي'), c.replaceAll('ء', '')]) {
        f = f.replaceAll(RegExp('ا+'), 'ا');
        if (f.endsWith('وا')) out.add(f.substring(0, f.length - 1));
        out.add(f);
      }
    }
  }
  return out..remove('');
}

int distance(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = [i];
    for (var j = 1; j <= b.length; j++) {
      cur.add(min(min(cur[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)));
    }
    prev = cur;
  }
  return prev.last;
}

double similarity(String expected, String heard) {
  final a = variants(expected), b = variants(heard);
  if (a.isEmpty || b.isEmpty) return 0;
  if (a.any(b.contains)) return 1;
  var best = 0.0;
  for (final v in a) {
    for (final h in b) {
      best = max(best, 1 - distance(v, h) / max(v.length, h.length));
    }
  }
  return best;
}

/// المسموع جزء مقطوع من الكلمة: ليس خطأ من القارئ.
bool clipped(String expected, String heard) {
  final h = _clean(heard);
  return h.length <= 2 || variants(expected).any((v) => v.startsWith(h));
}

class Session {
  Session(this.words, {this.starts = const {}})
      : marks = List.filled(words.length, Mark.hidden),
        cursor = 0 {
    _skipSigns();
  }
  Session._(this.words, this.marks, this.cursor, this.repeats, this.unmatched);

  /// ما سمعه التطبيق مكان الكلمة الخاطئة (فقط عند وضوح التقابل).
  final Map<int, String> spoken = {};
  final List<String> _pending = [];
  bool _anchored = false; // طابقنا كلمة في هذا المقطع نفسه

  final List<String> words;
  Set<int> starts = const {}; // بدايات السور
  final List<Mark> marks;
  int cursor;
  int repeats = 0;
  int unmatched = 0;

  bool get done => cursor >= words.length;
  /// ما زال يقرأ خارج النص: كلام غير مطابق والموضع لم يتقدم.
  bool strayed(int oldUnmatched, int oldCursor) =>
      !done && cursor > 0 && cursor == oldCursor && unmatched > oldUnmatched && marks[cursor] != Mark.uncertain;

  Session copy() =>
      Session._(words, List.of(marks), cursor, repeats, unmatched)
        ..starts = starts
        ..spoken.addAll(spoken)
        .._pending.addAll(_pending);

  /// علامات الوقف ليست كلمات منطوقة.
  void _skipSigns() {
    while (!done && variants(words[cursor]).isEmpty) {
      marks[cursor] = cursor > 0 ? marks[cursor - 1] : Mark.hidden;
      cursor++;
    }
  }

  void _accept(int i, Mark m) {
    marks[i] = m;
    cursor = i + 1;
    _pending.clear();
    _skipSigns();
  }

  /// [partial]: نتيجة أثناء القراءة؛ تُظهر الصحيح فقط ولا تحكم بخطأ.
  void hear(String text, {bool partial = false}) {
    final heard = text.split(RegExp(r'\s+')).where((h) => _clean(h).isNotEmpty).toList();
    _locate(heard);
    _anchored = false;
    for (var n = 0; n < heard.length && !done; n++) {
      var h = heard[n];
      // الاستعاذة والبسملة في أول السورة ليستا خطأ.
      if (starts.contains(cursor) && _openers.contains(_clean(h)) && similarity(words[cursor], h) < 1) continue;
      // «يا أيها» كلمتان نطقاً وكلمة واحدة رسماً.
      if (n + 1 < heard.length && similarity(words[cursor], h) < 1 && similarity(words[cursor], h + heard[n + 1]) == 1) {
        h += heard[++n];
      }
      if (similarity(words[cursor], h) == 1) {
        _accept(cursor, Mark.correct);
        _anchored = true;
        continue;
      }
      // كلمة سابقة يتبعها ما بعد الموضع هي إبدال لا تكرار.
      final after = _nextWord(cursor);
      final replaced = n + 1 < heard.length && after < words.length && similarity(words[after], heard[n + 1]) == 1;
      if (!replaced && words.sublist(max(0, cursor - 8), cursor).any((w) => similarity(w, h) == 1)) {
        repeats++;
        continue;
      }
      if (partial) {
        // لا توقف العرض عند كلمة واحدة: تابع إن تطابقت كلمتان بعدها.
        final j = _nextWord(cursor);
        if (j < words.length && n + 1 < heard.length && similarity(words[j], h) == 1 && similarity(words[_nextWord(j).clamp(0, words.length - 1)], heard[n + 1]) == 1) {
          _accept(j, Mark.correct);
        }
        continue;
      }
      if (_jump(heard, n, h)) continue;
      if (_skipFar(heard, n)) continue;
      unmatched++;
      _pending.add(h);
      if (similarity(words[cursor], h) >= 0.6) marks[cursor] = Mark.uncertain;
    }
  }

  /// بدء القراءة من وسط الصفحة: ثلاث كلمات متتالية تحدد الموضع دون احتساب خطأ.
  void _locate(List<String> heard) {
    if (heard.length < 3 || marks.any((m) => m != Mark.hidden)) return;
    final real = [for (var i = 0; i < words.length; i++) if (variants(words[i]).isNotEmpty) i];
    bool at(int k) => [0, 1, 2].every((d) => similarity(words[real[k + d]], heard[d]) == 1);
    if (real.length < 3 || at(0)) return;
    for (var k = 1; k + 2 < real.length; k++) {
      if (at(k)) {
        cursor = real[k];
        return;
      }
    }
  }

  /// نسيان آية أو أكثر: ثلاث كلمات متتالية لاحقة تثبت الموضع الجديد.
  bool _skipFar(List<String> heard, int n) {
    if (n + 2 >= heard.length || marks.every((m) => m == Mark.hidden)) return false;
    final real = [for (var i = cursor; i < words.length && i < cursor + 80; i++) if (variants(words[i]).isNotEmpty) i];
    for (var k = 1; k + 2 < real.length; k++) {
      if ([0, 1, 2].every((d) => similarity(words[real[k + d]], heard[n + d]) == 1)) {
        for (final i in real.take(k)) {
          marks[i] = Mark.skipped;
        }
        _accept(real[k], Mark.correct);
        _anchored = true;
        return true;
      }
    }
    return false;
  }

  List<int> _ahead() => [
        for (var j = cursor + 1, k = 0; j < words.length && k < 8; j++)
          if (variants(words[j]).isNotEmpty && ++k > 0) j
      ];

  int _nextWord(int j) {
    do {
      j++;
    } while (j < words.length && variants(words[j]).isEmpty);
    return j;
  }

  /// قفزة إلى كلمة لاحقة. الخطأ لا يتأكد إلا بدليل من السياق.
  bool _jump(List<String> heard, int n, String h) {
    final ahead = _ahead();
    for (var g = 0; g < ahead.length; g++) {
      final j = ahead[g];
      if (similarity(words[j], h) != 1) continue;
      final gap = [cursor, ...ahead.take(g)];
      final after = _nextWord(j);
      final two = n + 1 < heard.length && after < words.length && similarity(words[after], heard[n + 1]) == 1;
      final long = _clean(h).length >= 4;
      if (!two && !(long && g < 3)) continue;
      // كلمة مسموعة مشابهة للمطلوبة قد تكون خطأ النموذج لا القارئ.
      final clear = _pending.isEmpty || _pending.length == gap.length &&
          [for (var i = 0; i < gap.length; i++) similarity(words[gap[i]], _pending[i]) < 0.6].every((x) => x);
      final sure = gap.length <= 3 &&
          gap.every((i) => marks[i] != Mark.uncertain) &&
          ((two && clear && (_pending.isNotEmpty || _anchored)) || (long && gap.length == 1 && _pending.length == 1 && clear && cursor > 0));
      // كلمة انقطع صوتها، أو أداة قصيرة أسقطها النموذج: برتقالي دون رنين.
      final cut = gap.length == 1 && (_pending.isEmpty ? variants(words[gap[0]]).every((v) => v.length <= 2) : _pending.length == 1 && clipped(words[gap[0]], _pending[0]));
      for (var i = 0; i < gap.length; i++) {
        marks[gap[i]] = cut ? Mark.uncertain : (sure ? Mark.wrong : Mark.skipped);
        if (!cut && sure && _pending.isNotEmpty) spoken[gap[i]] = _pending[i];
      }
      _accept(j, Mark.correct);
      _anchored = true;
      return true;
    }
    return false;
  }

  void help() {
    if (!done) _accept(cursor, Mark.helped);
  }

  int count(Mark m) => [
        for (var i = 0; i < words.length; i++)
          if (marks[i] == m && variants(words[i]).isNotEmpty) i
      ].length;
}
