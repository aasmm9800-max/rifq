import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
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
  void Function(String)? onText;
  void Function(String)? onError;

  Future<void> _load() async {
    final dir = (await getApplicationSupportDirectory()).path;
    for (final n in ['encoder.int8.onnx', 'decoder.int8.onnx', 'tokens.txt']) {
      final data = await rootBundle.load('assets/models/quran-base-$n');
      final f = File('$dir/quran-base-$n');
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
      final (bool ok, String value) = m as (bool, String);
      if (!ready.isCompleted) {
        ready.completeError(StateError(value));
        return;
      }
      ok ? onText?.call(value) : onError?.call(value);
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
    _sub = stream.listen((b) => _segmenter.add(b).forEach(_send), onDone: end.complete, onError: (Object e) => onError?.call('$e'));
    return true;
  }

  void _send(Float32List samples) {
    if (_worker == null) return;
    _pending++;
    _worker!.send(samples);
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
            whisper: OfflineWhisperModelConfig(encoder: '$dir/quran-base-encoder.int8.onnx', decoder: '$dir/quran-base-decoder.int8.onnx', language: 'ar', task: 'transcribe'),
            tokens: '$dir/quran-base-tokens.txt',
            modelType: 'whisper',
            numThreads: 2)));
  } catch (e) {
    out.send((false, '$e'));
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
    try {
      final s = recognizer.createStream();
      try {
        s.acceptWaveform(samples: m as Float32List, sampleRate: 16000);
        recognizer.decode(s);
        out.send((true, recognizer.getResult(s).text));
      } finally {
        s.free();
      }
    } catch (e) {
      out.send((false, '$e'));
    }
  });
}
