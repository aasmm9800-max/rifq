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
  const PageText({super.key, required this.ayahs, required this.names, required this.marks, required this.testing, this.cursor = 0, this.colors = true, this.size = 24, this.onAyah});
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
    final style = TextStyle(fontFamily: 'AmiriQuran', fontSize: size, height: 2.1, color: ink);
    final out = <Widget>[];
    var spans = <InlineSpan>[];
    var i = 0;
    void flush() {
      if (spans.isEmpty) return;
      out.add(Text.rich(TextSpan(children: spans), textAlign: TextAlign.justify, textDirection: TextDirection.rtl, style: style));
      spans = [];
    }

    for (final a in ayahs) {
      if (a.number == 1) {
        flush();
        out.add(Text('سورة ${names[a.surah - 1]}', textAlign: TextAlign.center, style: style.copyWith(color: gold)));
        if (a.surah != 1 && a.surah != 9) out.add(Text(basmala, textAlign: TextAlign.center, style: style));
      }
      var offset = 0;
      for (final w in a.words) {
        final at = i++;
        if (!testing) {
          // تلوين الأحكام داخل الكلمة.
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
          spans.add(TextSpan(text: w, style: TextStyle(color: c ?? Colors.transparent, backgroundColor: c == null && m == Mark.uncertain ? const Color(0x66E0B83C) : null)));
        }
        spans.add(const TextSpan(text: ' '));
        offset += w.length + 1;
      }
      spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: GestureDetector(
              onTap: () => onAyah?.call(a),
              child: Text('\u06DD${arabicNumber(a.number)} ', textScaler: TextScaler.noScaling, style: style.copyWith(color: gold, height: 1.4)))));
    }
    flush();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: out);
  }
}
