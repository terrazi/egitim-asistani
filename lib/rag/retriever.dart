import '../core/turkish_text.dart';
import 'embedder.dart';
import 'index_store.dart';
import 'query_corrector.dart';

class Hit {
  const Hit({required this.chunk, required this.fused, required this.cosine, required this.keywordTerms});
  final ChunkRow chunk;
  final double fused; // RRF skoru
  final double cosine; // vektör benzerliği (yoksa 0)
  final int keywordTerms; // FTS'te eşleşen kök sayısı (yoksa 0)
}

class RetrievalResult {
  const RetrievalResult(this.hits, {required this.strong, required this.query, required this.corrected});
  final List<Hit> hits;

  /// Eşik kapısı: false ise "dokümanlarda yok" denir, uydurma yapılmaz.
  final bool strong;

  /// Aramada kullanılan (katlanmış, düzeltilmiş) sorgu.
  final String query;

  /// Sorgu, doküman kelimeleriyle düzeltildi mi?
  final bool corrected;
}

/// Hibrit arama: FTS5 (BM25) + vektör, Reciprocal Rank Fusion ile birleşir.
/// Sorgu önce doküman sözlüğüyle düzeltilir (konuşma tanıma hatalarına karşı).
class Retriever {
  Retriever(this.store, this.embedder);

  final IndexStore store;
  final Embedder embedder;

  /// Açık hazır kütüphaneler, öncelik sırasıyla (MEB, Vikipedi…). Kullanıcının
  /// kitaplarında güçlü sonuç yoksa sırayla bunlarda aranır.
  List<IndexStore> Function() libraries = () => const [];

  static const int _rrfK = 60;

  Map<String, int>? _vocabRef;
  QueryCorrector? _corrector;

  QueryCorrector _correctorFor(Map<String, int> vocab) {
    final c = _corrector;
    if (c != null && identical(_vocabRef, vocab)) return c;
    _vocabRef = vocab;
    return _corrector = QueryCorrector(vocab);
  }

  /// [previousQuestion]: sohbette bir önceki soru. "Peki neden?" gibi kısa
  /// devam sorularında arama önceki sorunun konusuyla birlikte yapılır.
  Future<RetrievalResult> search(String question, {int topK = 5, String? previousQuestion}) async {
    final followUp = previousQuestion != null && trContentTokens(question).length < 3;
    final corrector = _correctorFor(store.vocabulary());
    final mainTokens = corrector.correctTokens(trTokens(question));
    final prevTokens = followUp ? corrector.correctTokens(trTokens(previousQuestion)) : const <String>[];
    final query = [...prevTokens, ...mainTokens].join(' ');
    final changed = followUp || mainTokens.join(' ') != trTokens(question).join(' ');

    final kw = store.keywordSearch(query, limit: 20);
    // Vektörler yalnızca aynı motorla üretildiyse karşılaştırılabilir.
    final indexedWith = store.getMeta('embedder');
    final useVectors = indexedWith == null || indexedWith == embedder.id;
    // Karma vektörleyici yazım benzerliğine baktığı için düzeltilmiş sorguyu,
    // anlam modeli ise doğal cümleyi daha iyi anlar.
    final vectorQuery = embedder.id.startsWith('hashing') ? query : _naturalQuery(question, previousQuestion);
    var vec = const <({int id, double score})>[];
    if (useVectors) {
      try {
        vec = store.vectorSearch(await embedder.embedQuery(vectorQuery), limit: 20);
      } catch (_) {
        // anlam modeli yüklenemedi / yüklenmedi (bellek az): kelime eşleşmesiyle devam edilir
      }
    }

    final fused = <int, double>{};
    for (var i = 0; i < kw.length; i++) {
      fused.update(kw[i].id, (s) => s + 1 / (_rrfK + i + 1), ifAbsent: () => 1 / (_rrfK + i + 1));
    }
    for (var i = 0; i < vec.length; i++) {
      fused.update(vec[i].id, (s) => s + 1 / (_rrfK + i + 1), ifAbsent: () => 1 / (_rrfK + i + 1));
    }
    final ranked = fused.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topIds = ranked.take(topK).map((e) => e.key).toList();
    final chunks = store.getChunks(topIds);

    final cosById = {for (final v in vec) v.id: v.score};
    final kwById = {for (final k in kw) k.id: k.matchedTerms};
    final hits = [
      for (final c in chunks)
        Hit(
          chunk: c,
          fused: fused[c.id]!,
          cosine: cosById[c.id] ?? 0,
          keywordTerms: kwById[c.id] ?? 0,
        ),
    ];

    // Eşik kapısı: sorudaki içerik köklerinin en az yarısı (ve en az 2'si)
    // bir parçada geçiyorsa VEYA vektör benzerliği eşiği aşıyorsa güçlü say.
    // Devam sorusunda konu önceki sorudan gelir; eşik ona göre hesaplanır.
    final gate = followUp ? prevTokens.join(' ') : query;
    final qTerms = trContentTokens(gate).map(trStem).toSet().length;
    final needTerms = qTerms <= 2 ? qTerms : (qTerms / 2).ceil().clamp(2, qTerms).toInt();
    final strong = hits.any((h) =>
        (needTerms > 0 && h.keywordTerms >= needTerms) ||
        h.cosine >= embedder.strongMatchThreshold);

    if (!strong) {
      final fromLibrary = _searchLibraries(question, previousQuestion, followUp, topK);
      if (fromLibrary != null) return fromLibrary;
    }
    return RetrievalResult(hits, strong: strong, query: query, corrected: changed);
  }

  /// Kitaplarda bulunamayanı hazır kütüphanelerde arar (kelime araması).
  /// Sorgu kitap sözlüğüyle düzeltilmez: kitapta olmayan bir ad, kitaptaki
  /// benzer bir kelimeye çevrilmesin.
  RetrievalResult? _searchLibraries(String question, String? previous, bool followUp, int topK) {
    final libs = libraries();
    if (libs.isEmpty) return null;
    final prev = followUp && previous != null ? trTokens(previous) : const <String>[];
    final query = [...prev, ...trTokens(question)].join(' ');
    final gate = followUp ? prev.join(' ') : query;
    final qTerms = trContentTokens(gate).where((t) => !IndexStore.askWords.contains(t)).map(trStem).toSet().length;
    final needTerms = qTerms <= 2 ? qTerms : (qTerms / 2).ceil().clamp(2, qTerms).toInt();
    if (needTerms == 0) return null;
    for (final lib in libs) {
      final List<({int id, int matchedTerms})> kw;
      try {
        kw = lib.libraryKeywordSearch(query, limit: topK * 2);
      } catch (_) {
        continue; // bozuk/eksik kütüphane dosyası aramayı düşürmesin
      }
      if (kw.isEmpty) continue;
      final byId = {for (final k in kw) k.id: k.matchedTerms};
      final ids = kw.map((k) => k.id).take(topK).toList();
      final chunks = lib.getChunks(ids);
      final hits = [
        for (var i = 0; i < chunks.length; i++)
          Hit(chunk: chunks[i], fused: 1 / (_rrfK + i + 1), cosine: 0, keywordTerms: byId[chunks[i].id] ?? 0),
      ];
      if (hits.any((h) => h.keywordTerms >= needTerms)) {
        return RetrievalResult(hits, strong: true, query: query, corrected: false);
      }
    }
    return null;
  }

  /// Anlam araması için doğal cümle (katlanmamış); devam sorusunda önceki
  /// soru da eklenir.
  static String _naturalQuery(String question, String? previous) {
    if (previous != null && trContentTokens(question).length < 3) return '$previous $question';
    return question;
  }
}
