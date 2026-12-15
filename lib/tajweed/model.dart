/// تشغيل نموذج التجويد (HisnLabs Tajweed v2) بمكتبة ONNX المرفقة مع sherpa.
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'judge.dart';
import 'package:rifq/tajweed/ort/ort_env.dart';
import 'package:rifq/tajweed/ort/ort_session.dart';
import 'package:rifq/tajweed/ort/ort_value.dart';

const _symbols = 'ءبتثجحخدذرزسشصضطظعغفقكلمنهوياۦۥَُِ۪ـٲڇں۾ؙۜ';

class TajweedModel {
  TajweedModel(String path, this.filters) {
    OrtEnv.instance.init();
    _session = OrtSession.fromFile(File(path), OrtSessionOptions()..setIntraOpNumThreads(2));
  }
  late final OrtSession _session;
  final Float32List filters; // 80 × 201

  Heard hear(Float32List samples) {
    const lead = 6400;
    final x = Float32List(samples.length + lead * 2)..setAll(lead, samples);
    final frames = min(3000, x.length ~/ 160 ~/ 2 * 2);
    final cos400 = List.generate(400, (i) => cos(2 * pi * i / 400));
    final sin400 = List.generate(400, (i) => sin(2 * pi * i / 400));
    final window = List.generate(400, (i) => 0.5 - 0.5 * cos400[i]);
    final mel = Float32List(80 * frames);
    final frame = Float64List(400), power = Float64List(201);
    var top = -1e9;
    for (var t = 0; t < frames; t++) {
      for (var i = 0; i < 400; i++) {
        var k = t * 160 + i - 200;
        if (k < 0) k = -k;
        if (k >= x.length) k = 2 * x.length - 2 - k;
        frame[i] = x[k] * window[i];
      }
      for (var f = 0; f < 201; f++) {
        var re = 0.0, im = 0.0, p = 0;
        for (var i = 0; i < 400; i++) {
          re += frame[i] * cos400[p];
          im -= frame[i] * sin400[p];
          p += f;
          if (p >= 400) p -= 400;
        }
        power[f] = re * re + im * im;
      }
      for (var b = 0; b < 80; b++) {
        var sum = 0.0;
        for (var f = 0; f < 201; f++) {
          sum += filters[b * 201 + f] * power[f];
        }
        final v = log(max(sum, 1e-10)) / ln10;
        mel[b * frames + t] = v;
        if (v > top) top = v;
      }
    }
    for (var i = 0; i < mel.length; i++) {
      mel[i] = (max(mel[i], top - 8) + 4) / 4;
    }
    final input = OrtValueTensor.createTensorWithDataList(mel, [1, 80, frames]);
    final riwaya = OrtValueTensor.createTensorWithDataList(Int64List.fromList([0]), [1]);
    final options = OrtRunOptions();
    final out = _session.run(options, {'mel': input, 'riwaya': riwaya});
    final rows = (out[0]!.value as List)[0] as List;
    final text = StringBuffer();
    final probs = <double>[];
    var prev = 0;
    for (final row in rows) {
      final r = (row as List).cast<double>();
      var best = 0;
      for (var i = 1; i < r.length; i++) {
        if (r[i] > r[best]) best = i;
      }
      if (best != prev && best != 0) {
        text.write(_symbols[best - 1]);
        probs.add(exp(r[best]));
      }
      prev = best;
    }
    input.release();
    riwaya.release();
    options.release();
    for (final o in out) {
      o?.release();
    }
    return Heard(text.toString(), probs);
  }
}
