import 'package:flutter/material.dart';
import '../recitation/aligner.dart';

String arabicNumber(int n) =>
    n.toString().split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join();

/// نص ثابت التخطيط: الإخفاء يغيّر اللون فقط ولا يغيّر المواضع.
class PageText extends StatelessWidget {
  const PageText({super.key, required this.ayahs, required this.firstAyah, required this.marks, required this.testing, this.size = 26});
  final List<List<String>> ayahs;
  final int firstAyah;
  final List<Mark> marks;
  final bool testing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final spans = <InlineSpan>[];
    var i = 0;
    for (var a = 0; a < ayahs.length; a++) {
      for (final w in ayahs[a]) {
        final m = testing ? marks[i] : Mark.correct;
        i++;
        final shown = !testing || m == Mark.correct || m == Mark.helped;
        spans.add(TextSpan(
            text: w,
            style: TextStyle(
                color: shown ? (m == Mark.helped ? const Color(0xFFB08D3C) : ink) : Colors.transparent,
                backgroundColor: m == Mark.uncertain
                    ? const Color(0x66E0B83C)
                    : m == Mark.skipped ? const Color(0x55C0392B) : null)));
        spans.add(const TextSpan(text: ' '));
      }
      spans.add(TextSpan(text: '\u06DD${arabicNumber(firstAyah + a)} ', style: const TextStyle(color: Color(0xFFB08D3C))));
    }
    return Text.rich(TextSpan(children: spans),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.justify,
        style: TextStyle(fontFamily: 'AmiriQuran', fontSize: size, height: 2.2, color: ink));
  }
}
