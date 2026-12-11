import 'dart:io';

import 'package:egitim_asistani/core/app_log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Günlük ve kapanma kayıtları: program kendiliğinden kapanırsa son satırlar diskte kalır.
void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('ea_gunluk');
  });

  tearDown(() {
    AppLog.reset();
  });

  test('debugPrint satırları zamanıyla dosyaya yazılır, art arda aynı satır tek satıra iner', () {
    AppLog.init(dir.path);
    debugPrint('[bellek] dil modeli yukleniyor');
    for (var i = 0; i < 5; i++) {
      debugPrint('[kamera] kare');
    }
    debugPrint('[kamera] kapatiliyor');
    AppLog.flush();
    final text = File('${dir.path}/gunluk.txt').readAsStringSync();
    expect(text, contains('==== Program açıldı'));
    expect(text, contains('[bellek] dil modeli yukleniyor'));
    expect('[kamera] kare'.allMatches(text).length, 1);
    expect(text, contains('(önceki satır 4 kez daha)'));
    expect(RegExp(r'\d\d\.\d\d \d\d:\d\d:\d\d \[kamera\] kapatiliyor').hasMatch(text), isTrue);
    expect(AppLog.tail(2).split('\n').length, 2);
  });

  test('dosya büyüyünce eski yarısı atılır; program yeniden açılınca günlük sürer', () {
    AppLog.init(dir.path);
    final long = 'x' * 1500;
    for (var i = 0; i < 400; i++) {
      AppLog.add('$i $long');
      if (i % 50 == 0) AppLog.flush();
    }
    AppLog.flush();
    final f = File('${dir.path}/gunluk.txt');
    expect(f.lengthSync(), lessThan(420 * 1024));
    expect(f.readAsStringSync(), contains('399 x'));
    AppLog.reset();
    AppLog.init(dir.path);
    AppLog.flush();
    expect(f.readAsStringSync(), contains('399 x'), reason: 'yeniden açılışta eski satırlar silinmez');
  });

  test('Android kapanma neden kodları Türkçe adlandırılır; rapor kayıtları ve günlüğü içerir', () async {
    expect(AppLog.reasonName(3), contains('BELLEK YETMEDİ'));
    expect(AppLog.reasonName(5), contains('ÇÖKTÜ'));
    expect(AppLog.reasonName(6), contains('ANR'));
    expect(AppLog.reasonName(10), contains('kullanıcı kapattı'));
    expect(AppLog.reasonName(99), 'bilinmiyor (99)');
    AppLog.init(dir.path);
    debugPrint('[kamera] acildi: phone');
    final report = await AppLog.report(device: 'RAM: 8.0 GB');
    expect(report, contains('Cihaz: RAM: 8.0 GB'));
    expect(report, contains('Son kapanmalar (Android):'));
    expect(report, contains('[kamera] acildi: phone'));
  });
}
