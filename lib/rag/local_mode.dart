/// Yerel yapay zeka (telefondaki dil modeli) yapay zeka listesinde: yeri ve kuralları. Windows'taki karşılığı sk/local_ai.py;
/// özdeşlik sınaması tools/yerel_uret.py → test/yerel_test.dart.
///
/// Yeri (localMode): off kapalı · first ilk sırada (önce yerel modelin cevabı okunur, ötekilerin cevabı gelince yenilenir) ·
/// last son sırada (önce ötekiler, yerel model en son; farklı dediği sorular söylenir; ötekiler veremezse yerel cevap) ·
/// fallback yalnız ötekilere ulaşılamazsa (varsayılan). Yerel model resim göremez: okunan yazıyı, PDF yazısını ya da sesle
/// okunan soruyu çözer.
library;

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

/// İki sütunlu karede sütunları ayıran dikey boşluğun yeri (kare oranı); tek sütunsa null. Boşluk: karenin ortasına yakın
/// (0,30–0,70), hiçbir (ya da satırların %10'undan azı) satırın kesmediği, iki yanında en az üçer satır olan ve iki yandaki
/// satırların aynı yüksekliklerde yan yana durduğu yer (Windows: _gutter).
double? _gutter(List<OcrLine> rows) {
  if (rows.length < 6) return null;
  (int, double, double)? best; // (kesen, ortaya uzaklık, x)
  final limit = rows.length ~/ 10 > 1 ? rows.length ~/ 10 : 1;
  for (var step = 30; step <= 70; step++) {
    final x = step / 100.0;
    final cross = rows.where((r) => r.$2 < x && x < r.$4).length;
    if (cross > limit) continue;
    final left = rows.where((r) => r.$4 <= x).toList();
    final right = rows.where((r) => r.$2 >= x).toList();
    if (left.length < 3 || right.length < 3) continue;
    final side = right.where((r) => left.any((l) => l.$3 < r.$5 && r.$3 < l.$5)).length;
    if (side < 2) continue;
    final dist = (x - 0.5).abs();
    if (best == null || cross < best.$1 || (cross == best.$1 && dist < best.$2)) best = (cross, dist, x);
  }
  return best?.$3;
}

/// Bir karenin satırları okuma sırasıyla: yukarıdan aşağı, soldan sağa; iki sütunlu karede önce sol sütun, sonra sağ sütun.
/// İki sütuna yayılan satır (başlık, ortak yönerge) bölge sınırıdır: önceki bölgenin sol ve sağ sütunu ondan önce yazılır.
List<OcrLine> _frameOrder(List<OcrLine> lines) {
  final idx = [for (var i = 0; i < lines.length; i++) i]..sort((i, j) {
      final a = lines[i], b = lines[j];
      final ya = _row(a), yb = _row(b);
      if (ya != yb) return ya.compareTo(yb);
      final c = a.$2.compareTo(b.$2);
      return c != 0 ? c : i.compareTo(j);
    });
  final rows = [for (final i in idx) lines[i]];
  final x = _gutter(rows);
  if (x == null) return rows;
  final out = <OcrLine>[], left = <OcrLine>[], right = <OcrLine>[];
  for (final r in rows) {
    if (r.$4 <= x) {
      left.add(r);
    } else if (r.$2 >= x) {
      right.add(r);
    } else {
      out
        ..addAll(left)
        ..addAll(right)
        ..add(r);
      left.clear();
      right.clear();
    }
  }
  return out
    ..addAll(left)
    ..addAll(right);
}

/// Birkaç karenin yazı tanıma satırları [(metin, x0, y0, x1, y1)] -> tek metin: her kare okuma sırasıyla (iki sütunlu karede
/// önce sol sütun); aynı satır ikinci kez yazılmaz. Çok uzunsa kesilir.
String ocrJoin(List<List<(String, double, double, double, double)>> frames, {int limit = 6000}) {
  final out = <String>[];
  final seen = <String>{};
  var size = 0;
  for (final lines in frames) {
    for (final l in _frameOrder(lines)) {
      final text = l.$1;
      final key = _norm(text);
      if (key.isEmpty || !seen.add(key)) continue;
      out.add(text.trim());
      size += text.length + 1;
      if (size >= limit) return out.join('\n');
    }
  }
  return out.join('\n');
}

// ------------------------------------------------------------------ yazıyı sorulara bölme (Windows: sk/local_exam.py split_exam)

final RegExp _qNum = RegExp(r'^\s*(?:soru\s*)?(\d{1,3})\s*[\.\)]\s*(.*)$', caseSensitive: false);
final RegExp _qOpt = RegExp(r'^\s*\(?([A-Ea-e])\s*[\)\.]\s*(.*)$');
final RegExp _qInline = RegExp(r'(?:(?<=\s)|^)\(?([A-E])\)\s');
final RegExp _groupTr = RegExp(
    r"(\d{1,3})\s*(?:\.|'?[^\s\d.]{1,4})?\s*(?:-|–|—|ve|ile|ila)\s*(\d{1,3})\s*(?:\.|'?[^\s\d.]{1,4})?\s*(?:[^\s\d]{1,12}\s+){0,2}soru",
    caseSensitive: false);
final RegExp _groupEn = RegExp(r'\bquestions?\s+(\d{1,3})\s*(?:-|–|—|to|through|and|&)\s*(\d{1,3})\b', caseSensitive: false);
final RegExp _refers = RegExp(r'parça|metin|paragraf|yukarıdaki|yazar|passage|text|author|paragraph', caseSensitive: false);
final RegExp _cue = RegExp(r'göre|cevapla|ilgili|bağlı|dayan', caseSensitive: false);

// Yazı tanımanın şık harflerini bozması: "Cc)", "©)", "©7", "8)", "0)", "€)", "A]", "B}"… Yalnız sıradaki şık beklenirken kabul edilir.
final RegExp _optAny = RegExp(r'^\s*[\(\[]?\s*(Cc|[A-Ea-e©€80OÖ])\s*[\)\]\}\|\.]\s*(.*)$');
final RegExp _optBareC = RegExp(r'^\s*©\s*(.*)$');
const Map<String, String> _aliases = {'Cc': 'C', '©': 'C', '€': 'E', '8': 'B', '0': 'D', 'O': 'D', 'Ö': 'D'};
final RegExp _brokenA = RegExp(r'^\s*[\(\[]?\s*[A4]\s*[\)\]\}\|\.]?\s*([^a-zçğıöşü\s?].{0,38})$');
final RegExp _stemEnd = RegExp(r'(\?|-{3,}\.?|…)\s*$');

/// Bundan kısa, numarasız ara yazı parça sayılmaz (önceki şıkkın devamı ya da üst bilgi).
const int passageMin = 120;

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

/// Şık satırı: (harf, metin) ya da null. Düzgün "A) …" her zaman; bozuk okunmuş biçim yalnız [expected] harfi beklenirken.
(String, String)? _optMatch(String line, String? expected) {
  final m = _qOpt.firstMatch(line);
  if (m != null) return (m.group(1)!.toUpperCase(), m.group(2)!.trim());
  if (expected == null) return null;
  final a = _optAny.firstMatch(line);
  if (a != null) {
    final letter = _aliases[a.group(1)!] ?? a.group(1)!.toUpperCase();
    if (letter == expected) return (letter, a.group(2)!.trim());
  }
  if (expected == 'C') {
    final c = _optBareC.firstMatch(line);
    if (c != null) return ('C', c.group(1)!.trim());
  }
  return null;
}

/// Satırdaki yan yana şıklar ("… A) x B) y C) z"): (öndeki yazı, [[harf, şık]]) ya da null. Şıklar [first] harfinden başlayıp
/// sırayla ilerlemeli ve en az ikisi aynı satırda olmalı.
(String, List<List<String>>)? _inlineOptions(String line, [String first = 'A']) {
  final parts = [for (final m in _qInline.allMatches(line)) (m.start, m.group(1)!)];
  for (var i = 0; i < parts.length; i++) {
    final (pos, letter) = parts[i];
    if (letter != first) continue;
    final run = [parts[i]];
    for (final (pos2, l2) in parts.skip(i + 1)) {
      if (l2.codeUnitAt(0) == run.last.$2.codeUnitAt(0) + 1) run.add((pos2, l2));
    }
    if (run.length < 2) continue;
    final out = <List<String>>[];
    for (var j = 0; j < run.length; j++) {
      final (p0, l0) = run[j];
      final end = j + 1 < run.length ? run[j + 1].$1 : line.length;
      final piece = line.substring(p0, end);
      out.add([l0, piece.substring(piece.indexOf(')') + 1).trim()]);
    }
    return (line.substring(0, pos).trim(), out);
  }
  return null;
}

/// Kameradan ya da belgeden okunmuş yazıyı sorulara böler: [(numara, ortak parça, soru gövdesi, [(harf, şık)])].
///
/// Şıklar (A'dan başlayıp sırayla ilerleyen satırlar) soru sonunu belirler; şıklardan önceki yazıda numaralı SON satır sorunun
/// başıdır, ondan önceki uzun yazı birkaç soruya ortak parçadır ("1. - 3. soruları aşağıdaki parçaya göre cevaplayınız" satırı
/// aralığı verir). Parça, aralıktaki sorulara; aralık yoksa hemen sonraki soruya ve parçaya gönderme yapan ("parçaya göre",
/// "passage"…) sonraki sorulara eklenir. Numarası okunamayan soru öncekinin bir fazlası (ilk soruysa [expected]) sayılır; aynı
/// numara iki kez okunduysa (örtüşen kareler) şıkkı çok olan, eşitse gövdesi uzun olan kalır. İkiden az şıkkı olan soru atılır.
List<(int?, String, String, List<(String, String)>)> splitExam(String text, [int? expected]) {
  final lines = [
    for (final ln in text.replaceAll('\r', '\n').split('\n'))
      if (ln.trim().isNotEmpty) ln.trim()
  ];
  final segs = <(List<String>, List<List<String>>)>[];
  var buf = <String>[];
  var opts = <List<String>>[];
  for (final line in lines) {
    final cont = opts.isNotEmpty && opts.last[0].compareTo('E') < 0
        ? _inlineOptions(line, String.fromCharCode(opts.last[0].codeUnitAt(0) + 1))
        : null;
    if (cont != null && cont.$1.isEmpty) {
      opts.addAll(cont.$2); // önceki şıkların devamı ("C) z D) w")
      continue;
    }
    final inl = _inlineOptions(line);
    if (inl != null) {
      // yeni soru: "[3. kök] A) x B) y …"
      if (opts.isNotEmpty) {
        segs.add((buf, opts));
        buf = <String>[];
      }
      if (inl.$1.isNotEmpty) buf.add(inl.$1);
      opts = inl.$2;
      continue;
    }
    final o = _optMatch(
        line, opts.isNotEmpty && opts.last[0].compareTo('E') < 0 ? String.fromCharCode(opts.last[0].codeUnitAt(0) + 1) : null);
    if (o != null) {
      final (letter, rest) = o;
      if ((opts.isEmpty && letter == 'A') || (opts.isNotEmpty && letter.codeUnitAt(0) == opts.last[0].codeUnitAt(0) + 1)) {
        opts.add([letter, rest]);
        continue;
      }
      if (opts.isEmpty && letter == 'B' && buf.isNotEmpty) {
        final a = _brokenA.firstMatch(buf.last);
        if (a != null && !_qNum.hasMatch(buf.last)) {
          // "A4", "A] x": A şıkkı bozuk okunmuş
          buf.removeLast();
          opts = [
            ['A', a.group(1)!.trim()],
            ['B', rest]
          ];
          continue;
        }
        if (_stemEnd.hasMatch(buf.last)) {
          // A şıkkı hiç okunamamış: soru kökünden sonra B ile başlar
          opts = [
            ['B', rest]
          ];
          continue;
        }
      }
    }
    if (opts.isNotEmpty) {
      if (_qNum.hasMatch(line) || groupRange(line) != null || opts.last[0] == 'E') {
        segs.add((buf, opts));
        buf = [line];
        opts = <List<String>>[];
      } else {
        opts.last[1] = ('${opts.last[1]} $line').trim();
      }
      continue;
    }
    buf.add(line);
  }
  if (opts.isNotEmpty) segs.add((buf, opts));

  final out = <(int?, String, String, List<(String, String)>)>[];
  var passage = '';
  (int, int)? prange;
  int? lastN;
  for (final (sbuf, sopts) in segs) {
    int? start;
    for (var i = sbuf.length - 1; i >= 0; i--) {
      if (_qNum.hasMatch(sbuf[i]) && groupRange(sbuf[i]) == null) {
        start = i;
        break;
      }
    }
    List<String> pre, stemLines;
    int? n;
    if (start == null) {
      pre = const [];
      stemLines = sbuf;
    } else {
      final m = _qNum.firstMatch(sbuf[start])!;
      pre = sbuf.sublist(0, start);
      n = int.parse(m.group(1)!);
      stemLines = [if (m.group(2)!.isNotEmpty) m.group(2)!, ...sbuf.sublist(start + 1)];
    }
    (int, int)? rng;
    var body = <String>[];
    for (final line in pre) {
      final r = groupRange(line);
      if (r != null) {
        rng = r;
        body = <String>[]; // aralık satırından önceki yazı bu parçaya ait değil
      } else {
        body.add(line);
      }
    }
    final preText = body.join(' ').trim();
    final newPassage = rng != null || preText.length >= passageMin;
    if (!newPassage && preText.isNotEmpty && out.isNotEmpty) {
      final last = out.last.$4; // kısa ara yazı: önceki sorunun son şıkkının devamı
      last[last.length - 1] = (last.last.$1, ('${last.last.$2} $preText').trim());
    }
    n ??= lastN != null ? lastN + 1 : expected;
    final stem = stemLines.join('\n').trim();
    String use;
    if (newPassage) {
      passage = preText;
      prange = rng;
      use = passage;
    } else if (passage.isNotEmpty &&
        ((prange != null && n != null && prange.$1 <= n && n <= prange.$2) || (prange == null && _refers.hasMatch(stem)))) {
      use = passage;
    } else {
      use = '';
      if (prange == null || (n != null && n > prange.$2)) {
        passage = '';
        prange = null;
      }
    }
    if (n != null) lastN = n;
    if (sopts.length >= 2) out.add((n, use, stem, [for (final o in sopts) (o[0], o[1])]));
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
