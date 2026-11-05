/// Kitaptan "öğrenme": tanım ve kavramları çıkarır.
///
/// Ders kitaplarındaki tanım kalıpları yakalanır:
///   "Fotosentez, yeşil bitkilerin ... sürecidir."           (virgüllü özne)
///   "Canlıların besin üretme sürecine fotosentez denir."   (… denir / adı verilir)
///   "Hücre: Canlıların en küçük yapı birimi."              (sözlük satırı)
///   "Mitoz nedir?" başlığından sonraki cümleler            (soru başlığı)
///   "Mitoz ise ... bölünmedir."                             (… ise …dır)
/// Saf Dart'tır; `Isolate.run` içinde çalışır.
library;

import '../core/turkish_text.dart';
import 'chunker.dart';

class ConceptDraft {
  const ConceptDraft({required this.term, required this.definition, required this.page, required this.kind});
  final String term;
  final String definition;
  final int page;

  /// tanim (kalıptan çıkan tanım) · sozluk (sözlük satırı) · baslik (soru başlığı)
  final String kind;
}

final RegExp _hyphenBreak = RegExp(r'-\s*\n\s*(?=\p{Ll})', unicode: true);
final RegExp _copula = RegExp(r'(d|t)(ı|i|u|ü)r(lar|ler)?\.?$');
final RegExp _denir = RegExp(
  r'\s(denir|denilir|adı verilir|ad verilir|olarak adlandırılır|diye adlandırılır|olarak tanımlanır|olarak bilinir|şeklinde tanımlanır)\.?$',
);
final RegExp _glossary = RegExp(r"^([\p{L}][\p{L}\-’' ]{1,40}?)\s*:\s+(\S.{9,})$", unicode: true);
final RegExp _askHeading = RegExp(r'^(.{2,50}?)\s+(nedir|ne demektir|nelerdir)\s*\??$', caseSensitive: false);

/// İçindekiler satırı: "Olgunluk Dönemi ........ 23" (nokta dizisi + sayfa no).
final RegExp _tocLine = RegExp(r'(\.\s?){4,}\s*\d*\s*$|…{2,}\s*\d*\s*$');

/// Tanım değil, olay anlatan fiil çekimleri (geçmiş, gelecek, gereklilik) ve
/// var/yok cümleleri: "… kurmuştur", "… yapılacaktır", "… belirtilmelidir".
final RegExp _narrativeEnding = RegExp(r'(mis|mus)(tir|tur)$|(acak|ecek)(tir)?$|(mali|meli)(dir)$|^(vardir|yoktur|vardi|yoktu)$');

/// "… olarak tanımlanmıştır" gibi geçmiş zamanlı tanım cümleleri korunur.
final RegExp _definingVerb = RegExp(r'tanımlan|adlandırıl|denilmiş|olarak');

/// Virgülden sonra bir-iki kelime içinde yeni bir virgül gelirse bu bir
/// sayımdır, tanım değil: "Medeniyet, hürriyet, eşitlik gibi temalar …".
final RegExp _enumerationAfterComma = RegExp(r'^\S+(\s\S+)?,');

/// Sayfalardan kavramları çıkarır. Aynı kavram birden çok kez tanımlanmışsa
/// en fazla iki tanımı tutulur.
List<ConceptDraft> extractConcepts(List<PageText> pages) {
  final out = <ConceptDraft>[];
  final seen = <String, int>{};
  final same = <String>{};
  // "... denir" cümleleri: kavram adı (1-3 kelime) kitabın tamamına bakılarak
  // seçilir; bu yüzden önce toplanır, sayım tek geçişte yapılır.
  final pending = <({List<String> before, String sentence, int page})>[];

  void add(String term, String definition, int page, String kind) {
    final t = _cleanTerm(term);
    if (t == null) return;
    final def = definition.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (def.length < 15 || def.length > 600) return;
    final key = trFold(t);
    final n = seen[key] ?? 0;
    if (n >= 2) return;
    // Örtüşen parçalardan (eski belgeler) aynı cümle iki kez gelebilir.
    if (!same.add('$key|${trFold(def)}')) return;
    seen[key] = n + 1;
    out.add(ConceptDraft(term: t, definition: def, page: page, kind: kind));
  }

  for (final p in pages) {
    final text = p.text.replaceAll(_hyphenBreak, '');
    final lines = text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    // İçindekiler sayfasında tanım yoktur; bölüm adları "kavram" sanılmasın.
    if (lines.where(_tocLine.hasMatch).length >= 3) continue;

    // Sözlük satırları ve "… nedir?" başlıkları satır bazında.
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final g = _glossary.firstMatch(line);
      if (g != null &&
          g.group(1)!.split(' ').length <= 4 &&
          !line.contains('?') &&
          !_tocLine.hasMatch(line) &&
          !line.endsWith(',')) {
        add(g.group(1)!, '${g.group(1)!}: ${g.group(2)!}', p.page, 'sozluk');
        continue;
      }
      final h = _askHeading.firstMatch(line);
      if (h != null && line.length < 60 && i + 1 < lines.length) {
        final following = splitSentences(lines.skip(i + 1).take(4).join(' ')).take(2).join(' ');
        add(h.group(1)!, following, p.page, 'baslik');
      }
    }

    // Cümle bazında tanım kalıpları. Başlık satırları ("ÜNİTE 3 FOTOSENTEZ")
    // ayraç sayılır; yoksa noktasız başlık sonraki cümlenin öznesine karışır.
    final blocks = <String>[];
    final cur = <String>[];
    var prevEnded = true;
    for (final l in lines) {
      if (!l.contains(':') && looksLikeHeading(l, prevEndedSentence: prevEnded)) {
        if (cur.isNotEmpty) blocks.add(cur.join(' '));
        cur.clear();
        prevEnded = true;
        continue;
      }
      cur.add(l);
      prevEnded = RegExp(r'[.!?:]$').hasMatch(l);
    }
    if (cur.isNotEmpty) blocks.add(cur.join(' '));

    for (final s in blocks.expand(splitSentences)) {
      final words = s.split(' ');
      if (words.length < 4 || words.length > 70) continue;

      // "... X denir." / "... X adı verilir."
      final d = _denir.firstMatch(s);
      if (d != null) {
        final before = s.substring(0, d.start).trim().split(' ');
        if (before.isNotEmpty && before.first.isNotEmpty) pending.add((before: before, sentence: s, page: p.page));
        continue;
      }

      final lastWord = words.last.toLowerCase();
      final endsWithCopula = _copula.hasMatch(lastWord) || lastWord.startsWith('demek') || s.endsWith('anlamına gelir.');
      if (!endsWithCopula) continue;
      if (_narrativeEnding.hasMatch(trFold(lastWord)) && !_definingVerb.hasMatch(s)) continue;

      // "X, ... dır."  (özne en fazla 5 kelime, büyük harfle başlar)
      final comma = s.indexOf(', ');
      if (comma > 0) {
        final subject = s.substring(0, comma);
        final sw = subject.split(' ');
        final after = s.substring(comma + 2);
        if (sw.length <= 5 &&
            _startsUpper(subject) &&
            _looksLikeSubject(subject) &&
            !_enumerationAfterComma.hasMatch(after)) {
          add(subject, s, p.page, 'tanim');
          continue;
        }
      }
      // "X ise ... dır."
      final ise = s.indexOf(' ise ');
      if (ise > 0) {
        final subject = s.substring(0, ise);
        if (subject.split(' ').length <= 4 && _startsUpper(subject) && _looksLikeSubject(subject)) {
          add(subject, s, p.page, 'tanim');
        }
      }
    }
  }

  if (pending.isNotEmpty) {
    final candidates = <String>{
      for (final d in pending)
        for (var n = 2; n <= 3 && n <= d.before.length; n++) trFold(d.before.sublist(d.before.length - n).join(' ')),
    }..remove('');
    final counts = _countPhrases(pages, candidates);
    for (final d in pending) {
      final term = _bestTermBefore(d.before, counts);
      if (term != null) add(term, d.sentence, d.page, 'tanim');
    }
  }
  return out;
}

/// Verilen 2-3 kelimelik ifadelerin kitapta kaç kez geçtiğini tek geçişte sayar.
Map<String, int> _countPhrases(List<PageText> pages, Set<String> phrases) {
  final counts = <String, int>{};
  if (phrases.isEmpty) return counts;
  for (final p in pages) {
    final words = trFold(p.text).split(' ');
    for (var i = 0; i < words.length; i++) {
      for (var n = 2; n <= 3 && i + n <= words.length; n++) {
        final ph = words.sublist(i, i + n).join(' ');
        if (phrases.contains(ph)) counts[ph] = (counts[ph] ?? 0) + 1;
      }
    }
  }
  return counts;
}

/// "... sürecine fotosentez denir" → "fotosentez"; "... yapıya hücre zarı denir"
/// → "hücre zarı" (kitapta birden çok kez geçen en uzun aday seçilir).
String? _bestTermBefore(List<String> words, Map<String, int> counts) {
  if (words.isEmpty) return null;
  String? best;
  for (var n = 1; n <= 3 && n <= words.length; n++) {
    final cand = words.sublist(words.length - n).join(' ');
    if (n == 1) {
      best = cand;
      continue;
    }
    // Aday kitapta tek başına en az iki kez geçiyorsa gerçek bir kavramdır.
    final folded = trFold(cand);
    if (folded.isEmpty) break;
    if ((counts[folded] ?? 0) >= 2) best = cand;
  }
  return best;
}

const Set<String> _badFirstWord = {
  'bu', 'su', 'o', 'bunlar', 'ancak', 'ayrica', 'ozellikle', 'fakat', 'ama', 'cunku', 'yani', 'ornegin',
  'boylece', 'dolayisiyla', 'oysa', 'halbuki', 'ustelik', 'ote', 'bununla', 'kisacasi', 'once', 'sonra',
  'daha', 'bazen', 'genellikle', 'gunumuzde', 'eskiden', 'her', 'hem', 'ya', 'ise', 'nitekim', 'mesela',
  // Hitap ve söylem sözleri: "Sevgili öğrenciler, …", "Diğer yandan …", "Bilindiği gibi …"
  'sevgili', 'degerli', 'diger', 'bunun', 'bunu', 'buna', 'bundan', 'bunlarin', 'bunlardan', 'sunu', 'sunun',
  'onun', 'onlar', 'onlarin', 'sadece', 'yalnizca', 'bilindigi', 'kitapta', 'kitabin', 'kitabimizda', 'unitede',
  'ilk', 'birinci', 'ikinci', 'ucuncu', 'dorduncu', 'besinci', 'son', 'sonuc', 'sonucta', 'ayni', 'boyle',
  'soyle', 'kimi', 'bazi', 'bircok', 'cogu', 'tum', 'butun', 'hic', 'cok', 'en', 'pek', 'iste', 'zira',
  'hatta', 'yine', 'gene', 'asagida', 'yukarida', 'burada', 'orada', 'simdi', 'artik', 'aslinda', 'elbette',
  'kuskusuz', 'suphesiz', 'belki', 'tabii', 'boylelikle', 'biz', 'siz', 'ben', 'sen', 'kendi', 'kendisi',
  'bir', 've', 'ile', 'gibi', 'icin', 'kadar', 'diye', 'sizler', 'bizler', 'ayrintili', 'kisaca',
};

/// Virgülden önceki kısım gerçekten bir özne (kavram adı) mı? Zarf ve yan
/// cümleleri ("Osmanlı Devleti'nde,", "Bitkiler büyürken,") ayıklar.
bool _looksLikeSubject(String subject) {
  if (subject.contains(RegExp(r'[0-9:;"“”()]'))) return false;
  if (RegExp(r"['’]\p{L}", unicode: true).hasMatch(subject)) return false;
  final words = trFold(subject).split(' ');
  if (words.isEmpty || _badFirstWord.contains(words.first)) return false;
  final last = words.last;
  const endings = [
    'nda', 'nde', 'ndan', 'nden', 'daki', 'deki', 'taki', 'teki', 'ken', 'arak', 'erek', //
    'inca', 'ince', 'unca', 'unce', 'dikten', 'diktan', 'madan', 'meden',
  ];
  if (last.length > 5 && endings.any(last.endsWith)) return false;
  if (last.length > 6 && const ['dan', 'den', 'tan', 'ten'].any(last.endsWith)) return false;
  return true;
}

bool _startsUpper(String s) {
  if (s.isEmpty) return false;
  final c = s[0];
  return c != c.toLowerCase() || RegExp(r'^[ÇĞİÖŞÜ]').hasMatch(c);
}

String? _cleanTerm(String raw) {
  var t = raw.replaceAll(RegExp(r'[“”"«»()\[\]]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
  t = t.replaceAll(RegExp(r'[,.;:!?]+$'), '');
  if (t.length < 2 || t.length > 50) return null;
  final words = t.split(' ');
  if (words.length > 5) return null;
  final folded = trFold(t);
  if (folded.isEmpty || RegExp(r'^\d+$').hasMatch(folded)) return null;
  // Yalnızca bağlaç/zamir olan özneleri atla ("Bu", "Bunlar", "Böylece"...).
  const bad = {
    'bu', 'bunlar', 'boylece', 'ayrica', 'ornegin', 'yani', 'bunun', 'bunun icin', 'sonuc olarak', 'kisaca', //
    'ornek', 'not', 'cevap', 'soru', 'etkinlik', 'uyari', 'dikkat', 'hatirlatma', 'ipucu', 'kaynak', 'sekil',
    'tablo', 'gorsel', 'resim', 'sayfa', 'unite', 'bolum', 'konu', 'tarih', 'ad soyad', 'sinif', 'cozum',
    'kazanim', 'kazanimlar', 'amac', 'hedef', 'anahtar kelimeler', 'sorular', 'yanit', 'aciklama', 'okuma',
    'arastirma', 'degerlendirme', 'notlar', 'ozet', 'giris', 'sonuc', 'kaynakca', 'adi', 'soyadi', 'numara',
    'puan', 'sure', 'ders', 'okul', 'ogrenci', 'ogretmen', 'baslik', 'bilgi', 'bilgi notu', 'hatirlayalim',
  };
  if (bad.contains(folded) || trStopwords.contains(folded)) return null;
  return t;
}
