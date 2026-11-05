// PDF kitapların telefondaki okuyucuyla (pdfrx / PDFium) okunmasını denetler:
// her sayfanın metni, taranmış sayılan sayfalar, PDFium'un hecelemede
// bıraktığı görünmez işaretler, parçalama ve kavram çıkarma.
//
// GitHub'da "Model denemesi" iş akışında veri: pdf. Elle:
//   DENEME_DIR=deneme/kullanici flutter test deneme/pdf_okuma_test.dart
import 'dart:io';

import 'package:egitim_asistani/core/turkish_text.dart';
import 'package:egitim_asistani/rag/chunker.dart';
import 'package:egitim_asistani/rag/concepts.dart';
import 'package:egitim_asistani/rag/doc_ingest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

void main() {
  test('PDF kitaplar telefondaki gibi okunur', () async {
    final env = Platform.environment;
    final dir = env['DENEME_DIR'] ?? 'deneme/kullanici';
    final pdfs = Directory('$dir/kitaplar').listSync().whereType<File>().where((f) => f.path.endsWith('.pdf')).toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    if (pdfs.isEmpty) {
      markTestSkipped('PDF yok');
      return;
    }
    await pdfrxInitialize(tmpPath: Directory.systemTemp.createTempSync('pdfrx').path);

    final marks = RegExp('[\u0002￾­]');
    final leftover = RegExp(r'[\x00-\x08\x0E-\x1F￾￿­]');
    final report = StringBuffer()
      ..writeln('# PDF okuma denetimi (telefondaki PDFium okuyucusu)')
      ..writeln()
      ..writeln('| Kitap | Sayfa | Taranmış sayılan | Heceleme işareti | Temizlik sonrası kalan | Türkçe harf | Parça | Kavram |')
      ..writeln('| --- | --- | --- | --- | --- | --- | --- | --- |');
    final samples = StringBuffer();
    final problems = <String>[];

    for (final f in pdfs) {
      final name = f.uri.pathSegments.last.replaceAll('.pdf', '');
      final doc = await PdfDocument.openFile(f.path);
      final pages = <PageText>[];
      var scanned = <int>[];
      var markCount = 0, left = 0, tr = 0;
      final n = doc.pages.length;
      for (var i = 0; i < n; i++) {
        final raw = (await doc.pages[i].loadText())?.fullText ?? '';
        if (raw.trim().length < DocumentIngestor.scannedPageThreshold) scanned.add(i + 1);
        markCount += marks.allMatches(raw).length;
        final clean = trCleanInvisible(raw);
        left += leftover.allMatches(clean).length;
        tr += RegExp('[ğışçöüĞİŞÇÖÜ]').allMatches(clean).length;
        pages.add(PageText(i + 1, clean));
      }
      await doc.dispose();

      final chunks = chunkPages(pages);
      final concepts = extractConcepts(pages);
      report.writeln('| $name | $n | ${scanned.length} ${scanned.take(8).toList()} | $markCount | $left | $tr | '
          '${chunks.length} | ${concepts.length} |');

      final mid = pages.length > 20 ? pages[20].text : (pages.isEmpty ? '' : pages.last.text);
      samples
        ..writeln('### $name — sayfa 21 (temizlenmiş)')
        ..writeln()
        ..writeln('```')
        ..writeln(mid.length > 700 ? mid.substring(0, 700) : mid)
        ..writeln('```')
        ..writeln()
        ..writeln('Kavram örnekleri:')
        ..writeln();
      for (final c in concepts.take(5)) {
        final d = c.definition.length > 140 ? '${c.definition.substring(0, 140)}…' : c.definition;
        samples.writeln('- **${c.term}** (s. ${c.page}): $d');
      }
      samples.writeln();

      if (left > 0) problems.add('$name: temizlikten sonra $left görünmez karakter kaldı');
      if (scanned.length > n ~/ 10) problems.add('$name: ${scanned.length}/$n sayfa taranmış sayıldı (OCR\'a gider)');
      if (tr < 1000) problems.add('$name: Türkçe harf çok az ($tr) — yazı tipi kodlaması bozuk olabilir');
      if (chunks.isEmpty) problems.add('$name: parça çıkmadı');
    }

    report
      ..writeln()
      ..writeln(problems.isEmpty ? 'Sorun yok.' : 'Sorunlar:\n${problems.map((p) => '- $p').join('\n')}')
      ..writeln()
      ..write(samples);
    final out = env['RAPOR'];
    if (out != null) File(out).writeAsStringSync(report.toString());
    // ignore: avoid_print
    print(report);
    expect(problems, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 20)));
}
