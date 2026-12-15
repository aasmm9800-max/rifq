/// قواعد المد والغنة والإخفاء والإقلاب والقلقلة. منقولة باختصار من imam.py (HisnLabs، Apache-2.0).
library;

import 'dart:math';

class Heard {
  Heard(this.text, this.probs);
  final String text;
  final List<double> probs;
}

class _Unit {
  _Unit(this.kind, this.s, this.e, this.golden, this.hi, this.lo, this.char, this.word);
  final String kind, char;
  final int s, e, golden, hi, lo, word;
}

/// [lines]: سطر مرجع لكل آية. [counts]: عدد كلمات كل آية.
/// يعيد ملاحظات للكلمات من [from] إلى [to] (ترقيم الصفحة).
Map<int, String> judge(List<String> lines, List<int> counts, int from, int to, Heard heard) {
  final expected = StringBuffer();
  final units = <_Unit>[];
  final owner = <int, int>{}; // موضع الصوت المتوقع -> الكلمة
  var base = 0;
  for (var a = 0; a < lines.length; a++) {
    final part = lines[a].split('|');
    final spans = <int, (int, int)>{};
    if (part[1].isNotEmpty) {
      for (final x in part[1].split(';')) {
        final v = x.split(',').map(int.parse).toList();
        spans[v[0]] = (v[1], v[2]);
      }
    }
    final inside = [for (final w in spans.keys) if (base + w >= from && base + w < to) w];
    if (inside.isNotEmpty) {
      final start = spans[inside.first]!.$1, end = spans[inside.last]!.$2;
      final shift = expected.length - start;
      // الوقف وسط الآية يغيّر آخر كلمة، فلا نحكم عليها.
      final midStop = base + spans.keys.reduce(max) >= to;
      for (final x in part[2].isEmpty ? <String>[] : part[2].split(';')) {
        final v = x.split(',');
        final s = int.parse(v[1]), e = int.parse(v[2]);
        if (s < start || e > end) continue;
        final w = inside.lastWhere((w) => spans[w]!.$1 <= s, orElse: () => inside.first);
        if (midStop && w == inside.last) continue;
        units.add(_Unit(v[0], s + shift, e + shift, int.parse(v[3]), int.parse(v[4]), int.parse(v[5]), v[6], base + w));
      }
      // المد والقلقلة يُقرآن من النص الصوتي: عدد تكرار حرف المد هو عدد الحركات.
      final ph = part[0];
      for (final found in RegExp('ا{2,}|ۥ{2,}|ۦ{2,}|ڇ').allMatches(ph.substring(start, end))) {
        final s = start + found.start, e = start + found.end;
        final w = inside.lastWhere((w) => spans[w]!.$1 <= s, orElse: () => inside.first);
        if (midStop && w == inside.last) continue;
        final length = e - s;
        final last = e >= ph.length - 2; // المد العارض عند رأس الآية: 2 إلى 6
        units.add(found[0] == 'ڇ'
            ? _Unit('q', s + shift, e + shift, 1, 0, 0, 'ڇ', base + w)
            : _Unit('m', s + shift, e + shift, length, last ? 6 : length, last ? 2 : length, ph[s], base + w));
      }
      for (final w in inside) {
        if (midStop && w == inside.last) continue;
        for (var i = spans[w]!.$1; i < spans[w]!.$2; i++) {
          owner[i + shift] = base + w;
        }
      }
      expected.write(ph.substring(start, end));
    }
    base += counts[a];
  }
  final ref = expected.toString(), got = heard.text;
  if (ref.isEmpty || got.isEmpty) return {};

  // محاذاة المتوقع بالمسموع.
  final n = ref.length, m = got.length;
  final d = List.generate(n + 1, (i) => List<int>.generate(m + 1, (j) => i == 0 ? j : (j == 0 ? i : 0)));
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      d[i][j] = min(min(d[i - 1][j] + 1, d[i][j - 1] + 1), d[i - 1][j - 1] + (ref[i - 1] == got[j - 1] ? 0 : 1));
    }
  }
  if (d[n][m] > n * 0.3) return {}; // المسموع لا يطابق الموضع: لا نحكم.
  final at = List<int>.filled(n + 1, m);
  for (var i = n, j = m; i > 0;) {
    if (j > 0 && d[i][j] == d[i - 1][j - 1] + (ref[i - 1] == got[j - 1] ? 0 : 1)) {
      at[--i] = --j;
    } else if (d[i][j] == d[i - 1][j] + 1) {
      at[--i] = j;
    } else {
      j--;
    }
  }

  int run(int a, int b, String c) {
    var best = 0;
    for (var i = max(0, a); i < min(m, b); i++) {
      if (got[i] != c) continue;
      var x = i, y = i;
      while (x > 0 && got[x - 1] == c) {
        x--;
      }
      while (y < m && got[y] == c) {
        y++;
      }
      best = max(best, y - x);
      i = y;
    }
    return best;
  }

  final notes = <int, String>{};
  for (final u in units) {
    if (u.s < 2) continue; // أول الصوت قد يُقص.
    final a = max(0, at[u.s] - 1), b = min(m, at[u.e] + 1);
    if (a >= b || heard.probs.sublist(a, b).reduce(min) < 0.7) continue;
    final window = got.substring(a, b), count = run(a, b, u.char);
    final String? note = switch (u.kind) {
      'm' => count == 0
          ? 'المد'
          : count < u.lo - 1
              ? 'المد (قصير)'
              : count > u.hi + 1 && !(u.hi > 4)
                  ? 'المد (طويل)'
                  : null,
      'q' => window.contains('ڇ') ? null : 'القلقلة',
      'i' when u.char == '۾' => window.contains('۾') ? null : 'الإقلاب',
      'i' => (count == 0 && window.contains('ن')) || (count > 0 && count < u.golden - 1) ? 'الإخفاء' : null,
      _ => count < u.golden - 1 ? 'الغنة' : null,
    };
    if (note != null) notes[u.word] = note;
  }
  // الحركات: فتحة/ضمة/كسرة قُرئت غير المطلوبة، والحروف حولها مطابقة.
  const names = {'َ': 'الفتحة', 'ُ': 'الضمة', 'ِ': 'الكسرة'};
  for (var i = 2; i < n - 2; i++) {
    final j = at[i];
    final w = owner[i];
    if (w == null || j < 1 || j + 1 >= m || !names.containsKey(ref[i]) || !names.containsKey(got[j]) || ref[i] == got[j]) continue;
    if (ref[i - 1] != got[j - 1] || ref[i + 1] != got[j + 1] || heard.probs[j] < 0.85) continue;
    notes[w] = 'الحركة (${names[ref[i]]} وقُرئت ${names[got[j]]})';
  }
  return notes;
}
