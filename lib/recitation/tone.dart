import 'dart:math';
import 'dart:typed_data';

/// نغمة تنبيه هادئة (ربع ثانية) تُولَّد دون ملف صوتي.
Uint8List alertWav() {
  const rate = 16000, n = 6400;
  final d = ByteData(44 + n * 2);
  void tag(int at, String s) => Uint8List.sublistView(d).setAll(at, s.codeUnits);
  tag(0, 'RIFF');
  d.setUint32(4, 36 + n * 2, Endian.little);
  tag(8, 'WAVEfmt ');
  d.setUint32(16, 16, Endian.little);
  d.setUint16(20, 1, Endian.little);
  d.setUint16(22, 1, Endian.little);
  d.setUint32(24, rate, Endian.little);
  d.setUint32(28, rate * 2, Endian.little);
  d.setUint16(32, 2, Endian.little);
  d.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  d.setUint32(40, n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    // نغمتان هابطتان.
    final v = sin(2 * pi * (i < n ~/ 2 ? 660 : 440) * i / rate) * sin(pi * (i % (n ~/ 2)) / (n ~/ 2)) * 24000;
    d.setInt16(44 + i * 2, v.round(), Endian.little);
  }
  return d.buffer.asUint8List();
}
