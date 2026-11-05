import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/rag/logic_solver.dart';
import 'package:egitim_asistani/rag/question_parser.dart';
import 'package:flutter_test/flutter_test.dart';

String _q(String file, String startsWith) {
  for (final l in File(file).readAsLinesSync()) {
    if (l.trim().isEmpty) continue;
    final m = jsonDecode(l) as Map<String, dynamic>;
    if ((m['soru'] as String).startsWith(startsWith)) return '${m['soru']}\n#${m['cevap']}';
  }
  throw StateError('soru yok: $startsWith');
}

void main() {
  ({ParsedQuestion q, String key}) load(String file, String start) {
    final t = _q(file, start);
    final i = t.lastIndexOf('\n#');
    return (q: parseQuestion(t.substring(0, i)), key: t.substring(i + 2));
  }

  test('kat sorusu: program bütün yerleşimleri dener (zor set)', () {
    final x = load('deneme/sinav2/sorular.jsonl', 'Ahmet, Bora, Cansu');
    final p = LogicPuzzle.parse('KİŞİLER: Ahmet, Bora, Cansu, Defne, Ekin\nDEĞERLER: 1-5\nKOŞUL: Defne = 5\n'
        'KOŞUL: Ahmet = Cansu - 1\nKOŞUL: Bora > Ekin\nKOŞUL: Ekin != 1\nSORU: Cansu\n')!;
    expect(p.solutions(), hasLength(1));
    final why = StringBuffer();
    expect(p.answer(x.q, why: why), x.key);
    expect(why.toString(), contains('tek yerleşim'));
  });

  test('"kesinlikle doğrudur": seçenekler bütün yerleşimlerde sınanır', () {
    final x = load('deneme/sinav2/sorular.jsonl', 'Bir yarışmaya katılan K, L, M');
    const asDsl = {
      'L sonuncu olmuştur.': 'L = 5',
      'M ikinci olmuştur.': 'M = 2',
      'K dördüncü olmuştur.': 'K = 4',
      'P üçüncü olmuştur.': 'P = 3',
      "M, P'den önce bitirmiştir.": 'M < P',
    };
    final opts = [for (final o in x.q.options) '${o.letter}: ${asDsl[o.text]}'].join('\n');
    final p = LogicPuzzle.parse('KİŞİLER: K, L, M, N, P\nDEĞERLER: 1-5\nKOŞUL: K < L\nKOŞUL: K > M\nKOŞUL: N = 1\n'
        'KOŞUL: P != 5\nSORU: SEÇENEKLER\n$opts\n')!;
    expect(p.solutions()!.length, 3);
    expect(p.answer(x.q), x.key);
  });

  test('eşleştirme: kategoriler ve "veya"', () {
    final x = load('deneme/sinav2/sorular.jsonl', 'Ayşe, Berk, Ceren ve Doğa');
    final p = LogicPuzzle.parse('KİŞİLER: Ayşe, Berk, Ceren, Doğa\nDEĞERLER: elma, armut, kiraz, üzüm\n'
        'KOŞUL: Ayşe = kiraz veya Ayşe = üzüm\nKOŞUL: Berk != elma\nKOŞUL: Ceren = armut\nKOŞUL: Doğa != üzüm\nSORU: Doğa\n')!;
    expect(p.answer(x.q), x.key);
  });

  test('belirlenemeyen soru "kesin olarak belirlenemez" seçeneğine gider; sıradaki kişi sorulabilir', () {
    final q = parseQuestion('Dört kişi sıraya girmiştir.\n- A birincidir.\nBuna göre B kaçıncıdır?\nA) 1\nB) 2\nC) 3\nD) 4\n'
        'E) Kesin olarak belirlenemez');
    final p = LogicPuzzle.parse('KİŞİLER: A, B, C, D\nDEĞERLER: 1-4\nKOŞUL: A = 1\nSORU: B\n')!;
    expect(p.answer(q), 'E');
    final q2 = parseQuestion('Soru\nA) A\nB) B\nC) C\nD) D\nE) Kesin olarak belirlenemez');
    final p2 = LogicPuzzle.parse('KİŞİLER: A, B, C, D\nDEĞERLER: 1-4\nKOŞUL: A = 1\nKOŞUL: B = A + 1\nKOŞUL: C < D\nSORU: 3\n')!;
    expect(p2.answer(q2), 'C');
  });

  test('bozuk koşul ya da tanınmayan ad güvenilir sonuç vermez', () {
    expect(LogicPuzzle.parse('KİŞİLER: A, B\nSORU: A\n'), isNull);
    final p = LogicPuzzle.parse('KİŞİLER: A, B, C\nDEĞERLER: 1-3\nKOŞUL: A = Z + 1\nSORU: A\n')!;
    expect(p.solutions(), isNull);
  });

  test('bankadaki bütün mantık örnekleri programla aynı cevabı verir', () {
    var n = 0;
    for (final l in File('assets/ornekler/ornekler.jsonl').readAsLinesSync()) {
      if (l.trim().isEmpty) continue;
      final m = jsonDecode(l) as Map<String, dynamic>;
      if (m['tur'] != 'logic') continue;
      final cozum = m['cozum'] as String;
      final p = LogicPuzzle.parse(cozum);
      expect(p, isNotNull, reason: cozum);
      final sols = p!.solutions();
      expect(sols, hasLength(1), reason: '${m['soru']}\n$cozum');
      final want = RegExp(r'Cevap: ([^.)]+)').firstMatch(cozum)!.group(1)!.trim();
      final asked = p.query;
      final s = sols!.single;
      final got = int.tryParse(asked) != null
          ? s.entries.firstWhere((e) => p.values[e.value] == asked).key
          : p.values[s[asked]!];
      expect(got, want, reason: cozum);
      n++;
    }
    expect(n, greaterThan(20));
  });
}
