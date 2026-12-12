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

  test('Soru havuzunun açıklamalı çözümleri: hepsi okunur, cevap doğru şıktır; sınamada sorunun kendisi örnek gösterilmez', () {
    final text = File('assets/ornekler/havuz_cozumleri.jsonl').readAsStringSync();
    final lines = const LineSplitter().convert(text).where((l) => l.trim().isNotEmpty).toList();
    final items = ExampleBank.parsePool(text);
    expect(items.length, lines.length);
    expect(items.length, greaterThanOrEqualTo(700));
    // Programla gelen sorularla eşleşir ve cevap anahtarıyla aynıdır
    final pool = <String, String>{};
    for (final l in const LineSplitter().convert(File('assets/quiz/sorular.jsonl').readAsStringSync())) {
      if (l.trim().isEmpty) continue;
      final m = jsonDecode(l) as Map<String, dynamic>;
      pool['${m['text']}'.replaceFirst(RegExp(r'^\s*\d{1,4}\s*\.\s*'), '').trim()] = '${m['answer']}';
    }
    var sayisal = 0, mantik = 0, sozel = 0;
    for (final it in items) {
      final answer = pool[it.question];
      expect(answer, isNotNull, reason: it.question);
      final s = it.solution;
      if (s.startsWith('BİLİNMEYEN:')) {
        sayisal++;
        expect(s, contains('\nDENKLEM: '));
        expect(s, contains('\nSONUÇ: '));
      } else if (s.startsWith('KİŞİLER:')) {
        mantik++;
        expect(s, contains('Cevap: $answer) '));
      } else {
        sozel++;
        final m = RegExp(r'(Cevap|Answer): ([A-E])\) (.+)$').firstMatch(s);
        expect(m, isNotNull, reason: s);
        expect(m!.group(2), answer, reason: it.question);
        expect(it.question, contains('\n${m.group(2)}) ${m.group(3)}'));
      }
    }
    // ignore: avoid_print
    print('havuz çözümleri: $sayisal sayısal, $mantik mantık, $sozel sözel');
    expect(sayisal, greaterThanOrEqualTo(600));
    expect(mantik, greaterThanOrEqualTo(1063)); // 63 + "ALES Sözel Mantık (yeni)" 1000
    // Sınama: sorunun kendisi (numarası farklı olsa da) örnek olarak gösterilmez; uygulamada gösterilir
    final bank = ExampleBank([])..poolItems = items;
    final it = items.firstWhere((i) => i.solution.startsWith('BİLİNMEYEN:'));
    final asked = parseQuestion('17. ${it.question}');
    expect(bank.best(asked, it.type)?.question, it.question);
    bank.skipSame = true;
    expect(bank.best(asked, it.type)?.question, isNot(it.question));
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
    // Mükerrer ayıklama: aynı soru başka numarayla, büyük harfle, şıkları karışık gelse de yeniden eklenmez
    final again = ImportedQuestion(
      no: 17,
      stem: '“SİNEKLİ BAKKAL” romanının  yazarı aşağıdakilerden hangisidir',
      options: const {'A': 'Peyami Safa', 'B': 'Halide Edib Adıvar.', 'C': 'Reşat Nuri Güntekin', 'D': 'Refik Halit Karay', 'E': 'Şinasi'},
      answer: 'B',
    );
    final fresh = ImportedQuestion(
      no: 18,
      stem: '"Yaban" romanının yazarı aşağıdakilerden hangisidir?',
      options: const {'A': 'Peyami Safa', 'B': 'Yakup Kadri Karaosmanoğlu', 'C': 'Şinasi', 'D': 'Namık Kemal', 'E': 'Fuzuli'},
      answer: 'B',
    );
    expect(questionKey('17. SU KASİDESİ  kimin eseridir\nA) Nedim\nB) Fuzûlî.', 'B'), questionKey('3. Su Kasidesi kimin eseridir?\nA) Fuzuli\nB) Baki', 'A'));
    expect(questionKey('3. Su Kasidesi kimin eseridir?\nA) Fuzuli\nB) Baki', 'B'), isNot(questionKey('3. Su Kasidesi kimin eseridir?\nA) Fuzuli\nB) Baki', 'A')));
    final second = mergeUserQuestionsReport(stored, 'Edebiyat 2', [again, fresh, fresh]);
    expect((second.added, second.duplicates), (1, 2));
    expect(userQuestionSets(second.text), {'Edebiyat': 2, 'Edebiyat 2': 1});
    // Programla gelen (gömülü) sorularla aynı olanlar da eklenmez
    final withBuiltin = mergeUserQuestionsReport('', 'Edebiyat 4', [again, fresh], builtin: poolLine(edebiyat, 'Gömülü ders'));
    expect((withBuiltin.added, withBuiltin.duplicates), (1, 1));
    final all = mergeUserQuestionsReport(second.text, 'Edebiyat 3', [again, fresh]);
    expect((all.added, all.duplicates), (0, 2));
    expect(userBankItems('${second.text}\n${poolLine(again, 'Eski kayıt')}').length, 2);
    // Set silinince örnekler de gider
    source = removeUserQuestionSet(stored, 'Edebiyat');
    expect(bank.userItems, isEmpty);
    expect(bank.best(same, ExamType.book), isNull);
  });
}
