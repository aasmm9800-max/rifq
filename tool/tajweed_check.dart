// dart run tool/tajweed_check.dart model.onnx dir from to surahNumber ayahs...
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import '../lib/tajweed/judge.dart';
import '../lib/tajweed/model.dart';

void main(List<String> a) {
  final q = jsonDecode(File('assets/quran/quran.json').readAsStringSync()) as Map;
  final ref = File('assets/tajweed/ref.txt').readAsLinesSync();
  final all = q['ayahs'] as List;
  final model = TajweedModel(a[0], File('assets/tajweed/mel.bin').readAsBytesSync().buffer.asFloat32List());
  final files = Directory(a[1]).listSync().map((e) => e.path).where((p) => p.endsWith('.f32')).toList()..sort();
  for (var i = 0; i < files.length; i++) {
    final ayah = all.indexWhere((x) => x[0] == int.parse(a[2]) && x[1] == i + 1);
    final count = (all[ayah][4] as String).split(' ').length;
    final watch = Stopwatch()..start();
    final h = model.hear(Float32List.view(File(files[i]).readAsBytesSync().buffer));
    print('ayah ${i + 1}: ${watch.elapsedMilliseconds}ms ${h.text} => ${judge([ref[ayah]], [count], 0, count, h)}');
  }
}
