/// Yerel yapay zeka (telefondaki dil modeli) yapay zeka listesinde: yeri ve kuralları. Windows'taki karşılığı sk/local_ai.py;
/// özdeşlik sınaması tools/yerel_uret.py → test/yerel_test.dart.
///
/// Yeri (localMode): off kapalı · first ilk sırada (önce yerel modelin cevabı okunur, ötekilerin cevabı gelince yenilenir) ·
/// last son sırada (önce ötekiler, yerel model en son; farklı dediği sorular söylenir; ötekiler veremezse yerel cevap) ·
/// fallback yalnız ötekilere ulaşılamazsa (varsayılan). Yerel model resim göremez: okunan yazıyı, PDF yazısını ya da sesle
/// okunan soruyu çözer.
library;

import 'dart:convert';

const String localName = 'Yerel model';
const List<String> localModes = ['off', 'first', 'last', 'fallback', 'only'];
const String localDefaultMode = 'fallback';
const Map<String, String> localModeLabels = {
  'off': 'Kapalı',
  'first': 'İlk sırada (önce yerel model, sonra ötekiler)',
  'last': 'Son sırada (önce ötekiler, en son yerel model)',
  'fallback': 'Yalnız ötekilere ulaşılamazsa',
  'only': 'Yalnız yerel model (öteki modeller kullanılmaz)',
};
const String localNoteOnlyUnsupported = 'Yalnız yerel model seçili: öteki modeller kullanılmıyor ve bu iş yerel modelle yapılamıyor '
    '(yerel model resim ve PDF dosyası göremez).';

const String localNoteNoText = 'Yerel model soruyu göremez; yazısı okunamadığı için yerel model cevap vermedi.';
const String localNoteFallback = 'Öteki modellere ulaşılamadı; cevap yerel modelden (internetsiz) geldi.';
const String localNoteFirst = 'Önce yerel modelin cevabı okundu.';
const String localNoteFirstSame = '%s yerel modelle aynı cevabı verdi.';
const String localNoteFirstChanged = '%s farklı cevap verdi; cevap onunla yenilendi.';
const String localNoteFailed = 'Yerel model cevap veremedi: %s';
const String localNoteNoCloud = 'Öteki modellerin anahtarı ya da modeli girilmemiş; yalnız yerel model soruldu.';

const String localExamSystem = 'Sen çoktan seçmeli sınav sorularını çözen bir yardımcısın. Sana kameradan ya da belgeden okunmuş soru metni '
    'verilir; okuma hataları olabilir. Her soru için doğru şıkkı bul ve yalnız şu biçimde bir satır yaz: Soru N, X (N sorunun '
    'numarası, X doğru şıkkın harfi). Açıklama, gerekçe ya da başka bir şey yazma. Metinde çözülecek soru yoksa yalnız '
    'SORU YOK yaz.';

/// Model kurulu değilse ya da ayar tanınmıyorsa "off". "Yalnız yerel model" model kurulu olmasa da korunur: öteki modellere
/// geçilmez, yerel model kurulu değil hatası verilir.
String effectiveLocalMode(String mode, bool ready) {
  if (mode == 'only') return 'only';
  return ready && localModes.contains(mode) ? mode : 'off';
}

String localExamPrompt(String text, [int? expected, String extra = '']) {
  final lines = <String>[];
  if (expected != null && expected > 0) lines.add('Numarası okunamayan ilk soru $expected. sorudur.');
  if (extra.trim().isNotEmpty) lines.add('Ek talimat: ${extra.trim()}');
  lines.add('Soru metni:');
  lines.add(text.trim());
  return lines.join('\n');
}

final RegExp _line = RegExp(
    r'^\s*(?:\*\*)?\s*(?:soru|question)?\s*(\d{1,3})\s*[\.\):,\-–]?\s*(?:\*\*)?\s*[:,\-–]?\s*\(?([A-Ea-e])\)?(?![A-Za-zÇĞİÖŞÜçğıöşü])',
    caseSensitive: false);
final RegExp _bare = RegExp(r'^\s*(?:cevap|yanıt|answer)?\s*[:\-]?\s*\(?([A-Ea-e])\)?\s*[\.\)]?\s*$', caseSensitive: false);
final RegExp _think = RegExp(r'<think>.*?</think>', dotAll: true);

/// Küçük modelin cevabından yalnız "Soru N, X" satırları (aynı numaranın ilki). Tek harf yazdıysa ve numara biliniyorsa o numaraya
/// yazılır. "SORU YOK" korunur. Düşünme bölümü atılır.
String cleanLocalAnswers(String raw, [int? expected]) {
  final text = raw.replaceAll(_think, ' ');
  final out = <String>[];
  final seen = <int>{};
  var noQuestion = false;
  for (final part in text.replaceAll('\r', '\n').split('\n')) {
    final line = part.trim();
    if (line.isEmpty) continue;
    if (_stripChars(line, ' .*').toLowerCase() == 'soru yok') {
      noQuestion = true;
      continue;
    }
    final m = _line.firstMatch(line);
    if (m != null) {
      final n = int.parse(m.group(1)!);
      final letter = m.group(2)!.toUpperCase();
      if (seen.add(n)) out.add('Soru $n, $letter');
      continue;
    }
    final b = _bare.firstMatch(line);
    if (b != null && expected != null && expected > 0 && out.isEmpty) {
      out.add('Soru $expected, ${b.group(1)!.toUpperCase()}');
      seen.add(expected);
    }
  }
  if (out.isEmpty && noQuestion) return 'SORU YOK';
  return out.join('\n');
}

String _stripChars(String s, String chars) {
  var a = 0, b = s.length;
  while (a < b && chars.contains(s[a])) {
    a++;
  }
  while (b > a && chars.contains(s[b - 1])) {
    b--;
  }
  return s.substring(a, b);
}

final RegExp _letter = RegExp(r'^\(?([A-Ea-e])\)?(?![A-Za-zÇĞİÖŞÜçğıöşü])');

/// Karşılaştırma için şık: baştaki harf ("A şıkkı" -> "A"); harf yoksa büyük harfle bütünü ("Doğru").
String optionKey(String option) {
  final text = option.trim();
  final m = _letter.firstMatch(text);
  return m != null ? m.group(1)!.toUpperCase() : text.toUpperCase();
}

/// cloud, local: [(numara, şık)]. Dönüş: (aynı sayısı, [(numara, ötekinin şıkkı, yerelin şıkkı)]).
(int, List<(int, String, String)>) compareAnswers(List<(int?, String)> cloud, List<(int?, String)> local) {
  final mine = <int, String>{};
  for (final (n, o) in local) {
    if (n != null) mine[n] = o;
  }
  var same = 0;
  final diffs = <(int, String, String)>[];
  for (final (n, o) in cloud) {
    if (n == null || !mine.containsKey(n)) continue;
    if (optionKey(o) == optionKey(mine[n]!)) {
      same++;
    } else {
      diffs.add((n, o, mine[n]!));
    }
  }
  return (same, diffs);
}

String localDifferenceNote(int same, List<(int, String, String)> diffs) {
  if (diffs.isEmpty && same == 0) return 'Yerel model bu soruları cevaplayamadı.';
  if (diffs.isEmpty) return 'Yerel model de aynı cevabı verdi ($same soru).';
  final detail = [for (final (n, _, l) in diffs.take(5)) 'Soru $n: $l'].join(', ');
  return 'Yerel model ${diffs.length} soruda farklı cevap verdi ($detail)${same > 0 ? '; $same soruda aynı' : ''}.';
}

String localDifferenceSpoken(List<(int, String, String)> diffs) {
  if (diffs.isEmpty) return '';
  final parts = [for (final (n, _, l) in diffs.take(3)) '$n. soruda $l'];
  final more = diffs.length - 3;
  return 'Yerel model ${parts.join(', ')} dedi.${more > 0 ? ' $more soruda daha farklı.' : ''}';
}

/// Eğitim bölümünün öğretmen sırasında yerel modelin yeri: 'first', 'last', 'only' (yalnız yerel) ya da null.
String? localTutorPosition(String mode) {
  if (mode == 'first' || mode == 'only') return mode;
  if (mode == 'last' || mode == 'fallback') return 'last';
  return null;
}

String _norm(String text) =>
    text.trim().replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

typedef OcrLine = (String, double, double, double, double);

int _row(OcrLine l) => (l.$3 * 100 + 0.5).floor();

/// [lo, hi] aralığında (kare oranı) iki sütunu ayıran dikey boşluğun yeri; tek sütunsa null. Boşluk: aralığın ortasına yakın
/// (%30–%70), hiçbir (ya da satırların %10'undan azı) satırın kesmediği, iki yanında en az üçer satır olan ve iki yandaki
/// satırların aynı yüksekliklerde yan yana durduğu yer (Windows: _gutter).
double? _gutter(List<OcrLine> rows, [double lo = 0.0, double hi = 1.0]) {
  if (rows.length < 6) return null;
  (int, double, double)? best; // (kesen, ortaya uzaklık, x)
  final limit = rows.length ~/ 10 > 1 ? rows.length ~/ 10 : 1;
  for (var step = 30; step <= 70; step++) {
    final x = lo + (hi - lo) * step / 100.0;
    final cross = rows.where((r) => r.$2 < x && x < r.$4).length;
    if (cross > limit) continue;
    final left = rows.where((r) => r.$4 <= x).toList();
    final right = rows.where((r) => r.$2 >= x).toList();
    if (left.length < 3 || right.length < 3) continue;
    final side = right.where((r) => left.any((l) => l.$3 < r.$5 && r.$3 < l.$5)).length;
    if (side < 2) continue;
    final dist = (x - (lo + hi) / 2.0).abs();
    if (best == null || cross < best.$1 || (cross == best.$1 && dist < best.$2)) best = (cross, dist, x);
  }
  return best?.$3;
}

double _max(double a, double b) => a > b ? a : b;
double _min(double a, double b) => a < b ? a : b;

/// Yazı tanımanın verdiği sırayla ardışık satırlar blok olur (aynı paragraf: alt alta ve yatayda örtüşen satırlar). Yazı tanıma
/// bir bloğun içindeki satırları eğik karede de doğru sırada verir; satırları yalnız yüksekliğe göre dizmek eğik karede kısa ve
/// uzun satırları karıştırır (Windows: _blocks).
List<List<OcrLine>> _blocks(List<OcrLine> lines) {
  final blocks = <List<OcrLine>>[];
  for (final ln in lines) {
    if (blocks.isNotEmpty) {
      final p = blocks.last.last;
      final h = _max(_max(p.$5 - p.$3, ln.$5 - ln.$3), 0.005);
      final ov = _min(p.$4, ln.$4) - _max(p.$2, ln.$2);
      final narrow = _max(_min(p.$4 - p.$2, ln.$4 - ln.$2), 1e-6);
      if (ln.$3 >= p.$3 - 0.5 * h && ln.$3 - p.$5 <= 1.5 * h && ov >= 0.3 * narrow) {
        blocks.last.add(ln);
        continue;
      }
    }
    blocks.add([ln]);
  }
  return blocks;
}

/// [items]'ı [key]'e göre kararlı sıralar (eşitlerde önceki sıra korunur).
List<T> _stableSorted<T>(List<T> items, double Function(T) key) {
  final idx = [for (var i = 0; i < items.length; i++) i]..sort((i, j) {
      final c = key(items[i]).compareTo(key(items[j]));
      return c != 0 ? c : i.compareTo(j);
    });
  return [for (final i in idx) items[i]];
}

/// Bloklar yukarıdan aşağı; ilk satırları aynı yükseklikte olanlar (yan yana şıklar) soldan sağa (Windows: _rows).
List<List<OcrLine>> _rows(List<List<OcrLine>> blocks) {
  final order = _stableSorted(blocks, (b) => b[0].$3);
  final out = <List<OcrLine>>[];
  var row = <List<OcrLine>>[];
  for (final b in order) {
    if (row.isNotEmpty) {
      final f = row[0][0];
      final h = _min(f.$5 - f.$3, b[0].$5 - b[0].$3);
      final ov = _min(f.$5, b[0].$5) - _max(f.$3, b[0].$3);
      if (h > 0 && ov >= 0.5 * h) {
        row.add(b);
        continue;
      }
      out.addAll(_stableSorted(row, (x) => x[0].$2));
    }
    row = [b];
  }
  return out..addAll(_stableSorted(row, (x) => x[0].$2));
}

/// Blokların okuma sırası: yukarıdan aşağı (yan yana olanlar soldan sağa); aralıkta iki sütun varsa önce sol sütunun, sonra
/// sağ sütunun blokları; her yan kendi içinde yeniden bölünür (iki sayfa yan yana: dört sütun). İki sütuna yayılan blok
/// (başlık, ortak yönerge) bölge sınırıdır: önceki bölgenin sol ve sağ sütunu ondan önce yazılır (Windows: _columns).
List<List<OcrLine>> _columns(List<List<OcrLine>> blocks, [double lo = 0.0, double hi = 1.0, int depth = 0]) {
  final rows = _rows(blocks);
  final lines = [for (final b in blocks) ...b];
  final idx = [for (var i = 0; i < lines.length; i++) i]..sort((i, j) {
      final a = lines[i], b = lines[j];
      final ya = _row(a), yb = _row(b);
      if (ya != yb) return ya.compareTo(yb);
      final c = a.$2.compareTo(b.$2);
      return c != 0 ? c : i.compareTo(j);
    });
  final x = depth < 3 ? _gutter([for (final i in idx) lines[i]], lo, hi) : null;
  if (x == null) return rows;
  final out = <List<OcrLine>>[];
  var left = <List<OcrLine>>[], right = <List<OcrLine>>[];
  for (final b in rows) {
    var x0 = b[0].$2, x1 = b[0].$4;
    for (final l in b) {
      x0 = _min(x0, l.$2);
      x1 = _max(x1, l.$4);
    }
    if (x1 <= x + 0.02) {
      left.add(b);
    } else if (x0 >= x - 0.02) {
      right.add(b);
    } else {
      out
        ..addAll(_columns(left, lo, x, depth + 1))
        ..addAll(_columns(right, x, hi, depth + 1))
        ..add(b);
      left = [];
      right = [];
    }
  }
  return out
    ..addAll(_columns(left, lo, x, depth + 1))
    ..addAll(_columns(right, x, hi, depth + 1));
}

/// Bir karenin satırları okuma sırasıyla: yazı tanımanın blokları korunur, sütunlar soldan sağa ([_columns]; Windows: _frame_order).
List<OcrLine> _frameOrder(List<OcrLine> lines) => [
      for (final b in _columns(_blocks(lines))) ...b
    ];

final RegExp _keep = RegExp(r'[^0-9a-zçğıöşüâêîôû]');

Set<String> _bigrams(String text) {
  final t = _norm(text).replaceAll(_keep, '');
  return {for (var i = 0; i + 1 < t.length; i++) t.substring(i, i + 2)};
}

/// Birkaç karenin yazı tanıma satırları [(metin, x0, y0, x1, y1)] -> tek metin: her kare okuma sırasıyla (iki sütunlu karede
/// önce sol sütun); aynı satır ikinci kez yazılmaz. Sonraki karede önceki karelerde okunmuş satırın biraz farklı okunmuşu
/// (örtüşen kareler: "34. The novel" / "54. ine novel") da atlanır. Çok uzunsa kesilir.
String ocrJoin(List<List<(String, double, double, double, double)>> frames, {int limit = 6000, bool perFrame = false}) {
  var text = _join(frames, limit);
  if (perFrame && frames.length > 1) {
    for (final lines in frames) {
      final t = [
        for (final l in _frameOrder(lines))
          if (l.$1.trim().isNotEmpty) fixLine(l.$1.trim())
      ].join('\n');
      text += frameSep + (t.length > limit ? t.substring(0, limit) : t);
    }
  }
  return text;
}

String _join(List<List<(String, double, double, double, double)>> frames, int limit) {
  final out = <String>[];
  final seen = <String>{};
  var size = 0;
  final earlier = <Set<String>>[]; // önceki karelerin satırlarının harf ikilileri
  for (final lines in frames) {
    final mine = <Set<String>>[];
    for (final l in _frameOrder(lines)) {
      final text = l.$1;
      final key = _norm(text);
      if (key.isEmpty || seen.contains(key)) continue;
      final grams = _bigrams(text);
      if (grams.length >= 11 &&
          earlier.any((g) => 2 * grams.intersection(g).length >= 0.8 * (grams.length + g.length))) {
        continue;
      }
      seen.add(key);
      mine.add(grams);
      out.add(fixLine(text.trim())); // yazı tanımanın karıştırdığı harfler sözlükle düzeltilir
      size += text.length + 1;
      if (size >= limit) return out.join('\n');
    }
    earlier.addAll(mine);
  }
  return out.join('\n');
}

// ------------------------------------------------------------------ yazıyı sorulara bölme (Windows: sk/local_exam.py split_exam)

final RegExp _qNum = RegExp(r'^\s*(?:soru\s*)?(\d{1,3})\s*[\.\)]\s*(.*)$', caseSensitive: false);
final RegExp _qOpt = RegExp(r'^\s*\(?([A-Ea-e])\s*[\)\.]\s*(.*)$');
final RegExp _groupTr = RegExp(
    r"(\d{1,3})\s*(?:\.|'?[^\s\d.]{1,4})?\s*(?:-|–|—|ve|ile|ila)\s*(\d{1,3})\s*(?:\.|'?[^\s\d.]{1,4})?\s*(?:[^\s\d]{1,12}\s+){0,2}soru",
    caseSensitive: false);
final RegExp _groupEn = RegExp(r'\b[qgo]uestions?\s+(\d{1,3})\s*(?:-|–|—|to|through|and|&)\s*(\d{1,3})\b', caseSensitive: false);
final RegExp _refers = RegExp(r'parça|metin|paragraf|yukarıdaki|yazar|passage|text|author|paragraph', caseSensitive: false);
final RegExp _cue = RegExp(r'göre|cevapla|ilgili|bağlı|dayan', caseSensitive: false);
final RegExp _groupTail = RegExp(r'cevaplay|göre|parça|metn|paragraf|passage|text|below|according|refer', caseSensitive: false);

/// Bundan kısa, numarasız ara yazı parça sayılmaz (önceki şıkkın devamı ya da üst bilgi).
const int passageMin = 120;

/// Şıkkın devamı sayılan yazı bundan uzunsa şık değil, sonraki sorunun yazısıdır (araya girmiş parça).
const int optionMax = 200;

// Yazı tanımanın şık harflerini bozması: "Cc)", "©)", "©7", "8)", "0)", "€)", "p)", "A]", "B}"…
final RegExp _optAny = RegExp(r'^\s*[\(\[]?\s*(Cc|GC|[A-Ea-e©€£&pGOÖ068])\s*([\)\]\}\|\.,])\s*(.*)$');
// Ayracı okunamamış şık ("C5", "E 32", "E describe…"): yalnız sıradaki şıksa.
final RegExp _optBare = RegExp(r'^\s*(Cc|GC|[B-E©€£&pGOÖ])(?:\s+(?=[a-zçğıöşü0-9])|(?=[0-9]))(.*)$');
final RegExp _optBareC = RegExp(r'^\s*©\s*(.*)$');
// Bozuk okunmuş harfin olası şıkları ("©" C ya da E olabilir); rakamlar yalnız sıradaki şık beklenirken ve ")" ile kabul edilir.
const Map<String, String> _aliases = {
  'Cc': 'C',
  'GC': 'C',
  'G': 'C',
  '6': 'C',
  '©': 'CE',
  '€': 'EC',
  '£': 'E',
  '&': 'E',
  'p': 'D',
  'O': 'D',
  'Ö': 'D',
  '0': 'D',
  '8': 'B'
};
// Satır içindeki şık işaretleri: "B) x", "©)25", "c) 48", "p) 36" (önünde boşluk ya da satır başı).
final RegExp _tok = RegExp(r'(?:(?<=\s)|^)\(?(Cc|GC|[A-Ea-e©€£&pGOÖ068])([\)\]\}])');
// Satır başındaki bir-iki karakterlik gürültü ("7 B) …", "i E) …", "_ A) …", "'B) …"); numara ("7.") gürültü sayılmaz.
final RegExp _noise = RegExp(r'^\s*(\S{1,2}\s+|[^A-Za-z0-9_\s(]{1,2})(?=\(?[A-E]\))');
final RegExp _noiseNum = RegExp(r'^[0-9]+[.)]\s*$');
const List<String> _sentEnd = ['.', '!', ':', '"', '”', '’', "'"];
final RegExp _brokenA = RegExp(r'^\s*[\(\[]?\s*[A4]\s*[\)\]\}\|\.]?\s*([^a-zçğıöşü\s?].{0,38})$');
final RegExp _stemEnd = RegExp(r'(\?|-{3,}\.?|…)\s*$');

/// "1. - 3. soruları aşağıdaki parçaya göre…" / "1 ile 3 arasındaki soruları bu metne göre…" / "Questions 31-34 refer to…"
/// satırındaki soru aralığı; yoksa null. Türkçede aralık satır başında olmalı ya da satırda "göre, cevaplayınız, ilgili…" geçmeli;
/// satır başka numaralı bir soruyla başlıyorsa (ör. "12. Bu parçada 3-4 kişinin…") aralık sayılmaz.
(int, int)? groupRange(String line) {
  for (final rx in [_groupEn, _groupTr]) {
    final m = rx.firstMatch(line);
    if (m == null) continue;
    final a = int.parse(m.group(1)!), b = int.parse(m.group(2)!);
    if (!(0 < a && a < b && b <= a + 10)) continue;
    if (identical(rx, _groupTr) && m.start > 2 && !_cue.hasMatch(line)) continue;
    final n = _qNum.firstMatch(line);
    if (n != null && int.parse(n.group(1)!) != a) continue;
    return (a, b);
  }
  return null;
}

// Noktasız basılmış / noktası okunamamış soru numaraları (yalnız noktalı numara hiç yoksa bakılır): "Soru 30", "30:", "30-",
// tek başına "30" satırı (ardından büyük harfle başlayan yazı gelir; tablo sayıları gibi art arda sayı satırları sayılmaz) ve
// cümle başında "30 Aşağıdaki…". Bunlar okunmazsa numara "sıradaki soru"dan verilirdi (30. soru 97 sayılıyordu). Aynı yazıda
// noktalı numarası okunan sorular varsa noktasız numara onlarla sıra tutmalıdır; tutmazsa okunamamış sayılır.
const String _capStart = 'A-ZÇĞİÖŞÜ"“\'(‘';
final RegExp _numSoru = RegExp(r'^\s*soru\s*(\d{1,3})\s*[\.\):\-–]?\s*(.*)$', caseSensitive: false);
final RegExp _numMark = RegExp(r'^\s*(\d{1,3})\s*[:\-–]\s*([' + _capStart + r'].*)$');
final RegExp _numBare = RegExp(r'^\s*(\d{1,3})\s*$');
final RegExp _numWord = RegExp(r'^\s*(\d{1,3})\s+([' + _capStart + r'].*)$');
final RegExp _capLine = RegExp(r'^\s*[' + _capStart + r']*[A-ZÇĞİÖŞÜ]');

/// [i]. satır noktasız yazılmış soru numarasıysa (numara, satırın kalanı); değilse null.
(int, String)? _looseNum(List<String> lines, int i) {
  final line = lines[i];
  final first = i == 0 || _sentEnd.any(lines[i - 1].trimRight().endsWith);
  var m = _numSoru.firstMatch(line) ?? (first ? _numMark.firstMatch(line) : null);
  if (m != null) return (int.parse(m.group(1)!), m.group(2)!.trim());
  m = _numBare.firstMatch(line);
  if (m != null) {
    final nxt = i + 1 < lines.length ? lines[i + 1] : '';
    final prev = i > 0 ? lines[i - 1] : '';
    if (_capLine.hasMatch(nxt) && !_numBare.hasMatch(prev)) return (int.parse(m.group(1)!), '');
    return null;
  }
  m = first ? _numWord.firstMatch(line) : null;
  if (m != null) return (int.parse(m.group(1)!), m.group(2)!.trim());
  return null;
}

bool _isLower(String c) => c.isNotEmpty && c.toLowerCase() == c && c.toUpperCase() != c;

/// [i]. satırdaki soru aralığı ve aralık yönergesinin kapladığı satır sayısı: (aralık, satır sayısı) ya da (null, 0). Satır
/// ikiye bölünmüş okunduysa ("Answer questions 38-41 according" / "to the passage below.") sonrakiyle birlikte; yönergenin
/// kısa, küçük harfle başlayan son parçası ("göre cevaplayınız.", "passage below.") da yönergeye sayılır.
((int, int)?, int) _groupAt(List<String> lines, int i) {
  var r = groupRange(lines[i]);
  var k = 1;
  if (r == null && i + 1 < lines.length && groupRange(lines[i + 1]) == null) {
    r = groupRange('${lines[i]} ${lines[i + 1]}');
    k = 2;
  }
  if (r == null) return (null, 0);
  if (i + k < lines.length) {
    final t = lines[i + k].trim();
    if (t.length < 35 &&
        _isLower(t.isEmpty ? '' : t[0]) &&
        (t.endsWith('.') || t.endsWith(':') || t.endsWith(',')) &&
        _groupTail.hasMatch(t)) {
      k += 1;
    }
  }
  return (r, k);
}

final RegExp _word = RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşüâîû]+');
final RegExp _proper = RegExp(r'(?<=[a-zçğıöşü,;] )([A-ZÇĞİÖŞÜ][a-zçğıöşü]{3,})');
final RegExp _cap = RegExp(r'^[A-ZÇĞİÖŞÜ]');
const Set<String> _common = {'according', 'although', 'anlatılmak', 'another', 'arasında', 'author', 'aşağıdaki', 'aşağıdakilerden', 'because', 'become', 'believed', 'between', 'birlikte', 'completes', 'cümlesinde', 'described', 'değildir', 'different', 'düşünce', 'example', 'following', 'hangisi', 'hangisidir', 'however', 'important', 'inferred', 'istenen', 'mentioned', 'olarak', 'olduğu', 'olduğunu', 'others', 'paragraph', 'parçada', 'parçadan', 'parçanın', 'parçaya', 'passage', 'people', 'question', 'questions', 'sentence', 'should', 'stated', 'statement', 'suggests', 'söylenebilir', 'therefore', 'through', 'vurgulanan', 'without', 'yalnızca', 'yukarıdaki', 'çıkarılabilir'};

String _low(String w) => w.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

/// Parçayı anmayan soru kökü parçayla aynı konuda mı: parçada cümle ortasında büyük harfle geçen bir özel ad kökte de büyük
/// harfle geçiyor ("Lombroso's ideas", "the First World War") ya da kökle parçanın altı ve daha uzun harfli en az iki ortak
/// sözcüğü var (Windows: _related).
bool _related(String stem, String passage) {
  final stemWords = [for (final m in _word.allMatches(stem)) m.group(0)!];
  final words = {for (final w in stemWords) _low(w)};
  final caps = {
    for (final w in stemWords)
      if (w.length >= 4 && _cap.hasMatch(w)) _low(w)
  };
  final proper = {for (final m in _proper.allMatches(passage)) _low(m.group(1)!)};
  if (caps.any(proper.contains)) return true;
  final longP = {
    for (final m in _word.allMatches(passage))
      if (m.group(0)!.length >= 6) _low(m.group(0)!)
  };
  return words.where((w) => w.length >= 6 && longP.contains(w) && !_common.contains(w)).length >= 2;
}

String _cands(String raw) {
  if ('ABCDE'.contains(raw)) return raw;
  if ('abcde'.contains(raw)) return raw.toUpperCase();
  return _aliases[raw] ?? '';
}

String _next(String? l) => l == null ? 'A' : String.fromCharCode(l.codeUnitAt(0) + 1);

/// İşaretin şık harfi: [allowed] içinde ve [prev]'den sonra gelen aday; [seq]'in ardılı (sıradaki şık) öncelikli. Rakam
/// ("8)", "0)", "6)") yalnız sıradaki şıksa kabul edilir. Uymuyorsa null.
String? _pick(String raw, String allowed, String? prev, String? seq) {
  final ok = [
    for (final c in _cands(raw).split(''))
      if (c.isNotEmpty && allowed.contains(c) && (prev == null || c.compareTo(prev) > 0)) c
  ];
  final nxt = _next(seq);
  if (ok.contains(nxt)) return nxt;
  if (RegExp(r'^[0-9]$').hasMatch(raw) || ok.isEmpty) return null;
  return ok[0];
}

/// Satırdaki şık işaretleri: [(başlangıç, bitiş, ham işaret, düzgün mü)]; düzgün = büyük harf + ")".
List<(int, int, String, bool)> _tokens(String line) => [
      for (final m in _tok.allMatches(line))
        (m.start, m.end, m.group(1)!, 'ABCDE'.contains(m.group(1)!) && m.group(1)!.length == 1 && m.group(2) == ')')
    ];

/// İlk işaretten başlayıp harfi sırayla artan şıklar: [(başlangıç, bitiş, harf, düzgün mü)]; ilk işaret uymuyorsa []. Uymayan
/// ara işaretler önceki şıkkın metninde kalır.
List<(int, int, String, bool)> _run(List<(int, int, String, bool)> toks, String allowed, String? prev, String? seq) {
  final run = <(int, int, String, bool)>[];
  for (final (start, end, raw, proper) in toks) {
    final letter = _pick(raw, allowed, prev, seq);
    if (letter == null) {
      if (run.isEmpty) return [];
      continue;
    }
    run.add((start, end, letter, proper));
    prev = letter;
    seq = letter;
  }
  return run;
}

List<List<String>> _texts(String line, List<(int, int, String, bool)> run) => [
      for (var j = 0; j < run.length; j++)
        [run[j].$3, line.substring(run[j].$2, j + 1 < run.length ? run[j + 1].$1 : line.length).trim()]
    ];

/// Satırdaki yan yana şıklar ("[3. kök] A) x B) y C) z"): (öndeki yazı, [[harf, şık]]) ya da null. Düzgün "A)" ile başlayıp
/// sırayla ilerlemeli ve en az ikisi düzgün okunmuş olmalı; aradaki bozuk okunmuş harfler ("c) 48", "p) 36", "©)25") de alınır.
(String, List<List<String>>)? _inlineOptions(String line) {
  final toks = _tokens(line);
  for (var i = 0; i < toks.length; i++) {
    final t = toks[i];
    if (t.$3 != 'A') continue;
    final run = _run(toks.sublist(i), 'ABCDE', null, null);
    if (run.length >= 2 && run.where((r) => r.$4).length >= 2) {
      return (line.substring(0, t.$1).trim(), _texts(line, run));
    }
  }
  return null;
}

/// Bir şıkkın metni içinde okunmuş sonraki şıklar ("89 D) 97"): [[harf, şık]…]; ilki [letter]. Sonraki şıklar [allowed]
/// içinde olmalı; düzgün değillerse sıradaki şık olmalı.
List<List<String>> _tail(String letter, String text, String allowed) {
  final toks = _tokens(text);
  for (var i = 0; i < toks.length; i++) {
    final run = _run(toks.sublist(i), allowed, letter, letter);
    if (run.isNotEmpty && (run.any((r) => r.$4) || run[0].$3 == _next(letter))) {
      return [
        [letter, text.substring(0, run[0].$1).trim()],
        ..._texts(text, run)
      ];
    }
  }
  return [
    [letter, text.trim()]
  ];
}

/// Satır başındaki şık ve aynı satırda ardından okunan şıklar: [[harf, şık]…] ya da null. Düzgün "A) …" her zaman; bozuk
/// okunmuş biçim ("Cc)", "©)", "p)", "8)"…) ve başında bir-iki karakter gürültü olan satır ("7 B) …") yalnız harfi [allowed]
/// içindeyken (sorunun henüz okunmamış şıkları); [seq] son okunan şık.
List<List<String>>? _optMatch(String line, String allowed, [String? seq]) {
  String? letter, rest;
  final m = _qOpt.firstMatch(line);
  if (m != null) {
    letter = m.group(1)!.toUpperCase();
    rest = m.group(2)!;
  } else {
    final nz = _noise.firstMatch(line);
    final mm = nz != null && !_noiseNum.hasMatch(nz.group(1)!) ? _qOpt.firstMatch(line.substring(nz.end)) : null;
    if (mm != null && (allowed.isNotEmpty ? '${allowed}A' : 'AB').contains(mm.group(1)!)) {
      letter = mm.group(1)!;
      rest = mm.group(2)!;
    } else if (allowed.isNotEmpty) {
      final a = _optAny.firstMatch(line);
      if (a != null) {
        final raw = a.group(1)!, closer = a.group(2)!;
        final r = a.group(3)!;
        rest = r;
        letter = _pick(raw, allowed, null, seq);
        if (letter != null && closer == ',' && letter != _next(seq)) letter = null;
        if (letter != null && RegExp(r'^[0-9]$').hasMatch(raw)) {
          // "8)", "0)", "8.3": soru numarası olmasın
          if (r.trimRight().endsWith('?') ||
              r.length > 80 ||
              (closer == '.' && !(_isLower(r.isEmpty ? '' : r[0]) || r.length <= 12))) {
            letter = null;
          }
        }
      }
      if (letter == null) {
        final b = _optBare.firstMatch(line);
        if (b != null && _pick(b.group(1)!, allowed, null, seq) == _next(seq)) {
          letter = _next(seq);
          rest = b.group(2)!;
        }
      }
      if (letter == null && allowed.contains('C')) {
        final c = _optBareC.firstMatch(line);
        if (c != null) {
          letter = 'C';
          rest = c.group(1)!;
        }
      }
    }
  }
  if (letter == null) return null;
  return _tail(letter, rest!, allowed.contains(letter) ? allowed : 'ABCDE');
}

/// Sorunun henüz okunmamış şık harfleri.
String _free(List<List<String>> opts) {
  final have = {for (final o in opts) o[0]};
  return [for (final l in 'ABCDE'.split('')) if (!have.contains(l)) l].join();
}

void _close(List<(List<String>, List<List<String>>)> segs, List<String> buf, List<List<String>> opts) {
  segs.add((buf, [...opts]..sort((a, b) => a[0].compareTo(b[0]))));
}

/// Kameradan ya da belgeden okunmuş yazıyı sorulara böler: [(numara, ortak parça, soru gövdesi, [(harf, şık)])].
///
/// Şıklar (A'dan başlayan satırlar; yan yana basılmış şıklar yazı tanımada "A, C, E, B, D" sırasıyla da gelebilir) soru sonunu
/// belirler; şıklardan önceki yazıda numaralı SON satır sorunun başıdır, ondan önceki uzun yazı birkaç soruya ortak parçadır
/// ("1. - 3. soruları aşağıdaki parçaya göre cevaplayınız" satırı aralığı verir). Parça, aralıktaki sorulara; aralık yoksa hemen
/// sonraki soruya ve parçaya gönderme yapan ("parçaya göre", "passage"…) sonraki sorulara eklenir. Numarası okunamayan soru,
/// parçanın aralığının başı, öncekinin bir fazlası ya da sonrakinin bir eksiği (ilk soruysa [expected]) sayılır; aynı numara iki
/// kez okunduysa (örtüşen kareler) şıkkı çok olan, eşitse gövdesi uzun olan kalır. İkiden az şıkkı olan soru atılır.
// ---------------------------------------------------------------- kareler arası oylama (aynı sorunun birkaç karedeki okunuşları)

/// ocrJoin(..., perFrame: true): birleşik yazı, ardından her karenin kendi yazısı bu işaretle ayrılarak.
const String frameSep = '\f';
const String _qLetters = 'abcçdefgğhıijklmnoöprsştuüvyzqwxâîû';
Map<String, double> _lmTable = const {};
double _lmFloor = 0.0;

/// Harf üçlüsü modeli (tools/egitim/harf3.json; telefonda assets/ocr/harf3.json) yüklenir; yüklenmezse bütün yazılar eşit sayılır.
void setQualityTable(String json) {
  try {
    final m = jsonDecode(json) as Map<String, dynamic>;
    _lmFloor = (m['taban'] as num).toDouble();
    _lmTable = {for (final e in (m['u'] as Map<String, dynamic>).entries) e.key: (e.value as num).toDouble()};
  } catch (_) {
    _lmTable = const {};
    _lmFloor = 0.0;
  }
}

bool get qualityTableLoaded => _lmTable.isNotEmpty;

/// Harf üçlüsü modeli için yazı: küçük harf (Türkçe I/İ), rakamlar "0", boşluklar tek boşluk, öteki işaretler "#" (Windows: qnorm).
String qnorm(String text) {
  final t = text.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
  final out = StringBuffer();
  for (final ch in t.split('')) {
    if (_qLetters.contains(ch)) {
      out.write(ch);
    } else if (ch.compareTo('0') >= 0 && ch.compareTo('9') <= 0 && ch.length == 1) {
      out.write('0');
    } else if (ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r') {
      out.write(' ');
    } else {
      out.write('#');
    }
  }
  return out.toString().replaceAll(RegExp(r' +'), ' ').trim();
}

/// Yazının düzgünlüğü: harf üçlülerinin ortalama log10 olasılığı (soru bankasından); bozuk okunmuş yazıda düşüktür.
double textQuality(String text) {
  final t = ' ${qnorm(text)} ';
  if (t.length < 5) return _lmFloor;
  var total = 0.0;
  for (var i = 0; i + 2 < t.length; i++) {
    total += _lmTable[t.substring(i, i + 3)] ?? _lmFloor;
  }
  return total / (t.length - 2);
}

// ---------------------------------------------------------------- yazı tanımanın karıştırdığı harflerin sözlükle düzeltilmesi

final RegExp _token = RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşüâîûÂÎÛ0-9]+');
const List<(String, String)> _confuse = [
  ('ı', 'i'), ('i', 'ı'), ('l', 'i'), ('i', 'l'), ('rn', 'm'), ('m', 'rn'), ('cl', 'd'), ('s', 'ş'), ('ş', 's'), //
  ('g', 'ğ'), ('ğ', 'g'), ('u', 'ü'), ('ü', 'u'), ('o', 'ö'), ('ö', 'o'), ('c', 'ç'), ('ç', 'c'), ('e', 'c'), ('c', 'e'), //
  ('q', 'g'), ('h', 'b'), ('1', 'l'), ('1', 'i'), ('0', 'o'), ('5', 's'), ('ı', 'l'), ('l', 'ı'),
];
Map<String, int> _vocab = const {};

/// Sözlük (tools/egitim/sozcukler.json; telefonda assets/ocr/sozcukler.json) yüklenir; yüklenmezse düzeltme yapılmaz.
void setVocabulary(String json) {
  try {
    _vocab = {for (final e in (jsonDecode(json) as Map<String, dynamic>).entries) e.key: (e.value as num).toInt()};
  } catch (_) {
    _vocab = const {};
  }
}

bool get vocabularyLoaded => _vocab.isNotEmpty;

String _lowTr(String w) => w.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

bool _isDigit(String ch) => ch.length == 1 && ch.compareTo('0') >= 0 && ch.compareTo('9') <= 0;

/// Sözlükte olmayan sözcükte yazı tanımanın karıştırdığı tek bir harf değiştirilince sözlükte olan tek (ya da açık ara en sık)
/// sözcük çıkıyorsa o yazılır ("anlatılrnak" -> "anlatılmak"); yoksa sözcük olduğu gibi kalır (Windows: fix_word).
String fixWord(String word) {
  if (_vocab.isEmpty || word.length < 4) return word;
  final chars = word.split('');
  if (chars.every(_isDigit)) return word;
  final letters = [for (final ch in chars) if (!_isDigit(ch)) ch];
  if (letters.length >= 2 && letters.every((ch) => ch == ch.toUpperCase() && ch != ch.toLowerCase())) return word;
  final w = _lowTr(word);
  if (_vocab.containsKey(w)) return word;
  final found = <String, int>{};
  for (final (a, b) in _confuse) {
    var i = w.indexOf(a);
    while (i >= 0) {
      final cand = w.substring(0, i) + b + w.substring(i + a.length);
      final n = _vocab[cand];
      if (n != null) found[cand] = n;
      i = w.indexOf(a, i + 1);
    }
  }
  if (found.isEmpty) return word;
  final ranked = found.entries.toList()
    ..sort((x, y) => x.value != y.value ? y.value.compareTo(x.value) : x.key.compareTo(y.key));
  if (ranked.length > 1 && ranked[0].value < 3 * ranked[1].value) return word;
  var best = ranked[0].key;
  final first = word[0];
  if (first != first.toLowerCase() && first == first.toUpperCase()) best = best[0].toUpperCase() + best.substring(1);
  return best;
}

/// Satırdaki sözcükler [fixWord] ile düzeltilir (yalnız yazı tanımadan gelen yazıda: [ocrJoin]) (Windows: fix_line).
String fixLine(String line) => line.replaceAllMapped(_token, (m) => fixWord(m.group(0)!));

bool _better((int, double) a, (int, double) b) => a.$1 != b.$1 ? a.$1 > b.$1 : a.$2 > b.$2;

/// Aynı numaralı sorunun okunuşları -> tek soru: şıkkı çok olan (eşitse kökü düzgün olan) esas alınır; her şık için en düzgün okunuş
/// seçilir, esasta eksik şık başka kareden tamamlanır; kök, en uzunun %80'inden kısa olmayan okunuşların en düzgünüdür; parça
/// esasınki (yoksa en uzunu) (Windows: _vote).
(int?, String, String, List<(String, String)>) _vote(List<(int?, String, String, List<(String, String)>)> cands) {
  var base = cands[0];
  for (final c in cands.skip(1)) {
    if (_better((c.$4.length, textQuality(c.$3)), (base.$4.length, textQuality(base.$3)))) base = c;
  }
  var longest = 0;
  for (final c in cands) {
    if (c.$3.length > longest) longest = c.$3.length;
  }
  var stem = base.$3;
  for (final c in cands) {
    if (c.$3.length >= 0.8 * longest && textQuality(c.$3) > textQuality(stem)) stem = c.$3;
  }
  var passage = base.$2;
  if (passage.isEmpty) {
    for (final c in cands) {
      if (c.$2.length > passage.length) passage = c.$2;
    }
  }
  final opts = <(String, String)>[];
  for (final letter in 'ABCDE'.split('')) {
    final texts = [
      for (final c in cands)
        for (final o in c.$4)
          if (o.$1 == letter) o.$2
    ];
    if (texts.isNotEmpty && (base.$4.any((o) => o.$1 == letter) || base.$4.length < 5)) {
      var best = texts[0];
      for (final t in texts.skip(1)) {
        if (textQuality(t) > textQuality(best)) best = t;
      }
      opts.add((letter, best));
    }
  }
  return (base.$1, passage, stem, opts);
}

/// Kameradan ya da belgeden okunmuş yazıyı sorulara böler ([_splitOne]). Yazı ocrJoin(..., perFrame: true) ile geldiyse her parça
/// ayrı bölünür ve aynı numaralı sorunun okunuşları oylanır ([_vote]) (Windows: split_exam).
Set<String> _qWords((int?, String, String, List<(String, String)>) q) => <String>{
      for (final m in _word.allMatches('${q.$3} ${[for (final o in q.$4) o.$2].join(' ')}'))
        if (m.group(0)!.length >= 3) _low(m.group(0)!)
    };

/// Başka karelerde okunmuş sorulardan içeriği (kök + şıklar, en az üç harfli sözcükler) bununla aynı olanın numarası: ortak
/// sözcükler bütün sözcüklerin en az %60'ı; birden çoksa en benzeri. Yoksa null.
int? _twin((int?, String, String, List<(String, String)>) q,
    Map<int, List<(int?, String, String, List<(String, String)>)>> byN) {
  final words = _qWords(q);
  if (words.isEmpty) return null;
  int? best;
  var score = 0.6;
  for (final e in byN.entries) {
    final other = _qWords(e.value.first);
    if (other.isEmpty) continue;
    final sim = words.intersection(other).length / words.union(other).length;
    if (sim >= score && (best == null || sim > score)) {
      best = e.key;
      score = sim;
    }
  }
  return best;
}

List<(int?, String, String, List<(String, String)>)> splitExam(String text, [int? expected]) {
  if (!text.contains(frameSep)) return _splitOne(text, expected);
  final parts = text.split(frameSep);
  final main = _splitOne(parts[0], expected);
  final byN = <int, List<(int?, String, String, List<(String, String)>)>>{};
  for (final q in main) {
    if (q.$1 != null) byN.putIfAbsent(q.$1!, () => []).add(q);
  }
  final extra = <int>[];
  for (final part in parts.skip(1)) {
    // tek karede numarası görünmeyen (kadraj dışında kalan) soru "sıradaki soru" sayılmaz (30. soru bir de 97 diye
    // çıkıyordu): numarası okunmadıysa içeriği aynı olan soruya katılır, öyle bir soru yoksa atılır
    for (final q in _splitOne(part)) {
      if (q.$1 == null) {
        final twin = _twin(q, byN);
        if (twin != null) {
          byN[twin]!.add((twin, q.$2, q.$3, q.$4));
          continue;
        }
      }
      if (q.$1 == null) continue;
      if (!byN.containsKey(q.$1)) {
        byN[q.$1!] = [];
        extra.add(q.$1!);
      }
      byN[q.$1]!.add(q);
    }
  }
  extra.sort();
  return [
    for (final q in main) q.$1 == null ? q : _vote(byN[q.$1]!),
    for (final n in extra) _vote(byN[n]!),
  ];
}

List<(int?, String, String, List<(String, String)>)> _splitOne(String text, [int? expected]) {
  final lines = [
    for (final ln in text.replaceAll('\r', '\n').split('\n'))
      if (ln.trim().isNotEmpty) ln.trim()
  ];
  final segs = <(List<String>, List<List<String>>)>[];
  var buf = <String>[];
  var opts = <List<String>>[];
  for (final line in lines) {
    final free = opts.isNotEmpty ? _free(opts) : '';
    final seq = opts.isNotEmpty ? opts.last[0] : null;
    final inl = _inlineOptions(line);
    if (inl != null) {
      // yeni soru: "[3. kök] A) x B) y …"
      if (opts.isNotEmpty) {
        _close(segs, buf, opts);
        buf = <String>[];
      }
      if (inl.$1.isNotEmpty) buf.add(inl.$1);
      opts = inl.$2;
      continue;
    }
    // önceki satır bozuk okunmuş A şıkkı olabilir ("A6", "A] x"): B şıkkı bozuk okunmuş olsa da aranır
    final broken = opts.isEmpty && buf.isNotEmpty && !_qNum.hasMatch(buf.last) && _brokenA.hasMatch(buf.last);
    final o = _optMatch(line, opts.isNotEmpty ? free : (broken ? 'BCDE' : ''), opts.isNotEmpty ? seq : (broken ? 'A' : null));
    if (o != null) {
      final letter = o[0][0];
      if (opts.isEmpty && letter == 'A') {
        opts = o;
        continue;
      }
      if (opts.isNotEmpty && o.every((x) => free.contains(x[0]))) {
        // sıradaki şık(lar) (yan yana basılmışlar "A, C, E, B, D" sırasıyla da gelebilir)
        opts.addAll(o);
        continue;
      }
      if (opts.isNotEmpty && letter == 'A') {
        // yeni sorunun şıkları (önceki sorunun kalan şıkları okunamamış)
        _close(segs, buf, opts);
        buf = <String>[];
        opts = o;
        continue;
      }
      if (opts.isEmpty && letter == 'B' && buf.isNotEmpty) {
        final a = _brokenA.firstMatch(buf.last);
        if (a != null && !_qNum.hasMatch(buf.last)) {
          // "A4", "A] x": A şıkkı bozuk okunmuş
          buf.removeLast();
          opts = [
            ['A', a.group(1)!.trim()],
            ...o
          ];
          continue;
        }
        if (_stemEnd.hasMatch(buf.last)) {
          // A şıkkı hiç okunamamış: soru kökünden sonra B ile başlar
          opts = o;
          continue;
        }
      }
    }
    if (opts.isNotEmpty) {
      if (_qNum.hasMatch(line) ||
          groupRange(line) != null ||
          !free.contains('E') ||
          opts.last[1].length + line.length > optionMax) {
        _close(segs, buf, opts);
        buf = [line];
        opts = <List<String>>[];
      } else {
        opts.last[1] = ('${opts.last[1]} $line').trim();
      }
      continue;
    }
    buf.add(line);
  }
  if (opts.isNotEmpty) _close(segs, buf, opts);

  // [numara, aralık, parça yazısı, kök, şıklar, önünde biten parçalar]
  final items = <_Item>[];
  final looseAt = <int>{}; // numarası noktasız okunan soruların sırası
  for (final (sbuf, sopts0) in segs) {
    var sopts = [for (final x in sopts0) (x[0], x[1])];
    final have = {for (final x in sopts) x.$1};
    final kept = <String>[];
    for (final line in sbuf) {
      // okuma sırası karışıp kökün önüne/içine düşmüş eksik şıklar ("B) …", "D) …")
      final m = _qOpt.firstMatch(line);
      if (m != null && !have.contains(m.group(1)!.toUpperCase()) && !_qNum.hasMatch(line)) {
        sopts = [...sopts, (m.group(1)!.toUpperCase(), m.group(2)!.trim())]..sort((a, b) => a.$1.compareTo(b.$1));
        have.add(m.group(1)!.toUpperCase());
      } else {
        kept.add(line);
      }
    }
    int? start;
    (int, String)? head;
    var loose = false;
    for (var i = kept.length - 1; i >= 0; i--) {
      if (_qNum.hasMatch(kept[i]) && _groupAt(kept, i).$1 == null) {
        start = i;
        final m = _qNum.firstMatch(kept[i])!;
        head = (int.parse(m.group(1)!), m.group(2)!);
        break;
      }
    }
    if (start == null) {
      for (var i = kept.length - 1; i >= 0; i--) {
        if (_groupAt(kept, i).$1 != null || (i > 0 && _groupAt(kept, i - 1).$1 != null)) continue;
        head = _looseNum(kept, i);
        if (head != null) {
          start = i;
          loose = true;
          break;
        }
      }
    }
    List<String> pre, stemLines;
    int? n;
    if (start == null) {
      pre = const [];
      stemLines = kept;
      for (var i = 0; i < kept.length; i++) {
        final (r, used) = _groupAt(kept, i);
        if (r != null) {
          // numarası okunamamış, aralık satırından sonra gelen soru: son (en çok üç) satır kök, öncesi parça
          final k = i + used;
          final rest = kept.sublist(k);
          var j = rest.length - 1;
          while (j > 0 && rest.length - j < 3 && !_sentEnd.any(rest[j - 1].trimRight().endsWith)) {
            j -= 1;
          }
          if (j < 0) j = 0;
          pre = [...kept.sublist(0, k), ...rest.sublist(0, j)];
          stemLines = rest.sublist(j);
          break;
        }
      }
    } else {
      pre = kept.sublist(0, start);
      n = head!.$1;
      stemLines = [if (head.$2.isNotEmpty) head.$2, ...kept.sublist(start + 1)];
    }
    (int, int)? rng;
    var body = <String>[];
    final found = <((int, int), String)>[];
    var i = 0;
    while (i < pre.length) {
      final (r, used) = _groupAt(pre, i);
      if (r != null) {
        if (rng != null && body.isNotEmpty) found.add((rng, body.join(' ').trim()));
        rng = r;
        body = <String>[]; // aralık satırından önceki yazı bu parçaya ait değil
        i += used;
        continue;
      }
      if (rng != null && _qNum.hasMatch(pre[i])) {
        // şıkları okunamamış numaralı soru: aralığın parçası burada biter
        found.add((rng, body.join(' ').trim()));
        rng = null;
        body = <String>[];
        i += 1;
        continue;
      }
      body.add(pre[i]);
      i += 1;
    }
    var preText = body.join(' ').trim();
    if (rng == null && preText.length < passageMin) {
      if (preText.isNotEmpty && items.isNotEmpty && body.length <= 2 && !body.any(_qNum.hasMatch)) {
        // kısa ara yazı: önceki sorunun son şıkkının devamı
        final last = items.last.opts;
        last[last.length - 1] = (last.last.$1, ('${last.last.$2} $preText').trim());
      }
      preText = '';
    }
    if (loose) looseAt.add(items.length);
    items.add(_Item(n, rng, preText, stemLines.join('\n').trim(), sopts, found));
  }

  // noktasız numara: aralığın dışındaysa ya da noktalı numarası okunan en yakın soruyla sıra tutmuyorsa okunamamış sayılır
  final strict = [
    for (var i = 0; i < items.length; i++)
      if (items[i].n != null && !looseAt.contains(i)) (i, items[i].n!)
  ];
  for (final i in looseAt) {
    final it = items[i];
    final r = it.rng;
    if (r != null && !(r.$1 <= it.n! && it.n! <= r.$2)) {
      it.n = null;
    } else if (strict.isNotEmpty) {
      var best = strict.first;
      for (final x in strict) {
        if ((x.$1 - i).abs() < (best.$1 - i).abs()) best = x;
      }
      if (it.n != best.$2 + (i - best.$1)) it.n = null;
    }
  }

  // numaralar: okunamayan, parçanın aralığının başı ya da öncekinin bir fazlası sayılır
  int? lastN;
  for (final it in items) {
    it.n ??= it.rng != null ? it.rng!.$1 : (lastN != null ? lastN + 1 : null);
    if (it.n != null) lastN = it.n;
  }
  var lead = 0; // baştaki numarası okunamayan sorular
  while (lead < items.length && items[lead].n == null) {
    lead++;
  }
  // öncekinden çıkarılamadıysa sonrakinin bir eksiği
  for (var k = items.length - 2; k >= 0; k--) {
    final nx = items[k + 1].n;
    if (items[k].n == null && nx != null && nx > 1) items[k].n = nx - 1;
  }
  // baştakiler "sıradaki soru"dan (expected) sayılır; ama yazıda sonraki sorunun numarası okunduysa ve sıradaki soru ondan
  // çıkan numaradan 2'den çok uzaksa (eski sınavdan kalmış ya da sayfa sırasız çekilmiş) yazıdaki sıra geçerlidir
  if (lead > 0 && expected != null && (items[0].n == null || (items[0].n! - expected).abs() <= 2)) {
    for (var k = 0; k < lead; k++) {
      items[k].n = expected + k;
    }
  }
  // yanlış okunmuş numara ("34." yerine "54."): iki yanındaki sorular ardışık bir boşluk bırakıyorsa o boşluğun numarasıdır
  for (var k = 1; k < items.length - 1; k++) {
    final p = items[k - 1].n, nn = items[k].n, q = items[k + 1].n;
    if (p != null && q != null && q - p == 2 && nn != p + 1) items[k].n = p + 1;
  }

  // ortak parçalar: aralık satırı okunduysa aralıktaki HER soruya (yazıdaki sırası ne olursa olsun; iki karede okunduysa uzunu);
  // aralık okunamadıysa parça, hemen sonraki ve onu izleyen, parçaya gönderme yapan sorulara
  final ranges = <((int, int), String)>[];
  for (final it in items) {
    for (final (r, t) in [...it.found, if (it.rng != null && it.preText.isNotEmpty) (it.rng!, it.preText)]) {
      if (t.isEmpty) continue;
      final same = ranges.indexWhere((x) => x.$1 == r);
      if (same >= 0) {
        if (t.length > ranges[same].$2.length) ranges[same] = (r, t);
      } else {
        ranges.add((r, t));
      }
    }
  }

  // Parçaya gönderme yapmayan soru, hemen sonraki soru (kendi parçası yok, numarası ardışık) parçaya gönderme yapıyorsa aynı
  // parçanın sorusudur.
  bool bridges(int k) {
    if (k + 1 >= items.length) return false;
    final a = items[k], b = items[k + 1];
    return b.preText.isEmpty &&
        b.rng == null &&
        _refers.hasMatch(b.stem) &&
        (a.n == null || b.n == null || b.n == a.n! + 1);
  }

  final out = <(int?, String, String, List<(String, String)>)>[];
  var chain = '';
  for (var k = 0; k < items.length; k++) {
    final it = items[k];
    final n = it.n;
    final hit = [
      for (final r in ranges)
        if (n != null && r.$1.$1 <= n && n <= r.$1.$2) r.$2
    ];
    final own = it.rng == null ? it.preText : '';
    final refers = _refers.hasMatch(it.stem);
    String use;
    if (hit.isNotEmpty) {
      use = hit.last;
      if (own.length > use.length) use = own; // aralığın parçası eksik okunmuş, sorunun önünde daha uzunu var
      chain = '';
    } else if (own.isNotEmpty && (refers || bridges(k))) {
      // parçanın ilk sorusu parçayı anmasa da sonraki anıyorsa
      use = chain = own;
    } else if (chain.isNotEmpty && (refers || bridges(k) || _related(it.stem, chain))) {
      use = chain;
    } else {
      use = chain = '';
    }
    if (it.opts.length >= 2) out.add((n, use, it.stem, it.opts));
  }
  final best = <int, (int?, String, String, List<(String, String)>)>{};
  final order = <Object>[];
  for (final q in out) {
    final key = q.$1;
    if (key == null) {
      order.add(q);
      continue;
    }
    final old = best[key];
    if (old == null) {
      best[key] = q;
      order.add(key);
    } else if (q.$4.length > old.$4.length || (q.$4.length == old.$4.length && q.$3.length > old.$3.length)) {
      best[key] = q;
    }
  }
  return [for (final x in order) x is int ? best[x]! : x as (int?, String, String, List<(String, String)>)];
}

class _Item {
  _Item(this.n, this.rng, this.preText, this.stem, this.opts, this.found);
  int? n;
  final (int, int)? rng;
  final String preText;
  final String stem;
  final List<(String, String)> opts;
  final List<((int, int), String)> found;
}

/// Yerel model için önceden verilmiş ortak paragrafın başı: birden çok soruysa "3. - 5. soruları aşağıdaki parçaya göre
/// cevaplayınız." satırı, ardından paragrafın yazısı (sesle / yazıyla verildiyse; kamerayla çekildiyse karelerinin yazısı sorunun
/// karelerininkiyle birlikte arkasından gelir). [splitExam] bu satırla paragrafı aralıktaki sorulara ekler (Windows: passage_head).
String localPassageHead(List<int> numbers, [String text = '']) {
  final nums = {...numbers}.toList()..sort();
  final lines = <String>[];
  if (nums.length >= 2 && nums.last - nums.first <= 10) {
    lines.add('${nums.first}. - ${nums.last}. soruları aşağıdaki parçaya göre cevaplayınız.');
  }
  if (text.trim().isNotEmpty) lines.add(text.trim());
  return lines.join('\n');
}

/// [splitExam]'ın kısa biçimi: [(numara, gövde, [(harf, şık)])]; gövde = ortak parça + soru.
List<(int?, String, List<(String, String)>)> splitQuestions(String text, [int? expected]) => [
      for (final (n, p, stem, opts) in splitExam(text, expected)) (n, p.isNotEmpty ? '$p\n\n$stem'.trim() : stem, opts)
    ];

String localFmt(String template, String value) => template.replaceFirst('%s', value);

// ------------------------------------------------------------------ uzun soru yazısı (Windows: local_budget, local_chunks, merge_answers)

/// Bağlamdan cevap (160 belirteç) ve talimat için ayrılan belirteç.
const int localReserve = 500;

/// Yerel modele bir seferde verilecek soru yazısı (harf): bağlamdan cevap ve talimat payı düşülür, belirteç başına 2 harf sayılır
/// (okuma hatalı Türkçe yazıda belirteç başına 2–3 harf; az sayılır ki sığsın). iPhone'da bağlam 2048: 3096 harf.
int localBudget(int contextSize) {
  final v = (contextSize - localReserve) * 2;
  return v > 800 ? v : 800;
}

final RegExp _qStart = RegExp(r'^\s*(?:soru\s*)?\d{1,3}\s*[\.\)]', caseSensitive: false);

/// Soru yazısını modele sığan parçalara böler: önce soru başlarından (satır başında numara), sığmayan soru satırlarından, sığmayan
/// satır boşluktan; parçalar sırayla, her biri en çok [budget] harf.
List<String> localChunks(String text, int budget) {
  final t = text.trim();
  if (t.isEmpty) return const [];
  if (t.length <= budget) return [t];
  final blocks = <String>[];
  var cur = <String>[];
  for (final line in t.split('\n')) {
    if (cur.isNotEmpty && _qStart.hasMatch(line)) {
      blocks.add(cur.join('\n'));
      cur = <String>[];
    }
    cur.add(line);
  }
  if (cur.isNotEmpty) blocks.add(cur.join('\n'));
  final pieces = <String>[];
  for (final block in blocks) {
    if (block.length <= budget) {
      pieces.add(block);
      continue;
    }
    for (var line in block.split('\n')) {
      while (line.length > budget) {
        var cut = line.lastIndexOf(' ', budget);
        if (cut <= 0) cut = budget;
        pieces.add(line.substring(0, cut));
        line = line.substring(cut).trimLeft();
      }
      if (line.isNotEmpty) pieces.add(line);
    }
  }
  final out = <String>[];
  var acc = '';
  for (final piece in pieces) {
    if (acc.isNotEmpty && acc.length + 1 + piece.length > budget) {
      out.add(acc);
      acc = piece;
    } else {
      acc = acc.isEmpty ? piece : '$acc\n$piece';
    }
  }
  if (acc.isNotEmpty) out.add(acc);
  return out;
}

final RegExp _answerLine = RegExp(r'^Soru (\d+), ([A-E])$');

/// Parçaların temizlenmiş cevapları -> tek cevap: her numaranın ilki, sırayla; hiç cevap yoksa ve bir parça "SORU YOK" dediyse
/// SORU YOK; hiçbiri yoksa boş.
String mergeLocalAnswers(List<String> parts) {
  final lines = <String>[];
  final seen = <int>{};
  var none = false;
  for (final clean in parts) {
    for (final raw in clean.split('\n')) {
      final line = raw.trim();
      final m = _answerLine.firstMatch(line);
      if (m != null) {
        if (seen.add(int.parse(m.group(1)!))) lines.add(line);
      } else if (line == 'SORU YOK') {
        none = true;
      }
    }
  }
  if (lines.isNotEmpty) return lines.join('\n');
  return none ? 'SORU YOK' : '';
}

/// Model hatası soru yazısının bağlama sığmamasından mı (llama.cpp: "prompt too long", "exceeds the available context size").
bool localTooLong(String message) {
  final m = message.toLowerCase();
  return m.contains('too long') || m.contains('context');
}
