import 'dart:async';
import 'dart:typed_data';

import 'package:egitim_asistani/sinav/exam_frames.dart';
import 'package:flutter_test/flutter_test.dart';

/// Taramada fotoğraf iyileştirmeleri sınırlı sayıda aynı anda sürer (iPhone 12 mini'de sınırsız iş birikip belleği dolduruyor, program
/// taramanın sonuna doğru donup kapanıyordu). Tarama bitince yalnız kullanılacak karelerin iyileştirmesi beklenir.
void main() {
  Shot shot(int i) => Shot(Uint8List.fromList([i]), i / 2, 100.0 + i, 0.0, true, Float32List(4), null);

  test('yerel model için kareler taramanın her bölümünden seçilir (yarım çekilmiş ardışık kareler birlikte okunur)', () {
    // 0-4 sayfanın üstü (az net), 5-9 altı (çok net): en net dört kare hep alttan olurdu
    final shots = [for (var i = 0; i < 10; i++) Shot(Uint8List.fromList([i]), i / 2, i < 5 ? 50.0 + i : 200.0 + i, 0.0, true, Float32List(4), null)];
    expect([for (final j in bestJpegs(shots, 4)) j.first], [6, 7, 8, 9]);
    expect([for (final j in spreadJpegs(shots, 4)) j.first], [1, 4, 6, 9]);
    expect([for (final j in spreadJpegs(shots, 2)) j.first], [4, 9]);
    expect([for (final j in spreadJpegs(shots.reversed.toList(), 2)) j.first], [4, 9]);
    expect([for (final j in spreadJpegs(shots.sublist(0, 3), 6)) j.first], [0, 1, 2]);
    expect(spreadJpegs(const [], 4), isEmpty);
  });

  test('aynı anda en çok [limit] iş; biten işin sonucu fotoğrafın yerine geçer', () async {
    var running = 0, peak = 0;
    final gates = <int, Completer<void>>{};
    final q = RenderQueue(2, (jpeg) async {
      running++;
      if (running > peak) peak = running;
      final gate = gates[jpeg.first] = Completer<void>();
      await gate.future;
      running--;
      return Uint8List.fromList([jpeg.first + 100]);
    });
    final shots = [for (var i = 0; i < 10; i++) shot(i)];
    for (final s in shots) {
      q.add(s);
    }
    await Future<void>.delayed(Duration.zero);
    expect(q.running, 2);
    expect(q.waiting, 8);
    expect(gates.keys.toList(), [0, 1]);
    gates[0]!.complete();
    await Future<void>.delayed(const Duration(milliseconds: 1));
    expect(shots[0].jpeg.first, 100);
    expect(gates.keys.toList(), [0, 1, 2]);
    expect(peak, 2);

    // Tarama bitti: sıradakiler kendiliğinden başlamaz; yalnız istenenler (8, 9) yapılır
    q.hold();
    gates[1]!.complete();
    await Future<void>.delayed(const Duration(milliseconds: 1));
    expect(gates.keys.toList(), [0, 1, 2]);
    final settled = q.settle([shots[8], shots[9]]);
    await Future<void>.delayed(const Duration(milliseconds: 1));
    expect(gates.keys.toList(), [0, 1, 2, 8]);
    gates[8]!.complete();
    await Future<void>.delayed(const Duration(milliseconds: 1));
    expect(gates.keys.toList(), [0, 1, 2, 8, 9]);
    gates[9]!.complete();
    gates[2]!.complete();
    await settled;
    expect(shots[8].jpeg.first, 108);
    expect(shots[9].jpeg.first, 109);
    expect(shots[5].jpeg.first, 5); // hiç iyileştirilmedi
    expect(peak, 2);
    expect(q.waiting, 5);
  });

  test('iyileştirme hata verirse fotoğraf olduğu gibi kalır; durdurulunca bekleyenler atılır', () async {
    final q = RenderQueue(1, (jpeg) async => throw StateError('çözülemedi'));
    final a = shot(1), b = shot(2), c = shot(3);
    q
      ..add(a)
      ..add(b)
      ..add(c);
    await q.settle([a]);
    expect(a.jpeg.first, 1);
    q.drop();
    expect(q.waiting, 0);
    await q.settle([b, c]); // atılanlar beklenmez
  });
}
