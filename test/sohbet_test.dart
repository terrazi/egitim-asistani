import 'package:egitim_asistani/rag/conversation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Sohbet cümleleri kitaplarda aranmaz', () {
    test('selam, hal hatır, teşekkür, duygu ve asistan soruları sohbettir', () {
      for (final t in [
        'Merhaba',
        'Selam, nasılsın?',
        'Günaydın hocam',
        'Çok teşekkür ederim',
        'Sağ ol, sana da iyi akşamlar',
        'Sen kimsin?',
        'Neler yapabilirsin?',
        'Bugün çok yoruldum',
        'Yarın sınavım var, çok stresliyim',
        'Evet',
      ]) {
        expect(isSmallTalk(t), isTrue, reason: t);
      }
    });

    test('bilgi soruları ve devam soruları sohbet sayılmaz', () {
      for (final t in [
        'Merhaba, fotosentez nedir?',
        'Peki fotosentez?',
        'Peki nerede?',
        'Hücre zarı nasıldır?',
        'Tanzimat edebiyatının özelliklerini anlat',
        'Divan edebiyatı ile halk edebiyatının farkı ne?',
        'Ahmet Mithat Efendi kimdir?',
        'Selam, Yunus Emre hangi yüzyılda yaşadı?',
      ]) {
        expect(isSmallTalk(t), isFalse, reason: t);
      }
    });
  });

  group('Saat ve tarih telefonun saatinden', () {
    final now = DateTime(2026, 11, 5, 13, 51);
    test('saat', () => expect(clockAnswer('Saat kaç?', now), 'Saat 13.51.'));
    test('gün', () => expect(clockAnswer('Bugün günlerden ne?', now), 'Bugün 5 Kasım 2026 Perşembe.'));
    test('tarih', () => expect(clockAnswer('Bugünün tarihi ne', now), 'Bugün 5 Kasım 2026 Perşembe.'));
    test('saat ve tarih değilse karışmaz', () {
      expect(clockAnswer('Osmanlıda saat kulesi ne zaman yapıldı?', now), isNull);
      expect(clockAnswer('Fotosentez nedir?', now), isNull);
    });
  });
}
