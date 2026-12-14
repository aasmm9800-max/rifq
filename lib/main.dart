import 'package:flutter/material.dart';
import 'data/quran.dart';
import 'recitation/test_screen.dart';

void main() => runApp(const RifqApp());

ThemeData _theme(Brightness b) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B6B50), brightness: b, surface: b == Brightness.light ? const Color(0xFFFFF9EA) : const Color(0xFF0E1F19)));

class RifqApp extends StatelessWidget {
  const RifqApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      title: 'رِفْق',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      builder: (_, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: FutureBuilder<Quran>(
          future: _quran,
          builder: (_, s) => s.hasData ? ReaderScreen(quran: s.data!) : const Scaffold(body: Center(child: CircularProgressIndicator()))));
}

final Future<Quran> _quran = Quran.load();
