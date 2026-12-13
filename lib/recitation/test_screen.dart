import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../mushaf/page_text.dart';
import 'aligner.dart';
import 'engine.dart';
import 'tone.dart';

class TestScreen extends StatefulWidget {
  const TestScreen({super.key, required this.surah});
  final Map<String, dynamic> surah;
  @override
  State<TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends State<TestScreen> with WidgetsBindingObserver {
  final engine = Engine();
  final player = AudioPlayer();
  final alerted = <int>{};
  Session? preview;
  late final List<dynamic> verses = widget.surah['verses'] as List;
  late RangeValues range = RangeValues(1, verses.length.clamp(1, 10).toDouble());
  late Session session;
  late List<List<String>> ayahs;
  bool testing = false;
  bool listening = false;
  double size = 26;
  DateTime started = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reset();
  }

  void _reset() {
    ayahs = [
      for (var i = range.start.round() - 1; i < range.end.round(); i++)
        (verses[i]['text'] as String).split(' ')
    ];
    session = Session([for (final a in ayahs) ...a]);
    started = DateTime.now();
    alerted.clear();
    preview = null;
  }

  Future<void> _beep() async {
    try {
      // دون طلب تركيز صوتي كي لا يتوقف التسجيل.
      await player.play(BytesSource(alertWav(), mimeType: 'audio/wav'),
          ctx: AudioContext(android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.none)));
    } catch (e) {
      debugPrint('rifq: alert failed $e');
    }
  }

  void _heard(String text, bool partial) {
    if (partial) {
      preview = session.copy()..hear(text, partial: true);
    } else {
      session.hear(text);
      preview = null;
      var fresh = false;
      for (var i = 0; i < session.marks.length; i++) {
        if (session.marks[i] == Mark.wrong && alerted.add(i)) fresh = true;
      }
      if (fresh) _beep();
    }
    setState(() {});
  }

  Future<void> _stop() async {
    if (mounted) setState(() => listening = false);
    await engine.stop();
    preview = null;
  }

  Future<void> _mic() async {
    if (listening) return _stop();
    final current = session;
    engine.onText = (text, partial) {
      if (mounted && identical(current, session)) _heard(text, partial);
    };
    engine.onError = (e) => _say('خطأ في التعرف: $e');
    setState(() => listening = true);
    try {
      if (!await engine.start()) _say('اسمح بإذن الميكروفون من إعدادات التطبيق.');
    } catch (e) {
      _say('تعذّر تشغيل النموذج أو الميكروفون: $e');
    }
  }

  void _say(String m) {
    if (!mounted) return;
    setState(() => listening = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _help({bool wholeAyah = false}) async {
    await _stop();
    setState(() {
      if (!wholeAyah) return session.help();
      var end = 0;
      for (final a in ayahs) {
        end += a.length;
        if (end > session.cursor) break;
      }
      while (session.cursor < end && !session.done) {
        session.help();
      }
    });
  }

  Future<void> _finish() async {
    await _stop();
    final total = session.words.where((w) => variants(w).isNotEmpty).length;
    final ok = session.count(Mark.correct);
    final report = 'سورة ${widget.surah['name']}\n'
        'تعرّف عليها: $ok من $total\n'
        'متجاوزة (محتملة): ${session.count(Mark.skipped)}\n'
        'أخطاء مؤكدة: ${session.count(Mark.wrong)}\n'
        'غير مؤكدة: ${session.count(Mark.uncertain)}\n'
        'بالمساعدة: ${session.count(Mark.helped)}\n'
        'مكررة: ${session.repeats}، لم تُطابق: ${session.unmatched}\n'
        'المدة: ${DateTime.now().difference(started).inSeconds} ثانية';
    final p = await SharedPreferences.getInstance();
    await p.setStringList('results', [...?p.getStringList('results'), '${DateTime.now()}\n$report']);
    if (!mounted) return;
    await showDialog<void>(context: context, builder: (_) => AlertDialog(title: const Text('نتيجة الاختبار'), content: Text(report)));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // inactive يحدث مع نافذة الإذن، فلا نوقف عنده.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    engine.dispose();
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('${widget.surah['name']}'), actions: [
          IconButton(tooltip: 'تصغير الخط', icon: const Icon(Icons.text_decrease), onPressed: () => setState(() => size = (size - 2).clamp(18, 44))),
          IconButton(tooltip: 'تكبير الخط', icon: const Icon(Icons.text_increase), onPressed: () => setState(() => size = (size + 2).clamp(18, 44))),
        ]),
        body: Column(children: [
          if (!testing && verses.length > 1)
            RangeSlider(
                values: range,
                min: 1,
                max: verses.length.toDouble(),
                divisions: verses.length - 1,
                labels: RangeLabels('${range.start.round()}', '${range.end.round()}'),
                onChanged: (v) => setState(() {
                      range = v;
                      _reset();
                    })),
          Expanded(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: PageText(ayahs: ayahs, firstAyah: range.start.round(), marks: (preview ?? session).marks, cursor: (preview ?? session).cursor, testing: testing, size: size))),
          if (testing && session.spoken.isNotEmpty)
            ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 80),
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                  for (final e in session.spoken.entries) Text('سمع التطبيق «${e.value}» والصحيح «${session.words[e.key]}»'),
                ])),
          SafeArea(
              child: Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
            if (!testing)
              FilledButton(
                  onPressed: () => setState(() {
                        _reset();
                        testing = true;
                      }),
                  child: const Text('اختبار الحفظ'))
            else ...[
              FilledButton.icon(onPressed: _mic, icon: Icon(listening ? Icons.stop : Icons.mic), label: Text(listening ? 'إيقاف' : 'اقرأ')),
              OutlinedButton(onPressed: _help, child: const Text('أظهر كلمة')),
              OutlinedButton(onPressed: () => _help(wholeAyah: true), child: const Text('أظهر الآية')),
              TextButton(
                  onPressed: () async {
                    await _stop();
                    setState(_reset);
                  },
                  child: const Text('إعادة')),
              TextButton(onPressed: _finish, child: const Text('النتيجة')),
              TextButton(
                  onPressed: () async {
                    await _stop();
                    setState(() => testing = false);
                  },
                  child: const Text('إنهاء')),
            ],
          ])),
        ]),
      );
}
