import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/quran.dart';
import '../mushaf/index_screen.dart';
import '../mushaf/page_text.dart';
import '../tajweed/worker.dart';
import 'aligner.dart';
import 'engine.dart';

int today() => DateTime.now().millisecondsSinceEpoch ~/ 86400000;

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.quran});
  final Quran quran;
  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> with WidgetsBindingObserver {
  final engine = Engine();
  final player = AudioPlayer();
  final tajweedWorker = TajweedWorker();
  final review = <int, String>{}; // ملاحظات التجويد
  List<String> reference = const [];
  bool tajweedOn = false;
  (int, int)? spoken;
  final pager = PageController();
  final alerted = <int>{};
  SharedPreferences? prefs;
  int page = 0;
  List<Ayah>? surah; // وضع السورة الكاملة
  Session? session, preview;
  bool listening = false, colors = true;

  bool get testing => session != null;
  List<Ayah> get ayahs => surah ?? widget.quran.pages[page];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    rootBundle.loadString('assets/tajweed/ref.txt').then((t) => reference = t.split('\n'));
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        prefs = p;
        page = p.getInt('page') ?? 0;
        tajweedOn = p.getBool('tajweed') ?? false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (pager.hasClients) pager.jumpToPage(page);
      });
    });
  }

  Session _newSession() {
    final starts = <int>{};
    var n = 0;
    for (final a in ayahs) {
      if (a.number == 1 && a.surah != 9) starts.add(n);
      n += a.words.length;
    }
    alerted.clear();
    review.clear();
    spoken = null;
    preview = null;
    return Session([for (final a in ayahs) ...a.words], starts: {0, ...starts});
  }

  Future<void> _stop() async {
    if (mounted) setState(() => listening = false);
    await engine.stop();
    preview = null;
  }

  Future<void> _end() async {
    await _stop();
    if (mounted) setState(() => session = null);
  }

  void _say(String m) {
    if (!mounted) return;
    setState(() => listening = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _beep() async {
    HapticFeedback.vibrate();
    try {
      // دون طلب تركيز صوتي كي لا يتوقف التسجيل.
      await player.play(AssetSource('audio/error.wav'),
          ctx: AudioContext(android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.none)));
    } catch (e) {
      debugPrint('rifq: alert failed $e');
    }
  }

  void _heard(String text, bool partial) {
    final s = session!;
    if (partial) {
      preview = s.copy()..hear(text, partial: true);
    } else {
      final (unmatched, cursor) = (s.unmatched, s.cursor);
      s.hear(text);
      spoken = s.cursor > cursor ? (cursor, s.cursor) : null;
      preview = null;
      var fresh = false;
      for (var i = 0; i < s.marks.length; i++) {
        // الرنين للخطأ وللنسيان معاً. علامات الوقف لا تُحسب.
        final missed = s.marks[i] == Mark.wrong || s.marks[i] == Mark.skipped;
        if (missed && variants(s.words[i]).isNotEmpty && alerted.add(i)) fresh = true;
      }
      // يستمر الرنين مع كل مقطع خاطئ حتى يعود القارئ إلى النص.
      if (fresh || s.strayed(unmatched, cursor)) _beep();
    }
    setState(() {});
  }

  /// يفحص تجويد الكلمات التي قُرئت في المقطع. بلا رنين.
  Future<void> _tajweed(Float32List audio) async {
    final range = spoken, current = session;
    spoken = null;
    if (!tajweedOn || range == null || current == null || reference.isEmpty) return;
    final lines = [for (final a in ayahs) reference[widget.quran.ayahs.indexOf(a)]];
    final counts = [for (final a in ayahs) a.words.length];
    try {
      final found = await tajweedWorker.check((audio, lines, counts, range.$1, range.$2));
      if (mounted && identical(current, session)) setState(() => review.addAll(found));
    } catch (e) {
      debugPrint('rifq: tajweed $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر فحص التجويد: $e')));
    }
  }

  Future<void> _mic() async {
    if (listening) return _stop();
    final current = session;
    engine.onText = (text, partial) {
      if (mounted && identical(current, session)) _heard(text, partial);
    };
    engine.onAudio = _tajweed;
    engine.onError = (e) => _say('خطأ في التعرف: $e');
    setState(() => listening = true);
    try {
      if (!await engine.start()) _say('اسمح بإذن الميكروفون من إعدادات التطبيق.');
    } catch (e) {
      _say('تعذّر تشغيل النموذج أو الميكروفون: $e');
    }
  }

  // لا نوقف الميكروفون: القراءة تستمر من بعد الكلمة المُظهرة.
  void _help({bool wholeAyah = false}) {
    final s = session!;
    setState(() {
      preview = null;
      if (!wholeAyah) return s.help();
      var end = 0;
      for (final a in ayahs) {
        end += a.words.length;
        if (end > s.cursor) break;
      }
      while (s.cursor < end && !s.done) {
        s.help();
      }
    });
  }

  Future<void> _finish() async {
    await _stop();
    final s = session!;
    final total = s.words.where((w) => variants(w).isNotEmpty).length;
    final errors = s.count(Mark.wrong) + s.count(Mark.skipped) + s.count(Mark.helped);
    final report = 'صحيحة: ${s.count(Mark.correct)} من $total\nأخطاء مؤكدة: ${s.count(Mark.wrong)}\nمتجاوزة: ${s.count(Mark.skipped)}\nبالمساعدة: ${s.count(Mark.helped)}';
    // مراجعة متباعدة: خطأ = غداً، إتقان = ضعف المدة. تُحسب عند إكمال الصفحة فقط.
    if (surah == null && s.done) {
      final old = int.tryParse(prefs?.getString('gap$page') ?? '') ?? 1;
      final gap = errors > 0 ? 1 : (old * 2).clamp(1, 30);
      await prefs?.setString('gap$page', '$gap');
      await prefs?.setInt('due$page', today() + gap);
    }
    if (!mounted) return;
    await showDialog<void>(context: context, builder: (_) => AlertDialog(title: const Text('نتيجة الاختبار'), content: Text(report)));
  }

  void _go(int p, {bool whole = false, int surahNumber = 0}) {
    setState(() {
      surah = whole ? widget.quran.ayahs.where((a) => a.surah == surahNumber).toList() : null;
      page = p;
    });
    prefs?.setInt('page', p);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (pager.hasClients) pager.jumpToPage(p);
    });
  }

  Future<void> _index() async {
    await _end();
    if (!mounted || prefs == null) return;
    final r = await Navigator.push<(int, int)>(context, MaterialPageRoute(builder: (_) => IndexScreen(quran: widget.quran, prefs: prefs!)));
    if (r != null) _go(r.$1, whole: r.$2 > 0, surahNumber: r.$2);
  }

  void _legend() => showModalBottomSheet<void>(
      context: context,
      builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
            const Text('علامات الوقف', style: TextStyle(fontWeight: FontWeight.bold)),
            const Text('مـ (\u06D8) وقف لازم\nلا (\u06D9) لا تقف\nج (\u06DA) وقف جائز\nصلى (\u06D6) الوصل أولى\nقلى (\u06D7) الوقف أولى\n∴ (\u06DB) قف على أحد الموضعين', style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 20, height: 2)),
            const Text('ألوان التجويد', style: TextStyle(fontWeight: FontWeight.bold)),
            for (final (name, color) in tajweed.values) Row(children: [Icon(Icons.circle, color: color, size: 14), const SizedBox(width: 8), Text(name)]),
            const Divider(),
            const Text('النص: Tanzil.net — أحكام التجويد: cpfair/quran-tajweed (CC BY 4.0)'),
          ]));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // inactive يحدث مع نافذة الإذن، فلا نوقف عنده.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    engine.dispose();
    tajweedWorker.dispose();
    player.dispose();
    pager.dispose();
    super.dispose();
  }

  Widget _view(List<Ayah> list, bool current) {
    final text = PageText(
        ayahs: list,
        names: widget.quran.names,
        marks: (preview ?? session)?.marks ?? const [],
        cursor: (preview ?? session)?.cursor ?? 0,
        testing: current && testing,
        colors: colors,
        review: current ? review : const {});
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        // السورة الطويلة كاملة تُعرض بالتمرير.
        child: surah != null && list.length > 15 ? SingleChildScrollView(child: SizedBox(height: list.length * 55, child: text)) : text);
  }

  @override
  Widget build(BuildContext context) {
    final first = ayahs.first;
    final marked = prefs?.getStringList('bookmarks')?.contains('$page') ?? false;
    final s = session;
    return Scaffold(
      appBar: AppBar(toolbarHeight: 44, title: Text(surah == null ? 'ص ${page + 1} • جزء ${first.juz}' : widget.quran.names[first.surah - 1], style: const TextStyle(fontSize: 16)), actions: [
        FilterChip(
            label: const Text('تجويد'),
            selected: tajweedOn,
            onSelected: (v) {
              setState(() {
                tajweedOn = v;
                if (!v) review.clear();
              });
              prefs?.setBool('tajweed', v);
            }),
        IconButton(tooltip: 'الفهرس والبحث', icon: const Icon(Icons.menu_book), onPressed: _index),
        IconButton(
            tooltip: 'علامة مرجعية',
            icon: Icon(marked ? Icons.bookmark : Icons.bookmark_border),
            onPressed: surah != null
                ? null
                : () async {
                    final list = [...?prefs?.getStringList('bookmarks')];
                    marked ? list.remove('$page') : list.add('$page');
                    await prefs?.setStringList('bookmarks', list);
                    setState(() {});
                  }),
        PopupMenuButton<int>(
            onSelected: (v) {
              if (v == 0) setState(() => colors = !colors);
              if (v == 1) _legend();
            },
            itemBuilder: (_) => [
                  CheckedPopupMenuItem(value: 0, checked: colors, child: const Text('ألوان التجويد')),
                  const PopupMenuItem(value: 1, child: Text('دليل الوقف والتجويد')),
                ]),
      ]),
      body: Column(children: [
        Expanded(
            child: surah != null
                ? _view(surah!, true)
                : PageView.builder(
                    controller: pager,
                    physics: testing ? const NeverScrollableScrollPhysics() : null,
                    itemCount: 604,
                    onPageChanged: (p) {
                      setState(() => page = p);
                      prefs?.setInt('page', p);
                    },
                    itemBuilder: (_, p) => _view(widget.quran.pages[p], p == page))),
        if (s != null && s.spoken.isNotEmpty)
          ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 70),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                for (final e in s.spoken.entries) Text('سمع التطبيق «${e.value}» والصحيح «${s.words[e.key]}»'),
              ])),
        if (s != null && review.isNotEmpty)
          ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 60),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                for (final e in review.entries) Text('راجع ${e.value} في «${s.words[e.key]}»', style: const TextStyle(color: Color(0xFF7B1FA2))),
              ])),
        SafeArea(
            child: Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
          if (s == null) ...[
            FilledButton(onPressed: () => setState(() => session = _newSession()), child: const Text('اختبار الحفظ')),
            if (surah != null) TextButton(onPressed: () => _go(page), child: const Text('العودة للصفحات')),
          ] else ...[
            FilledButton.icon(onPressed: _mic, icon: Icon(listening ? Icons.stop : Icons.mic), label: Text(listening ? 'إيقاف' : 'اقرأ')),
            OutlinedButton(onPressed: _help, child: const Text('أظهر كلمة')),
            OutlinedButton(onPressed: () => _help(wholeAyah: true), child: const Text('أظهر الآية')),
            TextButton(
                onPressed: () async {
                  await _stop();
                  setState(() => session = _newSession());
                },
                child: const Text('إعادة')),
            TextButton(onPressed: _finish, child: const Text('النتيجة')),
            TextButton(onPressed: _end, child: const Text('إنهاء')),
          ],
        ])),
      ]),
    );
  }
}
