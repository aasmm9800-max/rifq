import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/quran.dart';
import '../recitation/aligner.dart';
import '../recitation/test_screen.dart';

/// يعيد (رقم الصفحة من صفر، رقم السورة إن طُلبت كاملة وإلا 0).
class IndexScreen extends StatefulWidget {
  const IndexScreen({super.key, required this.quran, required this.prefs});
  final Quran quran;
  final SharedPreferences prefs;
  @override
  State<IndexScreen> createState() => _IndexScreenState();
}

class _IndexScreenState extends State<IndexScreen> {
  String query = '';
  void _pick(int page, [int surah = 0]) => Navigator.pop(context, (page, surah));
  Widget _page(int p, [String? sub]) => ListTile(title: Text('صفحة ${p + 1}'), subtitle: sub == null ? null : Text(sub), onTap: () => _pick(p));

  @override
  Widget build(BuildContext context) {
    final q = widget.quran, prefs = widget.prefs;
    final term = plain(query, false);
    final found = term.length < 2 ? <Ayah>[] : q.ayahs.where((a) => a.search.any((t) => t.contains(term))).take(100).toList();
    final due = [for (var p = 0; p < 604; p++) if ((prefs.getInt('due$p') ?? 1 << 30) <= today()) p];
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
            title: TextField(decoration: const InputDecoration(hintText: 'ابحث في الآيات'), onChanged: (v) => setState(() => query = v)),
            bottom: const TabBar(tabs: [Tab(text: 'السور'), Tab(text: 'الأجزاء'), Tab(text: 'العلامات'), Tab(text: 'المراجعة')])),
        body: term.length >= 2
            ? ListView(children: [
                for (final a in found) ListTile(title: Text(a.text, style: const TextStyle(fontFamily: 'AmiriQuran')), subtitle: Text('${q.names[a.surah - 1]} ${a.number}'), onTap: () => _pick(a.page - 1)),
              ])
            : TabBarView(children: [
                ListView.builder(
                    itemCount: 114,
                    itemBuilder: (_, i) {
                      final start = q.ayahs.firstWhere((a) => a.surah == i + 1).page - 1;
                      return ListTile(
                          leading: Text('${i + 1}'),
                          title: Text(q.names[i]),
                          subtitle: Text('صفحة ${start + 1}'),
                          trailing: TextButton(onPressed: () => _pick(start, i + 1), child: const Text('السورة كاملة')),
                          onTap: () => _pick(start));
                    }),
                ListView.builder(
                    itemCount: 30,
                    itemBuilder: (_, i) => ListTile(title: Text('الجزء ${i + 1}'), onTap: () => _pick(q.ayahs.firstWhere((a) => a.juz == i + 1).page - 1))),
                ListView(children: [for (final p in prefs.getStringList('bookmarks') ?? <String>[]) _page(int.parse(p))]),
                due.isEmpty ? const Center(child: Text('لا توجد مراجعة مستحقة اليوم')) : ListView(children: [for (final p in due) _page(p, 'حان وقت مراجعتها')]),
              ]),
      ),
    );
  }
}
