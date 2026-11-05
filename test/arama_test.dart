import 'dart:typed_data';

import 'package:egitim_asistani/rag/answerer.dart';
import 'package:egitim_asistani/rag/embedder.dart';
import 'package:egitim_asistani/rag/index_store.dart';
import 'package:egitim_asistani/rag/llm_engine.dart';
import 'package:egitim_asistani/rag/retriever.dart';
import 'package:flutter_test/flutter_test.dart';

/// Testte gerçek model yerine kullanılan, hazır cevabı kelime kelime
/// "üreten" sahte dil modeli.
class FakeLlm implements LlmEngine {
  FakeLlm(this.reply);
  final String reply;
  List<ChatTurn>? lastTurns;

  @override
  String get name => 'Sahte model';

  @override
  Future<void> warmUp() async {}

  @override
  Stream<String> chat(
    List<ChatTurn> turns, {
    int maxTokens = 256,
    double temperature = 0.3,
    int thinkBudget = 0,
    void Function(String thought)? onThinking,
    String? grammar,
  }) async* {
    lastTurns = turns;
    for (final w in reply.split(' ')) {
      yield '$w ';
    }
  }

  @override
  void cancel() {}

  @override
  Future<void> release() async {}
}

/// Arama + cevap hattının uçtan uca testi (bellekte SQLite).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late IndexStore store;
  late Answerer answerer;

  setUp(() async {
    store = IndexStore.open(':memory:');
    final embedder = HashingEmbedder();
    final docId = store.addDocument('Biyoloji 9', '/yok.pdf');
    final chunks = [
      (
        page: 12,
        heading: 'ÜNİTE 3 FOTOSENTEZ',
        text: 'Fotosentez, yeşil bitkilerin güneş ışığını kullanarak karbondioksit ve sudan besin '
            'ürettiği süreçtir. Bu süreç kloroplastlarda gerçekleşir ve sonunda oksijen açığa çıkar.',
      ),
      (
        page: 20,
        heading: 'ÜNİTE 4 HÜCRE',
        text: 'Hücre zarı seçici geçirgendir. Hücre zarının yapısında yağlar ve proteinler bulunur.',
      ),
    ];
    final items = <({int page, String heading, String text, Float32List vector})>[];
    for (final c in chunks) {
      items.add((
        page: c.page,
        heading: c.heading,
        text: c.text,
        vector: await embedder.embedDocument(title: c.heading, text: c.text),
      ));
    }
    store.addChunks(docId, items);
    store.setDocumentStatus(docId, 'ready', pages: 30);
    answerer = Answerer(retriever: Retriever(store, embedder));
  });

  tearDown(() => store.dispose());

  group('Yapay zekasız (alıntı)', () {
    test('konuşma tanıma hatalı soru düzeltilip belgeden cevaplanır', () async {
      final a = await answerer.answer('Foto Centez nedir');
      expect(a.mode, AnswerMode.alinti);
      expect(a.searchedFor, 'fotosentez nedir');
      expect(a.displayText, contains('Fotosentez'));
      expect(a.sources.single.chunk.page, 12);
    });

    test('ilgili cümle seçilir', () async {
      final a = await answerer.answer('Hücre zarı nasıldır?');
      expect(a.mode, AnswerMode.alinti);
      expect(a.displayText, contains('seçici geçirgendir'));
      expect(a.sources.single.chunk.page, 20);
    });

    test('selam ve saat soruları kitaplarda aranmaz', () async {
      final a = await answerer.answer('Merhaba, nasılsın?');
      expect(a.mode, AnswerMode.sohbet);
      expect(a.sources, isEmpty);
      expect(a.displayText, contains('Merhaba'));
      final t = await answerer.answer('Saat kaç?');
      expect(a.mode, AnswerMode.sohbet);
      expect(t.displayText, startsWith('Saat '));
    });

    test('belgede olmayan konu için uydurmaz', () async {
      final a = await answerer.answer('Deprem nasıl oluşur?');
      expect(a.mode, AnswerMode.bulunamadi);
      expect(a.sources, isEmpty);
    });

    test('kısa devam sorusu önceki sorunun konusuyla aranır', () async {
      final a = await answerer.answer('Peki nerede?', previousQuestion: 'Fotosentez nedir?');
      expect(a.mode, AnswerMode.alinti);
      expect(a.sources.single.chunk.page, 12);
    });
  });

  group('Yapay zeka (sahte model ile)', () {
    test('belgeye dayanan cümleler doğrulanır ve sesli okunur, uydurma cümle okunmaz', () async {
      final llm = FakeLlm('Fotosentez kloroplastlarda gerçekleşir [K1]. Bu süreçte oksijen açığa çıkar [K1]. '
          'Ay peyniri yeşil renktedir.');
      answerer.llm = llm;
      final spoken = <String>[];
      final updates = <Answer>[];
      final a = await answerer.answer(
        'Fotosentez nerede gerçekleşir?',
        onSpeak: spoken.add,
        onUpdate: updates.add,
      );
      expect(a.mode, AnswerMode.uretken);
      expect(a.generating, isFalse);
      expect(a.sentences.length, 3);
      expect(a.sentences.where((s) => s.verified).length, 2);
      expect(a.sentences.last.verified, isFalse);
      expect(spoken, ['Fotosentez kloroplastlarda gerçekleşir [K1].', 'Bu süreçte oksijen açığa çıkar [K1].']);
      expect(a.sources.first.chunk.page, 12);
      expect(a.displayText, isNot(contains('peyniri')));
      // İlk güncelleme: yapay zeka yazarken alıntı hemen gösterilir.
      expect(updates.first.mode, AnswerMode.alinti);
      expect(updates.first.generating, isTrue);
      // Modele kaynaklar ve soru gönderildi.
      expect(llm.lastTurns!.first.role, TurnRole.system);
      expect(llm.lastTurns!.last.text, contains('KAYNAKLAR'));
      expect(llm.lastTurns!.last.text, contains('[K1]'));
    });

    test('model tamamen uydurursa güvenli alıntıya dönülür', () async {
      answerer.llm = FakeLlm('Ay peyniri yeşil renktedir. Mars çikolatadan yapılmış büyük bir gezegendir.');
      final spoken = <String>[];
      final a = await answerer.answer('Fotosentez nerede gerçekleşir?', onSpeak: spoken.add);
      expect(a.mode, AnswerMode.alinti);
      expect(a.lowConfidence, isTrue);
      expect(spoken.single, contains('sayfasında şöyle yazıyor'));
    });

    test('model "belgede yok" derse alıntı gösterilir', () async {
      answerer.llm = FakeLlm('Bu bilgi dokümanlarda yok.');
      final a = await answerer.answer('Fotosentez nerede gerçekleşir?');
      expect(a.mode, AnswerMode.alinti);
      expect(a.lowConfidence, isTrue);
    });

    test('belgede yoksa ve izin verildiyse genel bilgiyle, etiketli cevaplar', () async {
      answerer.llm = FakeLlm('Depremler yer kabuğundaki ani kırılmalarla oluşur.');
      final spoken = <String>[];
      final a = await answerer.answer('Deprem nasıl oluşur?', generalKnowledge: true, onSpeak: spoken.add);
      expect(a.mode, AnswerMode.genel);
      expect(a.note, contains('geçmiyor'));
      expect(a.sentences.single.text, contains('Depremler'));
      expect(spoken.first, contains('Genel bilgime göre'));
    });

    test('genel bilgi kapalıysa belgede olmayan soruya model çalıştırılmaz', () async {
      final llm = FakeLlm('Uydurma cevap.');
      answerer.llm = llm;
      final a = await answerer.answer('Deprem nasıl oluşur?');
      expect(a.mode, AnswerMode.bulunamadi);
      expect(llm.lastTurns, isNull);
    });

    test('yapay zeka kapalıysa model çalıştırılmaz', () async {
      final llm = FakeLlm('Fotosentez kloroplastlarda gerçekleşir.');
      answerer.llm = llm;
      final a = await answerer.answer('Fotosentez nerede gerçekleşir?', useAi: false);
      expect(a.mode, AnswerMode.alinti);
      expect(llm.lastTurns, isNull);
    });
  });

  group('Yardımcılar', () {
    test('cümle doğrulama', () {
      final pool = {'fotosen', 'klorop', 'gercekl', 'oksij'};
      expect(Answerer.isSupported('Fotosentez kloroplastlarda gerçekleşir.', pool), isTrue);
      expect(Answerer.isSupported('Ay peyniri yeşil renktedir ve uzaydadır.', pool), isFalse);
      expect(Answerer.isSupported('Evet.', pool), isTrue);
    });

    test('model biçim işaretleri temizlenir', () {
      expect(Answerer.cleanModelSentence('- **Fotosentez** önemlidir.'), 'Fotosentez önemlidir.');
      expect(Answerer.cleanModelSentence('3. ünitede anlatılır.'), '3. ünitede anlatılır.');
    });
  });
}
