import 'dart:typed_data';

import 'package:egitim_asistani/sinav/exam_answers.dart';
import 'package:egitim_asistani/sinav/exam_frames.dart';
import 'package:egitim_asistani/sinav/exam_session.dart';
import 'package:flutter_test/flutter_test.dart';

Shot _shot(double t, double sharp, {double block = 1.0, bool clean = true, double sig = 0}) =>
    Shot(Uint8List(0), t, sharp, block, clean, Float32List(signatureRows * signatureCols)..fillRange(0, signatureRows * signatureCols, sig), null);

void main() {
  test('oturum: kayıt, aynı soru yenilenir, başka bölüm ayrı saklanır, dosya satırları', () {
    final s = ExamSession();
    const t1 = 'Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet';
    const t2 = 'Reasüransın temel amacı aşağıdakilerden hangisidir || Riski paylaşmak';
    var rows = s.record(parseAnswerLines('Soru 1, A, Bir || $t1\nSoru 2, B, İki'), origin: 'kamera', model: 'M', time: '10:00:00');
    expect(rows.map((r) => r.spoken).toList(), ['Soru 1, A şıkkı, Bir', 'Soru 2, B şıkkı, İki']);
    expect(s.expected, 3);
    // aynı soru yeniden: cevabı yenilenir
    s.record(parseAnswerLines('Soru 1, C, Üç || $t1'), origin: 'kamera', model: 'M', time: '10:01:00');
    expect(s.answers[1]!.option, 'C şıkkı');
    expect(s.others, isEmpty);
    // aynı numaralı FARKLI soru: Başka Bölüm 1
    rows = s.record(parseAnswerLines('Soru 1, D, Dört || $t2'), origin: 'kamera', model: 'M', time: '10:02:00');
    expect(rows.single.other, 1);
    expect(rows.single.spoken, 'Soru 1, D şıkkı, Dört, başka bölüm 1');
    expect(rows.single.shortSpoken, 'Başka bölüm 1, soru 1, D şıkkı.');
    expect(s.answers[1]!.option, 'C şıkkı');
    expect(s.expected, 3);
    expect(s.rows.map((r) => r.fileLine).toList(),
        ['1. Soru / C şıkkı / Üç', 'Başka Bölüm 1 - 1. Soru / D şıkkı / Dört', '2. Soru / B şıkkı / İki']);
    expect(s.fileText, contains('1. Soru / C şıkkı / Üç\t(kamera, M, 10:01:00)\n'));
    // numarasız cevap sıradaki numarayı alır
    s.record(parseAnswerLines('Bursa, Kâr'), origin: 'pdf', model: 'M', time: '10:03:00');
    expect(s.answers[3]!.spoken, 'Soru 3, B şıkkı, Kâr');
    // kaldığı yerden devam
    final again = ExamSession.decode(s.encode());
    expect(again.expected, 4);
    expect(again.rows.map((r) => r.fileLine).toList(), s.rows.map((r) => r.fileLine).toList());
    again.clear();
    expect(again.rows, isEmpty);
    expect(again.expected, 1);
  });

  test('kare seçimi: toplayıcı dilim başına en iyi kareyi tutar', () {
    final c = ScanCollector(2.0, rate: 2);
    FrameMeasure m(double sharp) => FrameMeasure(sharp, 1.0, Float32List(signatureRows * signatureCols), null);
    expect(c.add(Uint8List(1), m(100), 10.0), isTrue);
    expect(c.add(Uint8List(2), m(300), 10.2), isTrue);
    expect(c.add(Uint8List(3), m(200), 10.6), isTrue);
    expect(c.add(Uint8List(4), m(50), 11.9), isTrue);
    expect(c.add(Uint8List(5), m(999), 12.0), isFalse, reason: 'süre doldu');
    final shots = c.finish();
    expect(shots.map((s) => s.jpeg.length).toList(), [2, 3, 4]);
    expect(c.seen, 4);
  });

  test('kare seçimi: kötü tarama gönderilmez, bulanık ve tekrar kareler azaltılır, etiketler', () {
    final bad = [for (var i = 0; i < 12; i++) _shot(i * 0.5, i == 0 ? 400 : 20)];
    expect(unsendable(bad).bad, isTrue);
    expect(unsendable(bad).empty, 11);
    expect(unsendable(bad.take(9).toList()).bad, isFalse, reason: '10 kareden azında hüküm verilmez');
    final good = [for (var i = 0; i < 12; i++) _shot(i * 0.5, 400)];
    expect(unsendable(good).bad, isFalse);

    // art arda aynı görüntü (imza aynı): en iyi 2 kare kalır
    final same = [_shot(0, 300), _shot(0.5, 500), _shot(1.0, 400), _shot(1.5, 100, sig: 50)];
    final report = ThinReport();
    final kept = thin(same, report);
    expect(kept.map((s) => s.time).toList(), [0.5, 1.0, 1.5]);
    expect(report.repeats, 1);

    // çok bulanık kare iki yanında neti varsa atılır
    final blurry = [_shot(0, 400, sig: 0), _shot(0.5, 10, sig: 20), _shot(1.0, 400, sig: 40)];
    final r2 = ThinReport();
    expect(thin(blurry, r2).length, 2);
    expect(r2.blurry, 1);

    // bozuk kare yakınında sağlamı varsa atılır
    final broken = [_shot(0, 400, sig: 0), _shot(0.5, 400, block: 1.5, sig: 20), _shot(1.0, 400, sig: 40)];
    final r3 = ThinReport();
    expect(thin(broken, r3).length, 2);
    expect(r3.damaged, 1);

    expect(shotLabel(_shot(0.5, 400), 2, 100), '0,5–1,0 sn');
    expect(shotLabel(_shot(1.2, 50), 2, 100), '1,0–1,5 sn (bulanık kare)');
    expect(shotLabel(_shot(0.0, 400, block: 2.0), 1, 100), '0,0–1,0 sn (bozuk kare)');

    // saniyede 1 kare: her saniyenin en iyisi (küçük görüntü yoksa kayma ölçülmez)
    final two = [_shot(0.1, 100), _shot(0.6, 300), _shot(1.1, 200), _shot(1.6, 50)];
    final sel = selectShots(two, 2, thinFrames: false, sent: 1);
    expect(sel.shots.map((s) => s.time).toList(), [0.6, 1.1]);
    expect(sel.report.perSecond, 2);
    expect(sel.labels, ['0,5–1,0 sn', '1,0–1,5 sn']);
  });

  test('ölçümler: düz görüntüde netlik sıfır, keskin kenarda büyük; kayma ortak alanı', () {
    GrayImage img(int Function(int x, int y) f) {
      const w = 320, h = 180;
      final d = Uint8List(w * h);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          d[y * w + x] = f(x, y);
        }
      }
      return GrayImage(d, w, h);
    }

    final flat = img((x, y) => 128);
    final text = img((x, y) => ((x ~/ 6 + y ~/ 9) % 2 == 0) ? 30 : 220);
    expect(sharpness(flat), 0.0);
    expect(sharpness(text), greaterThan(1000));
    expect(blockiness(flat), closeTo(1.0, 1e-9));
    expect(signatureDifference(signature(flat), signature(flat)), 0.0);
    expect(signatureDifference(signature(flat), signature(text)), greaterThan(1.0));

    // rastgele (tekrarsız) desenin 30 hücre kaydırılmış hâli: ortak alan (64 - 30) / 64
    const wide = 100;
    final bits = <int>[];
    var seed = 12345;
    for (var i = 0; i < wide * 36; i++) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      bits.add((seed >> 16) & 1);
    }
    final a = img((x, y) => bits[(y ~/ 5) * wide + x ~/ 5] == 0 ? 40 : 210);
    final b = img((x, y) => bits[(y ~/ 5) * wide + x ~/ 5 + 30] == 0 ? 40 : 210);
    expect(sharedArea(motionThumb(a), motionThumb(a)), closeTo(1.0, 1e-9));
    final share = sharedArea(motionThumb(a), motionThumb(b));
    expect(share, isNotNull);
    expect(share!, closeTo(34 / 64, 0.06), reason: 'görüntü 30 hücre kaydı');
    expect(sharedArea(motionThumb(flat), motionThumb(flat)), isNull, reason: 'düz sayfada ölçülemez');
  });
}
