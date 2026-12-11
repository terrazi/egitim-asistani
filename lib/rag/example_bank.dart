/// Çözümlü örnek bankası (assets/ornekler/ornekler.jsonl): asistan her soruda
/// aynı türden en benzer çözümlü örneği okur — açık kitap sınavında benzer
/// bir sorunun çözümüne bakmak gibi. Sayısal örnekler modelin yazması
/// gereken biçimdedir (BİLİNMEYEN / DENKLEM / İSTENEN / SONUÇ).
library;

import 'dart:convert';

import 'exam_domain.dart';
import 'exam_methods.dart';
import 'question_import.dart' show QuestionSeen, questionKey, questionSimilarity;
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

/// Kullanıcının yüklediği sorulardan (Eğitim > soru setleri; ayarlardaki `userQuestions`, her satır bir soru) çözümlü örnekler.
/// Sorunun doğru şıkkı çözüm olarak yazılır; tür, sorunun kendisinden belirlenir (çözücünün kullandığı kurallarla).
/// Sayısal ve mantık soruları alınmaz: o türlerde model çözüm yolunu (denklem, tablo) görmelidir, yalnız doğru şık yanıltır.
List<BankItem> userBankItems(String userQuestions) {
  final out = <BankItem>[];
  final seen = QuestionSeen();
  for (final line in const LineSplitter().convert(userQuestions)) {
    if (line.trim().isEmpty) continue;
    try {
      final m = jsonDecode(line) as Map<String, dynamic>;
      if (!seen.add(questionKey('${m['text'] ?? ''}', '${m['answer'] ?? ''}'))) continue; // mükerrer soru bir kez örnek olur
      final answer = '${m['answer'] ?? ''}'.trim().toUpperCase();
      final text = '${m['text'] ?? ''}'.trim().replaceFirst(RegExp(r'^\d{1,3}\s*[.)]\s*'), '');
      if (answer.isEmpty || text.isEmpty) continue;
      final choice = RegExp('^${RegExp.escape(answer)}\\)\\s*(.+)\$', multiLine: true).firstMatch(text)?.group(1)?.trim();
      if (choice == null || choice.isEmpty) continue;
      final parsed = parseQuestion(text);
      final domain = detectDomain(parsed);
      if (domain == ExamDomain.matematik || domain == ExamDomain.mantik) continue;
      out.add(BankItem(
        examType(parsed, domain),
        text,
        domain == ExamDomain.ingilizce ? 'Answer: $answer) $choice' : 'Cevap: $answer) $choice',
      ));
    } catch (_) {}
  }
  return out;
}

class ExampleBank {
  ExampleBank(this.items);

  final List<BankItem> items;

  /// Kullanıcının yüklediği sorular (ayarlardaki metin); değiştikçe örnekler yeniden kurulur.
  String Function()? userSource;
  String? _userText;
  List<BankItem> _userItems = const [];

  /// Kullanıcının yüklediği sorulardan gelen örnekler.
  List<BankItem> get userItems {
    final text = userSource?.call() ?? '';
    if (text != _userText) {
      _userText = text;
      _userItems = userBankItems(text);
    }
    return _userItems;
  }

  /// Bilgi (kitap) sorularında örnek ancak soruyla bu kadar örtüşüyorsa gösterilir: benzer ama başka bir bilgiyi soran örnek yanıltır.
  static const double bookFloor = 0.3;

  /// Ölçümde (deneme setleri) ölçülen soruya bundan fazla benzeyen örnekler
  /// atlanır; uygulamada sınır yoktur (en benzer örnek en yararlısıdır).
  double maxSimilarity = 1.01;

  /// "Yerel yapay zekayı sına": sınanan sorunun kendisi (sayıları ve sözleriyle neredeyse aynısı) örnek olarak gösterilmez;
  /// yoksa model cevabı örnekten okur ve sınama anlamsızlaşır. Aynı türden, sayıları farklı örnekler gösterilmeye devam eder.
  bool skipSame = false;

  /// Programla gelen soru havuzundan (assets/quiz/sorular.jsonl, yeni dersler) çözümlü örnekler; açılışta arka planda kurulur.
  List<BankItem> poolItems = const [];

  static String _sameText(String s) =>
      s.toLowerCase().replaceFirst(RegExp(r'^\s*\d{1,4}\s*[.)]\s*'), '').replaceAll(RegExp(r'[^0-9a-zçğıöşüâîû]+'), ' ').trim();

  static bool sameQuestion(String bankQuestion, String asked) {
    final a = _sameText(bankQuestion.split('\nA)').first), b = _sameText(asked);
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b || a.contains(b) || b.contains(a)) return true;
    return questionSimilarity(a, b) >= 0.9;
  }

  /// Programla gelen soruların açıklamalı çözümleri (assets/ornekler/havuz_cozumleri.jsonl). Türü "oto" olan satırların türü,
  /// çözücünün soruya bakarak belirlediği türle aynı kuralla bulunur; böylece örnek, aynı türdeki soruda seçilir.
  /// Binlerce satır olduğu için açılışta ayrı bir iş parçacığında (compute) çağrılır.
  static List<BankItem> parsePool(String jsonl) {
    final out = <BankItem>[];
    for (final line in const LineSplitter().convert(jsonl)) {
      if (line.trim().isEmpty) continue;
      try {
        final m = jsonDecode(line) as Map<String, dynamic>;
        final soru = '${m['soru'] ?? ''}'.trim(), cozum = '${m['cozum'] ?? ''}'.trim();
        if (soru.isEmpty || cozum.isEmpty) continue;
        ExamType? type = ExamType.values.where((t) => t.name == m['tur']).firstOrNull;
        if (type == null) {
          final parsed = parseQuestion(soru);
          type = examType(parsed, detectDomain(parsed));
        }
        out.add(BankItem(type, soru, cozum));
      } catch (_) {}
    }
    return out;
  }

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
    for (final it in [...items, ...poolItems, ...userItems]) {
      if (it.type != type) continue;
      final j = jaccard(qs, it.stems);
      if (j >= maxSimilarity) continue;
      if (skipSame && j >= 0.5 && sameQuestion(it.question, q.raw)) continue;
      if (j > bestScore) {
        bestScore = j;
        best = it;
      }
    }
    return bestScore >= (type == ExamType.book ? bookFloor : 0.06) ? best : null;
  }

  /// Modele gösterilecek metin.
  static String lesson(BankItem it, {required bool english}) {
    String cut(String s, int n) => s.length <= n ? s : '${s.substring(0, n)}…';
    return english
        ? 'A SOLVED SIMILAR EXAMPLE (follow the same way of thinking):\nQuestion: ${cut(it.question, 700)}\n${cut(it.solution, 600)}'
        : 'ÇÖZÜMLÜ BENZER ÖRNEK (aynı yolu izle):\nSoru: ${cut(it.question, 700)}\n${cut(it.solution, 600)}';
  }
}
