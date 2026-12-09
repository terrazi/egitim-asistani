import 'package:egitim_asistani/ui/camera_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('seri okuma: aynı sayfa yeniden sorulmaz, yeni soru sorulur', () {
    const a = '12. Aşağıdakilerden hangisi sigortanın temel ilkelerinden biri değildir? A) Azami iyi niyet B) Tazminat C) Halefiyet';
    const aAgain = '12. Asağıdakilerden hangisi sigortanın temel ilkelerinden biri degildir? A) Azami iyi niyet B) Tazminat C) Halefiyet D)';
    const b = '13. Reasüransın temel amacı aşağıdakilerden hangisidir? A) Riski paylaşmak B) Primi artırmak C) Vergiden kaçınmak';
    expect(sameCameraPage(aAgain, a), isTrue, reason: 'okuma hataları olsa da aynı soru tanınır');
    expect(sameCameraPage(b, a), isFalse, reason: 'farklı soru yeni sayılır');
    expect(sameCameraPage(a, ''), isFalse, reason: 'ilk soruda önceki yoktur');
  });
}
