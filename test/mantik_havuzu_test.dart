import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/rag/exam_domain.dart';
import 'package:egitim_asistani/rag/logic_solver.dart';
import 'package:egitim_asistani/rag/question_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// "ALES Sözel Mantık (yeni)": 1000 özgün sözel mantık sorusu. Her soru programın mantık sorusu olarak
/// tanınmalı ve havuzdaki çözümü (koşul dili) programın kendi çözücüsüyle cevap anahtarındaki şıkkı vermeli.
void main() {
  test('1000 sözel mantık sorusu: mantık olarak tanınır, çözümleri programın çözücüsüyle doğru şıkkı verir', () {
    final keys = <String, String>{};
    var count = 0;
    for (final l in const LineSplitter().convert(File('assets/quiz/sorular.jsonl').readAsStringSync())) {
      if (l.trim().isEmpty) continue;
      final m = jsonDecode(l) as Map<String, dynamic>;
      if (m['course'] != 'ALES Sözel Mantık (yeni)') continue;
      count++;
      keys['${m['text']}'.replaceFirst(RegExp(r'^\s*\d{1,4}\s*\.\s*'), '').trim()] = '${m['answer']}';
    }
    expect(count, 1000);
    var solved = 0, logic = 0;
    final wrong = <String>[];
    for (final l in const LineSplitter().convert(File('assets/ornekler/havuz_cozumleri.jsonl').readAsStringSync())) {
      if (l.trim().isEmpty) continue;
      final m = jsonDecode(l) as Map<String, dynamic>;
      final soru = '${m['soru']}';
      final key = keys[soru];
      if (key == null) continue;
      final q = parseQuestion(soru);
      if (detectDomain(q) == ExamDomain.mantik) logic++;
      final out = '${m['cozum']}'.split('\n(Program').first;
      final puzzle = LogicPuzzle.parse(out);
      final letter = puzzle?.answer(q);
      if (letter == key) {
        solved++;
      } else if (wrong.length < 5) {
        wrong.add('${soru.split('\n').first.substring(0, 60)}… → $letter (anahtar $key)');
      }
    }
    // ignore: avoid_print
    print('sözel mantık: $count soru, $logic mantık olarak tanındı, $solved çözüm doğru şıkkı verdi');
    expect(wrong, isEmpty);
    expect(solved, 1000);
    expect(logic, 1000);
  });
}
