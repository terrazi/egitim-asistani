/// Türkçe metin yardımcıları: büyük/küçük harf, arama için katlama,
/// cümle bölme ve seslendirme öncesi normalizasyon.
///
/// Dart'ın `toLowerCase()` fonksiyonu dile duyarlı değildir:
/// "I".toLowerCase() == "i" olur (Türkçede "ı" olmalı) ve "İ" iki karaktere
/// ("i" + birleşen nokta) dönüşür. Bu dosya bu hataları düzeltir.
library;

import 'dart:math' as math;

/// Türkçe kurallarıyla küçük harfe çevirir.
String trLower(String s) =>
    s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

const Map<String, String> _fold = {
  'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u',
  'â': 'a', 'î': 'i', 'û': 'u', 'é': 'e',
};

final RegExp _nonWord = RegExp(r'[^a-z0-9]+');

/// PDF'lerden gelen görünmez karakterler (yumuşak tire, sıfır genişlikli
/// boşluk): "Ah­met Mid­hat" → "Ahmet Midhat". Yoksa kelimeler bölünür,
/// arama ve öğrenme bozulur. PDFium (telefondaki PDF okuyucu) satır sonunda
/// heceden bölünmüş kelimeyi birleştirir ama tirenin yerine U+0002 (bazı
/// yollarda U+FFFE) bırakır: "baş\u0002langıcından" → "başlangıcından".
/// Özel kullanım alanındaki simge yazı tipi karakterleri boşluğa çevrilir.
final RegExp _invisible = RegExp(r'[\x00-\x08\x0E-\x1F\u00AD\u200B-\u200D\u2060\uFEFF\uFFFE\uFFFF]');
final RegExp _privateUse = RegExp(r'[\uE000-\uF8FF]');
String trCleanInvisible(String s) => s.replaceAll(_invisible, '').replaceAll(_privateUse, ' ');

/// Arama için katlama: Türkçe küçük harf + çengel/nokta kaldırma +
/// harf/rakam dışı her şeyi boşluğa çevirme. STT ve OCR'nin
/// "ş/s", "ı/i" karışıklıkları aramayı bozmaz. (Hazır kütüphaneleri
/// hazırlayan tools/kutuphane_hazirla.py'deki tr_fold ile birebir aynı
/// olmalı; test/katlama_test.dart denetler.)
String trFold(String s) {
  final lower = trLower(trCleanInvisible(s));
  final buf = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    buf.write(_fold[ch] ?? ch);
  }
  return buf.toString().replaceAll(_nonWord, ' ').trim();
}

/// Katlanmış, en az 2 karakterli kelimeler.
List<String> trTokens(String s) =>
    trFold(s).split(' ').where((t) => t.length > 1).toList();

/// Sondan eklemeli Türkçe için kaba kök: "fotosentezin" -> "fotosen".
/// FTS5 önek araması (`kok*`) ve cümle doğrulamada kullanılır.
String trStem(String foldedToken) {
  if (foldedToken.length <= 5) return foldedToken;
  final keep = math.max(5, (foldedToken.length * 0.7).ceil());
  return foldedToken.substring(0, keep);
}

/// Çok sık geçen ve aramaya katkısı olmayan kelimeler (katlanmış hâlde).
const Set<String> trStopwords = {
  've', 'ile', 'bir', 'bu', 'su', 'o', 'da', 'de', 'ki', 'mi', 'mu', 'ne',
  'icin', 'gibi', 'daha', 'en', 'cok', 'ya', 'veya', 'ama', 'fakat', 'olan',
  'olarak', 'nedir', 'nasil', 'neden', 'hangi', 'kac', 'midir', 'mudur',
  'nelerdir', 'acikla', 'anlat', 'soyle', 'bana', 'beni', 'sen', 'ben',
};

/// Arama ve doğrulama için içerik kelimeleri (durak kelimeler hariç).
List<String> trContentTokens(String s) =>
    trTokens(s).where((t) => !trStopwords.contains(t)).toList();

/// Cümlelere böler. "3. ünite", "vb." gibi kısaltmalarda bölmez.
List<String> splitSentences(String text) {
  final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.isEmpty) return const [];
  final out = <String>[];
  var start = 0;
  for (var i = 0; i < clean.length; i++) {
    final c = clean[i];
    if (c != '.' && c != '!' && c != '?') continue;
    final atEnd = i == clean.length - 1;
    final nextIsSpace = !atEnd && clean[i + 1] == ' ';
    if (!atEnd && !nextIsSpace) continue;
    // Noktadan önceki kelime sayı veya kısaltma ise bölme.
    if (c == '.') {
      final before = clean.substring(start, i).split(' ').last;
      final isNumber = RegExp(r'^\d+$').hasMatch(before);
      final isAbbrev = const {'vb', 'vs', 'örn', 'bkz', 'Dr', 'Prof', 'yy', 's'}
          .contains(before);
      final nextLower = !atEnd &&
          i + 2 < clean.length &&
          clean[i + 2] == trLower(clean[i + 2]) &&
          RegExp(r'\p{L}', unicode: true).hasMatch(clean[i + 2]);
      if ((isNumber || isAbbrev) && nextLower) continue;
    }
    out.add(clean.substring(start, i + 1).trim());
    start = i + 1;
  }
  if (start < clean.length) {
    final rest = clean.substring(start).trim();
    if (rest.isNotEmpty) out.add(rest);
  }
  return out;
}

/// `[K1]`, `[K2]` gibi kaynak işaretlerini siler (seslendirme için).
String stripCitations(String s) =>
    s.replaceAll(RegExp(r'\s*\[K\d+\]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();

// ---------------------------------------------------------------------------
// Sayıları Türkçe okunuşa çevirme (seslendirme kalitesi için)
// ---------------------------------------------------------------------------

const _birler = ['', 'bir', 'iki', 'üç', 'dört', 'beş', 'altı', 'yedi', 'sekiz', 'dokuz'];
const _onlar = ['', 'on', 'yirmi', 'otuz', 'kırk', 'elli', 'altmış', 'yetmiş', 'seksen', 'doksan'];

String _ucBasamak(int n) {
  final y = n ~/ 100, o = (n % 100) ~/ 10, b = n % 10;
  final parts = <String>[];
  if (y > 0) parts.add(y == 1 ? 'yüz' : '${_birler[y]} yüz');
  if (o > 0) parts.add(_onlar[o]);
  if (b > 0) parts.add(_birler[b]);
  return parts.join(' ');
}

/// 0 – 999.999.999 arası tam sayıyı yazıya çevirir: 1984 -> "bin dokuz yüz seksen dört".
String sayiyiYaz(int n) {
  if (n == 0) return 'sıfır';
  if (n < 0) return 'eksi ${sayiyiYaz(-n)}';
  final milyon = n ~/ 1000000, bin = (n % 1000000) ~/ 1000, kalan = n % 1000;
  final parts = <String>[];
  if (milyon > 0) parts.add('${_ucBasamak(milyon)} milyon');
  if (bin > 0) parts.add(bin == 1 ? 'bin' : '${_ucBasamak(bin)} bin');
  if (kalan > 0) parts.add(_ucBasamak(kalan));
  return parts.join(' ');
}

/// Sıra sayısı: 3 -> "üçüncü", 4 -> "dördüncü", 40 -> "kırkıncı".
String siraSayisi(int n) {
  var w = sayiyiYaz(n);
  if (w.endsWith('dört')) w = '${w.substring(0, w.length - 4)}dörd';
  const unluler = 'aeıioöuü';
  String? son;
  for (var i = w.length - 1; i >= 0; i--) {
    if (unluler.contains(w[i])) {
      son = w[i];
      break;
    }
  }
  final ek = switch (son) {
    'a' || 'ı' => 'ıncı',
    'e' || 'i' => 'inci',
    'o' || 'u' => 'uncu',
    _ => 'üncü',
  };
  final sonHarfUnlu = unluler.contains(w[w.length - 1]);
  return sonHarfUnlu ? '$w${ek.substring(1)}' : '$w$ek';
}

/// Seslendirme öncesi metin düzeltmeleri: kaynak işaretleri, kısaltmalar,
/// yüzde ve "3. ünite" gibi sıra sayıları.
String forSpeech(String text) {
  var s = stripCitations(text);
  const abbrev = {
    'vb.': 've benzeri', 'vs.': 'vesaire', 'örn.': 'örneğin',
    'bkz.': 'bakınız', 'yy.': 'yüzyıl',
  };
  abbrev.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAllMapped(RegExp(r'%\s?(\d+)'), (m) => 'yüzde ${m[1]}');
  // "3. ünite" -> "üçüncü ünite" (yalnızca sonraki kelime küçük harfle başlıyorsa)
  s = s.replaceAllMapped(
    RegExp(r'\b(\d{1,4})\.\s+(?=\p{Ll})', unicode: true),
    (m) => '${siraSayisi(int.parse(m[1]!))} ',
  );
  return s;
}

/// Türkçe kurallarıyla büyük harfe çevirir: "istanbul ılıca" -> "İSTANBUL ILICA".
String trUpper(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
