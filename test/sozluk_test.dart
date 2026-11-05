import 'dart:typed_data';

import 'package:egitim_asistani/rag/answerer.dart';
import 'package:egitim_asistani/rag/dictionary.dart';
import 'package:egitim_asistani/rag/embedder.dart';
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
    yield reply;
  }

  @override
  void cancel() {}
  @override
  Future<void> release() async {}
}

const _entries = {
  'precipitate': 'precipitate: Türkçe: (isim) çökelti · (fiil) bir olayın meydana gelmesini hızlandırmak. '
      'İngilizce: (fiil) bring about abruptly · (sıfat) done with very great haste. Eş anlamlılar: hasty, precipitant.',
  'undermine': 'undermine: İngilizce: (fiil) destroy property or hinder normal operations. '
      'Eş anlamlılar: sabotage, subvert.',
  'alleviate': 'alleviate: Türkçe: (fiil) hafifletmek. İngilizce: (fiil) provide physical relief, as from pain.',
  'study': 'study: Türkçe: (isim) çalışma · (fiil) okumak. İngilizce: (fiil) be a student; consider in detail.',
  'come up with': 'come up with: İngilizce: (fiil) bring forth, usually something desirable. Eş anlamlılar: provide.',
  'atom': 'atom: Türkçe: (isim) atom. İngilizce: (isim) the smallest component of an element.',
};

Future<IndexStore> _store(String label, Map<String, String> docs) async {
  final store = IndexStore.open(':memory:', label: label);
  final embedder = HashingEmbedder();
  for (final MapEntry(:key, :value) in docs.entries) {
    final id = store.addDocument(key, '');
    final Float32List v = await embedder.embedDocument(title: key, text: value);
    store.addChunks(id, [(page: 0, heading: '', text: value, vector: v)]);
    store.setDocumentStatus(id, 'ready', pages: 1);
  }
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Sözlük sorusu tanıma', () {
    test('Türkçe ve İngilizce kelime anlamı soruları', () {
      expect(dictionaryQuery('precipitate ne demek?')?.word, 'precipitate');
      expect(dictionaryQuery('precipitate ne demek?')?.explicit, isFalse);
      expect(dictionaryQuery('Meticulous kelimesinin anlamı nedir?')?.word, 'Meticulous');
      expect(dictionaryQuery('Meticulous kelimesinin anlamı nedir?')?.explicit, isTrue);
      expect(dictionaryQuery('give up ne anlama gelir')?.word, 'give up');
      expect(dictionaryQuery('"undermine" ne demek')?.explicit, isTrue);
      expect(dictionaryQuery('undermine türkçesi nedir')?.explicit, isTrue);
      expect(dictionaryQuery("What does 'undermine' mean?")?.word, 'undermine');
      expect(dictionaryQuery('define come up with')?.word, 'come up with');
    });

    test('kelime anlamı sorusu olmayanlar sözlüğe gitmez', () {
      expect(dictionaryQuery('Fotosentez nedir?'), isNull);
      expect(dictionaryQuery('Yunus Emre kimdir?'), isNull);
      expect(dictionaryQuery('Hücre zarının görevi ne demektir, açıklar mısın?'), isNull);
      expect(dictionaryQuery('Çökelti ne demek?'), isNull); // Türkçe harf: İngilizce kelime değil
    });
  });

  group('Sözlükte arama', () {
    late IndexStore dict;
    setUp(() async => dict = await _store('Sözlük', _entries));
    tearDown(() => dict.dispose());

    test('çekimli hâller kök hâle getirilerek bulunur', () {
      expect(lookupWord(dict, 'Precipitated').single.docTitle, 'precipitate');
      expect(lookupWord(dict, 'undermining').single.docTitle, 'undermine');
      expect(lookupWord(dict, 'studies').single.docTitle, 'study');
      expect(lookupWord(dict, 'alleviates').single.docTitle, 'alleviate');
      expect(lookupWord(dict, 'came up with'), isEmpty); // düzensiz fiil bilinmez
      expect(lookupWord(dict, 'coming up with').single.docTitle, 'come up with');
      expect(lookupWord(dict, 'nonexistentword'), isEmpty);
    });

    test('İngilizce kısım ve seslendirme metni', () {
      expect(englishPart(_entries['precipitate']!), startsWith('(v.) bring about abruptly'));
      expect(englishPart(_entries['precipitate']!), contains('Synonyms: hasty'));
      expect(dictionarySpeech(_entries['precipitate']!),
          'precipitate kelimesinin Türkçe anlamı: (isim) çökelti. (fiil) bir olayın meydana gelmesini hızlandırmak.');
      expect(dictionarySpeech(_entries['undermine']!), _entries['undermine']);
      expect(isCognate(_entries['atom']!, 'atom'), isTrue);
      expect(isCognate(_entries['precipitate']!, 'precipitate'), isFalse);
    });
  });

  group('Cevaplama', () {
    late IndexStore books;
    late IndexStore dict;
    late Answerer answerer;

    setUp(() async {
      books = await _store('', {
        'Kimya 9': 'Atom, bir elementin özelliklerini taşıyan en küçük yapı taşıdır. Atomun merkezinde çekirdek bulunur.',
      });
      dict = await _store('Sözlük', _entries);
      answerer = Answerer(retriever: Retriever(books, HashingEmbedder()))..dictionary = () => dict;
    });
    tearDown(() {
      books.dispose();
      dict.dispose();
    });

    test('"precipitate ne demek" sözlük maddesiyle cevaplanır ve Türkçe anlamı okunur', () async {
      String? spoken;
      final a = await answerer.answer('precipitate ne demek?', useAi: false, onSpeak: (t) => spoken = t);
      expect(a.mode, AnswerMode.alinti);
      expect(a.sources.single.chunk.sourceLabel, 'Sözlük · precipitate');
      expect(a.quote, contains('çökelti'));
      expect(spoken, startsWith('precipitate kelimesinin Türkçe anlamı'));
      expect(spoken, isNot(contains('bring about')));
    });

    test('kitapta geçen ya da Türkçede de aynı olan kelimeyi kitap cevaplar', () async {
      final a = await answerer.answer('atom ne demek?', useAi: false);
      expect(a.sources, isNotEmpty);
      expect(a.sources.first.chunk.docTitle, 'Kimya 9');
    });

    test('açık soru ("Türkçesi nedir") her zaman sözlüğe gider', () async {
      final a = await answerer.answer('atom türkçesi nedir?', useAi: false);
      expect(a.sources.single.chunk.library, 'Sözlük');
    });

    test('İngilizce kelime sorusunda seçeneklerin tanımları modele verilir', () async {
      final llm = _Llm('A) alleviated: relief | YANLIŞ\nB) precipitated: abruptly | DOĞRU\nC) undermined: x | YANLIŞ\nCEVAP: B');
      final solver = QuestionSolver(store: books, retriever: Retriever(books, HashingEmbedder()), llm: llm)
        ..dictionary = () => dict;
      final a = await solver.solve(parseQuestion('The crisis was ---- by a series of unexpected events.\n'
          'A) alleviated\nB) precipitated\nC) undermined'));
      expect(a.solution!.answer, 'B');
      final prompt = llm.turns!.last.text;
      expect(prompt, contains('DICTIONARY'));
      expect(prompt, contains('- precipitated: (v.) bring about abruptly'));
      expect(prompt, contains('- undermined: (v.) destroy property'));
    });

    test('uzun seçeneklerde (çeviri) sözlük ipucu eklenmez', () async {
      final llm = _Llm('A) x: y | DOĞRU\nB) x: y | YANLIŞ\nCEVAP: A');
      final solver = QuestionSolver(store: books, retriever: Retriever(books, HashingEmbedder()), llm: llm)
        ..dictionary = () => dict;
      await solver.solve(parseQuestion('Which of the following is the closest in meaning to the sentence?\n'
          'A) The study was undermined by the lack of funding for the project.\n'
          'B) The project was finished thanks to the generous funding it received.'));
      expect(llm.turns!.last.text, isNot(contains('DICTIONARY')));
    });
  });
}
