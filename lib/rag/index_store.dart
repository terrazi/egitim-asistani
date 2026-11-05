import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

import '../core/turkish_text.dart';

class DocumentRow {
  const DocumentRow({
    required this.id,
    required this.title,
    required this.path,
    required this.pages,
    required this.status,
  });
  final int id;
  final String title;
  final String path;
  final int pages;
  final String status; // processing | ready | error
}

class ConceptRow {
  const ConceptRow({
    required this.id,
    required this.docId,
    required this.docTitle,
    required this.term,
    required this.definition,
    required this.page,
    required this.kind,
  });
  final int id;
  final int docId;
  final String docTitle;
  final String term;
  final String definition;
  final int page;
  final String kind; // tanim | sozluk | baslik | ogretilen
}

class ChunkRow {
  const ChunkRow({
    required this.id,
    required this.docId,
    required this.docTitle,
    required this.page,
    required this.heading,
    required this.text,
  });
  final int id;
  final int docId;
  final String docTitle;
  final int page;
  final String heading;
  final String text;
}

/// Telefonda tek dosyalık arama indeksi:
/// - `chunks`: parça metni, sayfa, başlık, vektör (Float32 BLOB)
/// - `chunks_fts`: katlanmış metin üzerinde FTS5 (BM25)
///
/// Vektör araması bellekte, normalize vektörlerle iç çarpım (kosinüs)
/// olarak yapılır. 1.000 sayfa ≈ 3.000 parça × 256 boyut ≈ 3 MB; bu
/// boyutta kaba kuvvet arama milisaniyeler sürer. On binlerce sayfada
/// sqlite-vec veya Qdrant Edge'e geçilmeli.
class IndexStore {
  IndexStore._(this._db);

  final Database _db;
  Map<int, Float32List>? _vectorCache;
  Map<String, int>? _vocab;

  static IndexStore open(String path) {
    final db = sqlite3.open(path);
    const schema = [
      'PRAGMA journal_mode=WAL',
      '''CREATE TABLE IF NOT EXISTS documents(
           id INTEGER PRIMARY KEY,
           title TEXT NOT NULL,
           path TEXT NOT NULL,
           pages INTEGER NOT NULL DEFAULT 0,
           status TEXT NOT NULL DEFAULT 'processing',
           created_at INTEGER NOT NULL)''',
      '''CREATE TABLE IF NOT EXISTS chunks(
           id INTEGER PRIMARY KEY,
           doc_id INTEGER NOT NULL,
           page INTEGER NOT NULL,
           heading TEXT NOT NULL,
           text TEXT NOT NULL,
           embedding BLOB)''',
      'CREATE INDEX IF NOT EXISTS idx_chunks_doc ON chunks(doc_id)',
      // Katlanmış (Türkçe karakterleri sadeleştirilmiş) metin üzerinde FTS5.
      "CREATE VIRTUAL TABLE IF NOT EXISTS chunks_fts USING fts5(folded, tokenize = 'unicode61')",
      // Dokümanlarda geçen kelimeler (sorgu düzeltme için).
      "CREATE VIRTUAL TABLE IF NOT EXISTS chunks_vocab USING fts5vocab('chunks_fts', 'row')",
      'CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT)',
      // Kitaptan öğrenilen kavramlar ve tanımlar (bilgi bankası).
      '''CREATE TABLE IF NOT EXISTS concepts(
        id INTEGER PRIMARY KEY,
        doc_id INTEGER NOT NULL,
        term TEXT NOT NULL,
        term_folded TEXT NOT NULL,
        definition TEXT NOT NULL,
        page INTEGER NOT NULL,
        kind TEXT NOT NULL)''',
      'CREATE INDEX IF NOT EXISTS idx_concepts_doc ON concepts(doc_id)',
      "CREATE VIRTUAL TABLE IF NOT EXISTS concepts_fts USING fts5(term_folded, def_folded, tokenize = 'unicode61')",
    ];
    for (final sql in schema) {
      db.execute(sql);
    }
    return IndexStore._(db);
  }

  // ---------------------------------------------------------------- belgeler

  int addDocument(String title, String path) {
    _db.execute(
      'INSERT INTO documents(title, path, created_at) VALUES (?, ?, ?)',
      [title, path, DateTime.now().millisecondsSinceEpoch],
    );
    return _db.lastInsertRowId;
  }

  void setDocumentStatus(int docId, String status, {int? pages}) {
    _db.execute(
      'UPDATE documents SET status = ?, pages = COALESCE(?, pages) WHERE id = ?',
      [status, pages, docId],
    );
  }

  List<DocumentRow> listDocuments() => _db
      .select('SELECT id, title, path, pages, status FROM documents ORDER BY created_at DESC')
      .map((r) => DocumentRow(
            id: r['id'] as int,
            title: r['title'] as String,
            path: r['path'] as String,
            pages: r['pages'] as int,
            status: r['status'] as String,
          ))
      .toList();

  void deleteDocument(int docId) {
    _db.execute('BEGIN');
    try {
      _db.execute(
        'DELETE FROM chunks_fts WHERE rowid IN (SELECT id FROM chunks WHERE doc_id = ?)',
        [docId],
      );
      _db.execute('DELETE FROM chunks WHERE doc_id = ?', [docId]);
      _db.execute(
        'DELETE FROM concepts_fts WHERE rowid IN (SELECT id FROM concepts WHERE doc_id = ?)',
        [docId],
      );
      _db.execute('DELETE FROM concepts WHERE doc_id = ?', [docId]);
      _db.execute('DELETE FROM meta WHERE key = ?', ['kavram_$docId']);
      _db.execute('DELETE FROM documents WHERE id = ?', [docId]);
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
    _vectorCache = null;
    _vocab = null;
  }

  // ---------------------------------------------------------------- parçalar

  /// Parçaları ve vektörlerini tek işlemde yazar.
  void addChunks(
    int docId,
    List<({int page, String heading, String text, Float32List vector})> items,
  ) {
    final insChunk = _db.prepare(
      'INSERT INTO chunks(doc_id, page, heading, text, embedding) VALUES (?, ?, ?, ?, ?)',
    );
    final insFts = _db.prepare('INSERT INTO chunks_fts(rowid, folded) VALUES (?, ?)');
    _db.execute('BEGIN');
    try {
      for (final it in items) {
        final v = it.vector;
        insChunk.execute([
          docId,
          it.page,
          it.heading,
          it.text,
          // Boş vektör: anlam vektörü sonra (arka planda) hesaplanacak.
          if (v.isEmpty) null else v.buffer.asUint8List(v.offsetInBytes, v.lengthInBytes),
        ]);
        final id = _db.lastInsertRowId;
        insFts.execute([id, trFold('${it.heading} ${it.text}')]);
        if (v.isNotEmpty) _vectorCache?[id] = v;
      }
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    } finally {
      insChunk.close();
      insFts.close();
      _vocab = null;
    }
  }

  List<ChunkRow> getChunks(Iterable<int> ids) {
    final list = ids.toList();
    if (list.isEmpty) return const [];
    final marks = List.filled(list.length, '?').join(',');
    final rows = _db.select(
      'SELECT c.id, c.doc_id, d.title, c.page, c.heading, c.text '
      'FROM chunks c JOIN documents d ON d.id = c.doc_id WHERE c.id IN ($marks)',
      list,
    );
    final byId = {
      for (final r in rows)
        r['id'] as int: ChunkRow(
          id: r['id'] as int,
          docId: r['doc_id'] as int,
          docTitle: r['title'] as String,
          page: r['page'] as int,
          heading: r['heading'] as String,
          text: r['text'] as String,
        ),
    };
    return [for (final id in list) if (byId[id] != null) byId[id]!];
  }

  // ---------------------------------------------------------------- arama

  /// FTS5 BM25 araması. Türkçe ekler için kelime kökleriyle önek araması yapar.
  /// Dönüş: (chunkId, eşleşen terim sayısı) — en iyi önce.
  List<({int id, int matchedTerms})> keywordSearch(String query, {int limit = 20}) {
    final stems = trContentTokens(query).map(trStem).toSet().toList();
    if (stems.isEmpty) return const [];
    final match = stems.map((s) => '"$s"*').join(' OR ');
    final rows = _db.select(
      'SELECT rowid AS id, folded FROM chunks_fts WHERE chunks_fts MATCH ? '
      'ORDER BY bm25(chunks_fts) LIMIT ?',
      [match, limit],
    );
    return rows.map((r) {
      final folded = ' ${r['folded'] as String}';
      final matched = stems.where((s) => folded.contains(' $s')).length;
      return (id: r['id'] as int, matchedTerms: matched);
    }).toList();
  }

  /// Kosinüs benzerliğiyle vektör araması (vektörler normalize kabul edilir).
  List<({int id, double score})> vectorSearch(Float32List query, {int limit = 20}) {
    final cache = _loadVectors();
    final scored = <({int id, double score})>[];
    cache.forEach((id, v) {
      final n = math.min(v.length, query.length);
      var dot = 0.0;
      for (var i = 0; i < n; i++) {
        dot += v[i] * query[i];
      }
      scored.add((id: id, score: dot));
    });
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(limit).toList();
  }

  Map<int, Float32List> _loadVectors() {
    final existing = _vectorCache;
    if (existing != null) return existing;
    final map = <int, Float32List>{};
    for (final r in _db.select('SELECT id, embedding FROM chunks WHERE embedding IS NOT NULL')) {
      final blob = r['embedding'] as Uint8List;
      // Hizalama için kopyala.
      map[r['id'] as int] = Float32List.view(Uint8List.fromList(blob).buffer);
    }
    _vectorCache = map;
    return map;
  }

  /// Anlam vektörü henüz hesaplanmamış parçalar (arka plan dizinleme).
  List<({int id, String heading, String text})> chunksWithoutEmbedding({int limit = 16}) => [
        for (final r in _db.select(
            'SELECT id, heading, text FROM chunks WHERE embedding IS NULL ORDER BY id LIMIT ?', [limit]))
          (id: r['id'] as int, heading: r['heading'] as String, text: r['text'] as String),
      ];

  int get pendingEmbeddings => _db.select('SELECT COUNT(*) AS n FROM chunks WHERE embedding IS NULL').first['n'] as int;

  /// Yeniden dizinleme için tüm parçalar (kimlik, başlık, metin).
  List<({int id, String heading, String text})> allChunks() => [
        for (final r in _db.select('SELECT id, heading, text FROM chunks ORDER BY id'))
          (id: r['id'] as int, heading: r['heading'] as String, text: r['text'] as String),
      ];

  int get chunkCount => _db.select('SELECT COUNT(*) AS n FROM chunks').first['n'] as int;

  /// Bir dokümanın parçaları, sayfa sırasıyla (sesli okuma için).
  List<ChunkRow> chunksOfDocument(int docId) => [
        for (final r in _db.select(
          'SELECT c.id, c.doc_id, d.title, c.page, c.heading, c.text '
          'FROM chunks c JOIN documents d ON d.id = c.doc_id WHERE c.doc_id = ? ORDER BY c.id',
          [docId],
        ))
          ChunkRow(
            id: r['id'] as int,
            docId: r['doc_id'] as int,
            docTitle: r['title'] as String,
            page: r['page'] as int,
            heading: r['heading'] as String,
            text: r['text'] as String,
          ),
      ];

  /// Parça vektörlerini tek işlemde günceller.
  void updateEmbeddings(List<({int id, Float32List vector})> items) {
    final st = _db.prepare('UPDATE chunks SET embedding = ? WHERE id = ?');
    _db.execute('BEGIN');
    try {
      for (final it in items) {
        final v = it.vector;
        st.execute([v.buffer.asUint8List(v.offsetInBytes, v.lengthInBytes), it.id]);
        _vectorCache?[it.id] = v;
      }
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    } finally {
      st.close();
    }
  }

  // ------------------------------------------------------------ kavramlar

  /// Bir belgenin kavramlarını kaydeder (öncekiler silinir).
  void setConcepts(int docId, List<({String term, String definition, int page, String kind})> items) {
    _db.execute('BEGIN');
    try {
      _db.execute(
        'DELETE FROM concepts_fts WHERE rowid IN (SELECT id FROM concepts WHERE doc_id = ?)',
        [docId],
      );
      _db.execute('DELETE FROM concepts WHERE doc_id = ?', [docId]);
      _insertConcepts(docId, items);
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Belgeye kavram ekler (öncekiler kalır) — kullanıcının öğrettikleri için.
  void addConcept(int docId, {required String term, required String definition, int page = 1, String kind = 'ogretilen'}) {
    _insertConcepts(docId, [(term: term, definition: definition, page: page, kind: kind)]);
  }

  void _insertConcepts(int docId, List<({String term, String definition, int page, String kind})> items) {
    final ins = _db.prepare(
      'INSERT INTO concepts(doc_id, term, term_folded, definition, page, kind) VALUES (?, ?, ?, ?, ?, ?)',
    );
    final fts = _db.prepare('INSERT INTO concepts_fts(rowid, term_folded, def_folded) VALUES (?, ?, ?)');
    try {
      for (final c in items) {
        final tf = trFold(c.term);
        ins.execute([docId, c.term, tf, c.definition, c.page, c.kind]);
        fts.execute([_db.lastInsertRowId, tf, trFold(c.definition)]);
      }
    } finally {
      ins.close();
      fts.close();
    }
  }

  int conceptCount({int? docId}) => docId == null
      ? _db.select('SELECT COUNT(*) AS n FROM concepts').first['n'] as int
      : _db.select('SELECT COUNT(*) AS n FROM concepts WHERE doc_id = ?', [docId]).first['n'] as int;

  /// Metinde adı geçen kavramlar (ör. soru kökü veya bir seçenek). Kavram
  /// adının tüm kelimeleri metinde (ek almış hâliyle) geçmelidir.
  List<ConceptRow> findConceptsIn(String text, {int limit = 6}) {
    final tokens = trContentTokens(text).where((t) => t.length >= 3).toSet();
    if (tokens.isEmpty) return const [];
    final stems = tokens.map(trStem).toSet();
    final match = stems.map((s) => 'term_folded:"$s"*').join(' OR ');
    final rows = _db.select(
      'SELECT c.id, c.doc_id, d.title, c.term, c.term_folded, c.definition, c.page, c.kind '
      'FROM concepts_fts f JOIN concepts c ON c.id = f.rowid JOIN documents d ON d.id = c.doc_id '
      'WHERE concepts_fts MATCH ? LIMIT 200',
      [match],
    );
    final out = <ConceptRow>[];
    final seen = <String>{};
    for (final r in rows) {
      final termWords = (r['term_folded'] as String).split(' ').where((w) => w.length > 1).toList();
      if (termWords.isEmpty) continue;
      final allIn = termWords.every((w) => stems.any((s) => _prefixMatch(trStem(w), s)));
      if (!allIn) continue;
      final key = '${r['term_folded']}|${r['definition']}';
      if (!seen.add(key)) continue;
      out.add(_conceptRow(r));
    }
    // Öğretilenler önce, sonra daha uzun (daha özgül) kavramlar.
    out.sort((a, b) {
      final ka = a.kind == 'ogretilen' ? 0 : 1;
      final kb = b.kind == 'ogretilen' ? 0 : 1;
      if (ka != kb) return ka.compareTo(kb);
      return b.term.length.compareTo(a.term.length);
    });
    return out.take(limit).toList();
  }

  /// Tanımı verilen metne en çok benzeyen kavramlar ("Yukarıdaki tanım
  /// hangi kavrama aittir?" sorularında soru kökü bir tanımdır).
  /// [score]: metindeki içerik köklerinin tanımda geçme oranı (0..1).
  List<({ConceptRow concept, double score})> findConceptsByDefinition(String text, {int limit = 5}) {
    final stems = trContentTokens(text).where((t) => t.length >= 3).map(trStem).toSet();
    if (stems.length < 2) return const [];
    final match = stems.map((s) => 'def_folded:"$s"*').join(' OR ');
    final rows = _db.select(
      'SELECT c.id, c.doc_id, d.title, c.term, c.term_folded, c.definition, c.page, c.kind '
      'FROM concepts_fts f JOIN concepts c ON c.id = f.rowid JOIN documents d ON d.id = c.doc_id '
      'WHERE concepts_fts MATCH ? ORDER BY bm25(concepts_fts) LIMIT 40',
      [match],
    );
    final out = <({ConceptRow concept, double score})>[];
    for (final r in rows) {
      final c = _conceptRow(r);
      // Kavramın adı tanımdan çıkarılır; aksi hâlde "Fotosentez, ..." gibi
      // tanımlar adın geçtiği her soruyla eşleşir.
      final termStems = trContentTokens(c.term).map(trStem).toSet();
      final defStems = trContentTokens(c.definition).map(trStem).where((s) => !termStems.contains(s)).toSet();
      if (defStems.isEmpty) continue;
      final hit = stems.where((s) => defStems.any((d) => _prefixMatch(d, s))).length;
      final score = hit / stems.length;
      if (score > 0) out.add((concept: c, score: score));
    }
    out.sort((a, b) => b.score.compareTo(a.score));
    return out.take(limit).toList();
  }

  /// Kavram listesi (Bilgi Bankası ekranı); [query] verilirse ad veya tanımda arar.
  List<ConceptRow> listConcepts({String query = '', int limit = 300}) {
    final q = trContentTokens(query).map(trStem).toList();
    final rows = q.isEmpty
        ? _db.select(
            'SELECT c.id, c.doc_id, d.title, c.term, c.term_folded, c.definition, c.page, c.kind '
            'FROM concepts c JOIN documents d ON d.id = c.doc_id ORDER BY c.term_folded LIMIT ?',
            [limit],
          )
        : _db.select(
            'SELECT c.id, c.doc_id, d.title, c.term, c.term_folded, c.definition, c.page, c.kind '
            'FROM concepts_fts f JOIN concepts c ON c.id = f.rowid JOIN documents d ON d.id = c.doc_id '
            'WHERE concepts_fts MATCH ? ORDER BY bm25(concepts_fts) LIMIT ?',
            [q.map((s) => '"$s"*').join(' AND '), limit],
          );
    return [for (final r in rows) _conceptRow(r)];
  }

  void deleteConcept(int id) {
    _db.execute('DELETE FROM concepts_fts WHERE rowid = ?', [id]);
    _db.execute('DELETE FROM concepts WHERE id = ?', [id]);
  }

  /// Kavramı olmayan (eski sürümde eklenmiş) hazır belgeler.
  List<int> documentsWithoutConcepts() => [
        for (final r in _db.select(
          "SELECT d.id FROM documents d WHERE d.status = 'ready' "
          'AND NOT EXISTS (SELECT 1 FROM concepts c WHERE c.doc_id = d.id)',
        ))
          r['id'] as int,
      ];

  ConceptRow _conceptRow(Row r) => ConceptRow(
        id: r['id'] as int,
        docId: r['doc_id'] as int,
        docTitle: r['title'] as String,
        term: r['term'] as String,
        definition: r['definition'] as String,
        page: r['page'] as int,
        kind: r['kind'] as String,
      );

  static bool _prefixMatch(String a, String b) => a == b || (a.length >= 4 && b.length >= 4 && (a.startsWith(b) || b.startsWith(a)));

  // ------------------------------------------------------------ öğrettiklerin

  static const String notesTitle = 'Öğrettiklerin';
  static const String notesPath = 'ogretilen';

  /// Kullanıcının düzeltmeleri ve öğrettiği bilgiler için özel belge.
  int notesDocumentId() {
    final rows = _db.select('SELECT id FROM documents WHERE path = ? LIMIT 1', [notesPath]);
    if (rows.isNotEmpty) return rows.first['id'] as int;
    final id = addDocument(notesTitle, notesPath);
    setDocumentStatus(id, 'ready', pages: 1);
    return id;
  }

  int? get notesDocumentIdIfExists {
    final rows = _db.select('SELECT id FROM documents WHERE path = ? LIMIT 1', [notesPath]);
    return rows.isEmpty ? null : rows.first['id'] as int;
  }

  /// Dokümanlarda geçen katlanmış kelimeler ve kaç parçada geçtikleri.
  Map<String, int> vocabulary() {
    final cached = _vocab;
    if (cached != null) return cached;
    final map = <String, int>{};
    for (final r in _db.select('SELECT term, doc FROM chunks_vocab')) {
      map[r['term'] as String] = r['doc'] as int;
    }
    return _vocab = map;
  }

  bool get isEmpty => _db.select('SELECT 1 FROM chunks LIMIT 1').isEmpty;

  String? getMeta(String key) {
    final rows = _db.select('SELECT value FROM meta WHERE key = ?', [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  void setMeta(String key, String value) => _db.execute(
        'INSERT INTO meta(key, value) VALUES (?, ?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        [key, value],
      );

  void dispose() => _db.close();
}
