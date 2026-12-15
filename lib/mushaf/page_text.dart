import 'dart:math';
import 'package:flutter/material.dart';
import '../data/quran.dart';
import '../recitation/aligner.dart';

String arabicNumber(int n) => n.toString().split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join();

const basmala = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';
const gold = Color(0xFFB08D3C);

/// أحكام التجويد: الاسم واللون.
const tajweed = <String, (String, Color)>{
  'ghunnah': ('غنة', Color(0xFF2E9E4F)),
  'ikhfa': ('إخفاء', Color(0xFF9C27B0)),
  'ikhfa_shafawi': ('إخفاء شفوي', Color(0xFFD81B8C)),
  'iqlab': ('إقلاب', Color(0xFF00ACC1)),
  'idghaam_ghunnah': ('إدغام بغنة', Color(0xFF00897B)),
  'idghaam_no_ghunnah': ('إدغام بلا غنة', Color(0xFF558B2F)),
  'idghaam_shafawi': ('إدغام شفوي', Color(0xFF7CB342)),
  'idghaam_mutajanisayn': ('إدغام متجانسين', Color(0xFF8D6E63)),
  'idghaam_mutaqaribayn': ('إدغام متقاربين', Color(0xFFA1887F)),
  'qalqalah': ('قلقلة', Color(0xFF1E88E5)),
  'madd_2': ('مد طبيعي', Color(0xFFC68400)),
  'madd_246': ('مد عارض', Color(0xFFEF6C00)),
  'madd_munfasil': ('مد منفصل', Color(0xFFF4511E)),
  'madd_muttasil': ('مد متصل', Color(0xFFD84315)),
  'madd_6': ('مد لازم', Color(0xFFB71C1C)),
  'hamzat_wasl': ('همزة وصل', Color(0xFF9E9E9E)),
  'lam_shamsiyyah': ('لام شمسية', Color(0xFF9E9E9E)),
  'silent': ('حرف لا يُنطق', Color(0xFF9E9E9E)),
};

/// الإخفاء يغيّر اللون فقط فلا تتحرك المواضع.
class PageText extends StatelessWidget {
  const PageText({super.key, required this.ayahs, required this.names, required this.marks, required this.testing, this.cursor = 0, this.colors = true, this.size = 24, this.onAyah, this.review = const {}});
  final Map<int, String> review;
  final List<Ayah> ayahs;
  final List<String> names;
  final List<Mark> marks;
  final bool testing, colors;
  final int cursor;
  final double size;
  final void Function(Ayah)? onAyah;

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return LayoutBuilder(builder: (context, box) {
      // أكبر خط تتسع معه الصفحة كاملة في الشاشة.
      var low = 9.0, high = 34.0;
      for (var k = 0; k < 7; k++) {
        final mid = (low + high) / 2;
        _height(mid, box.maxWidth, ink) <= box.maxHeight ? low = mid : high = mid;
      }
      return SingleChildScrollView(child: ConstrainedBox(constraints: BoxConstraints(minHeight: box.maxHeight), child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final b in _blocks(low, ink, shake: true))
          b == null ? const SizedBox.shrink() : b.$1 == null
              ? Text.rich(b.$2, textAlign: b.$3, textDirection: TextDirection.rtl, textScaler: TextScaler.noScaling)
              : SurahFrame(name: b.$1!, size: low),
      ])));
    });
  }

  double _height(double f, double width, Color ink) {
    var total = 4.0;
    for (final b in _blocks(f, ink)) {
      if (b == null) continue;
      if (b.$1 != null) {
        total += f * 2.4;
        continue;
      }
      final t = TextPainter(text: b.$2, textAlign: b.$3, textDirection: TextDirection.rtl)..layout(minWidth: width, maxWidth: width);
      total += t.height;
      t.dispose();
    }
    return total;
  }

  /// كل عنصر: (اسم السورة للإطار، أو نص ومحاذاته).
  List<(String?, TextSpan, TextAlign)?> _blocks(double f, Color ink, {bool shake = false}) {
    final style = TextStyle(fontFamily: 'AmiriQuran', fontSize: f, height: 1.9, color: ink);
    final out = <(String?, TextSpan, TextAlign)?>[];
    var spans = <InlineSpan>[];
    var i = 0;
    void flush() {
      if (spans.isNotEmpty) out.add((null, TextSpan(style: style, children: spans), TextAlign.justify));
      spans = [];
    }

    for (final a in ayahs) {
      if (a.number == 1) {
        flush();
        out.add((names[a.surah - 1], const TextSpan(), TextAlign.center));
        if (a.surah != 1 && a.surah != 9) out.add((null, TextSpan(text: basmala, style: style), TextAlign.center));
      }
      var offset = 0;
      for (final w in a.words) {
        final at = i++;
        if (!testing) {
          var done = 0;
          if (colors) {
            for (final (s, e, rule) in a.rules) {
              final from = (s - offset).clamp(done, w.length), to = (e - offset).clamp(0, w.length);
              if (to <= from) continue;
              spans.add(TextSpan(text: w.substring(done, from)));
              spans.add(TextSpan(text: w.substring(from, to), style: TextStyle(color: tajweed[rule]?.$2)));
              done = to;
            }
          }
          spans.add(TextSpan(text: w.substring(done)));
        } else {
          final m = marks[at];
          final Color? c = switch (m) {
            Mark.correct => const Color(0xFF1E9E5A),
            Mark.wrong => const Color(0xFFD32F2F),
            Mark.skipped => const Color(0xFFE08A00),
            Mark.uncertain => at < cursor ? const Color(0xFFE08A00) : null,
            Mark.helped => gold,
            Mark.hidden => null,
          };
          if (shake && (m == Mark.wrong || m == Mark.skipped) && variants(w).isNotEmpty) {
            spans.add(WidgetSpan(alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic, child: Shake(key: ValueKey(at), child: Text(w, textDirection: TextDirection.rtl, textScaler: TextScaler.noScaling, style: style.copyWith(color: c)))));
          } else {
            spans.add(TextSpan(
              text: w,
              style: TextStyle(
                  color: c ?? Colors.transparent,
                  decoration: TextDecoration.underline,
                  decorationStyle: review.containsKey(at) ? TextDecorationStyle.wavy : TextDecorationStyle.solid,
                  decorationColor: review.containsKey(at) ? const Color(0xFF7B1FA2) : (c == null ? const Color(0x40B08D3C) : Colors.transparent),
                  backgroundColor: c == null && m == Mark.uncertain ? const Color(0x66E0B83C) : null)));
          }
        }
        spans.add(const TextSpan(text: ' '));
        offset += w.length + 1;
      }
      spans.add(TextSpan(text: '\u06DD${arabicNumber(a.number)} ', style: const TextStyle(color: gold)));
    }
    flush();
    return out;
  }
}

/// إطار منقوش لاسم السورة، مرسوم برمجياً.
class SurahFrame extends StatelessWidget {
  const SurahFrame({super.key, required this.name, required this.size});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: size * 2.4,
      child: CustomPaint(painter: _Ornament(), child: Center(child: Text('سُورَةُ $name', textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: size, height: 1.3)))));
}

class _Ornament extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final line = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = gold;
    final green = Paint()..color = const Color(0xFF0B6B50);
    final r = Rect.fromLTWH(1, 3, s.width - 2, s.height - 6);
    canvas.drawRect(r, line);
    canvas.drawRect(r.deflate(3), line..strokeWidth = .7);
    final h = r.height / 2 - 4, side = s.width * .26;
    for (final left in [r.left + 6, r.right - 6 - side]) {
      final step = side / 3;
      for (var k = 0; k < 3; k++) {
        final c = Offset(left + step * (k + .5), r.center.dy);
        final petal = Path()..moveTo(c.dx, c.dy - h);
        for (final o in [Offset(step / 2, 0), Offset(0, h), Offset(-step / 2, 0), Offset(0, -h)]) {
          petal.quadraticBezierTo(c.dx, c.dy, c.dx + o.dx, c.dy + o.dy);
        }
        canvas.drawPath(petal, green);
        canvas.drawCircle(c, h / 4, Paint()..color = gold);
        canvas.drawCircle(c, h, line);
      }
    }
  }

  @override
  bool shouldRepaint(_Ornament old) => false;
}

/// تهتز الكلمة مرة واحدة عند ظهورها خطأً أو منسية، دون تحريك غيرها.
class Shake extends StatelessWidget {
  const Shake({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 800),
      child: child,
      builder: (_, t, c) => Transform.translate(offset: Offset(sin(t * pi * 10) * 6 * (1 - t), 0), child: c));
}
