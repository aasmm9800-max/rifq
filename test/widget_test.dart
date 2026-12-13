import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rifq/mushaf/page_text.dart';
import 'package:rifq/recitation/aligner.dart';
import 'cases.dart';

const words = ['ٱلْحَمْدُ', 'لِلَّهِ', 'رَبِّ', 'ٱلْعَٰلَمِينَ'];

void main() {
  cases.forEach((name, run) => test(name, () => expect(run(), true)));

  testWidgets('المواضع ثابتة عند الإخفاء والإظهار', (t) async {
    Future<List<TextBox>> boxes(bool testing) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: PageText(ayahs: const [words], firstAyah: 2, marks: List.filled(4, Mark.hidden), testing: testing))));
      await t.pumpAndSettle();
      final p = t.renderObject<RenderParagraph>(find.byType(RichText).last);
      return p.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length));
    }

    expect(await boxes(true), await boxes(false));
  });
}
