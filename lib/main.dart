import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'recitation/test_screen.dart';

void main() => runApp(const RifqApp());

ThemeData _theme(Brightness b) => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF0B6B50),
        brightness: b,
        surface: b == Brightness.light ? const Color(0xFFFFFFF8) : const Color(0xFF0E1F19)));

class RifqApp extends StatelessWidget {
  const RifqApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'رِفْق',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        builder: (_, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<dynamic> surahs = [];
  int? last;
  String query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = jsonDecode(await rootBundle.loadString('assets/quran/quran.json')) as List;
    final p = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        surahs = data;
        last = p.getInt('last');
      });
    }
  }

  Future<void> _open(int index) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('last', index);
    if (!mounted) return;
    setState(() => last = index);
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => TestScreen(surah: surahs[index] as Map<String, dynamic>)));
  }

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (var i = 0; i < surahs.length; i++)
        if ((surahs[i]['name'] as String).contains(query)) i
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('رِفْق — رفيق القرآن')),
      body: Column(children: [
        if (last != null && surahs.isNotEmpty)
          FilledButton(onPressed: () => _open(last!), child: Text('متابعة سورة ${surahs[last!]['name']}')),
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(decoration: const InputDecoration(hintText: 'ابحث باسم السورة'), onChanged: (v) => setState(() => query = v)),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: shown.length,
            itemBuilder: (_, n) {
              final s = surahs[shown[n]];
              return ListTile(
                  leading: Text('${s['id']}'),
                  title: Text('${s['name']}'),
                  trailing: Text('${s['total_verses']} آية'),
                  onTap: () => _open(shown[n]));
            },
          ),
        ),
      ]),
    );
  }
}
