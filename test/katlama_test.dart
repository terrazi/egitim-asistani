import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/core/turkish_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Hazır kütüphaneler (Vikipedi, MEB) bilgisayarda Python ile dizinlenir
/// (tools/kutuphane_hazirla.py). Telefondaki aramanın onları bulabilmesi için
/// iki taraftaki katlama birebir aynı olmalı.
void main() {
  test('Python tr_fold ile Dart trFold aynı sonucu verir', () {
    final data = jsonDecode(File('test/katlama_ornekleri.json').readAsStringSync()) as List;
    final diffs = <String>[];
    for (final row in data) {
      final input = row[0] as String, expected = row[1] as String;
      final got = trFold(input);
      if (got != expected) diffs.add('${jsonEncode(input.length > 60 ? input.substring(0, 60) : input)}\n  dart:   $got\n  python: $expected');
    }
    expect(diffs, isEmpty, reason: diffs.take(10).join('\n'));
    expect(data.length, greaterThan(100));
  });
}
