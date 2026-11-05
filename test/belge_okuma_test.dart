import 'dart:io';

import 'package:egitim_asistani/core/tar_extract.dart';
import 'package:egitim_asistani/core/turkish_text.dart';
import 'package:egitim_asistani/rag/chunker.dart';
import 'package:egitim_asistani/rag/doc_reader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Word (.docx) metni', () {
    const xml = '<w:document><w:body>'
        '<w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>Fotosentez</w:t></w:r></w:p>'
        '<w:p><w:r><w:t xml:space="preserve">Bitkiler ışığı </w:t></w:r>'
        '<w:r><w:t>kullanır &amp; besin üretir.</w:t></w:r></w:p>'
        '<w:p><w:r><w:br w:type="page"/></w:r></w:p>'
        '<w:p><w:r><w:t>İkinci sayfa.</w:t></w:r></w:p>'
        '</w:body></w:document>';

    test('paragraflar, başlık ve sayfa sonu okunur', () {
      final pages = docxXmlToPages(xml);
      expect(pages.length, 2);
      expect(pages[0].page, 1);
      expect(pages[0].text, 'FOTOSENTEZ\nBitkiler ışığı kullanır & besin üretir.');
      expect(pages[1].page, 2);
      expect(pages[1].text, 'İkinci sayfa.');
    });

    test('Word başlığı parçalayıcıda başlık olur', () {
      final chunks = chunkPages(docxXmlToPages(xml.replaceAll(
        'kullanır &amp; besin üretir.',
        List.filled(30, 'kullanır ve besin üretir').join(' '),
      )));
      expect(chunks.first.heading, 'FOTOSENTEZ');
    });

    test('XML karakterleri çözülür', () {
      expect(decodeXmlEntities('a &lt;b&gt; &quot;c&quot; &#252; &#x15F;'), 'a <b> "c" ü ş');
    });
  });

  group('Metin dosyası', () {
    test('Türkçe Windows (1254) kodlaması tanınır', () {
      final bytes = [0x49, 0xFE, 0xFD, 0x6B, 0x20, 0xF0, 0xFC, 0xFE, 0x69, 0xF6, 0xE7];
      expect(decodeTurkishText(bytes), 'Işık ğüşiöç');
    });

    test('UTF-8 ve BOM', () {
      expect(decodeTurkishText([0xEF, 0xBB, 0xBF, 0xC3, 0x87, 0x61, 0xC4, 0x9F]), 'Çağ');
    });

    test('sayfalara bölünür', () {
      final text = List.generate(60, (i) => 'satır $i ${List.filled(10, 'kelime').join(' ')}\n').join('\n');
      final pages = textToPages(text, wordsPerPage: 100);
      expect(pages.length, greaterThan(3));
      expect(pages.first.page, 1);
    });

    test('Türkçe büyük harf', () {
      expect(trUpper('istanbul ılıca çağ'), 'İSTANBUL ILICA ÇAĞ');
    });
  });

  group('Model paketi parçaları', () {
    test('parçalı tar tek paket gibi açılır', () {
      final whole = File('test/veri/ornek.tar').readAsBytesSync();
      final tmp = Directory.systemTemp.createTempSync('parca_test');
      try {
        final cuts = [0, 700, 3000, whole.length];
        final paths = <String>[];
        for (var i = 0; i + 1 < cuts.length; i++) {
          final p = '${tmp.path}/paket.tar.${(i + 1).toString().padLeft(3, '0')}';
          File(p).writeAsBytesSync(whole.sublist(cuts[i], cuts[i + 1]));
          paths.add(p);
        }
        final out = '${tmp.path}/acilan';
        expect(extractTarFiles(paths, out), 4);
        expect(File('$out/phontab').readAsStringSync(), 'phon');
        expect(File('$out/voices/!v/m1').readAsStringSync(), 'variant');
        expect(File('$out/lang/trk/tr').readAsStringSync(), 'name turkish\nlanguage tr\n');
      } finally {
        tmp.deleteSync(recursive: true);
      }
    });

    test('eksik parça hata verir', () {
      final whole = File('test/veri/ornek.tar').readAsBytesSync();
      final tmp = Directory.systemTemp.createTempSync('eksik_test');
      try {
        final p = '${tmp.path}/paket.tar.001';
        File(p).writeAsBytesSync(whole.sublist(0, 1600));
        expect(() => extractTarFiles([p], '${tmp.path}/acilan'), throwsA(isA<FileSystemException>()));
      } finally {
        tmp.deleteSync(recursive: true);
      }
    });
  });
}
