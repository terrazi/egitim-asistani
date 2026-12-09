/// Öğrenme modunun soru sırası ve ilerleme kaydı (arayüzden bağımsız, testli).
///
/// Sorular karıştırılmış bir desteden sırayla gelir; deste bitmeden aynı soru
/// tekrar sorulmaz. Yanlış cevaplanan sorular "yanlışlarım" listesine girer ve
/// doğru cevaplanana kadar orada kalır; "Yanlışlarımı tekrar et" kipinde yalnız
/// bu sorular sorulur.
library;

import 'dart:convert';
import 'dart:math';

/// Havuzdaki bir sorunun değişmez kimliği (ders + sınav + soru kökü özeti).
String learnKey(String course, String sinav, String stem) {
  final text = '$course|$sinav|${stem.trim()}';
  // FNV-1a (32 bit): kısa, kararlı, platformdan bağımsız.
  var h = 0x811c9dc5;
  for (final unit in utf8.encode(text)) {
    h ^= unit;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

/// Karıştırılmış deste: [next] her çağrıda bir sıra numarası verir; deste
/// bitince yeniden karılır (son soru hemen ardından tekrar gelmez).
class LearnDeck {
  LearnDeck(this.length, {Random? random}) : _rng = random ?? Random() {
    _shuffle(null);
  }

  final int length;
  final Random _rng;
  final List<int> _order = [];
  int _at = 0;

  /// Bu turda sorulan soru sayısı ve turdaki toplam.
  int get asked => _at;
  int get remaining => _order.length - _at;

  void _shuffle(int? avoidFirst) {
    _order
      ..clear()
      ..addAll(List<int>.generate(length, (i) => i))
      ..shuffle(_rng);
    if (avoidFirst != null && _order.length > 1 && _order.first == avoidFirst) {
      final swap = _order.removeAt(0);
      _order.add(swap);
    }
    _at = 0;
  }

  /// Sıradaki sorunun sıra numarası; deste boşsa null.
  int? next() {
    if (length == 0) return null;
    if (_at >= _order.length) _shuffle(_order.isEmpty ? null : _order.last);
    return _order[_at++];
  }
}

/// Bir dersin ilerlemesi.
class CourseStat {
  const CourseStat({this.correct = 0, this.total = 0});
  final int correct;
  final int total;

  /// Başarı yüzdesi (0–100); hiç soru çözülmediyse 0.
  int get percent => total == 0 ? 0 : ((correct * 100) / total).round();
}

/// Kalıcı ilerleme: ders başına doğru/toplam ve yanlış cevaplanan sorular.
class LearnProgress {
  LearnProgress({Map<String, CourseStat>? stats, Set<String>? wrong})
      : stats = stats ?? {},
        wrong = wrong ?? {};

  final Map<String, CourseStat> stats;
  final Set<String> wrong;

  int get correct => stats.values.fold(0, (a, s) => a + s.correct);
  int get total => stats.values.fold(0, (a, s) => a + s.total);
  int get percent => total == 0 ? 0 : ((correct * 100) / total).round();

  /// Bir cevabı işler: sayaçlar artar; yanlışsa soru yanlışlar listesine girer,
  /// doğruysa listeden çıkar.
  void record({required String course, required String key, required bool isCorrect}) {
    final old = stats[course] ?? const CourseStat();
    stats[course] = CourseStat(correct: old.correct + (isCorrect ? 1 : 0), total: old.total + 1);
    if (isCorrect) {
      wrong.remove(key);
    } else {
      wrong.add(key);
    }
  }

  void reset() {
    stats.clear();
    wrong.clear();
  }

  String encode() => jsonEncode({
        'stats': {
          for (final e in stats.entries) e.key: [e.value.correct, e.value.total],
        },
        'wrong': wrong.toList(),
      });

  static LearnProgress decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return LearnProgress();
    try {
      final j = (jsonDecode(raw) as Map).cast<String, dynamic>();
      final stats = <String, CourseStat>{};
      ((j['stats'] as Map?) ?? const {}).forEach((k, v) {
        if (v is List && v.length == 2 && v[0] is num && v[1] is num) {
          stats['$k'] = CourseStat(correct: (v[0] as num).toInt(), total: (v[1] as num).toInt());
        }
      });
      final wrong = {for (final w in (j['wrong'] as List?) ?? const []) '$w'};
      return LearnProgress(stats: stats, wrong: wrong);
    } catch (_) {
      return LearnProgress();
    }
  }
}
