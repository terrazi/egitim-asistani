import 'dart:math' as math;
import 'dart:typed_data';

import 'dart:io';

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
    this.library = '',
  });
  final int id;
  final int docId;
  final String docTitle;
  final int page;
  final String heading;
  final String text;

  /// Hazır kütüphaneden geldiyse kısa adı ("Vikipedi", "MEB"); kullanıcının
  /// kendi kitaplarından geldiyse boş.
  final String library;

  bool get fromLibrary => library.isNotEmpty;

  /// Ekranda kaynak satırı: "Kitap · sayfa 12", "Vikipedi · Yunus Emre".
  String get sourceLabel {
    if (library == 'Vikipedi') return 'Vikipedi · $docTitle';
    final base = page > 0 ? '$docTitle · sayfa $page' : docTitle;
    return library.isEmpty ? base : '$library · $base';
  }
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
  IndexStore._(this._db, this.label);

  final Database _db;

  /// Hazır kütüphane dizininde kısa ad ("Vikipedi", "MEB"); ana dizinde boş.
  final String label;
  _VectorTable? _vectorCache;
  Map<String, int>? _vocab;

  static IndexStore open(String path, {String label = ''}) {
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
    return IndexStore._(db, label);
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

  /// Tek bir parçayı siler (ör. hata defterinden bir kayıt).
  void deleteChunk(int id) {
    _db.execute('BEGIN');
    try {
      _db.execute('DELETE FROM chunks_fts WHERE rowid = ?', [id]);
      _db.execute('DELETE FROM chunks WHERE id = ?', [id]);
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
    _vectorCache = null;
  }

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
        if (v.isNotEmpty) _vectorCache = null;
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
          library: label,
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

  /// Büyük hazır kütüphanelerde arama: önce sorudaki köklerin hepsini
  /// içeren parçalar (hızlı ve isabetli), yoksa kökler tek tek (VEYA).
  /// Soru kelimeleri ("kimdir", "nerededir") aramadan çıkarılır.
  List<({int id, int matchedTerms})> libraryKeywordSearch(String query, {int limit = 12}) {
    final stems = trContentTokens(query).where((t) => !askWords.contains(t)).map(trStem).toSet().toList();
    if (stems.isEmpty) return const [];
    for (final op in const [' AND ', ' OR ']) {
      if (op == ' OR ' && stems.length == 1) break;
      final match = stems.map((s) => '"$s"*').join(op);
      // Kütüphanelerde FTS tablosu metin saklamaz (yer kazanmak için);
      // eşleşen kök sayısı parça metninden hesaplanır. Fazladan aday alınıp
      // başlığı soruyla örtüşenler öne alınır ("Fotosentez" maddesi,
      // "Anoksijenik fotosentez"ten önce).
      final rows = _db.select(
        'SELECT c.id AS id, c.heading AS heading, c.text AS text FROM chunks_fts f JOIN chunks c ON c.id = f.rowid '
        'WHERE chunks_fts MATCH ? ORDER BY bm25(chunks_fts) LIMIT ?',
        [match, limit * 4],
      );
      if (rows.isEmpty) continue;
      final ranked = <({int id, int matchedTerms, int bonus, int order})>[];
      var order = 0;
      for (final r in rows) {
        final heading = r['heading'] as String;
        final folded = ' ${trFold('$heading ${r['text']}')}';
        final matched = stems.where((s) => folded.contains(' $s')).length;
        final titleWords = trFold(heading).split(' ').where((w) => w.isNotEmpty).toList();
        final inTitle = stems.where((s) => titleWords.any((w) => w.startsWith(s))).length;
        final bonus = inTitle == stems.length ? (titleWords.length == stems.length ? 3 : 2) : (inTitle > 0 ? 1 : 0);
        ranked.add((id: r['id'] as int, matchedTerms: matched, bonus: bonus, order: order++));
      }
      ranked.sort((a, b) => a.bonus != b.bonus ? b.bonus.compareTo(a.bonus) : a.order.compareTo(b.order));
      return [for (final x in ranked.take(limit)) (id: x.id, matchedTerms: x.matchedTerms)];
    }
    return const [];
  }

  /// Başlığı tam olarak [title] olan belgelerin parçaları (sözlükte kelime).
  List<ChunkRow> lookupTitle(String title, {int limit = 3}) => [
        for (final r in _db.select(
          'SELECT c.id, c.doc_id, d.title, c.page, c.heading, c.text FROM documents d JOIN chunks c ON c.doc_id = d.id '
          'WHERE d.title = ? COLLATE NOCASE ORDER BY c.id LIMIT ?',
          [title.trim(), limit],
        ))
          ChunkRow(
            id: r['id'] as int,
            docId: r['doc_id'] as int,
            docTitle: r['title'] as String,
            page: r['page'] as int,
            heading: r['heading'] as String,
            text: r['text'] as String,
            library: label,
          ),
      ];

  /// Kütüphane aramasında atılan soru kelimeleri.
  static const Set<String> askWords = {
    'kimdir', 'kim', 'kimin', 'kime', 'kimi', 'nerede', 'nerededir', 'nereye', 'nereden', 'neresi', 'neresidir',
    'zaman', 'hangisi', 'hangisidir', 'kactir', 'kacinci', 'nelerdir', 'neydi', 'kimdi', 'nedir', 'ne', 'mi',
    'midir', 'mudur', 'misin', 'soyler', 'misiniz', 'bilgi', 'ver', 'hakkinda', 'anlatir', 'anlatin',
    // Kesme işaretinden sonra kalan ekler: "Türkiye'nin" → "turkiye nin"
    'nin', 'nun', 'in', 'un', 'dan', 'den', 'tan', 'ten', 'ndan', 'nden', 'na', 'ye', 'yi', 'yu', 'si', 'su', 'ni',
    'nu', 'te', 'ta', 'dir', 'dur', 'tir', 'tur', 'li', 'lu', 'ler', 'lar', 'deki', 'daki',
  };

  /// Hazır öğrenilmiş kitapları (başka bir dizin dosyası) bu dizine ekler.
  /// Aynı adlı kitap zaten varsa atlanır. Dönüş: eklenen kitap sayısı.
  int mergeFrom(String otherPath) {
    _db.execute('ATTACH DATABASE ? AS s', [otherPath]);
    try {
      int maxOf(String table) => (_db.select('SELECT IFNULL(MAX(id), 0) AS m FROM main.$table').first['m'] as int);
      final docOff = maxOf('documents'), chunkOff = maxOf('chunks'), conOff = maxOf('concepts');
      // Eklenecek kitaplar baştan sabitlenir: belgeler eklendikten sonra
      // "ana dizinde olmayanlar" sorgusu boş döner.
      final ids = [
        for (final r in _db.select(
          'SELECT id FROM s.documents WHERE title NOT IN (SELECT title FROM main.documents) ORDER BY id',
        ))
          r['id'] as int,
      ];
      if (ids.isEmpty) return 0;
      final newDocs = ids.join(',');
      _db.execute('BEGIN');
      try {
        _db.execute(
          'INSERT INTO main.documents(id, title, path, pages, status, created_at) '
          'SELECT id + ?, title, path, pages, status, created_at FROM s.documents WHERE id IN ($newDocs)',
          [docOff],
        );
        _db.execute(
          'INSERT INTO main.chunks(id, doc_id, page, heading, text, embedding) '
          'SELECT id + ?, doc_id + ?, page, heading, text, embedding FROM s.chunks WHERE doc_id IN ($newDocs)',
          [chunkOff, docOff],
        );
        _db.execute(
          'INSERT INTO main.chunks_fts(rowid, folded) SELECT f.rowid + ?, f.folded FROM s.chunks_fts f '
          'JOIN s.chunks c ON c.id = f.rowid WHERE c.doc_id IN ($newDocs)',
          [chunkOff],
        );
        _db.execute(
          'INSERT INTO main.concepts(id, doc_id, term, term_folded, definition, page, kind) '
          'SELECT id + ?, doc_id + ?, term, term_folded, definition, page, kind FROM s.concepts WHERE doc_id IN ($newDocs)',
          [conOff, docOff],
        );
        _db.execute(
          'INSERT INTO main.concepts_fts(rowid, term_folded, def_folded) SELECT f.rowid + ?, f.term_folded, f.def_folded '
          'FROM s.concepts_fts f JOIN s.concepts c ON c.id = f.rowid WHERE c.doc_id IN ($newDocs)',
          [conOff],
        );
        for (final id in ids) {
          final k = _db.select("SELECT value FROM s.meta WHERE key = 'kavram_$id'");
          if (k.isNotEmpty) setMeta('kavram_${id + docOff}', k.first['value'] as String);
        }
        final emb = _db.select("SELECT value FROM s.meta WHERE key = 'embedder'");
        if (emb.isNotEmpty && getMeta('embedder') == null) setMeta('embedder', emb.first['value'] as String);
        _db.execute('COMMIT');
      } catch (_) {
        _db.execute('ROLLBACK');
        rethrow;
      }
      _vectorCache = null;
      _vocab = null;
      return ids.length;
    } finally {
      _db.execute('DETACH DATABASE s');
    }
  }

  /// Kosinüs benzerliğiyle vektör araması (vektörler normalize kabul edilir).
  List<({int id, double score})> vectorSearch(Float32List query, {int limit = 20}) {
    final t = _loadVectors();
    final n = t.ids.length, d = t.dims;
    if (n == 0) return const [];
    final m = math.min(d, query.length);
    // En iyi [limit] sonucu tutan küçük liste (tümünü sıralamaya gerek yok).
    final best = <({int id, double score})>[];
    var floor = double.negativeInfinity;
    for (var r = 0; r < n; r++) {
      final base = r * d;
      var dot = 0.0;
      for (var i = 0; i < m; i++) {
        dot += t.q[base + i] * query[i];
      }
      final score = dot * t.scale[r];
      if (best.length < limit || score > floor) {
        best.add((id: t.ids[r], score: score));
        if (best.length > limit) {
          best.sort((a, b) => b.score.compareTo(a.score));
          best.removeLast();
        }
        if (best.length == limit) floor = best.map((e) => e.score).reduce(math.min);
      }
    }
    best.sort((a, b) => b.score.compareTo(a.score));
    return best;
  }

  /// Anlam vektörleri bellekte 8 bitlik sayılarla tutulur (her parça için
  /// 256 bayt + ölçek; 32 bitlik hâlinin dörtte biri). Kosinüs sıralaması
  /// pratikte değişmez, telefonda yüzlerce kitap belleği zorlamaz.
  _VectorTable _loadVectors() {
    final existing = _vectorCache;
    if (existing != null) return existing;
    final rows = _db.select('SELECT id, embedding FROM chunks WHERE embedding IS NOT NULL ORDER BY id');
    var dims = 0;
    for (final r in rows) {
      final b = r['embedding'] as Uint8List;
      if (b.length >= 4) {
        dims = b.length ~/ 4;
        break;
      }
    }
    final ids = Int32List(rows.length);
    final q = Int8List(rows.length * dims);
    final scale = Float32List(rows.length);
    var k = 0;
    for (final r in rows) {
      final blob = r['embedding'] as Uint8List;
      if (blob.length != dims * 4) continue; // farklı boyutlu eski kayıt
      final v = Float32List.view(Uint8List.fromList(blob).buffer); // hizalama için kopya
      var maxAbs = 0.0;
      for (var i = 0; i < dims; i++) {
        final a = v[i].abs();
        if (a > maxAbs) maxAbs = a;
      }
      final s = maxAbs == 0 ? 0.0 : maxAbs / 127;
      final base = k * dims;
      for (var i = 0; i < dims; i++) {
        q[base + i] = s == 0 ? 0 : (v[i] / s).round().clamp(-127, 127).toInt();
      }
      ids[k] = r['id'] as int;
      scale[k] = s;
      k++;
    }
    final t = _VectorTable(
      ids: k == rows.length ? ids : Int32List.fromList(ids.sublist(0, k)),
      q: k == rows.length ? q : Int8List.fromList(q.sublist(0, k * dims)),
      scale: k == rows.length ? scale : Float32List.fromList(scale.sublist(0, k)),
      dims: dims,
    );
    _vectorCache = t;
    return t;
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
            library: label,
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
        _vectorCache = null;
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


  /// Bilgi bankasının tutarlı bir kopyası (yedek için; açık veritabanından güvenle).
  void copyTo(String path) {
    final f = File(path);
    if (f.existsSync()) f.deleteSync();
    _db.execute("VACUUM INTO '${path.replaceAll("'", "''")}'");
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

  /// Dizinin tutarlı bir kopyasını yazar (hazır öğrenilmiş kitap paketi için).
  void exportTo(String path) => _db.execute('VACUUM INTO ?', [path]);

  void dispose() => _db.close();
}

/// Bellekteki anlam vektörleri: satır satır 8 bitlik değerler ve ölçekleri.
class _VectorTable {
  const _VectorTable({required this.ids, required this.q, required this.scale, required this.dims});
  final Int32List ids;
  final Int8List q;
  final Float32List scale;
  final int dims;
}
