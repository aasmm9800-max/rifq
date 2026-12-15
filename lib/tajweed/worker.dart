import 'dart:typed_data';
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'judge.dart';
import 'model.dart';

typedef Job = (Float32List, List<String>, List<int>, int, int);

/// يعمل في Isolate مستقل حتى لا يبطئ متابعة الكلمات.
class TajweedWorker {
  SendPort? _to;
  Future<void>? _loading;
  Isolate? _isolate;
  Future<void> _queue = Future.value();

  Future<void> _load() async {
    final dir = (await getApplicationSupportDirectory()).path;
    final data = await rootBundle.load('assets/tajweed/model-int8.onnx');
    final file = File('$dir/tajweed.onnx');
    if (!await file.exists() || await file.length() != data.lengthInBytes) {
      await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
    }
    final mel = await rootBundle.load('assets/tajweed/mel.bin');
    final ready = ReceivePort();
    _isolate = await Isolate.spawn(_run, (ready.sendPort, file.path, mel.buffer.asUint8List(mel.offsetInBytes, mel.lengthInBytes)));
    final first = await ready.first;
    if (first is! SendPort) throw StateError('$first');
    _to = first;
  }

  Future<Map<int, String>> check(Job job) {
    final done = Completer<Map<int, String>>();
    _queue = _queue.then((_) async {
      try {
        await (_loading ??= _load());
        final reply = ReceivePort();
        _to!.send((reply.sendPort, job));
        final r = await reply.first.timeout(const Duration(seconds: 30));
        reply.close();
        r is Map<int, String> ? done.complete(r) : done.completeError(StateError('$r'));
      } catch (e) {
        done.completeError(e);
      }
    });
    return done.future;
  }

  void dispose() => _isolate?.kill();
}

void _run((SendPort, String, Uint8List) args) {
  final (ready, path, mel) = args;
  final TajweedModel model;
  try {
    model = TajweedModel(path, Uint8List.fromList(mel).buffer.asFloat32List());
  } catch (e) {
    ready.send('$e');
    return;
  }
  final input = ReceivePort();
  ready.send(input.sendPort);
  input.listen((m) {
    final (SendPort reply, Job job) = m as (SendPort, Job);
    try {
      final (samples, lines, counts, from, to) = job;
      reply.send(judge(lines, counts, from, to, model.hear(samples)));
    } catch (e) {
      reply.send('$e');
    }
  });
}
