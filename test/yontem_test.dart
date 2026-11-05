import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/rag/embedder.dart';
import 'package:egitim_asistani/rag/exam_domain.dart';
import 'package:egitim_asistani/rag/exam_methods.dart';
import 'package:egitim_asistani/rag/index_store.dart';
import 'package:egitim_asistani/rag/llm_engine.dart';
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
}
