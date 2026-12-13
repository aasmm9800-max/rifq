import 'dart:io';
import '../test/cases.dart';

void main() {
  var bad = 0;
  cases.forEach((name, run) {
    final ok = run();
    if (!ok) bad++;
    print('${ok ? "PASS" : "FAIL"} $name');
  });
  print('${cases.length - bad}/${cases.length}');
  exit(bad);
}
