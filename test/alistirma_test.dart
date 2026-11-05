import 'package:egitim_asistani/rag/embedder.dart';
import 'package:egitim_asistani/rag/index_store.dart';
import 'package:egitim_asistani/rag/llm_engine.dart';
import 'package:egitim_asistani/rag/mistakes.dart';
import 'package:egitim_asistani/rag/practice.dart';
import 'package:egitim_asistani/rag/retriever.dart';
import 'package:egitim_asistani/rag/solver.dart';
import 'package:flutter_test/flutter_test.dart';

class _Seq implements LlmEngine {
  _Seq(this.replies);
  final List<String> replies;
  int calls = 0;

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
    final r = replies[calls.clamp(0, replies.length - 1)];
    calls++;
    for (final line in r.split('\n')) {
      yield '$line\n';
    }
  }

  @override
  void cancel() {}
  @override
  Future<void> release() async {}
}

const _book = '''
DENEME SINAVI 1

1. The plan failed; ----, the team did not give up.
A) nevertheless
B) therefore
C) for instance
D) similarly
E) moreover

2. Bir sayının 3 katının 4 fazlası 19'dur. Bu sayı kaçtır?
A) 3
B) 4
C) 5
D) 6
E) 7
Cevap: C

3) Aşağıdakilerden hangisi bir asal sayıdır?
A) 4
B) 6
C) 9
D) 11
E) 15

CEVAP ANAHTARI
1-A   2-C   3-D
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cevap anahtarlı test metni ayrıştırılır (satır içi cevap ve sondaki anahtar)', () {
    final items = parsePractice(_book);
    expect(items.map((i) => i.number), [1, 2, 3]);
    expect(items.map((i) => i.key), ['A', 'C', 'D']);
    expect(items[1].text, isNot(contains('Cevap:')));
    expect(items[0].parsed.options, hasLength(5));
  });

  test('JSON satırları da okunur', () {
    final items = parsePractice('{"soru": "x?\\nA) 1\\nB) 2\\nC) 3\\nD) 4\\nE) 5", "cevap": "B"}\n'
        '{"soru": "y?\\nA) 1\\nB) 2\\nC) 3\\nD) 4\\nE) 5", "cevap": "E"}');
    expect(items.map((i) => i.key), ['B', 'E']);
  });

  test('anahtarı olmayan ya da seçeneği eksik soru alınmaz', () {
    expect(parsePractice('1. Soru?\nA) a\nB) b\nC) c\nD) d\nE) e\n'), isEmpty);
    expect(parsePractice('1. Soru?\nA) a\nB) b\nCevap: A\n'), isEmpty);
  });

  test('alıştırma: yanlışın nedeni çıkarılıp hata defterine yazılır', () async {
    final store = IndexStore.open(':memory:');
    final embedder = HashingEmbedder();
    final llm = _Seq([
      // 1. soru: model yanlış (B) der, sonra doğru cevabın nedenini açıklar
      'A) nevertheless: no | YANLIŞ\nB) therefore: result | DOĞRU\nC) for instance: no | YANLIŞ\n'
          'D) similarly: no | YANLIŞ\nE) moreover: no | YANLIŞ\nCEVAP: B',
      'AÇIKLAMA: Plan başarısız oldu ama ekip pes etmedi: zıtlık var, bu yüzden nevertheless.',
    ]);
    final solver = QuestionSolver(store: store, retriever: Retriever(store, embedder), llm: llm);
    final runner = PracticeRunner(
      solver: solver,
      teach: ({required String text, required String heading}) async {
        final id = store.notesDocumentId();
        store.addChunks(id, [(page: 1, heading: heading, text: text, vector: await embedder.embedDocument(title: heading, text: text))]);
      },
    );
    final outcomes = await runner.run(parsePractice(_book).take(1).toList()).toList();
    expect(outcomes.single.correct, isFalse);
    expect(outcomes.single.given, 'B');
    expect(outcomes.single.learned, isTrue);
    final m = listMistakes(store).single;
    expect(m.correct, 'A');
    expect(m.wrong, 'B');
    expect(m.explanation, contains('zıtlık'));
    store.dispose();
  });
}
