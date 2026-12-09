import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/rag/exam_domain.dart';
import 'package:egitim_asistani/rag/exam_methods.dart';
import 'package:egitim_asistani/rag/example_bank.dart';
import 'package:egitim_asistani/rag/question_import.dart';
import 'package:egitim_asistani/rag/question_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Ek çözümlü örnekler (özgün sorular): hepsi okunur, beş şıklıdır ve çözümde doğru şık yazılıdır', () {
    final text = File('assets/ornekler/ek_ornekler.jsonl').readAsStringSync();
    final lines = const LineSplitter().convert(text).where((l) => l.trim().isNotEmpty).toList();
    final bank = ExampleBank.parse(text);
    expect(bank.items.length, lines.length);
    expect(bank.items.length, greaterThanOrEqualTo(60));
    var matched = 0;
    for (final it in bank.items) {
      expect(it.question, contains('\nA) '));
      expect(it.question, contains('\nE) '));
      final answer = RegExp(r'(Cevap|Answer): ([A-E])\) (.+)$').firstMatch(it.solution);
      expect(answer, isNotNull, reason: it.question);
      expect(it.question, contains('\n${answer!.group(2)}) ${answer.group(3)}'), reason: it.question);
      final parsed = parseQuestion(it.question);
      if (examType(parsed, detectDomain(parsed)) == it.type) matched++;
    }
    // Örnek ancak çözücünün soruya verdiği türle aynı türdeyse gösterilir
    // ignore: avoid_print
    print('ek örnekler: ${bank.items.length} sorunun $matched tanesinde yazılı tür, çözücünün belirlediği türle aynı');
    expect(matched, greaterThanOrEqualTo(bank.items.length ~/ 2));
  });

  test('Kullanıcının yüklediği sorular örnek bankasına girer (sayısal sorular hariç)', () {
    final edebiyat = ImportedQuestion(
      no: 3,
      stem: '"Sinekli Bakkal" romanının yazarı aşağıdakilerden hangisidir?',
      options: const {
        'A': 'Halide Edib Adıvar',
        'B': 'Reşat Nuri Güntekin',
        'C': 'Peyami Safa',
        'D': 'Refik Halit Karay',
        'E': 'Yakup Kadri Karaosmanoğlu',
      },
      answer: 'A',
    );
    final sayisal = ImportedQuestion(
      no: 4,
      stem: 'Bir sayının 3 katı 12 ise bu sayı kaçtır?',
      options: const {'A': '2', 'B': '3', 'C': '4', 'D': '5', 'E': '6'},
      answer: 'C',
    );
    final cevapsiz = ImportedQuestion(no: 5, stem: 'Cevabı bilinmeyen soru hangisidir?', options: const {'A': 'bir', 'B': 'iki'});
    final stored = mergeUserQuestions('', 'Edebiyat', [edebiyat, sayisal, cevapsiz]);
    final items = userBankItems(stored);
    expect(items.length, 1);
    expect(items.single.type, ExamType.book);
    expect(items.single.solution, 'Cevap: A) Halide Edib Adıvar');
    expect(items.single.question, startsWith('"Sinekli Bakkal" romanının'));

    var source = stored;
    final bank = ExampleBank([])..userSource = () => source;
    final same = parseQuestion('Sinekli Bakkal romanının yazarı aşağıdakilerden hangisidir?\nA) Peyami Safa\nB) Halide Edib Adıvar\nC) Namık Kemal\nD) Şinasi\nE) Fuzuli');
    expect(bank.best(same, ExamType.book)?.solution, 'Cevap: A) Halide Edib Adıvar');
    // Benzer kalıpta ama başka bilgiyi soran soruya örnek gösterilmez (yanıltmasın)
    final other = parseQuestion('Kutadgu Bilig adlı eserin yazarı kimdir?\nA) Kaşgarlı Mahmud\nB) Yusuf Has Hacib\nC) Fuzuli\nD) Baki\nE) Nedim');
    expect(bank.best(other, ExamType.book), isNull);
    // Set silinince örnekler de gider
    source = removeUserQuestionSet(stored, 'Edebiyat');
    expect(bank.userItems, isEmpty);
    expect(bank.best(same, ExamType.book), isNull);
  });
}
