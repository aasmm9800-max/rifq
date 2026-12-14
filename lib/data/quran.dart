import 'dart:convert';
import 'package:flutter/services.dart';
import '../recitation/aligner.dart';

class Ayah {
  Ayah(List<dynamic> d)
      : surah = d[0] as int, number = d[1] as int, page = d[2] as int, juz = d[3] as int, text = d[4] as String,
        rules = [for (final r in d[5] as List) (r[0] as int, r[1] as int, r[2] as String)];
  final int surah, number, page, juz;
  final String text;
  final List<(int, int, String)> rules;
  late final List<String> words = text.split(' ');
  late final List<String> search = [plain(text, false), plain(text, true)];
}

class Quran {
  Quran(this.names, this.ayahs)
      : pages = List.generate(604, (p) => ayahs.where((a) => a.page == p + 1).toList());
  final List<String> names;
  final List<Ayah> ayahs;
  final List<List<Ayah>> pages;

  static Future<Quran> load() async {
    final d = jsonDecode(await rootBundle.loadString('assets/quran/quran.json')) as Map<String, dynamic>;
    return Quran((d['names'] as List).cast<String>(), [for (final a in d['ayahs'] as List) Ayah(a as List)]);
  }
}
