import 'dart:io';

import 'package:egitim_asistani/core/load_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('guard'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('başarılı yükleme iz bırakmaz', () async {
    final g = LoadGuard(dir.path);
    final r = await g.run('dil', () async => 42);
    expect(r, 42);
    g.collect(['dil']);
    expect(g.crashes('dil'), 0);
  });

  test('yükleme sırasında kapanma bir sonraki açılışta sayılır', () async {
    // Yükleme sürerken uygulama "kapanır": işaret dosyası kalır.
    final g = LoadGuard(dir.path);
    final pending = g.run('dil', () => Future<void>.delayed(const Duration(hours: 1)));
    pending.ignore();
    await Future<void>.delayed(Duration.zero);

    // Yeniden açılış.
    final g2 = LoadGuard(dir.path)..collect(['dil', 'anlam']);
    expect(g2.crashes('dil'), 1);
    expect(g2.crashes('anlam'), 0);

    // İkinci kapanma.
    File('${dir.path}/.yukleniyor_dil').writeAsStringSync('x');
    final g3 = LoadGuard(dir.path)..collect(['dil']);
    expect(g3.crashes('dil'), 2);

    // Sonraki başarılı yükleme sayacı sıfırlar.
    await g3.run('dil', () async {});
    expect(g3.crashes('dil'), 0);
  });

  test('hata fırlatan yükleme kapanma sayılmaz', () async {
    final g = LoadGuard(dir.path);
    await expectLater(g.run('anlam', () async => throw StateError('bozuk dosya')), throwsStateError);
    g.collect(['anlam']);
    expect(g.crashes('anlam'), 0);
  });

  test('arka plana geçince işaret silinir', () async {
    final g = LoadGuard(dir.path);
    File('${dir.path}/.yukleniyor_dil').writeAsStringSync('x');
    g.clearMarkers(['dil']);
    g.collect(['dil']);
    expect(g.crashes('dil'), 0);
    g.reset('dil');
    expect(g.crashes('dil'), 0);
  });
}
