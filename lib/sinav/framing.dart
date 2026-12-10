/// Yazı tanıma satırlarına dayanan kadraj tarifi ve soru kapsamı (eski iPhone Sesli Kontrol: FramingCoach.swift — ViewLines, note, describe —,
/// QuestionSpotter.pieces ve QuestionCoverage). Windows programındaki sk/framing.py ile aynı kurallar ve cümleler.
/// Satır: (metin, x0, y0, x1, y1) — kare oranı, sol-üst orijin.
library;

import 'dart:math' as math;

import 'guidance.dart' as g;
import 'imaging.dart' as img;
import 'question_spotter.dart' as sp;

typedef FullLine = (String, double, double, double, double);

const double edgeEpsilon = 0.012;
const int maxWords = 4, minWords = 3;
const double gutterMin = 0.42, gutterMax = 0.58, gutterWidth = 0.14, peripheralBand = 0.28, minPlausible = 0.6, nearEdge = 0.12;
const int readableChars = 25;
const int questionMinKeys = 5;
const double sameOverlap = 0.5;

final RegExp _numberStart = RegExp(r'^\s*(\d{1,3})\s?[\.\)]\s*\S');
final RegExp _optionE = RegExp(r'^\s*\(?E(\s?[\)\.\]]|\s+(?=[A-Za-z]))');
final RegExp _optionLoose = RegExp(r'^\s*\(?([B-E](\s?[\)\.\]]|\s+(?=[A-Za-z]))|A(\s?[\)\.\]]|\s+(?=[A-Z])))');
final RegExp _optionAny = RegExp(r'^\s*\(?[A-E]\s?[\)\.\]]\s*\S');
final RegExp _optionEInside = RegExp(r'(^|\s)\(?E\s?[\)\.\]]\s*\S');
final RegExp _letter = RegExp(r'\p{L}', unicode: true);
final RegExp _digit = RegExp(r'\p{N}', unicode: true);
final RegExp _upper = RegExp(r'\p{Lu}', unicode: true);
final RegExp _lowerRe = RegExp(r'\p{Ll}', unicode: true);
final RegExp _junk = RegExp(r'[\p{P}\p{S}]', unicode: true);

bool _isLetter(String c) => _letter.hasMatch(c);
bool _isDigit(String c) => _digit.hasMatch(c);
bool _isUpper(String c) => _upper.hasMatch(c);
bool _isLower(String c) => _lowerRe.hasMatch(c);

double overlap(Set<String> a, Set<String> b) {
  if (a.isEmpty || b.isEmpty) return 0;
  return a.intersection(b).length / math.min(a.length, b.length);
}

String lowerTr(String s) => s.toLowerCase();

List<String> words(String text) {
  final out = <String>[];
  for (final raw in text.split(RegExp(r'[ \t\n]+'))) {
    var w = raw;
    while (w.isNotEmpty && _junk.hasMatch(w[0])) {
      w = w.substring(1);
    }
    while (w.isNotEmpty && _junk.hasMatch(w[w.length - 1])) {
      w = w.substring(0, w.length - 1);
    }
    if (w.split('').any((c) => _isLetter(c) || _isDigit(c))) out.add(w);
  }
  return out;
}

int letters(String text) => text.split('').where((c) => _isLetter(c) || _isDigit(c)).length;

bool isPlausibleWord(String word) {
  final chars = word.split('');
  final lets = [for (final c in chars) if (_isLetter(c)) c];
  if (lets.isEmpty) return word.isNotEmpty && word.length <= 4 && chars.every(_isDigit);
  if (lets.length == 1) return word.length == 1 && 'ABCDE'.contains(lets.first);
  if (!chars.every((c) => _isLetter(c) || "'’-".contains(c))) return false;
  if (!lets.any((c) => 'aeıioöuüAEIİOÖUÜ'.contains(c))) return false;
  final upper = lets.where(_isUpper).length;
  if (upper == 0 || upper == lets.length) return true;
  return upper == 1 && _isUpper(lets.first);
}

double plausibleRatio(String text) {
  final cands = [for (final w in words(text)) if (w.split('').any(_isLetter)) w];
  if (cands.isEmpty) return 0;
  return cands.where(isPlausibleWord).length / cands.length;
}

String? plausibleHead(List<String> ws) {
  final run = <String>[];
  for (final w in ws) {
    if (!isPlausibleWord(w) || run.length >= maxWords) break;
    run.add(w);
  }
  return run.length >= minWords ? run.join(' ') : null;
}

String? plausibleTail(List<String> ws) {
  final run = <String>[];
  for (final w in ws.reversed) {
    if (!isPlausibleWord(w) || run.length >= maxWords) break;
    run.insert(0, w);
  }
  return run.length >= minWords ? run.join(' ') : null;
}

bool isPeripheral(double x0, double x1) => (x1 > 1 - edgeEpsilon && x0 > 1 - peripheralBand) || (x0 < edgeEpsilon && x1 < peripheralBand);

bool isBodyText(FullLine l, double aspect) {
  final (text, x0, y0, x1, y1) = l;
  if (letters(text) < 3) return false;
  final w = x1 - x0, h = y1 - y0;
  if (w <= 0 || h <= 0) return false;
  if (h > w * aspect) return false;
  if (isPeripheral(x0, x1)) return false;
  if (x0 >= gutterMin && x1 <= gutterMax && w < gutterWidth) return false;
  return true;
}

/// Desenler (içinde-E dışında) "^" ile başlar: satır başında arar (Windows: re.match / re.search ile aynı).
bool _match(RegExp p, String text) => p.hasMatch(text);

int? questionNumber(String text) {
  final m = _numberStart.firstMatch(text);
  return m == null ? null : int.parse(m.group(1)!);
}

bool _startsLowercase(String text) {
  final t = text.trim();
  return t.isNotEmpty && _isLetter(t[0]) && _isLower(t[0]);
}

bool _endsSentence(String text) {
  final t = text.trim();
  if (t.isEmpty) return true;
  return '.?!…:;"”’»)'.contains(t[t.length - 1]);
}

class QuestionMark {
  QuestionMark(this.number, Set<String> keys) : keys = Set.of(keys);
  final int? number;
  final Set<String> keys;

  bool isSame(QuestionMark other) {
    if (keys.length >= questionMinKeys && other.keys.length >= questionMinKeys) return overlap(keys, other.keys) >= sameOverlap;
    if (number != null && other.number != null) return number == other.number;
    return false;
  }
}

class ViewLines {
  List<(String?, String)> starts = [];
  List<(String?, String)> ends = [];
  bool topCut = false, bottomCut = false;
  int chars = 0, sense = 0, completeQuestions = 0, ignored = 0;
  List<QuestionMark> completeMarks = [];
  bool topComplete = false, bottomComplete = false, paragraph = false;
  String? cutReason;
  List<int> questions = [];
  int? nextQuestion;
  Set<String> wordSet = {};
  Set<String> anchor = {};
  String? anchorHead;

  bool get isReadable => chars >= readableChars;

  static String _phrase(List<(String?, String)> items) => items.map((e) => e.$1 != null ? '${e.$1} ${e.$2}' : e.$2).join(', ');

  String? get startsText {
    final p = _phrase(starts);
    if (topCut) return starts.isEmpty ? 'Üst satır yarım kalıyor.' : 'Üst satır yarım kalıyor; ilk tam satır $p ile başlıyor.';
    return starts.isEmpty ? null : 'Üstte $p ile başlıyor.';
  }

  String? get endsText {
    final p = _phrase(ends);
    if (bottomCut) return ends.isEmpty ? 'Alt satır yarım kalıyor.' : 'Alt satır yarım kalıyor; son tam satır $p ile bitiyor.';
    return ends.isEmpty ? null : 'Altta $p ile bitiyor.';
  }

  String? get coverageText {
    final parts = [startsText, endsText].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join(' ');
  }

  String? get startsShort {
    final p = _phrase(starts);
    if (topCut) return starts.isEmpty ? 'Üst satır kesik.' : 'Üst satır kesik; ilk tam: $p.';
    return starts.isEmpty ? null : 'Üstte: $p.';
  }

  String? get endsShort {
    final p = _phrase(ends);
    if (bottomCut) return ends.isEmpty ? 'Alt satır kesik.' : 'Alt satır kesik; son tam: $p.';
    return ends.isEmpty ? null : 'Altta: $p.';
  }

  String? get shortCoverage {
    final parts = [startsShort, endsShort].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join(' ');
  }
}

class _Item {
  _Item(this.head, this.tail, this.top, this.bottom, this.mid);
  final String? head, tail;
  final double top, bottom, mid;
}

ViewLines makeViewLines(List<FullLine> raw, {double skipTop = 0, double aspect = 16 / 9}) {
  final r = ViewLines();
  final lines = [for (final l in raw) if (isBodyText(l, aspect)) l];
  r.ignored = raw.length - lines.length;
  for (final l in lines) {
    if ((l.$3 + l.$5) / 2 >= skipTop) {
      r.chars += letters(l.$1);
      r.sense += img.textSense(l.$1);
    }
  }
  final b = completeness(lines, skipTop: skipTop);
  r.topComplete = b.top;
  r.completeQuestions = b.complete;
  r.completeMarks = b.marks;
  r.bottomComplete = b.bottom;
  r.questions = b.questions;
  r.nextQuestion = b.next;
  r.cutReason = b.reason;
  r.paragraph = b.paragraph;
  final cov = coverage(lines, skipTop: skipTop);
  r.wordSet = cov.$1;
  r.anchor = cov.$2;
  r.anchorHead = cov.$3;
  final items = <_Item>[];
  for (final (text, x0, y0, x1, y1) in lines) {
    if ((y0 + y1) / 2 < skipTop) continue;
    final ws = words(text);
    if (ws.isEmpty) continue;
    final cutTop = y0 < skipTop + edgeEpsilon, cutBottom = y1 > 1 - edgeEpsilon;
    if (cutTop) r.topCut = true;
    if (cutBottom) r.bottomCut = true;
    if (cutTop || cutBottom || ws.length < minWords) continue;
    items.add(_Item(plausibleHead(ws), plausibleTail(ws), y0, y1, (x0 + x1) / 2));
  }
  if (items.isEmpty) return r;
  String? firstHead(List<_Item> lst) {
    _Item? best;
    for (final i in lst) {
      if (i.head != null && (best == null || i.top < best.top)) best = i;
    }
    return best?.head;
  }

  String? lastTail(List<_Item> lst) {
    _Item? best;
    for (final i in lst) {
      if (i.tail != null && (best == null || i.bottom > best.bottom)) best = i;
    }
    return best?.tail;
  }

  final left = [for (final i in items) if (i.mid < 0.5) i];
  final right = [for (final i in items) if (i.mid >= 0.5) i];
  if (left.length >= 2 && right.length >= 2) {
    var a = firstHead(left), b2 = firstHead(right);
    if (a != null && b2 != null) r.starts = [('solda', a), ('sağda', b2)];
    a = lastTail(left);
    b2 = lastTail(right);
    if (a != null && b2 != null) r.ends = [('solda', a), ('sağda', b2)];
  } else {
    final a = firstHead(items);
    if (a != null) r.starts = [(null, a)];
    final b2 = lastTail(items);
    if (b2 != null) r.ends = [(null, b2)];
  }
  return r;
}

List<String> _keyWords(String text) => [for (final w in words(text)) if (w.length >= 4 && isPlausibleWord(w)) lowerTr(w)];

class _CRow {
  _CRow(this.text, this.top, this.mid);
  final String text;
  final double top, mid;
}

(Set<String>, Set<String>, String?) coverage(List<FullLine> lines, {double skipTop = 0}) {
  final rows = <_CRow>[];
  for (final (text, x0, y0, x1, y1) in lines) {
    if ((y0 + y1) / 2 < skipTop || y0 < skipTop + edgeEpsilon || y1 > 1 - edgeEpsilon) continue;
    if (plausibleRatio(text) < minPlausible) continue;
    rows.add(_CRow(text, y0, (x0 + x1) / 2));
  }
  if (rows.isEmpty) return (<String>{}, <String>{}, null);
  final everything = {for (final row in rows) ..._keyWords(row.text)};
  final left = [for (final r in rows) if (r.mid < 0.45) r];
  final right = [for (final r in rows) if (r.mid > 0.55) r];
  final columns = left.length >= 3 && right.length >= 3 ? [left, right] : [rows];
  final anchor = <String>{};
  _CRow? highest;
  for (final column in columns) {
    final ordered = [...column]..sort((a, b) => a.top.compareTo(b.top));
    int? n;
    for (var i = 0; i < ordered.length; i++) {
      if (_match(_numberStart, ordered[i].text)) n = i;
    }
    final List<_CRow> block;
    if (n != null && !ordered.sublist(n + 1).any((r) => _match(_optionE, r.text))) {
      block = ordered.sublist(n, math.min(n + 3, ordered.length));
    } else {
      block = ordered.sublist(math.max(0, ordered.length - 3));
    }
    for (final row in block) {
      anchor.addAll(_keyWords(row.text));
    }
    if (block.isNotEmpty && (highest == null || block.first.top < highest.top)) highest = block.first;
  }
  final head = highest == null ? null : plausibleHead(words(highest.text));
  return (everything, anchor, head);
}

class Blocks {
  bool top = false, bottom = false, paragraph = false;
  List<int> questions = [];
  int? next;
  String? reason;
  int complete = 0;
  List<QuestionMark> marks = [];
}

class _Row {
  _Row(this.text, this.top, this.bottom, this.mid, this.min, this.max, this.cutTop, this.cutBottom, this.plausible);
  final String text;
  final double top, bottom, mid, min, max;
  final bool cutTop, cutBottom, plausible;
  double get width => max - min;
}

Blocks completeness(List<FullLine> lines, {double skipTop = 0}) {
  final res = Blocks();
  final rows = <_Row>[];
  for (final (text, x0, y0, x1, y1) in lines) {
    if ((y0 + y1) / 2 < skipTop || words(text).isEmpty) continue;
    rows.add(_Row(text, y0, y1, (x0 + x1) / 2, x0, x1, y0 < skipTop + edgeEpsilon, y1 > 1 - edgeEpsilon, plausibleRatio(text) >= minPlausible));
  }
  if (rows.isEmpty) return res;
  final left = [for (final r in rows) if (r.mid < 0.45) r];
  final right = [for (final r in rows) if (r.mid > 0.55) r];
  var merged = <_Row>[];
  final List<List<_Row>> columns;
  if (left.length >= 3 && right.length >= 3) {
    columns = [left, right];
    merged = [for (final r in rows) if (r.mid >= 0.45 && r.mid <= 0.55 && r.width >= 0.5) r];
  } else {
    columns = [rows];
  }
  var topOk = true, bottomOk = true;
  final reasons = <String>[];
  final done = <int>[], notDone = <int>[];
  final marks = <QuestionMark>[];
  var numberedRows = 0, unnumbered = 0;
  Set<String> keys(List<_Row> rs) => {
        for (final r in rs)
          for (final w in words(r.text))
            if (w.length >= 4 && isPlausibleWord(w)) lowerTr(w)
      };
  for (final row in merged) {
    if (row.cutTop) {
      topOk = false;
      reasons.add('üst: oluğu aşan satır kenara dayalı');
    }
    if (row.cutBottom) {
      bottomOk = false;
      reasons.add('alt: oluğu aşan satır kenara dayalı');
    }
  }
  for (var ci = 0; ci < columns.length; ci++) {
    final side = columns.length == 2 ? (ci == 0 ? 'sol ' : 'sağ ') : '';
    final ordered = [...columns[ci]]..sort((a, b) => a.top.compareTo(b.top));
    if (ordered.isEmpty) continue;
    final first = ordered.first;
    final starts = <(int, int)>[];
    for (var i = 0; i < ordered.length; i++) {
      final n = questionNumber(ordered[i].text);
      if (n != null) starts.add((i, n));
    }
    numberedRows += starts.length;
    for (var k = 0; k < starts.length; k++) {
      final (si, number) = starts[k];
      final end = k + 1 < starts.length ? starts[k + 1].$1 : ordered.length;
      final sl = ordered.sublist(si, end);
      final fromTop = ordered[si].top;
      final toTop = k + 1 < starts.length ? ordered[starts[k + 1].$1].top : double.infinity;
      final mergedE = merged.any((r) => r.top >= fromTop && r.top < toTop && _match(_optionEInside, r.text));
      var complete = !ordered[si].cutTop && (sl.any((r) => _match(_optionE, r.text)) || mergedE);
      if (complete && k == starts.length - 1) {
        int? e;
        for (var j = 0; j < sl.length; j++) {
          if (_match(_optionE, sl[j].text)) {
            e = si + j;
            break;
          }
        }
        if (e != null) {
          final after = ordered.sublist(e + 1);
          if (after.length > 2 || ordered[e].cutBottom || after.any((r) => r.cutBottom)) complete = false;
        }
      }
      if (complete) {
        done.add(number);
        marks.add(QuestionMark(number, keys(sl)));
      } else {
        notDone.add(number);
      }
    }
    var boundary = 0;
    for (var i = 0; i < ordered.length; i++) {
      final row = ordered[i];
      if (!_match(_optionE, row.text)) continue;
      final blockStart = boundary;
      boundary = i + 1;
      if (row.cutTop || row.cutBottom) continue;
      final block = ordered.sublist(blockStart, i + 1);
      if (block.any((r) => questionNumber(r.text) != null)) continue;
      final firstOpt = block.indexWhere((r) => _match(_optionLoose, r.text));
      if (firstOpt <= 0) continue;
      if (block.where((r) => _match(_optionLoose, r.text)).length < 4) continue;
      final head = block.first;
      if (head.cutTop || (blockStart == 0 && head.plausible && _startsLowercase(head.text))) continue;
      unnumbered++;
      marks.add(QuestionMark(null, keys(block)));
    }
    if (first.cutTop) {
      topOk = false;
      reasons.add('üst: $side' 'ilk satır kenara dayalı');
    } else if (_match(_optionAny, first.text) && !_match(_numberStart, first.text)) {
      topOk = false;
      reasons.add('üst: $side' 'şık satırıyla başlıyor');
    } else if (first.plausible && _startsLowercase(first.text)) {
      topOk = false;
      reasons.add('üst: $side' 'önceki satırın devamı (küçük harfle başlıyor)');
    }
    final last = ordered.last;
    int? lastN;
    for (var i = 0; i < ordered.length; i++) {
      if (_match(_numberStart, ordered[i].text)) lastN = i;
    }
    int? eAfter(int n) {
      for (var j = n + 1; j < ordered.length; j++) {
        if (_match(_optionE, ordered[j].text)) return j;
      }
      return null;
    }

    if (last.cutBottom) {
      bottomOk = false;
      reasons.add('alt: $side' 'son satır kenara dayalı');
    } else if (last.bottom >= 1 - nearEdge && lastN != null) {
      final e = eAfter(lastN);
      if (e != null) {
        if (ordered.length - (e + 1) > 2) {
          bottomOk = false;
          reasons.add('alt: $side' "E'den sonra çok satır var");
        }
      } else if (!merged.any((r) => r.top >= ordered[lastN!].top && _match(_optionEInside, r.text))) {
        bottomOk = false;
        reasons.add('alt: $side' 'son soruda E şıkkı yok, yazı dibe uzanıyor');
      }
    }
    final bool paragraphTail;
    if (lastN != null) {
      final e = eAfter(lastN);
      paragraphTail = e != null ? ordered.length - (e + 1) > 2 : false;
    } else {
      paragraphTail = true;
    }
    if (!last.cutBottom && last.plausible && paragraphTail && ordered.length >= 3 && !_match(_optionAny, last.text)) {
      final full = ordered.map((r) => r.width).reduce(math.max);
      if (last.width >= 0.85 * full && !_endsSentence(last.text)) {
        bottomOk = false;
        reasons.add('alt: $side' 'paragraf sürüyor (dolu satır, cümle bitmemiş)');
      }
    }
  }
  res.top = topOk;
  res.bottom = bottomOk;
  res.complete = done.length + unnumbered;
  res.marks = marks;
  res.reason = reasons.isEmpty ? null : reasons.join('; ');
  res.paragraph = numberedRows == 0 && rows.where((r) => _match(_optionAny, r.text)).length < 2;
  done.sort();
  var consecutive = true;
  for (var i = 0; i + 1 < done.length; i++) {
    if (done[i + 1] != done[i] + 1) consecutive = false;
  }
  if (done.isNotEmpty && consecutive) {
    final later = [for (final n in notDone) if (n > done.last) n];
    final nxt = later.isEmpty ? done.last + 1 : later.reduce(math.min);
    if (nxt == done.last + 1) {
      res.questions = done;
      res.next = nxt;
    }
  }
  return res;
}

// =============================================================================== kadraj notu ve tarifi
const List<String> _turns = ['up', 'right', 'down', 'left'];
const Map<String, String> moveWords = {'up': 'yukarı', 'right': 'sağa', 'down': 'aşağı', 'left': 'sola'};
const Map<String, String> dirSideWords = {'up': 'üst', 'right': 'sağ', 'down': 'alt', 'left': 'sol'};
const Map<String, String> _sideToDir = {'top': 'up', 'right': 'right', 'bottom': 'down', 'left': 'left'};
const Map<String, String> _adviceToDir = {'move_up': 'up', 'move_right': 'right', 'move_down': 'down', 'move_left': 'left'};
const Set<String> goodKinds = {'good', 'good_full', 'good_upper', 'good_lower', 'good_part', 'taken'};
const double emptyTopLimit = 0.42, emptyBottomLimit = 0.55;
const String okText = 'Uygun.';
const String capturedText = 'Alındı. Sonraki.';
const String halvesText = 'Tam sayfa olmuyor; yarım yarım çekin.';

String turned(String direction, int quarter) => _turns[(_turns.indexOf(direction) + quarter) % 4];

class LayoutReading {
  LayoutReading(this.layout, this.cutSides, this.allClear);
  final String layout;
  final List<String> cutSides;
  final bool allClear;
}

LayoutReading? layoutOf(g.PageMetrics m) {
  final e = g.usableEdges(m);
  if (e == null) return null;
  final key = '${e.state('top')}/${e.state('bottom')}';
  const table = {'clear/clear': 'full', 'clear/cut': 'upper', 'cut/clear': 'lower', 'cut/cut': 'middle'};
  final lay = table[key];
  if (lay == null) return null;
  return LayoutReading(lay, [for (final s in const ['left', 'right']) if (e.state(s) == 'cut') s], e.allClear);
}

String layoutText(LayoutReading r, bool verbose, {int turn = 0}) {
  final cs = r.cutSides;
  String sideOf(String s) => dirSideWords[turned(_sideToDir[s]!, turn)]!;
  if (!verbose) {
    final outside = cs.isEmpty ? '' : '${cs.map(sideOf).join(' ve ')} kenar dışarıda.';
    final String name;
    switch (r.layout) {
      case 'full':
        name = cs.isEmpty ? 'Tam sayfa.' : '${g.capital(dirSideWords[turned('up', turn)]!)} ve ${dirSideWords[turned('down', turn)]} boş;';
      case 'upper':
        name = cs.isEmpty ? 'Üst yarı.' : 'Üst yarı;';
      case 'lower':
        name = cs.isEmpty ? 'Alt yarı.' : 'Alt yarı;';
      default:
        name = 'Sayfa ortası.';
    }
    return outside.isEmpty ? name : '$name $outside';
  }
  final clause = cs.isEmpty ? '' : '${cs.map(sideOf).join(' ve ')}${cs.length == 1 ? ' kenarı' : ' kenarları'} kadrajın dışında kalıyor';
  switch (r.layout) {
    case 'full':
      if (cs.isNotEmpty) return 'Sayfanın üstü ve altı görünüyor; $clause.';
      return r.allClear ? 'Tam sayfa görünüyor, dört kenar boş.' : 'Tam sayfa görünüyor.';
    case 'upper':
      if (cs.isNotEmpty) return 'Sayfanın üst yarısı görünüyor; $clause.';
      return 'Sayfanın üst yarısı görünüyor, üst, sol ve sağ kenar boş. Alt kenardan alttaki sorunun bir bölümü giriyor olabilir.';
    case 'lower':
      if (cs.isNotEmpty) return 'Sayfanın alt yarısı görünüyor; $clause.';
      return 'Sayfanın alt yarısı görünüyor, alt, sol ve sağ kenar boş. Üst kenardan üstteki sorunun bir bölümü giriyor olabilir.';
    default:
      return 'Sayfanın ortası görünüyor, üst ve alt kenar kadraj dışında.';
  }
}

String? questionsText(ViewLines? lines) {
  if (lines == null || lines.questions.isEmpty || lines.nextQuestion == null) return null;
  final first = lines.questions.first, last = lines.questions.last, n = lines.questions.length;
  final said = n == 1 ? '$first. soru' : (n == 2 ? '$first. ve $last. sorular' : '$first. ile $last. arası sorular');
  return '$said tamam, sıradaki ${lines.nextQuestion}. soru.';
}

g.GuidanceDecision relaxed(g.GuidanceDecision d) {
  if (const ['no_text', 'blurry', 'glare', 'closer'].contains(d.advice)) return g.GuidanceDecision('ok', fill: d.fill);
  if (g.isMove(d.advice)) return d.scale > 1 ? g.GuidanceDecision('ok', fill: d.fill) : d;
  return d;
}

String _join(List<String?> parts) => parts.whereType<String>().where((s) => s.isNotEmpty).join(' ');

(String, String) halvesNote(ViewLines lines, LayoutReading? reading, bool? continuing, bool verbose, {int turn = 0}) {
  final up = moveWords[turned('up', turn)]!, down = moveWords[turned('down', turn)]!;
  final lay = reading?.layout;
  final topSeen = lay == 'full' || lay == 'upper';
  final bottomSeen = lay == 'full' || lay == 'lower';
  final topAnchored = continuing == true ? true : (continuing == false ? topSeen : (topSeen || lines.topComplete));
  final bottomReached = reading != null ? bottomSeen : lines.bottomComplete;
  final tails = questionsText(lines) == null ? lines.shortCoverage : null;
  if (!topAnchored) {
    if (continuing == false) {
      return ('incomplete', verbose ? 'Önceki parçayla örtüşmüyor. Kamerayı biraz $up kaydırın.' : 'Örtüşme yok, biraz $up.');
    }
    return ('incomplete', _join(['Metin kesik, biraz $up.', lines.shortCoverage]));
  }
  if (bottomReached) {
    if (continuing == true && lay != 'full') return ('good_lower', 'Alt parça, örtüşüyor.');
    if (reading != null && lay != 'middle') {
      final kind = lay == 'upper' ? 'good_upper' : (lay == 'lower' ? 'good_lower' : 'good_full');
      return (kind, _join([layoutText(reading, verbose, turn: turn), (lay == 'full' && !lines.paragraph) ? null : tails]));
    }
    return ('good', tails ?? (verbose ? 'Kadraj uygun.' : okText));
  }
  final label = continuing == true ? 'Orta parça, örtüşüyor.' : (topSeen ? 'Üst parça.' : 'Parça.');
  final move = lines.anchorHead != null ? '${g.capital(down)} kaydırın; ${lines.anchorHead} satırı kalsın.' : 'Biraz $down kaydırın.';
  return ('good_part', '$label $move');
}

/// Kadrajın kısa (koç) ya da uzun (kadraj kontrolü) değerlendirmesi: (tür, cümle).
(String, String) note(g.PageMetrics m, ViewLines? lines,
    {g.GuidanceConfig? config, double sharpFloor = 0.45, bool verbose = false, bool firstReadable = false, String plan = 'any', bool? continuing, int turn = 0}) {
  final c = config ?? g.GuidanceConfig();
  if (firstReadable && m.damaged) return ('damaged', verbose ? 'Görüntü bozuk. Kamerayı sabit tutun.' : 'Bozuk, sabit tutun.');
  if (firstReadable && !verbose && lines != null && lines.isReadable && lines.completeQuestions > 0) return ('taken', okText);
  var d = g.decide(m, c, sharpFloor);
  final proven = firstReadable && lines != null && lines.isReadable;
  if (firstReadable && plan == 'whole' && lines != null && !lines.isReadable) {
    final small = d.advice == 'closer' || (g.isMove(d.advice) && d.scale > 1);
    final lay = layoutOf(m);
    if (small || (d.advice == 'ok' && lay != null && lay.layout == 'full')) return ('halves', halvesText);
  }
  if (proven) d = relaxed(d);
  final a = d.advice;
  if (a == 'no_text') return ('no_text', verbose ? 'Yazı görünmüyor. Kamerayı sayfaya çevirin.' : 'Yazı yok.');
  if (a == 'blurry') {
    final close = d.fill >= 0.7;
    if (verbose) return ('blurry', close ? 'Görüntü net değil, çok yakınsınız. Biraz uzaklaşın.' : 'Görüntü net değil. Kamerayı sabit tutun.');
    return ('blurry', close ? 'Bulanık, uzaklaşın.' : 'Bulanık, sabit tutun.');
  }
  if (a == 'glare') return ('glare', verbose ? 'Sayfada parlama var. Kamerayı biraz eğin.' : 'Parlama. Kamerayı eğin.');
  if (g.isMove(a)) {
    final word = g.amountWord(d.shift, c);
    final direction = moveWords[turned(_adviceToDir[a]!, turn)]!;
    if (d.scale > 1) {
      final kind = a == 'move_right' ? 'shift_right' : 'shift_left';
      return (kind, verbose ? 'Yazı küçük. Önce kamerayı $word $direction kaydırıp sonra yaklaşın.' : '${g.capital(word)} $direction, sonra yaklaşın.');
    }
    final side = g.capital(dirSideWords[turned(a == 'move_right' ? 'right' : 'left', turn)]!);
    final kind = a == 'move_right' ? 'cut_right' : 'cut_left';
    return (kind, verbose ? '$side taraf kesik. Kamerayı $word $direction kaydırın.' : '${g.capital(word)} $direction.');
  }
  if (a == 'farther') return ('too_wide', verbose ? 'Sayfa kadraja sığmıyor. Biraz uzaklaşın.' : 'Uzaklaşın.');
  if (a == 'closer') return ('too_small', verbose ? 'Yazı küçük kalıyor. Biraz yaklaşın.' : 'Yaklaşın.');
  final reading = layoutOf(m);
  final lay = reading?.layout;
  if (proven) {
    final topSeen = lay == 'full' || lay == 'upper';
    final bottomSeen = lay == 'full' || lay == 'lower';
    if (plan == 'whole' && reading != null) {
      if (lay == 'full') return ('good_full', _join([layoutText(reading, verbose, turn: turn), lines.paragraph ? lines.shortCoverage : null]));
      return ('whole_page', 'Tüm sayfa için uzaklaşın.');
    }
    if (plan == 'halves') return halvesNote(lines, reading, continuing, verbose, turn: turn);
    final topOk = lines.topComplete || topSeen;
    final bottomOk = lines.bottomComplete || bottomSeen;
    if (!(topOk && bottomOk)) {
      if ((plan == 'halves' || lines.paragraph) && (topOk || bottomOk)) {
        return ('incomplete', _join(['Metin kesik, biraz ${moveWords[turned(topOk ? 'down' : 'up', turn)]}.', lines.shortCoverage]));
      }
      return ('incomplete', verbose ? 'Soru ya da paragraf tam görünmüyor. Tüm sayfa için uzaklaşın.' : 'Metin kesik, uzaklaşın.');
    }
    final tails = ((plan == 'halves' || lines.paragraph) && questionsText(lines) == null) ? lines.shortCoverage : null;
    if (reading != null && lay != 'middle') {
      final kind = lay == 'upper' ? 'good_upper' : (lay == 'lower' ? 'good_lower' : 'good_full');
      return (kind, _join([layoutText(reading, verbose, turn: turn), (lay == 'full' && !lines.paragraph) ? null : tails]));
    }
    return ('good', tails ?? (verbose ? 'Kadraj uygun.' : okText));
  }
  if (reading != null && lay == 'middle') {
    final tail = verbose ? ' Tam sayfa için uzaklaşın; yarım sayfa için kamerayı yukarı ya da aşağı kaydırın.' : ' Uzaklaşın ya da kaydırın.';
    return ('middle', layoutText(reading, verbose, turn: turn) + tail);
  }
  if (m.y0 - c.topBand > emptyTopLimit) {
    return (
      'empty_top',
      verbose
          ? 'Yazı kadrajın alt yarısında, üst taraf boş. Kamerayı biraz aşağı kaydırın.'
          : '${g.capital(dirSideWords[turned('up', turn)]!)} boş, biraz ${moveWords[turned('down', turn)]}.'
    );
  }
  if (reading != null) {
    final parts = <String?>[layoutText(reading, verbose, turn: turn)];
    final String kind;
    if (lay == 'upper') {
      kind = 'good_upper';
      parts.add(lines == null ? null : (verbose ? lines.endsText : lines.endsShort));
    } else if (lay == 'lower') {
      kind = 'good_lower';
      parts.add(lines == null ? null : (verbose ? lines.startsText : lines.startsShort));
    } else {
      kind = 'good_full';
    }
    return (kind, _join(parts));
  }
  final parts = <String?>[];
  if (m.y1 < emptyBottomLimit) parts.add(verbose ? 'Yazı kadrajın üst yarısında, alt taraf boş.' : 'Alt boş.');
  parts.add(lines == null ? null : (verbose ? lines.coverageText : lines.shortCoverage));
  final text = _join(parts);
  return ('good', text.isEmpty ? (verbose ? 'Kadraj uygun.' : okText) : text);
}

bool isFramingCorrection(String kind) => !goodKinds.contains(kind);

String describe(g.PageMetrics m, ViewLines? lines, {g.GuidanceConfig? config, double sharpFloor = 0.45}) {
  final c = config ?? g.GuidanceConfig();
  final (kind, text) = note(m, lines, config: c, sharpFloor: sharpFloor, verbose: true);
  if (!m.hasText || kind == 'no_text') return text;
  final parts = <String>[];
  final scenes = g.sceneParts(m, c);
  final layoutSaid = const ['good_full', 'good_upper', 'good_lower', 'middle'].contains(kind);
  if (!(layoutSaid && scenes.length == 1)) {
    final scene = g.describeScene(scenes, g.usableEdges(m));
    if (scene != null) parts.add(scene);
  }
  parts.add(text);
  if (isFramingCorrection(kind) && kind != 'middle' && lines?.coverageText != null) parts.add(lines!.coverageText!);
  return parts.join(' ');
}

// =============================================================================== soru parçaları ve kapsam
const double pieceEdge = 0.012, columnGap = 0.12, sideColumnReach = 0.5;
const int maxOptionRows = 4, coverMinFrames = 2, coverMinCutFrames = 3, coverMinTopVotes = 2, coverMinShared = 2;
const double coverSharedShare = 0.6;
const String optionLetterOrder = 'ABCDE';

class OptionView {
  final Set<String> words = {};
  bool cut = false;
}

class QuestionPiece {
  int? number;
  int body = 0;
  bool stemCut = false;
  final Map<String, OptionView> options = {};
  int? before;

  bool get isStrict => number != null && options.length >= sp.minOptions && body >= sp.minBodyLetters;

  String get summary {
    final head = number != null ? '$number' : (before != null ? '<$before' : '?');
    final keys = options.keys.toList()..sort();
    return '$head:${keys.map((k) => options[k]!.cut ? k.toLowerCase() : k).join()}${stemCut ? '!' : ''}';
  }
}

final RegExp _nonLetter = RegExp(r'[^\p{L}]+', unicode: true);

Set<String> rowWords(String text) => {for (final w in lowerTr(text).split(_nonLetter)) if (w.length >= 3) w};

class _PRow {
  _PRow(this.text, this.top, this.min, this.max);
  final String text;
  final double top, min, max;
}

List<List<_PRow>> _pieceColumns(List<_PRow> rows) {
  final columns = <List<_PRow>>[];
  var current = <_PRow>[];
  final sorted = [...rows]..sort((a, b) => a.min.compareTo(b.min));
  for (final row in sorted) {
    if (current.isNotEmpty && row.min - current.last.min >= columnGap) {
      columns.add(current);
      current = [];
    }
    current.add(row);
  }
  if (current.isNotEmpty) columns.add(current);
  return columns;
}

bool _startsQuestion(int number, QuestionPiece piece, List<_PRow> rows, int index) {
  if (piece.options.isEmpty) return true;
  if (piece.number != null && number == piece.number! + 1) return true;
  for (final row in rows.sublist(index + 1)) {
    if (sp.spotNumbered(row.text) != null) return false;
    final marks = sp.optionLetters(row.text);
    if (marks.isNotEmpty) return marks.contains('A');
  }
  return false;
}

List<List<_PRow>> _joinSideColumns(List<List<_PRow>> columns) {
  final result = [for (final c in columns) [...c]];
  for (var side = 0; side < result.length; side++) {
    final rows = result[side];
    if (rows.isEmpty || rows.any((r) => sp.spotNumbered(r.text) != null)) continue;
    if (!rows.any((r) => sp.optionLetters(r.text).isNotEmpty)) continue;
    var host = side - 1;
    while (host >= 0 && !result[host].any((r) => sp.spotNumbered(r.text) != null)) {
      host--;
    }
    if (host < 0) continue;
    final sideX = rows.map((r) => r.min).reduce(math.min);
    final hostX = result[host].isEmpty ? 0.0 : result[host].map((r) => r.min).reduce(math.min);
    if (sideX - hostX > sideColumnReach) continue;
    final starts = [for (final r in result[host]) if (sp.spotNumbered(r.text) != null) r.top]..sort();
    final kept = <_PRow>[];
    final bands = <int, List<_PRow>>{};
    for (final row in rows) {
      var band = -1;
      for (var i = 0; i < starts.length; i++) {
        if (row.top >= starts[i]) band = i;
      }
      if (band < 0) {
        kept.add(row);
      } else {
        bands.putIfAbsent(band, () => []).add(row);
      }
    }
    for (final band in bands.keys.toList()..sort()) {
      final bandRows = bands[band]!;
      final top = starts[band];
      final end = band + 1 < starts.length ? starts[band + 1] : double.infinity;
      final own = <String>{}, extra = <String>{};
      for (final row in result[host]) {
        if (row.top >= top && row.top < end) own.addAll(sp.optionLetters(row.text));
      }
      for (final row in bandRows) {
        extra.addAll(sp.optionLetters(row.text));
      }
      if (extra.isNotEmpty && extra.intersection(own).isEmpty) {
        result[host].addAll(bandRows);
      } else {
        kept.addAll(bandRows);
      }
    }
    result[side] = kept;
  }
  return [for (final c in result) if (c.isNotEmpty) c];
}

void _close(QuestionPiece piece, int? next, List<QuestionPiece> out) {
  if (piece.number == null) {
    if (piece.options.isEmpty) return;
    piece.before = next;
  }
  out.add(piece);
}

final RegExp _optionStartRe = RegExp(
  r'^\s*\(?(?:([B-E])(?:\s?[\)\.\]]|\s+(?=\p{L}))|(A)(?:\s?[\)\.\]]|\s+(?=[A-ZÇĞİÖŞÜ])))',
  unicode: true,
);

/// Karedeki soru parçaları (spotter satırlarından).
List<QuestionPiece> pieces(List<sp.SpotLine> raw) {
  final lines = sp.joinNumberRows(raw);
  final rows = [for (final l in lines) if (letters(l.text) > 0) _PRow(l.text, l.top, l.left, l.right)];
  final out = <QuestionPiece>[];
  for (final column in _joinSideColumns(_pieceColumns(rows))) {
    var piece = QuestionPiece();
    String? letter;
    var extraRows = 0;
    final ordered = [...column]..sort((a, b) => a.top.compareTo(b.top));
    for (var index = 0; index < ordered.length; index++) {
      final row = ordered[index];
      final cutRight = row.max > 1 - pieceEdge, cutLeft = row.min < pieceEdge;
      final start = sp.spotNumbered(row.text);
      if (start != null && _startsQuestion(start.$1, piece, ordered, index)) {
        _close(piece, start.$1, out);
        piece = QuestionPiece()
          ..number = start.$1
          ..body = start.$2
          ..stemCut = cutRight;
        letter = null;
        extraRows = 0;
        for (final inline in sp.optionLetters(row.text)) {
          piece.options[inline] = OptionView()..cut = cutRight;
        }
        continue;
      }
      final marks = sp.optionLetters(row.text);
      final startsOpt = _optionStartRe.firstMatch(row.text) != null;
      final cut = cutRight || (cutLeft && !(startsOpt && marks.isNotEmpty));
      if (marks.isEmpty) {
        if (letter != null) {
          if (extraRows >= maxOptionRows) continue;
          extraRows++;
          final view = piece.options.putIfAbsent(letter, OptionView.new);
          view.words.addAll(rowWords(row.text));
          if (cut) view.cut = true;
        } else if (piece.number != null && piece.options.isEmpty) {
          piece.body += letters(row.text);
          if (cut) piece.stemCut = true;
        }
        continue;
      }
      for (final mark in marks) {
        final view = piece.options.putIfAbsent(mark, OptionView.new);
        if (marks.length == 1) view.words.addAll(rowWords(row.text));
        if (cut) view.cut = true;
      }
      letter = marks.length == 1 ? marks.first : null;
      extraRows = 0;
    }
    _close(piece, null, out);
  }
  return out;
}

bool _similar(Set<String> a, Set<String> b) {
  final small = math.min(a.length, b.length);
  if (small < coverMinShared) return false;
  final common = a.intersection(b).length;
  return common >= coverMinShared && common / small >= coverSharedShare;
}

class QuestionCoverage {
  final List<int> incomplete = [];
  final Map<int, String> reasons = {};
  final Map<int, String> checked = {};
  String? expectedTop;
  int orphans = 0;

  String get logText {
    if (checked.isEmpty) return 'denetlenecek soru yok (hiçbir soru iki karede numarası, kökü ve şıklarıyla görülmedi)';
    final keys = checked.keys.toList()..sort();
    final listing = keys.map((k) => '$k:${checked[k]}').join(' ');
    final bad = incomplete.map((n) => '$n (${reasons[n] ?? ''})').join(', ');
    return 'denetlenen $listing; beklenen son şık ${expectedTop ?? 'belirsiz'}; bağlanamayan parça $orphans; tam görülmeyen ${bad.isEmpty ? 'yok' : bad}';
  }
}

class _Entry {
  int frames = 0, stemClean = 0;
  final Map<String, int> seen = {}, clean = {};
  final Map<String, Set<String>> words = {};

  void absorb(QuestionPiece p) {
    p.options.forEach((letter, view) {
      seen[letter] = (seen[letter] ?? 0) + 1;
      if (!view.cut) clean[letter] = (clean[letter] ?? 0) + 1;
      words.putIfAbsent(letter, () => <String>{}).addAll(view.words);
    });
  }
}

QuestionCoverage makeCoverage(List<List<QuestionPiece>> frames) {
  final result = QuestionCoverage();
  final entries = <int, _Entry>{};
  for (final ps in frames) {
    final counted = <int>{};
    for (final p in ps) {
      if (!p.isStrict || counted.contains(p.number)) continue;
      counted.add(p.number!);
      final e = entries.putIfAbsent(p.number!, _Entry.new);
      e.frames++;
      if (!p.stemCut) e.stemClean++;
    }
  }
  final established = {for (final kv in entries.entries) if (kv.value.frames >= coverMinFrames) kv.key};
  if (established.isEmpty) return result;
  var loose = <QuestionPiece>[];
  for (final ps in frames) {
    for (final p in ps) {
      final int owner;
      if (p.number != null) {
        owner = p.number!;
      } else if (p.before != null) {
        owner = p.before! - 1;
      } else {
        loose.add(p);
        continue;
      }
      if (established.contains(owner) && entries.containsKey(owner)) entries[owner]!.absorb(p);
    }
  }
  var rounds = 0;
  var changed = true;
  final sortedEst = established.toList()..sort();
  while (changed && rounds < 4) {
    changed = false;
    rounds++;
    final rest = <QuestionPiece>[];
    for (final p in loose) {
      final owners = <int>[];
      for (final n in sortedEst) {
        final e = entries[n];
        if (e == null) continue;
        if (p.options.entries.any((kv) => e.words.containsKey(kv.key) && _similar(kv.value.words, e.words[kv.key]!))) owners.add(n);
      }
      if (owners.length == 1) {
        entries[owners.first]!.absorb(p);
        changed = true;
      } else {
        rest.add(p);
      }
    }
    loose = rest;
  }
  result.orphans = loose.length;
  final tops = <String, int>{};
  for (final n in established) {
    final seen = entries[n]!.seen;
    if (seen.isNotEmpty) {
      final t = (seen.keys.toList()..sort()).last;
      tops[t] = (tops[t] ?? 0) + 1;
    }
  }
  final ranked = tops.entries.toList()..sort((a, b) => a.value != b.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
  if (ranked.isNotEmpty && ranked.first.value >= coverMinTopVotes) result.expectedTop = ranked.first.key;
  for (final n in sortedEst) {
    final e = entries[n]!;
    final seen = e.seen.keys.toSet();
    result.checked[n] = (seen.toList()..sort()).join();
    String? reason;
    final top = result.expectedTop;
    if (top != null && seen.isNotEmpty) {
      final last = (seen.toList()..sort()).last;
      if (last.compareTo(top) < 0) {
        final run = {for (final l in optionLetterOrder.split('')) if (l.compareTo(last) <= 0) l};
        final missing = [for (final l in optionLetterOrder.split('')) if (l.compareTo(last) > 0 && l.compareTo(top) <= 0) l];
        if (seen.length == run.length && seen.containsAll(run) && missing.isNotEmpty && !loose.any((p) => p.options.containsKey(missing.first))) {
          reason = '${missing.join()} hiçbir karede görülmedi';
        }
      }
    }
    if (reason == null) {
      final cut = <String>[];
      for (final letter in optionLetterOrder.split('')) {
        final sc = e.seen[letter] ?? 0, cc = e.clean[letter] ?? 0;
        if (sc < coverMinCutFrames || cc > 0) continue;
        if (!loose.any((p) => p.options.containsKey(letter) && !p.options[letter]!.cut)) cut.add(letter);
      }
      if (cut.isNotEmpty) {
        reason = '${cut.join()} her karede kenarda kesik';
      } else if (e.frames >= coverMinCutFrames && e.stemClean == 0) {
        reason = 'soru kökü her karede kenarda kesik';
      }
    }
    if (reason != null) {
      result.incomplete.add(n);
      result.reasons[n] = reason;
    }
  }
  return result;
}

/// Beklenen sorulardan henüz bütün şıklarıyla görülmeyenler (erken bitirme).
List<int> unseen(Set<int> targets, QuestionCoverage cov) {
  final sorted = targets.toList()..sort();
  final top = cov.expectedTop;
  if (top == null) return sorted;
  final needed = [for (final l in optionLetterOrder.split('')) if (l.compareTo(top) <= 0) l];
  return [
    for (final n in sorted)
      if (!cov.checked.containsKey(n) || !needed.every((l) => cov.checked[n]!.contains(l))) n
  ];
}
