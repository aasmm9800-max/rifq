import 'dart:math';
import 'dart:typed_data';

/// تقطيع PCM (16kHz، 16bit) عند الوقفات. Dart خالص.
class Segmenter {
  static const block = 1600; // 100ms
  final _pending = <double>[];
  final _blocks = <Float32List>[];
  final _levels = <double>[];
  int? _odd;
  double _noise = 0.0005, _peak = 0;
  int _quiet = 0, _voiced = 0, _shown = 0;

  /// لقطة من المقطع الجاري كل 0.8 ثانية لإظهار الكلمات أثناء القراءة.
  Float32List? partial() {
    if (_voiced == 0 || _blocks.length - _shown < 4) return null;
    _shown = _blocks.length;
    return Float32List.fromList([for (final b in _blocks) ...b]);
  }

  List<Float32List> add(Uint8List bytes) {
    for (final b in bytes) {
      if (_odd == null) {
        _odd = b;
      } else {
        var v = _odd! | (b << 8);
        if (v >= 32768) v -= 65536;
        _pending.add(v / 32768);
        _odd = null;
      }
    }
    final out = <Float32List>[];
    var at = 0;
    for (; at + block <= _pending.length; at += block) {
      _push(Float32List.fromList(_pending.sublist(at, at + block)), out);
    }
    _pending.removeRange(0, at);
    return out;
  }

  void _push(Float32List b, List<Float32List> out) {
    var power = 0.0;
    for (final v in b) {
      power += v * v;
    }
    final level = sqrt(power / b.length);
    // العتبة نسبية إلى صوت القارئ كي لا يضيع الصوت الخافت.
    _peak = max(level, _peak * 0.995);
    final loud = level > max(0.002, min(0.03, max(_noise * 3, _peak * 0.1)));
    if (!loud) _noise = 0.9 * _noise + 0.1 * level;
    _blocks.add(b);
    _levels.add(level);
    if (loud) {
      _voiced++;
      _quiet = 0;
    } else {
      _quiet++;
    }
    if (_voiced == 0) {
      if (_blocks.length > 8) _cut(1);
    } else if (_quiet >= 3 && (_voiced >= 12 || _quiet >= 10)) {
      // لا نقطع مقطعاً قصيراً جداً فالنموذج قد لا يتعرف عليه.
      out.add(_cut(_blocks.length));
    } else if (_blocks.length >= 200) {
      // مقطع طويل: اقطع عند أهدأ جزء في آخر 4 ثوان.
      var best = 160;
      for (var i = 161; i < 200; i++) {
        if (_levels[i] < _levels[best]) best = i;
      }
      out.add(_cut(best + 1));
      _voiced = _blocks.length;
    }
  }

  Float32List _cut(int n) {
    final r = Float32List.fromList([for (final b in _blocks.take(n)) ...b]);
    _blocks.removeRange(0, n);
    _shown = 0;
    _levels.removeRange(0, n);
    _voiced = 0;
    _quiet = 0;
    return r;
  }

  /// ما تبقى عند إيقاف الميكروفون.
  Float32List? flush() {
    Float32List? r;
    if (_voiced > 0) r = Float32List.fromList([..._cut(_blocks.length), ..._pending]);
    _blocks.clear();
    _levels.clear();
    _pending.clear();
    _odd = null;
    _voiced = 0;
    _quiet = 0;
    return r;
  }
}
