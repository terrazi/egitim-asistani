import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:image/image.dart' as im;
import 'package:pdfrx/pdfrx.dart' show PdfDocument, PdfPage;

import '../camera/ocr_service.dart';
import '../core/thermal_guard.dart';
import '../core/turkish_text.dart';
import 'chunker.dart';
import 'concepts.dart';
import 'doc_reader.dart';
import 'embedder.dart';
import 'index_store.dart';

class IngestProgress {
  const IngestProgress(this.stage, this.fraction, {this.error});
  final String stage;
  final double fraction; // 0..1
  final String? error;
}

/// PDF, Word (.docx) ve metin (.txt) dosyalarını telefonda okur, parçalar,
/// vektörler ve indekse yazar. Ağır işler küçük parçalar hâlinde ve arka
/// planda yapılır; telefon ısınırsa soğuması beklenir.
class DocumentIngestor {
  DocumentIngestor({
    required this.store,
    required this.embedder,
    required this.ocr,
    required this.docsDir,
  });

  final IndexStore store;
  final Embedder embedder;

  /// Anlam modeli kuruluysa vektörler kitap eklenirken değil, arka planda
  /// hesaplanır (200 sayfalık kitapta telefonda dakikalar sürer); kitap
  /// hemen kullanılabilir, kelime araması ve öğrenilen kavramlar hazırdır.
  bool deferEmbeddings = false;
  final OcrService ocr;
  final String docsDir;

  /// Bu sayıdan az karakterli sayfa "taranmış" kabul edilir ve OCR'a gider.
  static const int scannedPageThreshold = 30;

  Stream<IngestProgress> ingest(String sourcePath, String title, {String ext = 'pdf'}) async* {
    final dest = '$docsDir/doc_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await File(sourcePath).copy(dest);
    final docId = store.addDocument(title, dest);

    try {
      // 1) Sayfa metinleri
      final List<PageText> pages;
      if (ext == 'pdf') {
        pages = <PageText>[];
        await for (final p in _readPdf(dest, pages)) {
          yield p;
        }
      } else {
        yield const IngestProgress('Belge okunuyor', 0.1);
        pages = ext == 'docx' ? await _readDocxInIsolate(dest) : await _readTextInIsolate(dest);
        yield const IngestProgress('Belge okundu', 0.3);
      }

      // PDF'teki görünmez karakterler (yumuşak tire vb.) temizlenir.
      for (var i = 0; i < pages.length; i++) {
        pages[i] = PageText(pages[i].page, trCleanInvisible(pages[i].text));
      }

      // 2) Parçalama ayrı isolate'te (arayüz donmaz)
      final drafts = await _chunkInIsolate(pages);
      if (drafts.isEmpty) {
        store.setDocumentStatus(docId, 'error', pages: pages.length);
        yield const IngestProgress('Hata', 1.0, error: 'Bu belgede okunabilir yazı bulunamadı.');
        return;
      }

      // 3) Vektörleme ve yazma, küçük gruplar hâlinde
      const batch = 8;
      final defer = deferEmbeddings;
      for (var i = 0; i < drafts.length; i += batch) {
        final slice = drafts.sublist(i, math.min(i + batch, drafts.length));
        final items = <({int page, String heading, String text, Float32List vector})>[];
        for (final d in slice) {
          final v = defer ? Float32List(0) : await _embedSafe(d.heading.isEmpty ? title : d.heading, d.text);
          items.add((page: d.page, heading: d.heading, text: d.text, vector: v));
        }
        store.addChunks(docId, items);
        final done = math.min(i + batch, drafts.length);
        yield IngestProgress(
            defer ? 'Dizinleniyor ($done/${drafts.length} parça)' : 'Anlamına göre dizinleniyor ($done/${drafts.length} parça)',
            0.5 + 0.5 * done / drafts.length);
        if (!defer) await ThermalGuard.waitUntilCool();
      }

      // 4) Öğrenme: kitaptaki tanım ve kavramları bilgi bankasına çıkar.
      yield const IngestProgress('Kavramlar ve tanımlar öğreniliyor', 0.98);
      final concepts = await _conceptsInIsolate(pages);
      store.setConcepts(docId, [
        for (final c in concepts) (term: c.term, definition: c.definition, page: c.page, kind: c.kind),
      ]);
      store.setMeta('kavram_$docId', '${concepts.length}');

      store.setDocumentStatus(docId, 'ready', pages: pages.length);
      // Dizin tek tip vektörle tutulur: daha önce başka motorla dizinlenmiş
      // doküman varsa kayıt değişmez (uygulama yeniden dizinlemeyi önerir).
      if (store.getMeta('embedder') == null) store.setMeta('embedder', embedder.id);
      yield const IngestProgress('Hazır', 1.0);
    } catch (e) {
      store.setDocumentStatus(docId, 'error');
      yield IngestProgress('Hata', 1.0, error: 'Belge okunamadı: $e');
    } finally {
      // Kitabın kopyası saklanmaz: öğrenilen metin, anlam dizini ve kavramlar
      // dizinde durur (sesli okuma ve arama oradan çalışır). 200 sayfalık bir
      // PDF ~10–25 MB; dizindeki karşılığı birkaç MB.
      try {
        final f = File(dest);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  /// Tüm parçaları geçerli vektörleyiciyle yeniden vektörler (model paketi
  /// kurulunca anlam araması için).
  Stream<IngestProgress> reembedAll() async* {
    final chunks = store.allChunks();
    if (chunks.isEmpty) {
      store.setMeta('embedder', embedder.id);
      yield const IngestProgress('Hazır', 1.0);
      return;
    }
    try {
      const batch = 8;
      for (var i = 0; i < chunks.length; i += batch) {
        final slice = chunks.sublist(i, math.min(i + batch, chunks.length));
        final items = <({int id, Float32List vector})>[];
        for (final c in slice) {
          items.add((id: c.id, vector: await _embedSafe(c.heading, c.text)));
        }
        store.updateEmbeddings(items);
        final done = math.min(i + batch, chunks.length);
        yield IngestProgress('Yeniden dizinleniyor ($done/${chunks.length})', done / chunks.length);
        await ThermalGuard.waitUntilCool();
      }
      store.setMeta('embedder', embedder.id);
      yield const IngestProgress('Hazır', 1.0);
    } catch (e) {
      yield IngestProgress('Hata', 1.0, error: 'Yeniden dizinleme yarıda kaldı: $e');
    }
  }

  /// Önceki sürümde eklenmiş (kavramı çıkarılmamış) belgeleri öğrenir.
  /// Hızlıdır (model gerekmez); uygulama açılışında arka planda çalışır.
  Future<int> learnMissing() async {
    var learned = 0;
    for (final docId in store.documentsWithoutConcepts()) {
      if (docId == store.notesDocumentIdIfExists) continue;
      if (store.getMeta('kavram_$docId') != null) continue; // daha önce bakıldı, tanım yok
      final pages = [for (final c in store.chunksOfDocument(docId)) PageText(c.page, c.text)];
      if (pages.isEmpty) continue;
      final concepts = await _conceptsInIsolate(pages);
      store.setConcepts(docId, [
        for (final c in concepts) (term: c.term, definition: c.definition, page: c.page, kind: c.kind),
      ]);
      store.setMeta('kavram_$docId', '${concepts.length}');
      learned += concepts.length;
    }
    return learned;
  }

  /// Kullanıcının öğrettiği bilgi veya bir cevaba yaptığı düzeltme.
  /// "Öğrettiklerin" belgesine eklenir; benzer sorularda önce bu bilgi kullanılır.
  Future<void> teach({required String text, String heading = 'Düzeltme', String? term, String? definition}) async {
    final docId = store.notesDocumentId();
    Float32List v;
    try {
      v = await embedder.embedDocument(title: heading, text: text);
    } on EmbedderDeferred {
      v = Float32List(0); // vektör sonra (arka planda) hesaplanır
    }
    store.addChunks(docId, [(page: 1, heading: heading, text: text, vector: v)]);
    if (term != null && term.trim().isNotEmpty && definition != null && definition.trim().isNotEmpty) {
      store.addConcept(docId, term: term.trim(), definition: definition.trim());
    }
    if (store.getMeta('embedder') == null) store.setMeta('embedder', embedder.id);
  }

  /// Anlam vektörü bekleyen parçaları hesaplar (arka planda, telefon
  /// ısınırsa bekleyerek). [onProgress]: (biten, toplam). Dönüş: işlenen parça.
  Future<int> embedPending({void Function(int done, int total)? onProgress, bool Function()? shouldStop}) async {
    final total = store.pendingEmbeddings;
    var done = 0;
    while (shouldStop == null || !shouldStop()) {
      final batch = store.chunksWithoutEmbedding(limit: 8);
      if (batch.isEmpty) break;
      final items = <({int id, Float32List vector})>[];
      var deferred = false;
      for (final c in batch) {
        final v = await _embedSafe(c.heading, c.text);
        if (v.isEmpty) {
          deferred = true; // anlam modeli şimdi açılamıyor: kalanlar bekleyen kalır, sonra yeniden denenir
          break;
        }
        items.add((id: c.id, vector: v));
      }
      if (items.isNotEmpty) store.updateEmbeddings(items);
      done += items.length;
      onProgress?.call(done, total);
      if (deferred) break;
      await ThermalGuard.waitUntilCool();
    }
    return done;
  }

  /// Bir parça vektörlenemezse belge yine eklenir: o parça kelime aramasıyla
  /// bulunur (boş vektör anlam aramasında eşleşmez).
  Future<Float32List> _embedSafe(String title, String text) async {
    try {
      return await embedder.embedDocument(title: title, text: text);
    } on EmbedderDeferred {
      return Float32List(0); // boş: parça bekleyen kalır (sonra hesaplanır)
    } catch (e) {
      debugPrint('Parça vektörlenemedi: $e');
      return Float32List(embedder.dim);
    }
  }

  static Future<List<ConceptDraft>> _conceptsInIsolate(List<PageText> pages) =>
      Isolate.run(() => extractConcepts(pages));

  Stream<IngestProgress> _readPdf(String path, List<PageText> pages) async* {
    final doc = await PdfDocument.openFile(path);
    try {
      final total = doc.pages.length;
      for (var i = 0; i < total; i++) {
        final page = doc.pages[i];
        var text = await _pageText(page);
        if (text.trim().length < scannedPageThreshold) {
          yield IngestProgress('Sayfa ${i + 1}: taranmış, yazı okunuyor (OCR)', 0.5 * i / total);
          try {
            text = await _ocrPage(page);
          } catch (e) {
            // Tek bir sayfa okunamadı diye kitabın tamamı düşmesin (boş/resim sayfa).
            debugPrint('Sayfa ${i + 1} OCR ile okunamadı: $e');
          }
        }
        pages.add(PageText(i + 1, text));
        yield IngestProgress('Sayfalar okunuyor (${i + 1}/$total)', 0.5 * (i + 1) / total);
        if ((i + 1) % 10 == 0) await ThermalGuard.waitUntilCool();
      }
    } finally {
      await doc.dispose();
    }
  }

  /// Belgenin tüm metni (alıştırma dosyası için; kitaplığa eklenmez).
  /// PDF'in sayfa sayfa yazısı (soru yüklemede sayfa başı / sonu ve cevap anahtarı sayfaya göre aranır).
  Future<List<String>> readPdfPageTexts(String path) async {
    final pages = <PageText>[];
    await for (final _ in _readPdf(path, pages)) {}
    return [for (final p in pages) trCleanInvisible(p.text)];
  }

  Future<String> readAllText(String path, String ext) async {
    final List<PageText> pages;
    if (ext == 'pdf') {
      pages = <PageText>[];
      await for (final _ in _readPdf(path, pages)) {}
    } else if (ext == 'docx') {
      pages = await _readDocxInIsolate(path);
    } else {
      return trCleanInvisible(await File(path).readAsString());
    }
    return [for (final p in pages) trCleanInvisible(p.text)].join('\n');
  }

  static Future<List<PageText>> _readDocxInIsolate(String path) => Isolate.run(() => readDocxPages(path));

  static Future<List<PageText>> _readTextInIsolate(String path) => Isolate.run(() => readTextPages(path));

  /// Ayrı fonksiyon: Isolate.run'a giden kapanış yalnızca `pages`'i taşısın.
  static Future<List<ChunkDraft>> _chunkInIsolate(List<PageText> pages) =>
      Isolate.run(() => chunkPages(pages));

  /// pdfrx sürümleri arasında metin nesnesinin adı değiştiği için
  /// (PdfPageText / PdfPageRawText) yalnızca ortak `fullText` alanı okunur.
  Future<String> _pageText(PdfPage page) async {
    try {
      final dynamic t = await page.loadText();
      if (t == null) return '';
      return (t.fullText as String?) ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Sayfayı ~144 dpi görüntüye çizip ML Kit ile okur.
  Future<String> _ocrPage(PdfPage page) async {
    const scale = 2.0;
    final img = await page.render(
      fullWidth: page.width * scale,
      fullHeight: page.height * scale,
    );
    if (img == null) return '';
    final int w = img.width;
    final int h = img.height;
    final Uint8List bgra;
    try {
      bgra = Uint8List.fromList(img.pixels); // yerel belleği bırakmadan önce kopyala
    } finally {
      img.dispose();
    }
    final jpg = await _bgraToJpgInIsolate(bgra, w, h);
    return ocr.readImageBytes(jpg, ext: 'jpg');
  }

  static Future<Uint8List> _bgraToJpgInIsolate(Uint8List bgra, int w, int h) => Isolate.run(() {
        final image = im.Image.fromBytes(
          width: w,
          height: h,
          bytes: bgra.buffer,
          bytesOffset: bgra.offsetInBytes,
          numChannels: 4,
          order: im.ChannelOrder.bgra,
        );
        return im.encodeJpg(image, quality: 90);
      });
}
