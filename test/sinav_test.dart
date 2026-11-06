import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/audio/stt_service.dart' show plausibleTrOrEn;
import 'package:egitim_asistani/rag/embedder.dart';
import 'package:egitim_asistani/rag/exam_domain.dart';
import 'package:egitim_asistani/rag/index_store.dart';
import 'package:egitim_asistani/rag/llm_engine.dart';
import 'package:egitim_asistani/rag/question_parser.dart';
import 'package:egitim_asistani/rag/retriever.dart';
import 'package:egitim_asistani/rag/solver.dart';
import 'package:flutter_test/flutter_test.dart';

class _Llm implements LlmEngine {
  _Llm(this.reply);
  final String reply;
  List<ChatTurn>? turns;
  int think = 0;
  String? grammar;
  final grammars = <String?>[];
  final prompts = <String>[];

  @override
  String get name => 'Sahte';
  @override
  Future<void> warmUp() async {}
  @override
  Stream<String> chat(List<ChatTurn> turns,
      {int maxTokens = 256,
      double temperature = 0.3,
      int thinkBudget = 0,
      void Function(String thought)? onThinking,
      String? grammar}) async* {
    this.turns = turns;
    think = thinkBudget;
    this.grammar = grammar;
    grammars.add(grammar);
    prompts.add(turns.last.text);
    for (final w in reply.split(' ')) {
      yield '$w ';
    }
  }

  @override
  void cancel() {}
  @override
  Future<void> release() async {}
}

List<Map<String, dynamic>> _load(String path) => [
      for (final l in File(path).readAsLinesSync())
        if (l.trim().isNotEmpty) jsonDecode(l) as Map<String, dynamic>,
    ];

void main() {
  group('Soru türü', () {
    test('YDS/ALES deneme sorularının türü doğru tanınır', () {
      final wrong = <String>[];
      for (final (i, item) in _load('deneme/sinav/sorular.jsonl').indexed) {
        final tur = item['tur'] as String;
        final expected = tur.startsWith('ing')
            ? ExamDomain.ingilizce
            : tur == 'ales-sayisal'
                ? ExamDomain.matematik
                : tur == 'ales-mantik'
                    ? ExamDomain.mantik
                    : ExamDomain.paragraf;
        final got = detectDomain(parseQuestion(item['soru'] as String));
        if (got != expected) wrong.add('${i + 1} ($tur): $got');
      }
      expect(wrong, isEmpty, reason: wrong.join('\n'));
    });

    test('ders kitabı soruları kitap sorusu olarak kalır (kitaplarda aranır)', () {
      final wrong = <String>[];
      for (final (i, item) in _load('deneme/kullanici/sorular.jsonl').indexed) {
        final got = detectDomain(parseQuestion(item['soru'] as String));
        if (got != ExamDomain.kitap) wrong.add('${i + 1}: $got');
      }
      expect(wrong, isEmpty, reason: wrong.join('\n'));
    });

    test('sayı okuma ve sonucu seçeneğe eşleme', () {
      expect(parseNumber('660'), 660);
      expect(parseNumber('660 TL'), 660);
      expect(parseNumber('2/5'), 0.4);
      expect(parseNumber('%40'), 40);
      expect(parseNumber('3,5'), 3.5);
      expect(parseNumber('1.250'), 1250);
      expect(parseNumber('54 cm²'), 54);
      expect(parseNumber('Fotosentez'), isNull);
      expect(resultValue('800 × 0,75 × 1,1 = 660 TL'), 660);
      expect(resultValue('olasılık 4/10 = 2/5'), 0.4);
      final q = parseQuestion('Soru kaçtır?\nA) 1/5\nB) 2/5\nC) 1/2\nD) 3/5\nE) 2/3');
      expect(optionForValue(0.4, q.options), 'B');
      expect(optionForValue(0.7, q.options), isNull);
    });

    test('seslendirmede İngilizce cümle sezilir, Türkçe cümle Türkçe okunur', () {
      expect(isEnglishSentence('The decision was precipitated by a series of unexpected events.'), isTrue);
      expect(isEnglishSentence('destroy property or hinder normal operations; hollow out as if making a cave.'), isTrue);
      expect(isEnglishSentence('Doğru cevap B seçeneğidir.'), isFalse);
      expect(isEnglishSentence('Bu kitap da var mi'), isFalse);
      expect(isEnglishSentence('precipitate kelimesinin Türkçe anlamı: çökelti.'), isFalse);
      expect(isEnglishSentence('Fotosentez kloroplastlarda gerçekleşir.'), isFalse);
      expect(isEnglishSentence('Yes.'), isFalse); // çok kısa: Türkçe sesle okunur
      expect(isEnglishSentence('A) Mehmet Rauf'), isFalse);
      expect(isEnglishSentence('Atom bir elementin en kucuk parcasidir'), isFalse);
      expect(isEnglishSentence('Her biri on kat daha fazla'), isFalse);
      expect(isEnglishSentence('marked by extreme care in treatment of details.'), isTrue);
      for (final item in _load('deneme/sinav/sorular.jsonl')) {
        final soru = item['soru'] as String;
        final first = soru.split('\n').first;
        if ((item['tur'] as String).startsWith('ales')) {
          expect(isEnglishSentence(first), isFalse, reason: first);
        }
      }
    });

    test('otomatik konuşma dilinde Türkçe/İngilizce dışı çıktı yeniden çözülür', () {
      expect(plausibleTrOrEn('Fotosentez nedir?'), isTrue);
      expect(plausibleTrOrEn('What does undermine mean?'), isTrue);
      expect(plausibleTrOrEn('Dur.'), isTrue);
      expect(plausibleTrOrEn(''), isTrue);
      expect(plausibleTrOrEn('Фотосинтез что это'), isFalse);
      expect(plausibleTrOrEn('Fotosintez nədir?'), isFalse); // Azerice
      expect(plausibleTrOrEn('La fotosíntesis es un proceso'), isFalse);
    });

    test('İngilizce olumsuz soru sezilir', () {
      expect(isNegativeQuestion('Which of the following is NOT mentioned in the passage?'), isTrue);
      expect(isNegativeQuestion('All of the following are true EXCEPT ----.'), isTrue);
      expect(isNegativeQuestion('According to the passage, which of the following is true?'), isFalse);
    });
  });

  group('Beceri soruları', () {
    late Directory dir;
    late IndexStore store;
    late Retriever retriever;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('sinav');
      store = IndexStore.open('${dir.path}/d.db');
      retriever = Retriever(store, HashingEmbedder());
    });
    tearDown(() {
      store.dispose();
      dir.deleteSync(recursive: true);
    });

    test('matematik: bulunan sonuç seçeneğe eşitse o seçilir; model düşünerek çözer', () async {
      final llm = _Llm('SONUÇ: 800 × 0,75 × 1,1 = 660\nA) 600: yalnız indirim | YANLIŞ\nB) 640: hesap | DOĞRU\n'
          'C) 660: sonuç | YANLIŞ\nD) 680: fazla | YANLIŞ\nE) 720: fazla | YANLIŞ\nCEVAP: B');
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(parseQuestion('Fiyatı 800 TL olan bir ceket önce %25 indirime, sonra %10 zamma girmiştir. '
          'Son fiyatı kaç TL\'dir?\nA) 600\nB) 640\nC) 660\nD) 680\nE) 720'));
      expect(a.solution!.answer, 'C');
      expect(llm.think, greaterThan(0));
      expect(llm.grammars.first, contains('res ::= "SONUÇ: "'));
      // Denklem yazılmadığı için (kodla doğrulanamadı) şıklardan gitme de denendi.
      expect(llm.grammars.last, startsWith('root ::= unk eq'));
      expect(llm.turns!.last.text, isNot(contains('BİLGİLER')));
      expect(a.sources, isEmpty);
    });

    test('hızlı çözüm: konu notu, son denetim, kanıt önceliği ve şıklardan gitme yok; tek model turu', () async {
      Future<_Llm> math(bool compact) async {
        final llm = _Llm('SONUÇ: 800 × 0,75 × 1,1 = 660\nCEVAP: B');
        final solver = QuestionSolver(store: store, retriever: retriever, llm: llm)..compact = compact;
        final a = await solver.solve(parseQuestion('Fiyatı 800 TL olan bir ceket önce %25 indirime, sonra %10 zamma '
            'girmiştir. Son fiyatı kaç TL\'dir?\nA) 600\nB) 640\nC) 660\nD) 680\nE) 720'));
        expect(a.solution!.answer, 'C');
        return llm;
      }

      final fast = await math(true);
      expect(fast.grammars, hasLength(1));
      expect(fast.prompts.first, isNot(contains('FORMÜLLER')));
      final full = await math(false);
      expect(full.grammars.length, greaterThan(1));
      expect(full.prompts.first, contains('FORMÜLLER'));

      Future<_Llm> english(bool compact) async {
        final llm = _Llm('A) alleviated: wrong | YANLIŞ\nB) precipitated: caused | DOĞRU\nC) refuted: wrong | YANLIŞ\nCEVAP: B');
        final solver = QuestionSolver(store: store, retriever: retriever, llm: llm)..compact = compact;
        final a = await solver.solve(parseQuestion('The decision was ---- by a series of unexpected events.\n'
            'A) alleviated\nB) precipitated\nC) refuted'));
        expect(a.solution!.answer, 'B');
        return llm;
      }

      final enFast = await english(true), enFull = await english(false);
      expect(enFast.turns!.first.text, isNot(contains('Evidence priority')));
      expect(enFast.prompts.first, isNot(contains('Before CEVAP')));
      expect(enFull.turns!.first.text, contains('Evidence priority'));
      expect(enFull.prompts.first, contains('Before CEVAP'));
    });

    test('matematik: model denklem kurar, hesabı kod yapar (modelin yanlış sonucu düzeltilir)', () async {
      final llm = _Llm('BİLİNMEYEN: x = babanın bugünkü yaşı\nDENKLEM: x + 6 = 3*(x/4 + 6)\nSONUÇ: 52\nCEVAP: E');
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(parseQuestion('Bir babanın yaşı, oğlunun yaşının 4 katıdır. 6 yıl sonra babanın yaşı '
          'oğlunun yaşının 3 katı olacaktır. Buna göre babanın bugünkü yaşı kaçtır?\nA) 44\nB) 40\nC) 48\nD) 36\nE) 52'));
      expect(a.solution!.answer, 'C');
      expect(a.solution!.explanation, contains('x + 6 = 3*(x/4 + 6)'));
      expect(a.solution!.options.firstWhere((o) => o.label == 'C').fits, isTrue);
      expect(a.solution!.options.firstWhere((o) => o.label == 'E').reason, contains('sağlamıyor'));
      expect(llm.grammar, contains('eq ::= "DENKLEM: " side "=" side'));
      expect(llm.turns!.last.text, contains('BİLİNMEYEN: x ='));
    });

    test('matematik: istenen değer x cinsinden yazılırsa kod hesaplar (ardışık sayıların en büyüğü)', () async {
      final llm = _Llm('BİLİNMEYEN: x = en küçük çift sayı\nDENKLEM: x + (x + 2) + (x + 4) = 78\nİSTENEN: x + 4\n'
          'SONUÇ: 24\nCEVAP: A');
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(parseQuestion('Ardışık üç çift sayının toplamı 78\'dir. Bu sayıların en büyüğü kaçtır?\n'
          'A) 24\nB) 28\nC) 26\nD) 30\nE) 32'));
      expect(a.solution!.answer, 'B');
      expect(a.solution!.explanation, contains('x = 24'));
      expect(a.solution!.explanation, contains('= 28'));
      expect(llm.grammar, contains('want ::= "İSTENEN: "'));
      expect(llm.grammar, contains('"C("'));
      // Sayma: doğrudan hesap
      solver.llm = _Llm('BİLİNMEYEN: x = olasılık\nDENKLEM: x = C(3,2)/C(8,2)\nİSTENEN: x\nSONUÇ: 3/28\nCEVAP: C');
      final b = await solver.solve(parseQuestion('Bir torbada 3 kırmızı ve 5 mavi top vardır. Rastgele çekilen 2 topun '
          'ikisinin de kırmızı olma olasılığı kaçtır?\nA) 1/8\nB) 1/4\nC) 3/8\nD) 3/28\nE) 5/14'));
      expect(b.solution!.answer, 'D');
    });

    test('matematik: doğrusal olmayan denklem (iş problemi) ve harfle yazılan sonuç', () async {
      final solver = QuestionSolver(
          store: store, retriever: retriever, llm: _Llm('BİLİNMEYEN: x = gün\nDENKLEM: 1/12 + 1/6 = 1/x\nSONUÇ: 6\nCEVAP: A'));
      const soru = 'Bir işi Ahmet tek başına 12 günde, Burak tek başına 6 günde bitirebilmektedir. İkisi birlikte bu işi '
          'kaç günde bitirir?\nA) 6\nB) 3\nC) 5\nD) 4\nE) 9';
      expect((await solver.solve(parseQuestion(soru))).solution!.answer, 'D');
      // Denklem bozuksa modelin "SONUÇ: D" satırı kullanılır.
      solver.llm = _Llm('BİLİNMEYEN: x = gün\nDENKLEM: x = (\nSONUÇ: D\nCEVAP: A');
      expect((await solver.solve(parseQuestion(soru))).solution!.answer, 'D');
    });

    test('mantık: birden çok DOĞRU varsa SONUÇ satırındaki cevap seçenekle eşlenir', () async {
      final llm = _Llm('SONUÇ: Deniz\nA) Ece: en sağda | DOĞRU\nB) Cem: dördüncü | YANLIŞ\nC) Banu: ikinci | YANLIŞ\n'
          'D) Ali: birinci | YANLIŞ\nE) Deniz: üçüncü sırada | DOĞRU\nCEVAP: D');
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(parseQuestion('Ali, Banu, Cem, Deniz ve Ece adlı beş arkadaş bir sırada yan yana '
          'oturmaktadır. Bilinenler şunlardır:\n- Ali en soldadır.\n- Cem, Deniz\'in hemen sağındadır.\n- Ece en sağdadır.\n'
          '- Banu, Ali\'nin hemen sağındadır.\nBuna göre soldan üçüncü sırada kim oturmaktadır?\nA) Ece\nB) Cem\nC) Banu\nD) Ali\nE) Deniz'));
      expect(a.solution!.answer, 'E');
      expect(llm.grammar, contains('res ::= "SONUÇ: "'));
      // Tam kipte önce koşul dili denenir; hızlı çözümde doğrudan seçenekler değerlendirilir.
      expect(llm.grammars.first, contains('KİŞİLER'));
      final fast = _Llm(llm.reply);
      final quick = QuestionSolver(store: store, retriever: retriever, llm: fast)..compact = true;
      final b = await quick.solve(parseQuestion('Ali, Banu, Cem, Deniz ve Ece adlı beş arkadaş bir sırada yan yana '
          'oturmaktadır. Bilinenler şunlardır:\n- Ali en soldadır.\n- Cem, Deniz\'in hemen sağındadır.\n- Ece en sağdadır.\n'
          '- Banu, Ali\'nin hemen sağındadır.\nBuna göre soldan üçüncü sırada kim oturmaktadır?\nA) Ece\nB) Cem\nC) Banu\nD) Ali\nE) Deniz'));
      expect(b.solution!.answer, 'E');
      expect(fast.grammars, hasLength(1));
      expect(fast.grammars.first, isNot(contains('KİŞİLER')));
    });

    test('İngilizce soru İngilizce yönergeyle çözülür, kitaplarda aranmaz', () async {
      final llm = _Llm('A) alleviated: wrong meaning | YANLIŞ\nB) precipitated: caused by events | DOĞRU\n'
          'C) refuted: wrong | YANLIŞ\nCEVAP: B');
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(parseQuestion('The decision was ---- by a series of unexpected events.\n'
          'A) alleviated\nB) precipitated\nC) refuted'));
      expect(a.solution!.answer, 'B');
      expect(llm.turns!.first.text, contains('YDS and YÖKDİL'));
      expect(llm.turns!.last.text, startsWith('QUESTION:'));
      expect(a.note, isNull);
    });

    test('yapay zeka yoksa beceri sorusunda tahmin yapılmaz, nedeni söylenir', () async {
      final solver = QuestionSolver(store: store, retriever: retriever);
      final a = await solver.solve(parseQuestion('x + y = 10 ve x − y = 4 ise x · y kaçtır?\nA) 16\nB) 21\nC) 24'));
      expect(a.solution!.answer, isNull);
      expect(a.note, contains('matematik'));
    });
  });
}
