import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart';
import 'segmenter.dart';

class Engine {
  final _mic = AudioRecorder();
  final _segmenter = Segmenter();
  StreamSubscription<Uint8List>? _sub;
  Completer<void>? _streamEnd, _drain;
  SendPort? _worker;
  ReceivePort? _port;
  Future<void>? _loading;
  Future<bool>? _starting;
  int _pending = 0;
  bool _disposed = false;
  void Function(String text, bool partial)? onText;
  void Function(String)? onError;
  void Function(Float32List)? onAudio; // صوت المقطع النهائي بعد نصه
  final _finals = <Float32List>[];

  Future<void> _load() async {
    final dir = (await getApplicationSupportDirectory()).path;
    for (final n in ['model.int8.onnx', 'tokens.txt']) {
      final data = await rootBundle.load('assets/models/$n');
      final f = File('$dir/fc-$n');
      if (!await f.exists() || await f.length() != data.lengthInBytes) {
        final part = File('${f.path}.part');
        await part.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
        await part.rename(f.path);
      }
    }
    final port = _port = ReceivePort();
    final ready = Completer<SendPort>();
    port.listen((m) {
      if (m is SendPort) {
        ready.complete(m);
        return;
      }
      final (bool ok, String value, bool partial) = m as (bool, String, bool);
      if (!ready.isCompleted) {
        ready.completeError(StateError(value));
        return;
      }
      ok ? onText?.call(value, partial) : onError?.call(value);
      if (!partial && _finals.isNotEmpty) {
        final audio = _finals.removeAt(0);
        if (ok) onAudio?.call(audio);
      }
      if (--_pending == 0) _drain?.complete();
    });
    await Isolate.spawn(_run, (port.sendPort, dir));
    _worker = await ready.future;
  }

  Future<bool> start() => _starting ??= _start().whenComplete(() => _starting = null);

  Future<bool> _start() async {
    if (!await _mic.hasPermission()) return false;
    try {
      await (_loading ??= _load());
    } catch (_) {
      _loading = null;
      _port?.close();
      rethrow;
    }
    if (_disposed) return true;
    final stream = await _mic.startStream(const RecordConfig(encoder: AudioEncoder.pcm16bits, sampleRate: 16000, numChannels: 1));
    final end = _streamEnd = Completer<void>();
    _sub = stream.listen((b) {
      _segmenter.add(b).forEach(_send);
      // تُتجاوز اللقطة إن كان النموذج مشغولاً.
      final live = _pending == 0 ? _segmenter.partial() : null;
      if (live != null) _send(live, partial: true);
    }, onDone: end.complete, onError: (Object e) => onError?.call('$e'));
    return true;
  }

  void _send(Float32List samples, {bool partial = false}) {
    if (_worker == null) return;
    _pending++;
    if (!partial) _finals.add(samples);
    _worker!.send((samples, partial));
  }

  /// يوقف الميكروفون وينتظر نتائج كل المقاطع.
  Future<void> stop() async {
    await _starting?.catchError((_) => false);
    final sub = _sub;
    _sub = null;
    if (sub != null) {
      await _mic.stop();
      await _streamEnd!.future.timeout(const Duration(seconds: 1), onTimeout: () {});
      await sub.cancel();
      final rest = _segmenter.flush();
      if (rest != null) _send(rest);
    }
    if (_pending > 0) await (_drain ??= Completer<void>()).future.timeout(const Duration(seconds: 30), onTimeout: () {});
    _drain = null;
  }

  Future<void> dispose() async {
    _disposed = true;
    onText = null;
    onError = null;
    await stop();
    await _mic.dispose();
    _worker?.send(null); // يحرر النموذج ثم ينهي الـ Isolate
    _worker = null;
    _port?.close();
  }
}

void _run((SendPort, String) args) {
  final (out, dir) = args;
  final OfflineRecognizer recognizer;
  try {
    initBindings();
    recognizer = OfflineRecognizer(OfflineRecognizerConfig(
        model: OfflineModelConfig(
            nemoCtc: OfflineNemoEncDecCtcModelConfig(model: '$dir/fc-model.int8.onnx'),
            tokens: '$dir/fc-tokens.txt',
            numThreads: 2)));
  } catch (e) {
    out.send((false, '$e', false));
    return;
  }
  final input = ReceivePort();
  out.send(input.sendPort);
  input.listen((m) {
    if (m == null) {
      recognizer.free();
      input.close();
      return;
    }
    final (Float32List samples, bool partial) = m as (Float32List, bool);
    try {
      final s = recognizer.createStream();
      try {
        final watch = Stopwatch()..start();
        s.acceptWaveform(samples: samples, sampleRate: 16000);
        recognizer.decode(s);
        debugPrint('rifq: ${samples.length / 16000}s decoded in ${watch.elapsedMilliseconds}ms partial=$partial');
        out.send((true, recognizer.getResult(s).text, partial));
      } finally {
        s.free();
      }
    } catch (e) {
      out.send((false, '$e', partial));
    }
  });
}
