/// Alıştırma modu: cevap anahtarlı bir soru dosyası (test kitabı, deneme)
/// asistana çözdürülür; anahtarla karşılaştırılır, yanlışların nedeni
/// çıkarılıp Hata defterine yazılır. Böylece asistan aynı türden sorularda
/// bu hataları ders olarak kullanır. Sonuç soru türüne göre raporlanır.
library;

import 'dart:convert';

import '../core/thermal_guard.dart';
import 'exam_domain.dart';
import 'exam_methods.dart';
import 'mistakes.dart';
import 'question_parser.dart';
import 'solver.dart';

class PracticeItem {
  const PracticeItem(this.number, this.text, this.key);
  final int number;
  final String text;
  final String key;
  ParsedQuestion get parsed => parseQuestion(text);
}

final RegExp _questionStart = RegExp(r'^\s*(?:soru\s*)?(\d{1,3})\s*[.)\-–:]\s+(?=\S)', caseSensitive: false, multiLine: true);
final RegExp _inlineKey =
    RegExp(r'^\s*(?:doğru\s+cevap|cevap|yanıt|answer|key)\s*[:：=]\s*\(?([A-Ea-e])\)?\s*$', caseSensitive: false, multiLine: true);
final RegExp _keyHeading = RegExp(r'^\s*(cevap\s+anahtar[ıi]|cevaplar|yanıt\s+anahtar[ıi]|answer\s+key)\b.*$',
    caseSensitive: false, multiLine: true);
final RegExp _keyPair = RegExp(r'(\d{1,3})\s*[-.):=]?\s*([A-Ea-e])(?![a-zçğıöşü])');

/// Dosya metnindeki soruları ve cevaplarını çıkarır. Desteklenen biçimler:
/// * her satırda {"soru": "...", "cevap": "C"} (JSON satırları);
/// * "1. Soru metni ... A) ... E) ..." ve sorunun altında "Cevap: C";
/// * sonda "CEVAP ANAHTARI" başlığı ve altında "1-C 2-A 3-D …".
List<PracticeItem> parsePractice(String text) {
  final t = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  // JSON satırları
  final json = <PracticeItem>[];
  for (final line in t.split('\n')) {
    final l = line.trim();
    if (!l.startsWith('{')) continue;
    try {
      final m = jsonDecode(l) as Map<String, dynamic>;
      final soru = m['soru'] as String?;
      final cevap = (m['cevap'] as String?)?.trim().toUpperCase();
      if (soru != null && cevap != null && RegExp(r'^[A-E]$').hasMatch(cevap)) {
        json.add(PracticeItem(json.length + 1, soru, cevap));
      }
    } catch (_) {}
  }
  if (json.isNotEmpty) return json;

  // Cevap anahtarı bölümü
  var body = t;
  final keys = <int, String>{};
  final heading = _keyHeading.allMatches(t).lastOrNull;
  if (heading != null) {
    for (final m in _keyPair.allMatches(t.substring(heading.end))) {
      keys[int.parse(m.group(1)!)] = m.group(2)!.toUpperCase();
    }
    body = t.substring(0, heading.start);
  }

  // Sorular
  final starts = _questionStart.allMatches(body).toList();
  final out = <PracticeItem>[];
  var expected = 1;
  for (var i = 0; i < starts.length; i++) {
    final n = int.parse(starts[i].group(1)!);
    // Sorunun içindeki "1. madde" gibi sayıları atla: soru numaraları sırayla artar.
    if (n != expected && !(n == 1 && out.isEmpty)) continue;
    final end = i + 1 < starts.length ? starts[i + 1].start : body.length;
    var block = body.substring(starts[i].end, end).trim();
    String? key = keys[n];
    final inline = _inlineKey.firstMatch(block);
    if (inline != null) {
      key = inline.group(1)!.toUpperCase();
      block = block.replaceRange(inline.start, inline.end, '').trim();
    }
    expected = n + 1;
    if (key == null) continue;
    final q = parseQuestion(block);
    if (q.options.length < 4 || q.option(key) == null) continue;
    out.add(PracticeItem(n, block, key));
  }
  return out;
}

class PracticeOutcome {
  const PracticeOutcome({
    required this.item,
    required this.given,
    required this.type,
    required this.seconds,
    required this.learned,
  });
  final PracticeItem item;
  final String? given;
  final ExamType? type;
  final double seconds;

  /// Yanlışın nedeni çıkarılıp Hata defterine yazıldı mı?
  final bool learned;
  bool get correct => given == item.key;
}

/// Soruları sırayla çözer; her soru bitince sonucu bildirir.
class PracticeRunner {
  PracticeRunner({required this.solver, required this.teach});

  final QuestionSolver solver;

  /// Hata defterine yazma (DocumentIngestor.teach).
  final Future<void> Function({required String text, required String heading}) teach;

  bool _stopped = false;
  void stop() {
    _stopped = true;
    solver.cancel();
  }

  Stream<PracticeOutcome> run(List<PracticeItem> items, {bool learn = true, bool deep = false}) async* {
    _stopped = false;
    for (final item in items) {
      if (_stopped) break;
      await ThermalGuard.waitUntilCool();
      final q = item.parsed;
      final type = examType(q, detectDomain(q));
      final sw = Stopwatch()..start();
      String? given;
      try {
        given = (await solver.solve(q, deepThinking: deep)).solution?.answer;
      } catch (_) {}
      if (_stopped) break;
      var learned = false;
      if (learn && given != item.key) {
        try {
          final why = await solver.explainAnswer(q, item.key, wrong: given) ?? '';
          if (_stopped) break;
          await teach(
            text: QuestionSolver.noteFor(q, item.key, explanation: why),
            heading: mistakeHeading(type, given),
          );
          learned = true;
        } catch (_) {}
      }
      sw.stop();
      yield PracticeOutcome(item: item, given: given, type: type, seconds: sw.elapsedMilliseconds / 1000, learned: learned);
    }
  }
}
