import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:egitim_asistani/camera/ocr_service.dart';
import 'package:egitim_asistani/rag/answerer.dart';
import 'package:egitim_asistani/rag/chunker.dart';
import 'package:egitim_asistani/rag/concepts.dart';
import 'package:egitim_asistani/rag/doc_ingest.dart';
import 'package:egitim_asistani/rag/embedder.dart';
import 'package:egitim_asistani/rag/index_store.dart';
import 'package:egitim_asistani/rag/llm_engine.dart';
import 'package:egitim_asistani/rag/question_parser.dart';
import 'package:egitim_asistani/rag/retriever.dart';
import 'package:egitim_asistani/rag/solver.dart';
import 'package:flutter_test/flutter_test.dart';

/// Hazır cevabı kelime kelime "üreten" sahte dil modeli.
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

const _page12 = '''ÜNİTE 3 FOTOSENTEZ
Fotosentez, yeşil bitkilerin güneş ışığını kullanarak karbondioksit ve sudan besin ürettiği süreçtir. Bu süreç kloroplastlarda gerçekleşir ve sonunda oksijen açığa çıkar.
Canlıların besin üretme sürecine fotosentez denir. Hücrenin dışını saran ince zara hücre zarı denir.
Osmanlı Devleti'nde, tımar sistemi uygulanmıştır.
Bu nedenle, fotosentez önemlidir.
Mitoz ise vücut hücrelerinde görülen bölünmedir.
Kloroplast: Fotosentezin gerçekleştiği organeldir.
Kazanımlar: Öğrenci fotosentezi açıklar.''';

const _page14 = '''Solunum nedir?
Solunum, besinlerin parçalanarak enerji elde edilmesidir. Solunum mitokondride gerçekleşir.
Hücre zarı seçici geçirgendir. Hücre zarı, madde alışverişini kontrol eder.''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Soru çözümleme', () {
    test('alt alta seçenekler', () {
      final q = parseQuestion('Yeşil bitkilerin ışık enerjisiyle besin üretmesine ne denir?\n'
          'A) Solunum\nB) Fotosentez\nC) Boşaltım\nD) Sindirim\nE) Dolaşım');
      expect(q.kind, QuestionKind.coktanSecmeli);
      expect(q.options.map((o) => o.letter).join(), 'ABCDE');
      expect(q.option('B')!.text, 'Fotosentez');
      expect(q.negative, isFalse);
    });

    test('tek satırda küçük harfli seçenekler ve olumsuz soru', () {
      final q = parseQuestion('Aşağıdakilerden hangisi fotosentezin özelliklerinden biri değildir? '
          'a) Kloroplastta gerçekleşir b) Işık enerjisi gerekir c) Oksijen açığa çıkar d) Mitokondride gerçekleşir');
      expect(q.options.length, 4);
      expect(q.option('D')!.text, 'Mitokondride gerçekleşir');
      expect(q.negative, isTrue);
    });

    test('sesli sorulan seçenekler ("be şıkkı")', () {
      final q = parseQuestion('Yukarıdaki tanım hangisine aittir a şıkkı mitoz be şıkkı mayoz ce şıkkı fotosentez de şıkkı solunum');
      expect(q.kind, QuestionKind.coktanSecmeli);
      expect(q.options.map((o) => o.text).toList(), ['mitoz', 'mayoz', 'fotosentez', 'solunum']);
    });

    test('öncüllü soru', () {
      final q = parseQuestion('Fotosentez ile ilgili,\nI. Kloroplastta gerçekleşir.\nII. Oksijen tüketilir.\n'
          'III. Işık enerjisi kullanılır.\nifadelerinden hangileri doğrudur?\n'
          'A) Yalnız I\nB) Yalnız II\nC) I ve III\nD) II ve III\nE) I, II ve III');
      expect(q.kind, QuestionKind.oncullu);
      expect(q.statements.length, 3);
      expect(q.optionStatements(q.option('C')!), {1, 3});
      expect(q.question, contains('hangileri'));
    });

    test('doğru/yanlış ve açık uçlu soru', () {
      final tf = parseQuestion('Fotosentez kloroplastta gerçekleşir. Doğru mu yanlış mı?');
      expect(tf.kind, QuestionKind.dogruYanlis);
      expect(tf.statements.single, contains('kloroplastta'));
      expect(parseQuestion('Fotosentez nedir?').kind, QuestionKind.acik);
    });

    test('sonraki soru numarası son seçeneğe karışmaz', () {
      final q = parseQuestion('Hangisi Atatürk ilkelerinden biri değildir?\nA) Cumhuriyetçilik\nB) Halkçılık\n'
          'C) Laiklik\nD) Saltanatçılık\nE) Milliyetçilik\n\n5. Sonraki soru metni');
      expect(q.option('E')!.text, 'Milliyetçilik');
      expect(q.negative, isTrue);
    });

    test('olumsuzluk sezgisi', () {
      expect(isNegativeQuestion('Hangisi ile ulaşılamaz?'), isTrue);
      expect(isNegativeQuestion('Hangisinde görülmez?'), isTrue);
      expect(isNegativeQuestion('Hangisi doğrudur?'), isFalse);
      expect(isNegativeQuestion('Divan şiirinde kullanılmayan nazım biçimi aşağıdakilerden hangisidir?'), isTrue);
      expect(isNegativeQuestion('Bu eserde hangi özellik kullanılmamıştır?'), isTrue);
      // Tırnak içindeki örnek cümle ve uzun tanımdaki olumsuzluk soruyu olumsuz yapmaz.
      expect(isNegativeQuestion('"Müşk-bâr âdem yanlarına varsa hazz-etmezler." cümlesi yapısına göre aşağıdakilerden hangisidir?'),
          isFalse);
      expect(
          isNegativeQuestion("Hayatı boyunca Bağdat'ta yaşayan, İstanbul'a hiç gelemeyen, Leyla vü Mecnun mesnevisiyle "
              'tanınan şair aşağıdakilerden hangisidir?'),
          isFalse);
    });

    test('gerçek sınav sorularında olumsuz kökler doğru sezilir', () {
      final lines = File('deneme/kullanici/sorular.jsonl').readAsLinesSync().where((l) => l.trim().isNotEmpty).toList();
      const negatives = {2, 6, 10, 14, 15, 18, 23, 24, 27, 31, 32};
      final wrong = <int>[];
      for (var i = 0; i < lines.length; i++) {
        final q = parseQuestion((jsonDecode(lines[i]) as Map<String, dynamic>)['soru'] as String);
        if (q.negative != negatives.contains(i + 1)) wrong.add(i + 1);
      }
      expect(wrong, isEmpty, reason: 'yanlış sezilen sorular: $wrong');
    });
  });

  group('Kitaptan öğrenme (kavramlar)', () {
    test('tanım kalıpları yakalanır, başlık ve zarflar karışmaz', () {
      final c = extractConcepts([const PageText(12, _page12), const PageText(14, _page14)]);
      final terms = c.map((x) => x.term.toLowerCase()).toSet();
      expect(terms, containsAll(['fotosentez', 'hücre zarı', 'mitoz', 'kloroplast', 'solunum']));
      expect(terms.any((t) => t.contains('osmanlı') || t.contains('nedenle') || t.contains('kazanım')), isFalse);
      final foto = c.firstWhere((x) => x.term == 'Fotosentez');
      expect(foto.definition, startsWith('Fotosentez, yeşil bitkilerin'));
      expect(foto.page, 12);
    });

    test('içindekiler, hitaplar, sayımlar ve olay cümleleri kavram sayılmaz', () {
      const toc = 'İÇİNDEKİLER\n'
          'Olgunluk Dönemi: Edebiyat-ı Cedîde Yılları (1896-1901)........ 23\n'
          'Metin Çözümlemeleri: Şiir.............. 92\n'
          'HAREZM TÜRKÇESİ GRAMERİ: SES VE ŞEKİL ÖZELLİKLERİ ........ 87\n'
          'Önsöz ............ 9';
      const body = 'Sevgili öğrenciler, bu kitap Türk dilinin tarihî dönemlerini anlatan bir kaynaktır.\n'
          'Türk boyları, tarihin en eski zamanlarından beri üç kıtaya yayılmış ve birçok devlet kurmuştur.\n'
          'Medeniyet, hürriyet, eşitlik gibi temalar öne çıkan konulardır.\n'
          'Nesir, duygu ve düşüncelerin ölçü ve uyak kullanılmadan anlatıldığı yazı türüdür.\n'
          'Mesnevi, her beyti kendi arasında kafiyeli uzun nazım şekli olarak tanımlanmıştır.';
      final c = extractConcepts([const PageText(5, toc), const PageText(21, body)]);
      final terms = c.map((x) => x.term).toList();
      expect(terms, containsAll(['Nesir', 'Mesnevi']));
      expect(
          terms.any((t) =>
              t.contains('Sevgili') ||
              t.contains('Türk boyları') ||
              t.contains('Medeniyet') ||
              t.contains('Olgunluk') ||
              t.contains('Metin') ||
              t.contains('HAREZM')),
          isFalse,
          reason: '$terms');
    });
  });

  group('Soru çözücü', () {
    late IndexStore store;
    late Retriever retriever;
    late DocumentPagesFixture fx;

    setUp(() async {
      store = IndexStore.open(':memory:');
      final embedder = HashingEmbedder();
      fx = await DocumentPagesFixture.load(store, embedder);
      retriever = Retriever(store, embedder);
    });

    tearDown(() => store.dispose());

    const defQuestion = 'Yeşil bitkilerin ışık enerjisini kullanarak karbondioksit ve sudan besin üretmesine ne denir?\n'
        'A) Solunum\nB) Fotosentez\nC) Boşaltım\nD) Sindirim';

    test('tanım sorusu: tanım bilgi bankasından bulunur (yapay zekasız)', () async {
      expect(fx.concepts, greaterThan(3));
      final solver = QuestionSolver(store: store, retriever: retriever);
      final a = await solver.solve(parseQuestion(defQuestion));
      expect(a.mode, AnswerMode.cozum);
      expect(a.solution!.answer, 'B');
      expect(a.lowConfidence, isTrue); // yapay zekasız tahmin
      expect(a.sources, isNotEmpty);
    });

    test('yapay zeka her şıkkı değerlendirir; cevap değerlendirmeden seçilir', () async {
      final llm = FakeLlm('A) YANLIŞ - Solunum besini parçalar.\nB) DOĞRU - Tanım fotosentezi anlatıyor [1].\n'
          'C) YANLIŞ - Boşaltım atık atmaktır.\nD) YANLIŞ - Sindirim besinleri parçalar.\nCEVAP: B');
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final spoken = <String>[];
      final a = await solver.solve(parseQuestion(defQuestion), onSpeak: spoken.add);
      final s = a.solution!;
      expect(s.byAi, isTrue);
      expect(s.answer, 'B');
      expect(s.options.where((v) => v.fits == false).length, 3);
      expect(s.explanation, contains('fotosentez'));
      expect(spoken.single, startsWith('Cevap be şıkkı'));
      // İstemde kitaptaki tanım ve seçenekler bulunur.
      final prompt = llm.lastTurns!.last.text;
      expect(prompt, contains('yeşil bitkilerin'));
      expect(prompt, contains('B) Fotosentez'));
    });

    test('olumsuz soruda uymayan şık seçilir (model son harfi karıştırsa da)', () async {
      final llm = FakeLlm('A) DOĞRU - kloroplastta olur.\nB) DOĞRU - ışık gerekir.\nC) DOĞRU - oksijen çıkar.\n'
          'D) YANLIŞ - fotosentez mitokondride değil kloroplastta olur.\nCEVAP: A');
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(parseQuestion('Aşağıdakilerden hangisi fotosentezin özelliklerinden biri değildir?\n'
          'A) Kloroplastta gerçekleşir\nB) Işık enerjisi gerekir\nC) Oksijen açığa çıkar\nD) Mitokondride gerçekleşir'));
      expect(a.solution!.answer, 'D');
      expect(a.speechText, contains('uymayan'));
    });

    test('öncüllü soruda doğru öncül kümesi seçenekle eşlenir', () async {
      final llm = FakeLlm('I) DOĞRU - kloroplastta olur.\nII) YANLIŞ - oksijen üretilir.\nIII) DOĞRU - ışık kullanılır.\nCEVAP: E');
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(parseQuestion('Fotosentez ile ilgili,\nI. Kloroplastta gerçekleşir.\n'
          'II. Oksijen tüketilir.\nIII. Işık enerjisi kullanılır.\nifadelerinden hangileri doğrudur?\n'
          'A) Yalnız I\nB) Yalnız II\nC) I ve III\nD) II ve III\nE) I, II ve III'));
      expect(a.solution!.answer, 'C');
    });

    test('doğru/yanlış sorusu kitaptan doğrulanır (yapay zekasız)', () async {
      final solver = QuestionSolver(store: store, retriever: retriever);
      final a = await solver.solve(parseQuestion('Fotosentez kloroplastlarda gerçekleşir. Doğru mu yanlış mı?'));
      expect(a.solution!.statements.single.fits, isTrue);
    });

    test('soru kökü kitaptaki tanımla örtüşürse kitap esas alınır', () async {
      final llm = FakeLlm('A) Solunum: DOĞRU - x\nB) Fotosentez: YANLIŞ - y\nC) Boşaltım: YANLIŞ - z\n'
          'D) Sindirim: YANLIŞ - w\nCEVAP: A');
      final solver = QuestionSolver(store: store, retriever: retriever, llm: llm);
      final a = await solver.solve(parseQuestion(
          'Yeşil bitkilerin güneş ışığını kullanarak karbondioksit ve sudan besin ürettiği süreç hangisidir?\n'
          'A) Solunum\nB) Fotosentez\nC) Boşaltım\nD) Sindirim'));
      expect(a.solution!.answer, 'B');
      expect(a.note, contains('kitaptaki tanımla'));
    });

    test('düzeltmeden öğrenir: aynı soru öğretilen cevapla gelir', () async {
      final q = parseQuestion('Hangisi bir organeldir?\nA) Doku\nB) Kloroplast\nC) Organ');
      store.addChunks(store.notesDocumentId(), [
        (
          page: 1,
          heading: 'Düzeltme',
          text: QuestionSolver.noteFor(q, 'B', explanation: 'Kloroplast hücredeki bir organeldir.'),
          vector: Float32List(HashingEmbedder().dim),
        ),
      ]);
      // Seçeneklerin sırası değişse bile metne göre bulunur.
      final shuffled = parseQuestion('Hangisi bir organeldir?\nA) Kloroplast\nB) Organ\nC) Doku');
      final solver = QuestionSolver(store: store, retriever: retriever, llm: FakeLlm('CEVAP: C'));
      final a = await solver.solve(shuffled);
      expect(a.solution!.fromNotes, isTrue);
      expect(a.solution!.answer, 'A');
      expect(a.solution!.explanation, contains('organel'));
    });

    test('kitap hemen eklenir, anlam vektörleri arka planda hesaplanır', () async {
      final dir = Directory.systemTemp.createTempSync('ekle');
      final f = File('${dir.path}/kitap.txt')..writeAsStringSync('$_page12\n\f$_page14');
      final ing = DocumentIngestor(store: store, embedder: HashingEmbedder(), ocr: OcrService(), docsDir: dir.path)
        ..deferEmbeddings = true;
      String? error;
      await for (final p in ing.ingest(f.path, 'Biyoloji 10', ext: 'txt')) {
        error ??= p.error;
      }
      expect(error, isNull);
      expect(store.pendingEmbeddings, greaterThan(0));
      expect(await ing.embedPending(), greaterThan(0));
      expect(store.pendingEmbeddings, 0);
    });

    test('anlam modeli bellek azlığından açılmazsa parçalar boş vektörle kalıcı kaydedilmez, bekleyen kalır', () async {
      final dir = Directory.systemTemp.createTempSync('ertele');
      final f = File('${dir.path}/kitap.txt')..writeAsStringSync('$_page12\n\f$_page14');
      final emb = _ErteleyenEmbedder();
      final ing = DocumentIngestor(store: store, embedder: emb, ocr: OcrService(), docsDir: dir.path)..deferEmbeddings = true;
      await for (final _ in ing.ingest(f.path, 'Biyoloji 10', ext: 'txt')) {}
      final pending = store.pendingEmbeddings;
      expect(pending, greaterThan(0));
      emb.refuse = true;
      expect(await ing.embedPending(), 0); // döngüye girmeden durur
      expect(store.pendingEmbeddings, pending);
      await ing.teach(text: 'Ribozom protein sentezler.', heading: 'Düzeltme'); // hata vermez, sonra vektörlenir
      expect(store.pendingEmbeddings, pending + 1);
      emb.refuse = false;
      expect(await ing.embedPending(), pending + 1);
      expect(store.pendingEmbeddings, 0);
      // arama da anlam modeli açılamazken kelime eşleşmesiyle çalışır
      emb.refuse = true;
      final r = Retriever(store, emb);
      expect(await r.search('Ribozom ne yapar?'), isNotNull);
    });

    test('tanım sorusu ("nedir") bilgi bankasındaki tanımla cevaplanır', () async {
      final answerer = Answerer(retriever: retriever);
      final a = await answerer.answer('Mitoz nedir?');
      expect(a.mode, AnswerMode.alinti);
      expect(a.quote, contains('vücut hücrelerinde'));
    });
  });

  group('Model çıktısı ayrıştırma', () {
    test('kalın yazılı, tek satırlık değerlendirme', () {
      final v = QuestionSolver.parseVerdicts(
          '**A)** **Doğru** – kloroplastta. **B)** Doğru – ışık. **C)** Doğru. **D)** Yanlış – mitokondri değil. Cevap: D şıkkı',
          ['A', 'B', 'C', 'D']);
      expect(v['A']!.fits, isTrue);
      expect(v['D']!.fits, isFalse);
      expect(v['D']!.reason, contains('mitokondri'));
    });

    test('seçenekler önce aynen yazılsa da karar okunur', () {
      final v = QuestionSolver.parseVerdicts('A) Solunum\nB) Fotosentez\n\nA) YANLIŞ - x\nB) DOĞRU - y\nCEVAP: B', ['A', 'B']);
      expect(v['A']!.fits, isFalse);
      expect(v['B']!.fits, isTrue);
    });

    test('şablon kopyalanırsa karar yok sayılır; "uygun değil" olumsuzdur', () {
      expect(QuestionSolver.verdictOf('DOĞRU ya da YANLIŞ - kısa gerekçe').fits, isNull);
      expect(QuestionSolver.verdictOf('Uygun değil, çünkü …').fits, isFalse);
      expect(QuestionSolver.verdictOf('YANLIŞ: oksijen üretilir').reason, 'oksijen üretilir');
    });

    test('biçim kuralı (GBNF) satır başlarını ve cevabı zorlar', () {
      final g = QuestionSolver.buildGrammar(['A', 'B'], ['Solunum', 'Fotosentez'], answerLetters: ['A', 'B']);
      expect(g, contains('l0 ::= "A) Solunum: " r " | " v "\\n"'));
      expect(g, contains('ans ::= "CEVAP: " ("A" | "B")'));
      expect(QuestionSolver.lineHead('Bir: iki üç dört beş altı yedi sekiz'), 'Bir iki üç dört beş altı…');
      final v = QuestionSolver.parseVerdicts('A) Solunum: YANLIŞ - besin parçalar\nB) Fotosentez: DOĞRU - tanım\nCEVAP: B',
          ['A', 'B'], heads: {'A': 'Solunum', 'B': 'Fotosentez'});
      expect(v['A']!.fits, isFalse);
      expect(v['B']!.reason, 'tanım');
      // Gerekçe önce, karar sonra: gerekçedeki "doğru" kelimesi kararı etkilemez.
      final r = QuestionSolver.parseVerdicts(
          'A) Solunum: besini parçalar, doğru tanım değil | YANLIŞ\nB) Fotosentez: tanım bunu anlatır | DOĞRU\nCEVAP: B',
          ['A', 'B'],
          heads: {'A': 'Solunum', 'B': 'Fotosentez'});
      expect(r['A']!.fits, isFalse);
      expect(r['A']!.reason, 'besini parçalar, doğru tanım değil');
      expect(r['B']!.fits, isTrue);
    });

    test('son cevap harfi', () {
      expect(QuestionSolver.finalLetter('…\nCEVAP: C'), 'C');
      expect(QuestionSolver.finalLetter('Doğru cevap B şıkkıdır.'), 'B');
      expect(QuestionSolver.finalLetter('Cevap bulunamadı'), isNull);
    });
  });
}

/// Örnek ders kitabı: iki sayfa parçalara bölünür, dizine ve bilgi
/// bankasına yazılır (uygulamadaki belge ekleme hattı gibi).
class DocumentPagesFixture {
  DocumentPagesFixture(this.concepts);
  final int concepts;

  static Future<DocumentPagesFixture> load(IndexStore store, Embedder embedder) async {
    final pages = [const PageText(12, _page12), const PageText(14, _page14)];
    final docId = store.addDocument('Biyoloji 9', '/yok.pdf');
    final items = <({int page, String heading, String text, Float32List vector})>[];
    for (final d in chunkPages(pages)) {
      items.add((
        page: d.page,
        heading: d.heading,
        text: d.text,
        vector: await embedder.embedDocument(title: d.heading, text: d.text),
      ));
    }
    store.addChunks(docId, items);
    final concepts = extractConcepts(pages);
    store.setConcepts(docId, [
      for (final c in concepts) (term: c.term, definition: c.definition, page: c.page, kind: c.kind),
    ]);
    store.setDocumentStatus(docId, 'ready', pages: 14);
    return DocumentPagesFixture(store.conceptCount());
  }
}

/// Anlam modelinin bellek azlığından açılamamasını taklit eder ([EmbedderDeferred]).
class _ErteleyenEmbedder implements Embedder {
  final _inner = HashingEmbedder();
  var refuse = false;

  @override
  String get id => _inner.id;

  @override
  int get dim => _inner.dim;

  @override
  double get strongMatchThreshold => _inner.strongMatchThreshold;

  @override
  Future<Float32List> embedDocument({required String title, required String text}) =>
      refuse ? Future.error(const EmbedderDeferred()) : _inner.embedDocument(title: title, text: text);

  @override
  Future<Float32List> embedQuery(String query) =>
      refuse ? Future.error(const EmbedderDeferred()) : _inner.embedQuery(query);
}
