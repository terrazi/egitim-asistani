import 'package:egitim_asistani/core/turkish_text.dart';
import 'package:egitim_asistani/rag/query_corrector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final vocab = {
    'fotosentez': 5,
    'bitkilerin': 3,
    'hucre': 9,
    'zarinin': 2,
    'yapisi': 2,
    'klorofil': 4,
    'mitokondri': 3,
  };
  final c = QueryCorrector(vocab);

  group('Sorgu düzeltme', () {
    test('ikiye bölünmüş kelime birleşir (Whisper: "Foto Centez")', () {
      expect(c.correctTokens(trTokens('Foto Centez nedir')), ['fotosentez', 'nedir']);
    });

    test('tek harf hatası düzelir', () {
      expect(c.correctTokens(trTokens('hücere zarının yapısı')), ['hucre', 'zarinin', 'yapisi']);
    });

    test('uzun kelimede iki harf hatası düzelir', () {
      expect(c.correctTokens(['mitakondiri']), ['mitokondri']);
    });

    test('bilinen kelimelere, sayılara ve kısa kelimelere dokunulmaz', () {
      expect(c.correctTokens(['klorofil', '1984', 've']), ['klorofil', '1984', 've']);
    });

    test('dokümanda benzeri olmayan kelime aynen kalır', () {
      expect(c.correctTokens(['deprem']), ['deprem']);
    });

    test('sözlük boşsa sorgu değişmez', () {
      expect(QueryCorrector(const {}).correctTokens(['foto', 'centez']), ['foto', 'centez']);
    });
  });

  group('Düzenleme uzaklığı', () {
    test('temel durumlar', () {
      expect(boundedLevenshtein('kitap', 'kitab', 2), 1);
      expect(boundedLevenshtein('kitap', 'kitap', 2), 0);
      expect(boundedLevenshtein('', 'abc', 5), 3);
    });

    test('sınır aşılınca limit + 1 döner', () {
      expect(boundedLevenshtein('abc', 'xyz', 1), 2);
      expect(boundedLevenshtein('a', 'abcdef', 2), 3);
    });
  });
}
