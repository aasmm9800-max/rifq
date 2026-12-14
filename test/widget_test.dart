import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rifq/data/quran.dart';
import 'package:rifq/mushaf/page_text.dart';
import 'package:rifq/recitation/aligner.dart';
import 'cases.dart';

const words = ['ٱلْحَمْدُ', 'لِلَّهِ', 'رَبِّ', 'ٱلْعَٰلَمِينَ'];

void main() {
  cases.forEach((name, run) => test(name, () => expect(run(), true)));

  testWidgets('المواضع ثابتة عند الإخفاء والإظهار', (t) async {
    final ayah = Ayah([2, 2, 2, 1, words.join(' '), <dynamic>[]]);
    Future<Size> draw(Mark m) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: PageText(ayahs: [ayah], names: const ['', 'البقرة'], marks: List.filled(4, m), testing: true))));
      return t.getSize(find.byType(PageText));
    }

    expect(await draw(Mark.hidden), await draw(Mark.correct));
  });
}
