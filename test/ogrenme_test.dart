import 'dart:math';

import 'package:egitim_asistani/rag/learn_deck.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Öğrenme modu: soru sırası', () {
    test('deste bitmeden aynı soru tekrar gelmez; bitince yeniden karılır', () {
      final d = LearnDeck(5, random: Random(1));
      final first = [for (var i = 0; i < 5; i++) d.next()!];
      expect(first.toSet().length, 5);
      expect(d.remaining, 0);
      final second = [for (var i = 0; i < 5; i++) d.next()!];
      expect(second.toSet().length, 5);
      expect(second.first, isNot(first.last), reason: 'turun son sorusu yeni turun ilk sorusu olmaz');
    });

    test('boş destede soru yoktur; tek sorulu deste hep aynı soruyu verir', () {
      expect(LearnDeck(0).next(), isNull);
      final one = LearnDeck(1);
      expect([one.next(), one.next(), one.next()], [0, 0, 0]);
    });

    test('soru kimliği kararlıdır ve soruya göre değişir', () {
      expect(learnKey('Ders', 'ara', 'Soru kökü'), learnKey('Ders', 'ara', ' Soru kökü '));
      expect(learnKey('Ders', 'ara', 'Soru kökü'), isNot(learnKey('Ders', 'final', 'Soru kökü')));
      expect(learnKey('Ders', 'ara', 'Soru kökü').length, 8);
    });
  });

  group('Öğrenme modu: ilerleme', () {
    test('doğru ve yanlış cevaplar sayılır; yanlış soru doğru cevaplanınca listeden çıkar', () {
      final p = LearnProgress();
      p.record(course: 'A', key: 'k1', isCorrect: false);
      p.record(course: 'A', key: 'k2', isCorrect: true);
      p.record(course: 'B', key: 'k3', isCorrect: false);
      expect(p.total, 3);
      expect(p.correct, 1);
      expect(p.percent, 33);
      expect(p.stats['A']!.percent, 50);
      expect(p.wrong, {'k1', 'k3'});
      p.record(course: 'A', key: 'k1', isCorrect: true);
      expect(p.wrong, {'k3'});
    });

    test('ilerleme kaydedilip geri okunur; bozuk kayıt boş başlar', () {
      final p = LearnProgress()
        ..record(course: 'Türk Dili', key: 'abc', isCorrect: false)
        ..record(course: 'Türk Dili', key: 'def', isCorrect: true);
      final back = LearnProgress.decode(p.encode());
      expect(back.stats['Türk Dili']!.correct, 1);
      expect(back.stats['Türk Dili']!.total, 2);
      expect(back.wrong, {'abc'});
      expect(LearnProgress.decode('{bozuk').total, 0);
      expect(LearnProgress.decode(null).wrong, isEmpty);
      back.reset();
      expect(back.total, 0);
      expect(back.wrong, isEmpty);
    });
  });
}
