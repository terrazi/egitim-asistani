/// Çözümlü örnek bankası (assets/ornekler/ornekler.jsonl): asistan her soruda
/// aynı türden en benzer çözümlü örneği okur — açık kitap sınavında benzer
/// bir sorunun çözümüne bakmak gibi. Sayısal örnekler modelin yazması
/// gereken biçimdedir (BİLİNMEYEN / DENKLEM / İSTENEN / SONUÇ).
library;

import 'dart:convert';

import 'exam_methods.dart';
import 'question_parser.dart';

class BankItem {
  BankItem(this.type, this.question, this.solution) : stems = similarityStems(question.split('\nA)').first);
  final ExamType type;
  final String question;
  final String solution;
  final Set<String> stems;
}

/// Benzerlik için kelime kökleri (ilk 5 harf; araç tools/ornek_bankasi.py ile aynı).
Set<String> similarityStems(String s) => {
      for (final m in RegExp(r'[a-zA-ZçğıöşüÇĞİÖŞÜâîû]+').allMatches(s.toLowerCase()))
        if (m.group(0)!.length > 2) m.group(0)!.length > 5 ? m.group(0)!.substring(0, 5) : m.group(0)!,
    };

double jaccard(Set<String> a, Set<String> b) {
  final u = a.union(b).length;
  return u == 0 ? 0 : a.intersection(b).length / u;
}

class ExampleBank {
  ExampleBank(this.items);

  final List<BankItem> items;

  /// Ölçümde (deneme setleri) ölçülen soruya bundan fazla benzeyen örnekler
  /// atlanır; uygulamada sınır yoktur (en benzer örnek en yararlısıdır).
  double maxSimilarity = 1.01;

  static ExampleBank parse(String jsonl) {
    final out = <BankItem>[];
    for (final line in const LineSplitter().convert(jsonl)) {
      if (line.trim().isEmpty) continue;
      try {
        final m = jsonDecode(line) as Map<String, dynamic>;
        final type = ExamType.values.where((t) => t.name == m['tur']).firstOrNull;
        if (type == null) continue;
        out.add(BankItem(type, m['soru'] as String, m['cozum'] as String));
      } catch (_) {}
    }
    return ExampleBank(out);
  }

  /// Aynı türden en benzer örnek (yeterince benzer değilse null).
  BankItem? best(ParsedQuestion q, ExamType type) {
    final qs = similarityStems(q.kind == QuestionKind.oncullu ? '${q.context} ${q.statements.join(' ')}' : q.stem);
    BankItem? best;
    var bestScore = 0.0;
    for (final it in items) {
      if (it.type != type) continue;
      final j = jaccard(qs, it.stems);
      if (j >= maxSimilarity) continue;
      if (j > bestScore) {
        bestScore = j;
        best = it;
      }
    }
    return bestScore >= 0.06 ? best : null;
  }

  /// Modele gösterilecek metin.
  static String lesson(BankItem it, {required bool english}) {
    String cut(String s, int n) => s.length <= n ? s : '${s.substring(0, n)}…';
    return english
        ? 'A SOLVED SIMILAR EXAMPLE (follow the same way of thinking):\nQuestion: ${cut(it.question, 700)}\n${cut(it.solution, 600)}'
        : 'ÇÖZÜMLÜ BENZER ÖRNEK (aynı yolu izle):\nSoru: ${cut(it.question, 700)}\n${cut(it.solution, 600)}';
  }
}
