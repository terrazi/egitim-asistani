import 'dart:typed_data';

import 'package:egitim_asistani/camera/question_split.dart';
import 'package:flutter_test/flutter_test.dart';

/// Basit sayfa: her satır 40 piksel yüksekliğinde, alt alta.
List<OcrLine> _page(List<String> rows, {double x = 50, double y0 = 100, double w = 900}) => [
      for (var i = 0; i < rows.length; i++) OcrLine(rows[i], x, y0 + i * 50, x + w, y0 + i * 50 + 40),
    ];

void main() {
  test('sayfadaki iki tam soru ayrılır; sayfa numarası ve anlamsız satırlar atılır', () {
    final lines = [
      const OcrLine('ALES Deneme 3', 400, 5, 600, 40), // başlık
      ..._page([
        '12. Bir sayının 3 katının 5 fazlası 20 ise bu sayı kaçtır?',
        'A) 3', 'B) 4', 'C) 5', 'D) 6', 'E) 7',
        '~~ |// ..', // gürültü
        '13. Bir işi Ali 6 günde, Can 3 günde bitiriyor. Birlikte kaç günde bitirirler?',
        'A) 1', 'B) 2', 'C) 3', 'D) 4', 'E) 5',
      ]),
      const OcrLine('47', 480, 1960, 520, 1995), // sayfa numarası
    ];
    final qs = splitQuestions(lines, width: 1000, height: 2000);
    expect(qs.map((q) => q.number), [12, 13]);
    expect(qs.every((q) => q.complete), isTrue);
    expect(qs.first.options, 5);
    expect(qs.first.text, isNot(contains('ALES Deneme')));
    expect(qs.first.text, isNot(contains('~~')));
  });

  test('alttan kesik soru yarım sayılır; önceki sorunun kuyruğu üstten kesiktir', () {
    final lines = _page([
      'C) 12', 'D) 14', 'E) 16', // önceki sorunun şıkları (kökü görünmüyor)
      '7. Bir sınıfta 30 öğrenci vardır. Kızların sayısı erkeklerin 2 katı ise kaç kız vardır?',
      'A) 10', 'B) 15', 'C) 20',
    ], y0: 1500);
    final qs = splitQuestions(lines, width: 1000, height: 1900);
    expect(qs.firstWhere((q) => q.number == 7).cutBottom, isTrue);
    expect(qs.where((q) => q.complete), isEmpty);
  });

  test('metin içindeki "2. Dünya Savaşı" soru başı sayılmaz', () {
    final qs = splitQuestions(_page([
      '15. Aşağıdakilerden hangisi',
      '2. Dünya Savaşı sonrasında kurulan örgütlerden biridir?',
      'A) NATO', 'B) Hansa Birliği', 'C) Kutsal İttifak', 'D) Delos Birliği', 'E) Üçlü İtilaf',
    ]), width: 1000, height: 2000);
    expect(qs, hasLength(1));
    expect(qs.single.number, 15);
    expect(qs.single.complete, isTrue);
  });

  test('iki sütunlu sayfada önce sol sütun okunur', () {
    final left = _page(['1. Sol sütundaki soru kökü burada yazıyor?', 'A) a', 'B) b', 'C) c', 'D) d', 'E) e'], w: 400);
    final right = _page(['2. Sağ sütundaki soru kökü burada yazıyor?', 'A) a', 'B) b', 'C) c', 'D) d', 'E) e'], x: 550, w: 400);
    final qs = splitQuestions([...right, ...left], width: 1000, height: 2000);
    expect(qs.map((q) => q.number), [1, 2]);
    expect(qs.first.text, contains('Sol sütundaki'));
  });

  test('yan yana dizilmiş şıklar ayrı şık olarak okunur (A–B / C–D ve A–D / B–E / C)', () {
    List<OcrLine> grid(List<List<String>> rows) => [
          const OcrLine('5. The committee decided to ---- the proposal after a long debate.', 50, 100, 950, 140),
          for (var i = 0; i < rows.length; i++) ...[
            OcrLine(rows[i][0], 50, 160 + i * 50.0, 350, 200 + i * 50.0),
            if (rows[i].length > 1) OcrLine(rows[i][1], 500, 160 + i * 50.0, 800, 200 + i * 50.0),
          ],
        ];
    for (final layout in [
      [['A) reject', 'B) endorse'], ['C) postpone', 'D) amend'], ['E) ignore']],
      [['A) reject', 'D) amend'], ['B) endorse', 'E) ignore'], ['C) postpone']],
    ]) {
      final q = splitQuestions(grid(layout), width: 1000, height: 2000).single;
      expect(q.options, 5);
      expect(q.complete, isTrue);
      expect(q.text, contains('A) reject\nB) endorse\nC) postpone\nD) amend\nE) ignore'));
    }
    // Tek satıra okunmuş iki şık da ayrılır.
    expect(normalizeOptions(['Soru kökü?', 'A) 12 B) 14', 'C) 16 D) 18', 'E) 20']),
        'Soru kökü?\nA) 12\nB) 14\nC) 16\nD) 18\nE) 20');
  });

  test('sesli seçim: soru numarası, sayı sözcüğü ya da sıra', () {
    final qs = splitQuestions(_page([
      '12. Birinci soru kökü burada?', 'A) 1', 'B) 2', 'C) 3', 'D) 4', 'E) 5',
      '13. İkinci soru kökü burada?', 'A) 1', 'B) 2', 'C) 3', 'D) 4', 'E) 5',
      '14. Üçüncü soru kökü burada?', 'A) 1', 'B) 2', 'C) 3', 'D) 4', 'E) 5',
    ]), width: 1000, height: 2000);
    expect(pickByVoice('on üç', qs), 1);
    expect(pickByVoice('13. soruyu çöz', qs), 1);
    expect(pickByVoice('ikincisi', qs), 1);
    expect(pickByVoice('sonuncu', qs), 2);
    expect(pickByVoice('ilkini', qs), 0);
    expect(pickByVoice('bilmiyorum', qs), isNull);
  });

  test('JPEG boyutu ve EXIF yönü okunur', () {
    // SOI, APP1 (Exif, yön 6 = 90° döndürülmüş), SOF0 (yükseklik 300, genişlik 400)
    final exif = <int>[
      0x45, 0x78, 0x69, 0x66, 0, 0, // "Exif\0\0"
      0x4D, 0x4D, 0, 0x2A, 0, 0, 0, 8, // TIFF (büyük sonlu), IFD 8'de
      0, 1, // 1 giriş
      0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, 6, 0, 0, // Orientation = 6
      0, 0, 0, 0,
    ];
    final bytes = Uint8List.fromList([
      0xFF, 0xD8,
      0xFF, 0xE1, 0, exif.length + 2, ...exif,
      0xFF, 0xC0, 0, 11, 8, 0x01, 0x2C, 0x01, 0x90, 1, 1, 0x11, 0,
      0xFF, 0xD9,
    ]);
    final s = jpegSize(bytes)!;
    expect([s.width, s.height], [300, 400]);
  });
}
