/// Yazı tanıma satırlarından karede hangi SORULARIN göründüğünü bulur (otomatik taramayı başlatan "1. soru görüldü" kuralı).
/// Windows programındaki sk/spotter.py ile AYNI kural (o da eski iPhone Sesli Kontrol'ün QuestionSpotter.sight kuralıdır); özdeşlik
/// test/sinav_otomatik_test.dart ile denetlenir.
///
/// Bir numara ancak şu üçü birlikteyse soru sayılır: (1) satır başında numara ("1." / "1)"), (2) ardında en az [minBodyLetters] harflik
/// soru metni, (3) aynı sütunda, sıradaki numaraya kadar en az [minOptions] farklı şık (A–E).
library;

const int minOptions = 2;
const int minBodyLetters = 10;
const int minChars = 40;
const int numberMax = 300;
const double numberGap = 0.08;

/// Yazı tanıma satırı. Konumlar 0–1 arası; [top] karenin üst kenarından uzaklıktır.
class SpotLine {
  const SpotLine(this.text, this.top, this.midX, this.left, this.right);
  final String text;
  final double top;
  final double midX;
  final double left;
  final double right;
}

/// Bakış sonucu.
class QuestionSight {
  QuestionSight();

  /// SORU olarak görünen numaralar.
  final Set<int> numbers = {};

  /// Numarası okunsun okunmasın karede bir soru yapısı var: okunabilir yazı ve en az iki şık.
  bool looks = false;

  /// Okunan harf ve rakam sayısı.
  int chars = 0;

  /// Yarım soru: null | 'options_below' | 'head_above' | 'between'.
  String? cut;

  /// Karenin sorunu (eski ShotIssue adları: 'damaged', 'motion', 'focus', 'too_close', 'glare', 'no_text', 'small', 'cut_left', 'cut_right',
  /// 'overflow', 'tilt_rising', 'tilt_falling'). Yazı tanıma ilk hükmü [frameIssue] ile verir; akış piksel ölçüsüyle yeniden değerlendirir.
  String? issue;

  /// Tam satırlar (metin, x0, y0, x1, y1; kare oranı) ve yazı eğimi (derece; artı = sağa doğru yükselen), yazı tanıma verdiyse.
  List<(String, double, double, double, double)>? full;
  double? tilt;
}

// ---- kadraj sorunu (eski iPhone Sesli Kontrol: ShotIssue; burada yazı tanıma satırlarının kutularından, sadeleştirilmiş)
const double frameEdge = 0.02; // satır kadrajın kenarına bu kadar yakınsa o kenarda kesiliyor sayılır
const double frameEdgeShare = 0.5; // satırların en az bu oranı kenara değiyorsa yazı o kenarda kesiktir
const int frameMinEdgeLines = 3; // kenar ve küçüklük hükmü için en az bu kadar satır gerekir
const int frameEdgeLineLetters = 4; // bu kadar harfi olmayan satır (numara, şık harfi) hükme katılmaz
const double frameSmallSpan = 0.35; // yazının yatay yayılımı kadrajın bu oranından azsa kamera uzaktır
const int frameSmallLines = 4;
const int frameMinText = 8; // toplam harf + rakam bundan azsa kadrajda yazı yok sayılır

/// Karenin kadraj sorunu (Windows'taki spotter.frame_issue ile aynı kural).
String? frameIssue(List<SpotLine> raw) {
  var chars = 0;
  final rows = <SpotLine>[];
  for (final line in raw) {
    final count = spotLetters(line.text);
    if (count > 0) chars += count;
    if (count >= frameEdgeLineLetters) rows.add(line);
  }
  if (chars < frameMinText) return 'no_text';
  if (rows.length < frameMinEdgeLines) return null;
  final need = rows.length * frameEdgeShare;
  final atLeft = rows.where((r) => r.left <= frameEdge).length >= need;
  final atRight = rows.where((r) => r.right >= 1.0 - frameEdge).length >= need;
  if (atLeft && atRight) return 'overflow';
  if (atLeft) return 'cut_left';
  if (atRight) return 'cut_right';
  if (rows.length >= frameSmallLines) {
    var lo = rows.first.left, hi = rows.first.right;
    for (final r in rows) {
      if (r.left < lo) lo = r.left;
      if (r.right > hi) hi = r.right;
    }
    if (hi - lo < frameSmallSpan) return 'small';
  }
  return null;
}

final RegExp _numberStart = RegExp(r'^\s*(\d{1,3})\s?[\.\)](?:\s+\S|[^\d\s])');
final RegExp _numberAlone = RegExp(r'^\s*(\d{1,3})\s?[\.\)]?\s*$');
final RegExp _optionStart = RegExp(
  r'^\s*\(?(?:([B-E])(?:\s?[\)\.\]]|\s+(?=\p{L}))|(A)(?:\s?[\)\.\]]|\s+(?=[A-ZÇĞİÖŞÜ])))',
  unicode: true,
);
final RegExp _optionInside = RegExp(r'(?<![\p{L}\p{N}])([A-E])\s?\)', unicode: true);
final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

int spotLetters(String text) => _letterOrDigit.allMatches(text).length;

/// "34. Aşağıdakilerden hangisi" → (34, numaradan sonraki harf sayısı); numara satırı değilse null.
(int, int)? spotNumbered(String text) {
  final m = _numberStart.firstMatch(text);
  if (m == null) return null;
  final number = int.parse(m.group(1)!);
  if (number < 1 || number > numberMax) return null;
  final digits = m.group(1)!;
  final end = text.indexOf(digits, m.start) + digits.length;
  return (number, spotLetters(text.substring(end)));
}

/// Satırdaki şık harfleri: satır başındaki şık ve satır içindeki "X)" biçimleri.
Set<String> optionLetters(String text) {
  final found = <String>{};
  final m = _optionStart.firstMatch(text);
  if (m != null) found.add((m.group(1) ?? m.group(2))!);
  for (final x in _optionInside.allMatches(text)) {
    found.add(x.group(1)!);
  }
  return found;
}

/// Yalnız numaradan oluşan satır, aynı hizada hemen sağında başlayan satırla birleştirilir ("7." + "Aşağıdakilerden…").
List<SpotLine> joinNumberRows(List<SpotLine> lines) {
  final out = <SpotLine>[];
  final used = <int>{};
  for (var i = 0; i < lines.length; i++) {
    if (used.contains(i)) continue;
    final line = lines[i];
    final m = _numberAlone.firstMatch(line.text);
    final n = m == null ? null : int.parse(m.group(1)!);
    if (n != null && n >= 1 && n <= numberMax) {
      int? best;
      var bestGap = 0.0;
      for (var j = 0; j < lines.length; j++) {
        if (j == i || used.contains(j)) continue;
        final gap = lines[j].left - line.right;
        if ((lines[j].top - line.top).abs() <= 0.02 && gap >= -0.01 && gap <= numberGap && (best == null || gap < bestGap)) {
          best = j;
          bestGap = gap;
        }
      }
      if (best != null) {
        final o = lines[best];
        used.add(best);
        out.add(SpotLine('${m!.group(1)}. ${o.text.trim()}', line.top < o.top ? line.top : o.top, (line.left + o.right) / 2, line.left, o.right));
        continue;
      }
    }
    out.add(line);
  }
  return out;
}

QuestionSight questionSight(List<SpotLine> raw) {
  final result = QuestionSight()..issue = frameIssue(raw);
  final rows = <SpotLine>[];
  final allOptions = <String>{};
  for (final line in joinNumberRows(raw)) {
    final count = spotLetters(line.text);
    if (count <= 0) continue;
    result.chars += count;
    allOptions.addAll(optionLetters(line.text));
    rows.add(line);
  }
  if (rows.isEmpty) return result;
  // İki sütun: satırların ortaları açıkça sol ve sağ yarıya dağılmışsa her sütun ayrı okunur
  final left = [for (final r in rows) if (r.midX < 0.45) r];
  final right = [for (final r in rows) if (r.midX > 0.55) r];
  final columns = left.length >= 3 && right.length >= 3 ? [left, right] : [rows];
  var headOnly = false;
  var orphanOptions = false;
  for (final column in columns) {
    // kararlı sıralama: aynı yükseklikteki satırlar geliş sırasını korur
    final indexed = [for (var i = 0; i < column.length; i++) (i, column[i])]
      ..sort((a, b) => a.$2.top != b.$2.top ? a.$2.top.compareTo(b.$2.top) : a.$1.compareTo(b.$1));
    final ordered = [for (final e in indexed) e.$2];
    final starts = <(int, int, int)>[];
    for (var i = 0; i < ordered.length; i++) {
      final found = spotNumbered(ordered[i].text);
      if (found != null) starts.add((i, found.$1, found.$2));
    }
    final before = <String>{};
    for (final row in ordered.take(starts.isEmpty ? ordered.length : starts.first.$1)) {
      before.addAll(optionLetters(row.text));
    }
    if (before.length >= minOptions) orphanOptions = true;
    for (var k = 0; k < starts.length; k++) {
      final (index, number, rest) = starts[k];
      final end = k + 1 < starts.length ? starts[k + 1].$1 : ordered.length;
      final options = optionLetters(ordered[index].text);
      var body = rest;
      var sawOption = false;
      for (var i = index + 1; i < end; i++) {
        final found = optionLetters(ordered[i].text);
        if (found.isEmpty) {
          if (!sawOption) body += spotLetters(ordered[i].text);
        } else {
          sawOption = true;
          options.addAll(found);
        }
      }
      if (options.length >= minOptions && body >= minBodyLetters) {
        result.numbers.add(number);
      } else if (k == starts.length - 1 && body >= minBodyLetters && options.isEmpty) {
        headOnly = true;
      }
    }
  }
  result.looks = result.chars >= minChars && allOptions.length >= minOptions;
  if (result.numbers.isEmpty) {
    if (headOnly && orphanOptions) {
      result.cut = 'between';
    } else if (headOnly) {
      result.cut = 'options_below';
    } else if (orphanOptions) {
      result.cut = 'head_above';
    }
  }
  return result;
}

/// Düz metnin satırlarını tek sütunlu, yukarıdan aşağı sıralı satırlara çevirir (sınama ve basit kaynaklar için).
List<SpotLine> pageLines(String text) {
  final rows = text.split('\n');
  final n = rows.isEmpty ? 1 : rows.length;
  return [for (var i = 0; i < rows.length; i++) SpotLine(rows[i], i / n, 0.5, 0.05, 0.95)];
}
