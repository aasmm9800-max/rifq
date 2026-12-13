import 'dart:math';

enum Mark { hidden, correct, uncertain, skipped, helped }

String _clean(String s) => s
    .replaceAll(RegExp('[\u0610-\u061A\u064B-\u065F\u06D6-\u06ED\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ءا', 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp('[^\u0621-\u064A]'), '');

/// صيغ إملائية محتملة للكلمة العثمانية (بسبب الألف الخنجرية).
Set<String> variants(String w) => {
      _clean(w.replaceAll('\u0670', '')),
      _clean(w.replaceAll(RegExp('[وىي]\u0670'), 'ا').replaceAll('\u0670', 'ا')),
    }..remove('');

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
  var best = 0.0;
  final h = _clean(heard);
  for (final v in variants(expected)) {
    best = max(best, 1 - distance(v, h) / max(v.length, h.length));
  }
  return best;
}

class Session {
  Session(this.words)
      : marks = List.filled(words.length, Mark.hidden),
        cursor = 0 {
    _skipSigns();
  }
  Session._(this.words, this.marks, this.cursor, this.repeats, this.unmatched);

  final List<String> words;
  final List<Mark> marks;
  int cursor;
  int repeats = 0;
  int unmatched = 0;

  bool get done => cursor >= words.length;
  Session copy() =>
      Session._(words, List.of(marks), cursor, repeats, unmatched);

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
    _skipSigns();
  }

  void hear(String text) {
    final heard = text.split(RegExp(r'\s+')).where((h) => _clean(h).isNotEmpty).toList();
    for (var n = 0; n < heard.length && !done; n++) {
      var h = heard[n];
      // «يا أيها» المنطوقة كلمتان وهي في الرسم كلمة واحدة.
      if (n + 1 < heard.length && similarity(words[cursor], h) < 1 && similarity(words[cursor], h + heard[n + 1]) == 1) {
        h += heard[++n];
      }
      if (similarity(words[cursor], h) == 1) {
        _accept(cursor, Mark.correct);
        continue;
      }
      if (words.sublist(max(0, cursor - 8), cursor).any((w) => similarity(w, h) == 1)) {
        repeats++;
        continue;
      }
      var found = -1;
      for (var j = cursor + 1; j < min(cursor + 9, words.length); j++) {
        // القفز يحتاج دليلاً: كلمة طويلة أو تطابق الكلمة التالية أيضاً.
        final next = n + 1 < heard.length && j + 1 < words.length && similarity(words[j + 1], heard[n + 1]) == 1;
        if (similarity(words[j], h) == 1 && (next || (j <= cursor + 3 && _clean(h).length >= 4))) {
          found = j;
          break;
        }
      }
      if (found >= 0) {
        for (var k = cursor; k < found; k++) {
          if (marks[k] != Mark.uncertain) marks[k] = Mark.skipped;
        }
        _accept(found, Mark.correct);
      } else {
        // لا تخمين: تبقى الكلمة مخفية مع علامة مراجعة.
        unmatched++;
        if (similarity(words[cursor], h) >= 0.6) marks[cursor] = Mark.uncertain;
      }
    }
  }

  void help() {
    if (!done) _accept(cursor, Mark.helped);
  }

  int count(Mark m) => [
        for (var i = 0; i < words.length; i++)
          if (marks[i] == m && variants(words[i]).isNotEmpty) i
      ].length;
}
