/// Okuma parçaları: kameradan okunan (ya da yazılan) parça saklanır; parçaya dayanan
/// bir soru gelince (soru metninde parça yoksa) kendiliğinden soruya eklenir.
library;

import '../core/turkish_text.dart';

class Passage {
  Passage(this.text, {this.from, this.to}) : added = DateTime.now();
  final String text;

  /// "31-34. soruları aşağıdaki parçaya göre…" yönergesindeki soru aralığı.
  final int? from, to;
  final DateTime added;

  int get words => text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
}

final RegExp _rangeTr = RegExp(r'(\d{1,3})\s*[-–]\s*(\d{1,3})\s*\.?\s*soru\S*\s+.*?(parça|metin|paragraf)', caseSensitive: false);
final RegExp _rangeEn = RegExp(r'questions?\s+(\d{1,3})\s*[-–]\s*(\d{1,3})', caseSensitive: false);

/// Soru bir okuma parçasına mı dayanıyor? ("parçaya göre", "according to the passage"…)
bool needsPassage(String question) {
  final f = trFold(question);
  return RegExp(r'\b(bu parca|parcaya gore|parcada|parcanin|parcadan|bu metin|metne gore|metinde|yazara gore|yazarin|paragrafta|paragrafa gore)')
          .hasMatch(f) ||
      RegExp(r'\b(the passage|in the passage|according to the (passage|text|author)|the author|the text|it can be inferred from)',
              caseSensitive: false)
          .hasMatch(question);
}

/// Metin bir okuma parçası mı: şıksız, uzun (en az 50 sözcük) ve soru cümlesi değil.
bool looksLikePassage(String text, {int options = 0}) {
  if (options > 0) return false;
  final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  if (words < 50) return false;
  final trimmed = text.trim();
  return !trimmed.endsWith('?');
}

/// Yönergedeki soru aralığı (ör. 31-34).
({int from, int to})? passageRange(String text) {
  final m = _rangeTr.firstMatch(text) ?? _rangeEn.firstMatch(text);
  if (m == null) return null;
  final a = int.parse(m.group(1)!), b = int.parse(m.group(2)!);
  return a <= b && b - a < 20 ? (from: a, to: b) : null;
}

/// Sorunun başındaki numara ("32. …").
int? questionNumber(String question) {
  final m = RegExp(r'^\s*(\d{1,3})\s*[.)]').firstMatch(question);
  return m == null ? null : int.parse(m.group(1)!);
}

class PassageStore {
  final List<Passage> items = [];

  Passage? get latest => items.isEmpty ? null : items.last;

  void add(String text) {
    final r = passageRange(text);
    // Yönerge satırını parçadan ayır.
    final body = text.replaceFirst(RegExp(r'^.*?(cevaplay\w*|answer\w*)[^\n]*\n', caseSensitive: false, dotAll: false), '').trim();
    final t = body.length > 80 ? body : text.trim();
    if (items.any((p) => _similar(p.text, t))) return;
    items.add(Passage(t, from: r?.from, to: r?.to));
    if (items.length > 6) items.removeAt(0);
  }

  void clear() => items.clear();

  /// Soruya uygun parça: soru numarası aralıktaysa o, değilse en son eklenen.
  Passage? forQuestion(String question) {
    if (items.isEmpty) return null;
    final n = questionNumber(question);
    if (n != null) {
      for (final p in items.reversed) {
        if (p.from != null && p.to != null && n >= p.from! && n <= p.to!) return p;
      }
    }
    return items.last;
  }

  /// Soru parçaya dayanıyor ve metni içinde parça yoksa parçayı başa ekler.
  String attach(String question) {
    if (!needsPassage(question)) return question;
    final stemWords = question.split(RegExp(r'\s+')).length;
    if (stemWords > 90) return question; // parça zaten soruyla birlikte
    final p = forQuestion(question);
    return p == null ? question : '${p.text}\n\n$question';
  }

  static bool _similar(String a, String b) {
    final sa = trFold(a).split(' ').toSet(), sb = trFold(b).split(' ').toSet();
    if (sa.isEmpty || sb.isEmpty) return false;
    return sa.intersection(sb).length / sa.union(sb).length > 0.8;
  }
}
