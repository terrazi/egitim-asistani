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

/// Birkaç karenin yazı tanıma satırları [(metin, x0, y0, x1, y1)] -> tek metin: her kare yukarıdan aşağı, soldan sağa; aynı satır
/// ikinci kez yazılmaz. Çok uzunsa kesilir.
String ocrJoin(List<List<(String, double, double, double, double)>> frames, {int limit = 6000}) {
  final out = <String>[];
  final seen = <String>{};
  var size = 0;
  for (final lines in frames) {
    final idx = [for (var i = 0; i < lines.length; i++) i]..sort((i, j) {
        final a = lines[i], b = lines[j];
        final ya = (a.$3 * 100 + 0.5).floor(), yb = (b.$3 * 100 + 0.5).floor();
        if (ya != yb) return ya.compareTo(yb);
        final c = a.$2.compareTo(b.$2);
        return c != 0 ? c : i.compareTo(j);
      });
    for (final i in idx) {
      final text = lines[i].$1;
      final key = _norm(text);
      if (key.isEmpty || !seen.add(key)) continue;
      out.add(text.trim());
      size += text.length + 1;
      if (size >= limit) return out.join('\n');
    }
  }
  return out.join('\n');
}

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
