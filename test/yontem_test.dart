import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/rag/embedder.dart';
import 'package:egitim_asistani/rag/example_bank.dart';
import 'package:egitim_asistani/rag/exam_domain.dart';
import 'package:egitim_asistani/rag/exam_methods.dart';
import 'package:egitim_asistani/rag/exam_topics.dart';
import 'package:egitim_asistani/rag/index_store.dart';
import 'package:egitim_asistani/rag/llm_engine.dart';
import 'package:egitim_asistani/rag/math_expr.dart';
import 'package:egitim_asistani/rag/mistakes.dart';
import 'package:egitim_asistani/rag/question_parser.dart';
import 'package:egitim_asistani/rag/retriever.dart';
import 'package:egitim_asistani/rag/solver.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sırayla cevap veren sahte dil modeli (ilk tur, ikinci tur…).
class _Seq implements LlmEngine {
  _Seq(this.replies);
  final List<String> replies;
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
    prompts.add(turns.last.text);
    final r = replies[(prompts.length - 1).clamp(0, replies.length - 1)];
    for (final line in r.split('\n')) {
      yield '$line\n';
    }
  }

  @override
  void cancel() {}
  @override
  Future<void> release() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('deneme sorularının türleri doğru sezilir', () {
    const expected = {
      'ing-kelime': ExamType.enVocabulary,
      'ing-dilbilgisi': ExamType.enGrammar,
      'ing-baglac': ExamType.enConnector,
      'ing-cumle': ExamType.enSentenceCompletion,
      'ing-ceviri': ExamType.enTranslation,
      'ing-anlam': ExamType.enTranslation,
      'ing-diyalog': ExamType.enDialogue,
      'ing-ilgisiz': ExamType.enIrrelevant,
      'ing-paragraf': ExamType.enParagraphCompletion,
      'ing-okuma': ExamType.enReading,
      'ales-mantik': ExamType.logic,
    };
    final wrong = <String>[];
    for (final line in [
      ...File('deneme/sinav/sorular.jsonl').readAsLinesSync(),
      ...File('deneme/sinav2/sorular.jsonl').readAsLinesSync(),
    ].where((l) => l.trim().isNotEmpty)) {
      final item = jsonDecode(line) as Map<String, dynamic>;
      final q = parseQuestion(item['soru'] as String);
      final tur = item['tur'] as String;
      final t = examType(q, detectDomain(q));
      final want = expected[tur];
      final ok = want != null
          ? t == want
          : tur == 'ales-sayisal'
              ? t.name.startsWith('math')
              : t.name.startsWith('tr');
      if (!ok) wrong.add('$tur → ${t.name}: ${(item['soru'] as String).split('\n').first}');
    }
    expect(wrong, isEmpty, reason: wrong.join('\n'));
  });

  test('sayısal alt türler ve Türkçe paragraf türleri', () {
    ExamType t(String s) {
      final q = parseQuestion(s);
      return examType(q, detectDomain(q));
    }

    expect(t('Bir torbada 3 kırmızı ve 5 mavi top vardır. Rastgele çekilen 2 topun ikisinin de kırmızı olma olasılığı kaçtır?\n'
        'A) 3/28\nB) 1/4\nC) 3/8\nD) 1/8\nE) 5/14'), ExamType.mathCounting);
    expect(t('Bir sayının 7 ile bölümünden kalan 3 tür. Bu sayının 5 katının 7 ile bölümünden kalan kaçtır?\n'
        'A) 1\nB) 2\nC) 3\nD) 4\nE) 5'), ExamType.mathNumber);
    expect(t('Kenar uzunluğu 6 cm olan karenin alanı kaç cm²dir?\nA) 24\nB) 30\nC) 36\nD) 42\nE) 48'), ExamType.mathGeometry);
    expect(t('Bir havuzu A musluğu 6 saatte doldurmaktadır. B musluğu 9 saatte boşaltmaktadır. İkisi birlikte açılırsa havuz kaç saatte dolar?\n'
        'A) 12\nB) 15\nC) 18\nD) 20\nE) 24'), ExamType.mathRates);
    expect(t('a ∆ b = 2a − b işlemi tanımlanıyor. Buna göre 3 ∆ 5 işleminin sonucu kaçtır?\nA) 1\nB) 2\nC) 3\nD) 4\nE) 5'),
        ExamType.mathOperation);
    expect(t('Bir ürün %20 zamlı fiyatı 480 TL ise ürünün zamdan önceki fiyatı kaç TL dir?\nA) 360\nB) 380\nC) 400\nD) 420\nE) 440'),
        ExamType.mathPercent);
    expect(parseNumber('4√3'), closeTo(6.92820323, 1e-6));
    expect(parseNumber('2π'), closeTo(6.28318530, 1e-6));
  });

  test('her yöntem ve örnek dolu; örnekler deneme sorularından alınmadı', () {
    final questions = [
      for (final f in ['deneme/sinav/sorular.jsonl', 'deneme/sinav2/sorular.jsonl']) File(f).readAsStringSync().toLowerCase(),
    ].join('\n');
    for (final t in ExamType.values) {
      final m = examMethod(t);
      if (t == ExamType.enOther) continue;
      expect(m.trim(), isNotEmpty, reason: t.name);
      // Örnek cümle deneme setinde geçmemeli (ölçüm şişmesin).
      final ex = RegExp(r'(?:Example|Örnek): "?([^"\n]{20,60})').firstMatch(m)?.group(1);
      if (ex != null) expect(questions.contains(ex.toLowerCase()), isFalse, reason: '${t.name}: $ex');
    }
  });

  group('ikinci tur', () {
    late IndexStore store;
    late Retriever retriever;
    setUp(() {
      store = IndexStore.open(':memory:');
      retriever = Retriever(store, HashingEmbedder());
    });
    tearDown(() => store.dispose());

    const question = 'The city has grown rapidly over the past decade; ----, its infrastructure has failed to keep pace.\n'
        'A) in other words\nB) for instance\nC) therefore\nD) likewise\nE) however';

    test('iki seçenek DOĞRU işaretlenirse yalnızca adaylar yeniden karşılaştırılır', () async {
      final llm = _Seq([
        'A) in other words: restates the idea, no restatement here | YANLIŞ\n'
            'B) for instance: introduces an example, not an example | YANLIŞ\n'
            'C) therefore: shows a result of the growth | DOĞRU\n'
            'D) likewise: shows similarity, the parts are opposite | YANLIŞ\n'
            'E) however: shows a contrast between growth and failure | DOĞRU\n'
            'CEVAP: C',
        'COMPARISON: growth should bring better infrastructure but it failed, so the relation is contrast\nCEVAP: E',
      ]);
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(parseQuestion(question));
      expect(a.solution!.answer, 'E');
      expect(llm.prompts, hasLength(2));
      expect(llm.prompts.first, contains('METHOD (how an expert solves connector questions)'));
      final second = llm.prompts.last;
      expect(second, contains('C) therefore'));
      expect(second, contains('E) however'));
      expect(second, isNot(contains('A) in other words')));
      expect(second, contains('COMPARISON:'));
      expect(a.solution!.explanation, contains('contrast'));
    });

    test('kararıyla çelişen gerekçe ("correctly") ikinci turu başlatır', () async {
      final llm = _Seq([
        'A) in other words: not a restatement | YANLIŞ\n'
            'B) for instance: not an example | YANLIŞ\n'
            'C) therefore: shows a result | DOĞRU\n'
            'D) likewise: not similar | YANLIŞ\n'
            'E) however: correctly shows the contrast | YANLIŞ\n'
            'CEVAP: C',
        'COMPARISON: contrast, so however\nCEVAP: E',
      ]);
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(parseQuestion(question));
      expect(llm.prompts, hasLength(2));
      expect(a.solution!.answer, 'E');
    });

    test('tek ve tutarlı karar varsa ikinci tur yapılmaz', () async {
      final llm = _Seq([
        'A) in other words: not a restatement | YANLIŞ\n'
            'B) for instance: not an example | YANLIŞ\n'
            'C) therefore: a result does not fit | YANLIŞ\n'
            'D) likewise: not similar | YANLIŞ\n'
            'E) however: shows the contrast | DOĞRU\n'
            'CEVAP: E',
      ]);
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(parseQuestion(question));
      expect(llm.prompts, hasLength(1));
      expect(a.solution!.answer, 'E');
    });

    test('gerekçe yönü', () {
      expect(QuestionSolver.reasonLeaning('This option correctly uses the although structure.'), isTrue);
      expect(QuestionSolver.reasonLeaning('This does not fit the context.'), isFalse);
      expect(QuestionSolver.reasonLeaning('Bilgilerde bu eser geçmez.'), isFalse);
      expect(QuestionSolver.reasonLeaning('Bilgi bu tarihi doğrular.'), isTrue);
      expect(QuestionSolver.reasonLeaning('A plausible option.'), isNull);
    });
  });

  group('hata defteri', () {
    late IndexStore store;
    late Retriever retriever;
    setUp(() {
      store = IndexStore.open(':memory:');
      retriever = Retriever(store, HashingEmbedder());
    });
    tearDown(() => store.dispose());

    Future<void> teach(ParsedQuestion q, String letter, String why, String? wrong) async {
      final id = store.notesDocumentId();
      final text = QuestionSolver.noteFor(q, letter, explanation: why);
      store.addChunks(id, [
        (page: 1, heading: mistakeHeading(examType(q, detectDomain(q)), wrong), text: text,
            vector: await HashingEmbedder().embedDocument(title: 'Düzeltme', text: text)),
      ]);
    }

    final old = parseQuestion('The museum was closed for renovation; ----, the exhibition was moved to the city library.\n'
        'A) moreover\nB) for instance\nC) therefore\nD) likewise\nE) however');
    final fresh = parseQuestion('The road was blocked by heavy snow; ----, the drivers had to take a longer route.\n'
        'A) nevertheless\nB) for example\nC) consequently\nD) similarly\nE) in contrast');

    test('düzeltme türüyle kaydedilir, listelenir ve silinir', () async {
      await teach(old, 'C', 'The museum was closed, so the exhibition was moved: result, not contrast.', 'E');
      final list = listMistakes(store);
      expect(list, hasLength(1));
      expect(list.single.type, ExamType.enConnector);
      expect(list.single.wrong, 'E');
      expect(list.single.correct, 'C');
      expect(list.single.correctText, 'therefore');
      expect(examTypeLabel(list.single.type), 'YDS/YÖKDİL · bağlaç');
      store.deleteChunk(list.single.chunkId);
      expect(listMistakes(store), isEmpty);
    });

    test('aynı türden yeni soruda en benzer düzeltme modele ders olarak verilir', () async {
      await teach(old, 'C', 'The museum was closed, so the exhibition was moved: result, not contrast.', 'E');
      final llm = _Seq(['A) nevertheless: contrast | YANLIŞ\nB) for example: no | YANLIŞ\nC) consequently: result | DOĞRU\n'
          'D) similarly: no | YANLIŞ\nE) in contrast: no | YANLIŞ\nCEVAP: C']);
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(fresh);
      expect(a.solution!.answer, 'C');
      expect(llm.prompts.first, contains('A PAST MISTAKE ON THE SAME KIND OF QUESTION'));
      expect(llm.prompts.first, contains('Wrong answer given before: E'));
      expect(llm.prompts.first, contains('result, not contrast'));
      // Başka türden soruya (dil bilgisi) bu ders verilmez.
      final llm2 = _Seq(['A) x: y | DOĞRU\nB) x: y | YANLIŞ\nC) x: y | YANLIŞ\nD) x: y | YANLIŞ\nE) x: y | YANLIŞ\nCEVAP: A']);
      solver.llm = llm2;
      await solver.solve(parseQuestion('By the time we arrived, the film ----.\nA) had started\nB) starts\nC) will start\n'
          'D) has started\nE) is starting'));
      expect(llm2.prompts.first, isNot(contains('PAST MISTAKE')));
    });

    test('doğru cevabın nedeni açıklanır; sayısalda denklem kodla doğrulanır', () async {
      final solver = QuestionSolver(
          store: store,
          retriever: retriever,
          llm: _Seq(['AÇIKLAMA: Yol kapalı olduğu için sürücüler uzun yoldan gitti; bu bir sonuçtur, zıtlık değil.']));
      expect(await solver.explainAnswer(fresh, 'C', wrong: 'A'), contains('sonuçtur'));
      const soru = 'Ardışık üç çift sayının toplamı 78\'dir. Bu sayıların en büyüğü kaçtır?\nA) 24\nB) 28\nC) 26\nD) 30\nE) 32';
      solver.llm = _Seq(['BİLİNMEYEN: x = en küçük sayı\nDENKLEM: x + (x + 2) + (x + 4) = 78\nİSTENEN: x + 4']);
      expect(await solver.explainAnswer(parseQuestion(soru), 'B'), contains('x + (x + 2) + (x + 4) = 78'));
      // Doğru cevaba götürmeyen çözüm kaydedilmez.
      solver.llm = _Seq(['BİLİNMEYEN: x = en küçük sayı\nDENKLEM: x + (x + 2) + (x + 4) = 78\nİSTENEN: x']);
      expect(await solver.explainAnswer(parseQuestion(soru), 'B'), isNull);
    });
  });

  test('konu anlatımı sorunun alt konusuna göre seçilir', () {
    String? topic(String text) {
      final q = parseQuestion(text);
      return topicFor(q, examType(q, detectDomain(q)))?.id;
    }

    expect(topic('Had the engineers checked the design, the bridge ---- today.\nA) would still stand\nB) stands\n'
        'C) has stood\nD) will stand\nE) had stood'), 'conditionals');
    expect(topic('Hardly ---- the station when the train left.\nA) had we reached\nB) we had reached\nC) we reached\n'
        'D) did we reach\nE) have we reached'), 'inversion');
    expect(topic('The documents ---- before the meeting, as nobody could find them afterwards.\nA) must have been lost\n'
        'B) should lose\nC) can lose\nD) had to lose\nE) would lose'), 'modals');
    expect(topic('The scientist, ---- research changed the field, retired last year.\nA) whose\nB) which\nC) that\n'
        'D) whom\nE) where'), 'relatives');
    expect(topic('Success depends ---- effort and is not limited ---- talent.\nA) on / to\nB) at / in\nC) in / at\n'
        'D) with / for\nE) from / by'), 'prepositions');
    expect(topic('The plan failed; ----, the team did not give up.\nA) nevertheless\nB) therefore\nC) for instance\n'
        'D) similarly\nE) moreover'), 'connectors');
    // Sayısal formül sayfaları.
    expect(topic('x^2 - 5x + 6 = 0 denkleminin kökleri toplamı kaçtır?\nA) 5\nB) 6\nC) -5\nD) 1\nE) -6'), 'f-cebir');
    expect(topic('Bir aritmetik dizinin ilk terimi 3, ortak farkı 4\'tür. Bu dizinin 10. terimi kaçtır?\nA) 39\nB) 40\n'
        'C) 43\nD) 35\nE) 41'), 'f-sayilar');
  });

  test('sin, cos, tan derece cinsinden hesaplanır (alan ve kosinüs teoremi)', () {
    expect(Equation.expression('6*8*sin(30)/2')!(0), closeTo(12, 1e-9));
    expect(Equation.parse('x^2 = 3^2 + 4^2 - 2*3*4*cos(90)')!.solve(), closeTo(5, 1e-6));
    expect(Equation.expression('tan(45)')!(0), closeTo(1, 1e-9));
    expect(Equation.expression('tan(90)')!(0).isFinite, isFalse);
  });

  group('çözümlü örnek bankası', () {
    final bank = ExampleBank.parse(File('assets/ornekler/ornekler.jsonl').readAsStringSync());

    test('bankadaki her sayısal çözüm uygulamanın hesaplayıcısıyla doğrulanır', () {
      expect(bank.items.length, greaterThan(250));
      var checked = 0;
      for (final it in bank.items.where((i) => i.type.name.startsWith('math'))) {
        String? line(String k) => RegExp('$k:\\s*([^\\n]+)').firstMatch(it.solution)?.group(1)?.trim();
        final eq = Equation.parse(line('DENKLEM')!);
        expect(eq, isNotNull, reason: it.solution);
        final want = Equation.expression(line('İSTENEN')!);
        expect(want, isNotNull, reason: it.solution);
        final x = eq!.solve();
        expect(x, isNotNull, reason: it.solution);
        final v = want!(x!);
        final expected = parseNumber(line('SONUÇ')!);
        expect(expected, isNotNull, reason: it.solution);
        expect(v, closeTo(expected!, 1e-6 * (1 + expected.abs())), reason: '${it.question}\n${it.solution}');
        checked++;
      }
      expect(checked, greaterThan(200));
      for (final t in [ExamType.logic, ExamType.enVocabulary, ExamType.enGrammar, ExamType.trMainIdea]) {
        expect(bank.items.where((i) => i.type == t), isNotEmpty, reason: t.name);
      }
    });

    test('en benzer örnek seçilir; ölçümde çok benzeyenler atlanır', () {
      final q = parseQuestion('Bir havuzu A musluğu 10 saatte dolduruyor, B musluğu dolu havuzu 15 saatte boşaltıyor. İkisi '
          'birlikte açılırsa boş havuz kaç saatte dolar?\nA) 20\nB) 25\nC) 30\nD) 35\nE) 40');
      final type = examType(q, detectDomain(q));
      expect(type, ExamType.mathRates);
      final best = bank.best(q, type)!;
      expect(best.question, contains('havuz'));
      expect(best.solution, contains('DENKLEM: 1/'));
      final strict = ExampleBank(bank.items)..maxSimilarity = 0.45;
      final other = strict.best(q, type);
      expect(other == null || jaccard(similarityStems(q.stem), other.stems) < 0.45, isTrue);
    });

    test('sayısal soruda benzer çözüm modele gösterilir', () async {
      final store = IndexStore.open(':memory:');
      final llm = _Seq(['BİLİNMEYEN: x = süre\nDENKLEM: 1/10 - 1/15 = 1/x\nİSTENEN: x\nSONUÇ: 30\nCEVAP: C']);
      final solver = QuestionSolver(store: store, retriever: Retriever(store, HashingEmbedder()), llm: llm)..examples = bank;
      final a = await solver.solve(parseQuestion('Bir havuzu A musluğu 10 saatte dolduruyor, B musluğu dolu havuzu 15 saatte '
          'boşaltıyor. İkisi birlikte açılırsa boş havuz kaç saatte dolar?\nA) 20\nB) 25\nC) 30\nD) 35\nE) 40'));
      expect(a.solution!.answer, 'C');
      expect(llm.prompts.first, contains('ÇÖZÜMLÜ BENZER ÖRNEK'));
      store.dispose();
    });
  });

  test('sayısal: denklemle bulunamazsa şıklardan gidilir (program her şıkkı dener)', () async {
    final store = IndexStore.open(':memory:');
    final llm = _Seq([
      'BİLİNMEYEN: x = sayı\nDENKLEM: 2*x = 2*x\nİSTENEN: x\nSONUÇ: bilinmiyor\nCEVAP: A',
      'BİLİNMEYEN: x = en büyük sayı\nDENKLEM: (x - 4) + (x - 2) + x = 78',
    ]);
    final solver = QuestionSolver(store: store, retriever: Retriever(store, HashingEmbedder()), llm: llm);
    final a = await solver.solve(parseQuestion('Ardışık üç çift sayının toplamı 78\'dir. Bu sayıların en büyüğü kaçtır?\n'
        'A) 24\nB) 28\nC) 26\nD) 30\nE) 32'));
    expect(llm.prompts, hasLength(2));
    expect(llm.prompts.last, contains('Şıklardan gideceğiz'));
    expect(a.solution!.answer, 'B');
    expect(a.solution!.explanation, contains('Şıklardan gidildi'));
    store.dispose();
  });

  test('sayısal: istenen değer x cinsindeyse şıklar geriye doğru denenir', () async {
    final store = IndexStore.open(':memory:');
    // Denklemin kökü taramada bulunmasa da şık değerlerinden geri çözülür: x^2 = 196 (x = 14), istenen 2x.
    final llm = _Seq(['BİLİNMEYEN: x = kenar\nDENKLEM: x^2 = 196\nİSTENEN: 2*x\nSONUÇ: 28\nCEVAP: C']);
    final solver = QuestionSolver(store: store, retriever: Retriever(store, HashingEmbedder()), llm: llm);
    final a = await solver.solve(parseQuestion('Alanı 196 cm² olan karenin bir kenarının 2 katı kaç cm\'dir?\n'
        'A) 24\nB) 26\nC) 28\nD) 30\nE) 32'));
    expect(a.solution!.answer, 'C');
    expect(llm.prompts, hasLength(1));
    store.dispose();
  });
}
