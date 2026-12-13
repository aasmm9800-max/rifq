import 'package:flutter/material.dart';
import '../recitation/aligner.dart';

String arabicNumber(int n) =>
    n.toString().split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join();

/// نص ثابت التخطيط: الإخفاء يغيّر اللون فقط ولا يغيّر المواضع.
class PageText extends StatelessWidget {
  const PageText({super.key, required this.ayahs, required this.firstAyah, required this.marks, required this.testing, this.cursor = 0, this.size = 26});
  final int cursor;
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
        final at = i++;
        final m = testing ? marks[at] : Mark.hidden;
        // غير المؤكد عند موضع القراءة لا يكشف الجواب.
        final Color? color = !testing
            ? ink
            : switch (m) {
                Mark.correct => const Color(0xFF1E9E5A),
                Mark.wrong => const Color(0xFFD32F2F),
                Mark.skipped => const Color(0xFFE08A00),
                Mark.uncertain => at < cursor ? const Color(0xFFE08A00) : null,
                Mark.helped => const Color(0xFFB08D3C),
                Mark.hidden => null,
              };
        spans.add(TextSpan(
            text: w,
            style: TextStyle(
                color: color ?? Colors.transparent,
                backgroundColor: color == null && m == Mark.uncertain ? const Color(0x66E0B83C) : null)));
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
