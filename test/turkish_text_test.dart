import 'package:egitim_asistani/core/turkish_text.dart';
import 'package:egitim_asistani/rag/chunker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Türkçe küçük harf ve katlama', () {
    test('I/İ doğru küçülür', () {
      expect(trLower('ISPARTA İZMİR'), 'ısparta izmir');
    });

    test('arama katlaması çengel ve noktaları kaldırır', () {
      expect(trFold("Şişli'de ÇAĞ Iğdır"), 'sisli de cag igdir');
    });

    test('PDF okuyucunun bıraktığı görünmez işaretler kelimeyi bölmez', () {
      // PDFium satır sonu hecelemesini birleştirip yerine U+0002 / U+FFFE koyar.
      expect(trCleanInvisible('genellikle baş\u0002langıcından XIII. yüzyıla ka\u0002dar'),
          'genellikle başlangıcından XIII. yüzyıla kadar');
      expect(trCleanInvisible('Ya\uFFFEvuz Sultan Selim'), 'Yavuz Sultan Selim');
      expect(trCleanInvisible('Ah\u00ADmet Mid\u00ADhat'), 'Ahmet Midhat');
      expect(trCleanInvisible('ok\uF04E işareti'), 'ok  işareti');
      expect(trCleanInvisible('satır\r\nsonu\tsekme'), 'satır\r\nsonu\tsekme');
      expect(trFold('gelişi\u0002mini'), 'gelisimini');
    });

    test('kök önek araması için kısalır', () {
      expect(trStem('fotosentezin'), 'fotosente');
      expect(trStem('hucre'), 'hucre');
    });
  });

  group('Sayılar', () {
    test('sayıyı yazıya çevirir', () {
      expect(sayiyiYaz(1984), 'bin dokuz yüz seksen dört');
      expect(sayiyiYaz(100), 'yüz');
    });

    test('sıra sayıları ünlü uyumuna uyar', () {
      expect(siraSayisi(2), 'ikinci');
      expect(siraSayisi(3), 'üçüncü');
      expect(siraSayisi(4), 'dördüncü');
      expect(siraSayisi(6), 'altıncı');
      expect(siraSayisi(10), 'onuncu');
      expect(siraSayisi(24), 'yirmi dördüncü');
      expect(siraSayisi(40), 'kırkıncı');
      expect(siraSayisi(1000), 'bininci');
    });
  });

  group('Seslendirme ve cümleler', () {
    test('seslendirme normalizasyonu', () {
      expect(forSpeech('3. ünite [K1] %25 vb.'), 'üçüncü ünite yüzde 25 ve benzeri');
    });

    test('kaynak işaretleri silinir', () {
      expect(stripCitations('A [K1] B[K2].'), 'A B.');
    });

    test('"3. ünite" gibi yerlerde cümle bölünmez', () {
      final s = splitSentences('Hücre zarı seçici geçirgendir. 3. ünitede anlatılır! Neden?');
      expect(s, ['Hücre zarı seçici geçirgendir.', '3. ünitede anlatılır!', 'Neden?']);
    });
  });

  group('Parçalama', () {
    test('numaralı başlık tanınır, cümle başlık sayılmaz', () {
      expect(looksLikeHeading('2.3 Hücre Zarının Yapısı'), isTrue);
      expect(looksLikeHeading('Bu konu çok önemlidir.'), isFalse);
    });

    test('örtüşmeli parçalar, yalnızca örtüşmeden parça üretilmez', () {
      final line = List.generate(20, (i) => 'k$i').join(' ');
      final text = 'ÜNİTE 3 FOTOSENTEZ\n${List.filled(30, line).join('\n')}';
      final chunks = chunkPages([PageText(7, text)]);
      expect(chunks.length, 2);
      expect(chunks.first.heading, 'ÜNİTE 3 FOTOSENTEZ');
      expect(chunks.first.page, 7);
      final first = chunks[0].text.split(' ');
      final second = chunks[1].text.split(' ');
      expect(second.take(50).toList(), first.sublist(first.length - 50));
    });
  });
}
