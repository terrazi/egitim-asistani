/// Kamera oturum hafızası: toplu taramada toplanan sorular ve daha önce çözülen
/// sorular (aynı soru yeniden görüntüye girince tekrar çözülmez).
library;

import '../core/turkish_text.dart';

class ScanItem {
  ScanItem(this.text, this.number);
  final String text;
  final int? number;
}

class ScanSession {
  final List<ScanItem> queue = [];
  final List<({Set<String> words, String summary})> _answered = [];

  static Set<String> _words(String text) =>
      trFold(text).split(' ').where((w) => w.length > 2 && !RegExp(r'^\d+$').hasMatch(w)).toSet();

  static bool _same(Set<String> a, Set<String> b) {
    if (a.isEmpty || b.isEmpty) return false;
    return a.intersection(b).length / a.union(b).length >= 0.8;
  }

  /// Toplu taramaya ekler; aynı soru zaten varsa ya da çözüldüyse false.
  bool add(String text, int? number) {
    final w = _words(text);
    if (queue.any((q) => _same(_words(q.text), w))) return false;
    if (_answered.any((a) => _same(a.words, w))) return false;
    queue.add(ScanItem(text, number));
    queue.sort((a, b) => (a.number ?? 9999).compareTo(b.number ?? 9999));
    return true;
  }

  /// Daha önce çözüldüyse kısa özeti ("Cevap: C) …").
  String? answerFor(String text) {
    final w = _words(text);
    for (final a in _answered.reversed) {
      if (_same(a.words, w)) return a.summary;
    }
    return null;
  }

  void markAnswered(String text, String summary) {
    final w = _words(text);
    _answered.removeWhere((a) => _same(a.words, w));
    _answered.add((words: w, summary: summary));
    if (_answered.length > 300) _answered.removeAt(0);
  }
}
