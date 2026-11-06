/// Kameradan okunan sayfada soruları ayırma: OCR satırları sayfadaki konumlarıyla
/// okunur; gereksiz yazılar (sayfa başlığı/numarası, anlamsız harf dizileri) atılır,
/// metin soru numaralarından bölünür, kenarda kesilen ya da şıkları eksik sorular
/// "yarım" sayılır. Tek tam soru varsa doğrudan o; birden çoksa kullanıcıya sorulur.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../core/turkish_text.dart';
import '../rag/passages.dart';
import '../rag/question_parser.dart';

/// OCR'ın okuduğu bir satır ve görüntüdeki yeri (piksel).
class OcrLine {
  const OcrLine(this.text, this.left, this.top, this.right, this.bottom);
  final String text;
  final double left, top, right, bottom;
  double get height => bottom - top;
  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;
}

/// Sayfada bulunan bir soru (ya da soru parçası).
class QuestionCandidate {
  QuestionCandidate({
    required this.number,
    required this.lines,
    required this.text,
    required this.options,
    required this.cutTop,
    required this.cutBottom,
  });

  /// Soru numarası (sayfada yazıyorsa).
  final int? number;
  final List<OcrLine> lines;
  final String text;

  /// Okunan şık sayısı (A, B, C… sırayla).
  final int options;

  /// Üstten (soru kökü) ya da alttan (şıklar) kesik.
  final bool cutTop, cutBottom;
  bool get complete => !cutTop && !cutBottom;

  double get left => lines.map((l) => l.left).reduce(math.min);
  double get top => lines.map((l) => l.top).reduce(math.min);
  double get right => lines.map((l) => l.right).reduce(math.max);
  double get bottom => lines.map((l) => l.bottom).reduce(math.max);

  /// Kısa ad: "13. soru" ya da ilk sözcükler.
  String get label {
    if (number != null) return '$number. soru';
    final words = text.split(RegExp(r'\s+')).take(4).join(' ');
    return words.length > 28 ? '${words.substring(0, 28)}…' : words;
  }
}

final RegExp _startRe = RegExp(r'^\s*(\d{1,3})\s*[.)]\s*(?=\S)');
final RegExp _optionRe = RegExp(r'^\s*\(?[A-Ea-e]\s*[).:]');
final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

bool _isNoise(OcrLine l) {
  final t = l.text.trim();
  if (t.isEmpty) return true;
  // Çoğu işaretten oluşan satır (kenar süsü, gölge, çizgi) okunmuş anlamsız harflerdir.
  final good = _letterOrDigit.allMatches(t).length;
  if (good / t.length < 0.5) return true;
  if (t.length <= 2 && !_optionRe.hasMatch(t) && !RegExp(r'^[A-Ea-e]$').hasMatch(t)) return true;
  return false;
}

/// Satırları okuma sırasına dizer (iki sütunlu sayfada önce sol sütun) ve aynı
/// hizadaki parçaları (yan yana yazılmış şıklar gibi) tek satırda birleştirir.
List<List<OcrLine>> _readingRows(List<OcrLine> lines, double width) {
  final mid = width / 2;
  bool spans(OcrLine l) => l.right - l.left > width * 0.6;
  final leftCol = lines.where((l) => !spans(l) && l.centerX < mid).length;
  final rightCol = lines.where((l) => !spans(l) && l.centerX >= mid).length;
  final spanning = lines.where(spans).length;
  final twoColumns = leftCol >= 3 && rightCol >= 3 && spanning <= lines.length * 0.2 &&
      // sütunlar arasında boşluk: sol sütun satırları ortayı pek geçmez
      lines.where((l) => !spans(l) && l.centerX < mid).every((l) => l.right < mid + width * 0.12);
  int col(OcrLine l) => !twoColumns || spans(l) || l.centerX < mid ? 0 : 1;
  final sorted = List<OcrLine>.of(lines)
    ..sort((a, b) {
      final c = col(a).compareTo(col(b));
      return c != 0 ? c : a.top.compareTo(b.top);
    });
  final medianH = (List<double>.of(lines.map((l) => l.height))..sort())[lines.length ~/ 2];
  final rows = <List<OcrLine>>[];
  for (final l in sorted) {
    final last = rows.isEmpty ? null : rows.last;
    if (last != null && col(last.first) == col(l) && (last.first.centerY - l.centerY).abs() < medianH * 0.5) {
      last.add(l);
    } else {
      rows.add([l]);
    }
  }
  for (final r in rows) {
    r.sort((a, b) => a.left.compareTo(b.left));
  }
  return rows;
}

final RegExp _markerRe = RegExp(r'(?<![\p{L}\p{N}])(?:\(?([A-Ea-e])\s?\)|([A-E])\s?[.:\-–](?=\s))\s*', unicode: true);

/// Şıkları ayrı satırlara ve harf sırasına dizer: dizgide yan yana (A–B / C–D) ya da
/// sütun sütun (A–D / B–E / C) yerleştirilmiş şıklar tek şık gibi okunmasın.
String normalizeOptions(List<String> rows) {
  final stem = <String>[];
  final opts = <String, String>{};
  String? last;
  for (final row in rows) {
    final t = row.trim();
    if (t.isEmpty) continue;
    final ms = _markerRe.allMatches(t).toList();
    if (ms.isEmpty || ms.first.start != 0) {
      // Şıktan önce: soru kökü; şıklardan sonra: bir önceki şıkkın devamı.
      if (last == null) {
        stem.add(t);
      } else {
        opts[last] = '${opts[last]} $t'.trim();
      }
      continue;
    }
    for (var k = 0; k < ms.length; k++) {
      final letter = (ms[k].group(1) ?? ms[k].group(2))!.toUpperCase();
      final end = k + 1 < ms.length ? ms[k + 1].start : t.length;
      opts.putIfAbsent(letter, () => t.substring(ms[k].end, end).trim());
      last = letter;
    }
  }
  if (opts.isEmpty) return rows.join('\n').trim();
  final letters = opts.keys.toList()..sort();
  return [...stem, for (final l in letters) '$l) ${opts[l]}'].join('\n').trim();
}

/// Sayfadaki soruları ayırır; okuma sırasıyla döner.
List<QuestionCandidate> splitQuestions(List<OcrLine> raw, {required double width, required double height}) {
  var lines = raw.where((l) => !_isNoise(l)).toList();
  // Sayfanın en üstündeki ve en altındaki kısa yazılar (başlık, kitap adı, sayfa numarası).
  lines = lines.where((l) {
    final edge = l.top < height * 0.05 || l.bottom > height * 0.95;
    if (!edge) return true;
    final t = l.text.trim();
    return _startRe.hasMatch(t) || _optionRe.hasMatch(t) || t.split(RegExp(r'\s+')).length > 4;
  }).toList();
  if (lines.isEmpty) return const [];

  final rows = _readingRows(lines, width);
  final rowText = [for (final r in rows) r.map((l) => l.text.trim()).join('  ')];

  // Soru başları: satır başında "12." / "12)"; numaralar artarak gider (metin içindeki
  // "2. Dünya Savaşı" gibi sayılar soru başı sayılmaz).
  final starts = <int>[];
  final numbers = <int>[];
  for (var i = 0; i < rows.length; i++) {
    final m = _startRe.firstMatch(rowText[i]);
    if (m == null) continue;
    final n = int.parse(m.group(1)!);
    final rest = rowText[i].substring(m.end);
    if (_letterOrDigit.allMatches(rest).length < 2) continue;
    if (numbers.isNotEmpty && (n <= numbers.last || n > numbers.last + 3)) continue;
    starts.add(i);
    numbers.add(n);
  }

  final segments = <({int? number, int from, int to, bool tail})>[];
  if (starts.isEmpty) {
    segments.add((number: null, from: 0, to: rows.length, tail: false));
  } else {
    if (starts.first > 0) segments.add((number: null, from: 0, to: starts.first, tail: true));
    for (var k = 0; k < starts.length; k++) {
      segments.add((number: numbers[k], from: starts[k], to: k + 1 < starts.length ? starts[k + 1] : rows.length, tail: false));
    }
  }

  final out = <QuestionCandidate>[];
  for (final s in segments) {
    final segRows = rows.sublist(s.from, s.to);
    final segLines = [for (final r in segRows) ...r];
    if (segLines.isEmpty) continue;
    final text = normalizeOptions(rowText.sublist(s.from, s.to));
    final q = parseQuestion(text);
    final letters = q.options.map((o) => o.letter).toList();
    var options = 0;
    for (final l in const ['A', 'B', 'C', 'D', 'E']) {
      if (!letters.contains(l)) break;
      options++;
    }
    final stemWords = (q.options.isEmpty ? text : q.stem).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    // Numaralı sorulardan önceki şıksız uzun metin okuma parçasıdır (yönergesiyle);
    // kısa ve şıksızsa önceki sorunun kesik kuyruğu, yani gürültüdür.
    final passage = !q.options.isNotEmpty && looksLikePassage(text);
    if (s.tail && options == 0 && !passage) continue;
    final top = segLines.map((l) => l.top).reduce(math.min);
    final bottom = segLines.map((l) => l.bottom).reduce(math.max);
    final nearTop = top < height * 0.02;
    final nearBottom = bottom > height * 0.96;
    final hasOptions = q.options.isNotEmpty;
    final cutTop = (s.tail && !passage) || (s.number == null && nearTop && hasOptions) || (hasOptions && stemWords < 3);
    final cutBottom = hasOptions ? (options < 4 || (options == 4 && nearBottom)) : (s.number != null && nearBottom);
    out.add(QuestionCandidate(
      number: s.number,
      lines: segLines,
      text: text,
      options: options,
      cutTop: cutTop,
      cutBottom: cutBottom,
    ));
  }
  return out;
}

// ------------------------------------------------------------ sesli seçim

const _ones = {'bir': 1, 'iki': 2, 'uc': 3, 'dort': 4, 'bes': 5, 'alti': 6, 'yedi': 7, 'sekiz': 8, 'dokuz': 9};
const _tens = {'on': 10, 'yirmi': 20, 'otuz': 30, 'kirk': 40, 'elli': 50, 'altmis': 60, 'yetmis': 70, 'seksen': 80, 'doksan': 90};
const _ordinals = {
  'birinci': 0, 'ilk': 0, 'ikinci': 1, 'ucuncu': 2, 'dorduncu': 3, 'besinci': 4, 'altinci': 5, //
  'ustteki': 0, 'yukaridaki': 0, 'soldaki': 0,
};

/// Söylenen sayı (rakamla ya da "on üç" gibi) ya da sıra ("ikincisi", "son", "ortadaki").
int? _spokenNumber(String folded) {
  final d = RegExp(r'\d{1,3}').firstMatch(folded);
  if (d != null) return int.parse(d.group(0)!);
  var total = 0;
  var seen = false;
  for (final w in folded.split(RegExp(r'[^a-z]+'))) {
    if (_tens.containsKey(w)) {
      total += _tens[w]!;
      seen = true;
    } else if (_ones.containsKey(w)) {
      total += _ones[w]!;
      seen = true;
    } else if (w == 'yuz') {
      total = (total == 0 ? 1 : total) * 100;
      seen = true;
    }
  }
  return seen ? total : null;
}

/// Kullanıcının sesli seçimini sorulardan birine eşler; anlaşılmazsa null.
int? pickByVoice(String spoken, List<QuestionCandidate> choices) {
  if (choices.isEmpty) return null;
  final f = trFold(spoken).toLowerCase();
  for (final e in _ordinals.entries) {
    if (RegExp('\\b${e.key}').hasMatch(f)) return e.value < choices.length ? e.value : null;
  }
  if (RegExp(r'\b(son|sonuncu|alttaki|asagidaki|sagdaki)').hasMatch(f)) return choices.length - 1;
  if (RegExp(r'\bortadaki').hasMatch(f)) return choices.length ~/ 2;
  final n = _spokenNumber(f);
  if (n == null) return null;
  final byNumber = choices.indexWhere((c) => c.number == n);
  if (byNumber >= 0) return byNumber;
  // Soru numarası değil de sırası söylendiyse ("iki" → ikinci soru).
  if (choices.every((c) => c.number != n) && n >= 1 && n <= choices.length) return n - 1;
  return null;
}

// ------------------------------------------------------------ görüntü boyutu

/// JPEG'in (EXIF yönüne göre döndürülmüş) genişlik ve yüksekliği; okunamazsa null.
({double width, double height})? jpegSize(Uint8List b) {
  if (b.length < 4 || b[0] != 0xFF || b[1] != 0xD8) return null;
  var orientation = 1;
  int? w, h;
  var i = 2;
  while (i + 4 <= b.length) {
    if (b[i] != 0xFF) {
      i++;
      continue;
    }
    final marker = b[i + 1];
    if (marker == 0xD8 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
      i += 2;
      continue;
    }
    if (marker == 0xD9 || marker == 0xDA) break;
    final len = (b[i + 2] << 8) | b[i + 3];
    final seg = i + 4;
    if (marker == 0xE1 && seg + 14 <= b.length && String.fromCharCodes(b.sublist(seg, seg + 4)) == 'Exif') {
      orientation = _exifOrientation(b, seg + 6, math.min(b.length, i + 2 + len)) ?? 1;
    } else if ((marker >= 0xC0 && marker <= 0xC3) || (marker >= 0xC5 && marker <= 0xC7) || (marker >= 0xC9 && marker <= 0xCB)) {
      if (seg + 5 <= b.length) {
        h = (b[seg + 1] << 8) | b[seg + 2];
        w = (b[seg + 3] << 8) | b[seg + 4];
      }
      break;
    }
    i += 2 + len;
  }
  if (w == null || h == null || w == 0 || h == 0) return null;
  final rotated = orientation >= 5 && orientation <= 8;
  return rotated ? (width: h.toDouble(), height: w.toDouble()) : (width: w.toDouble(), height: h.toDouble());
}

int? _exifOrientation(Uint8List b, int tiff, int end) {
  if (tiff + 8 > end) return null;
  final little = b[tiff] == 0x49;
  int u16(int p) => little ? b[p] | (b[p + 1] << 8) : (b[p] << 8) | b[p + 1];
  int u32(int p) => little
      ? b[p] | (b[p + 1] << 8) | (b[p + 2] << 16) | (b[p + 3] << 24)
      : (b[p] << 24) | (b[p + 1] << 16) | (b[p + 2] << 8) | b[p + 3];
  final ifd = tiff + u32(tiff + 4);
  if (ifd + 2 > end) return null;
  final count = u16(ifd);
  for (var k = 0; k < count; k++) {
    final e = ifd + 2 + k * 12;
    if (e + 12 > end) break;
    if (u16(e) == 0x0112) return u16(e + 8);
  }
  return null;
}
