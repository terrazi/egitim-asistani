/// Yerel yapay zeka: "Yalnız emin olduklarını cevapla" ve "Yerel yapay zekayı sına".
///
/// Küçük modelin kendi "eminim" demesine güvenilmez. Güven dışarıdan ölçülür: soru, şıkların yerleri kaydırılarak birkaç kez
/// çözdürülür; çözümlerin yeterince çoğunda aynı şık çıkarsa cevap verilir, çıkmazsa soru bırakılır. Eşik, cevap anahtarlı
/// sorularla yapılan sınamadan seçilir (cevap verdiklerinin en az %90'ı doğru olacak en geniş ayar).
/// Windows'taki karşılığı sk/sure.py; özdeşlik sınaması tools/emin_uret.py → test/emin_test.dart.
library;

import 'question_parser.dart';
import 'solver.dart';

/// Ayar seçenekleri: (kaç kez çözülür, en az kaçında aynı şık çıkmalı).
const List<(int, int)> sureChoices = [(3, 3), (5, 4), (5, 5)];
const (int, int) sureDefault = (3, 3);

/// Eşik önerisinde aranan en düşük isabet ve en az cevap sayısı.
const double sureTarget = 0.90;
const int sureMinAnswered = 5;

/// Sınamada her soru en çok bu kadar çözülür (3'lü ve 5'li ayarların ikisi de aynı çözümlerden hesaplanır).
const int sureCalibrationRuns = 5;

String sureChoiceLabel((int, int) c) {
  final (runs, agree) = c;
  if (agree >= runs) return '$runs kez çöz, ${runs == 3 ? 'üçü' : 'beşi'} de aynıysa cevapla';
  return '$runs kez çöz, en az ${agree == 4 ? 'dördü' : agree == 3 ? 'üçü' : '$agree tanesi'} aynıysa cevapla';
}

/// [runs] çözümün şık sıraları. order[i]: yeni sıradaki i. şıkkın eski sırası. İlk çözüm asıl sıradır; sonrakiler kaydırılır
/// (her şık başka bir harfe gelir), şık sayısını aşan çözümler ters sırayla kaydırılır.
List<List<int>> voteOrders(int n, int runs) {
  final out = <List<int>>[];
  for (var r = 0; r < runs; r++) {
    if (r < n) {
      out.add([for (var i = 0; i < n; i++) (i + r) % n]);
    } else {
      out.add([for (var i = 0; i < n; i++) (n - 1 - i + r) % n]);
    }
  }
  return out;
}

const List<String> _letters = ['A', 'B', 'C', 'D', 'E', 'F'];

/// Şıkları [order] sırasıyla yeniden harflenmiş soru metni.
String permutedText(String stem, List<String> options, List<int> order) {
  final b = StringBuffer(stem.trim());
  for (var i = 0; i < order.length; i++) {
    b.write('\n${_letters[i]}) ${options[order[i]].trim()}');
  }
  return b.toString();
}

/// Kaydırılmış sorudaki cevap harfinin asıl sorudaki karşılığı.
String? mapBack(List<int> order, String? letter) {
  if (letter == null) return null;
  final i = _letters.indexOf(letter);
  if (i < 0 || i >= order.length) return null;
  return _letters[order[i]];
}

/// Çözümlerin sayımı. Eşitlikte önce çıkan şık öne geçer; cevapsız çözüm oy sayılmaz.
class VoteResult {
  const VoteResult(this.top, this.agree, this.runs, this.counts);
  final String? top;
  final int agree;
  final int runs;
  final Map<String, int> counts;

  bool sure(int minAgree) => top != null && agree >= minAgree;
}

VoteResult tally(List<String?> letters) {
  final counts = <String, int>{};
  final first = <String, int>{};
  for (var i = 0; i < letters.length; i++) {
    final l = letters[i];
    if (l == null) continue;
    counts[l] = (counts[l] ?? 0) + 1;
    first.putIfAbsent(l, () => i);
  }
  String? top;
  var best = 0;
  for (final e in counts.entries) {
    if (e.value > best || (e.value == best && top != null && first[e.key]! < first[top]!)) {
      top = e.key;
      best = e.value;
    }
  }
  return VoteResult(top, best, letters.length, counts);
}

/// Emin olunamayan sorunun notu (ekranda ve sesle).
String sureNote(VoteResult v) {
  if (v.top == null) return 'Emin değilim: çözümlerde cevap çıkmadı. Bu soruyu bırakıyorum.';
  return 'Emin değilim: ${v.runs} çözümün ${v.agree} tanesinde ${v.top} çıktı. Bu soruyu bırakıyorum.';
}

/// Emin olunan cevabın notu.
String sureConfirmed(VoteResult v) => '${v.runs} çözümün ${v.agree} tanesinde aynı cevap çıktı.';

/// Bir ayarın sınama sonucu.
class SureScore {
  const SureScore(this.choice, this.total, this.answered, this.correct);
  final (int, int) choice;
  final int total;
  final int answered;
  final int correct;

  double get accuracy => answered == 0 ? 0 : correct / answered;
  double get coverage => total == 0 ? 0 : answered / total;
}

/// Sınamanın satırları: her soru için çözümlerin (asıl sıraya çevrilmiş) harfleri ve doğru cevap.
List<SureScore> sureScores(List<(List<String?>, String)> rows, {List<(int, int)> choices = sureChoices}) {
  final out = <SureScore>[];
  for (final c in choices) {
    final (runs, agree) = c;
    var answered = 0, correct = 0, total = 0;
    for (final (letters, key) in rows) {
      if (letters.length < runs) continue;
      total++;
      final v = tally(letters.sublist(0, runs));
      if (!v.sure(agree)) continue;
      answered++;
      if (v.top == key) correct++;
    }
    out.add(SureScore(c, total, answered, correct));
  }
  return out;
}

/// Önerilen ayar: isabeti en az [target] olan ve en az [minAnswered] soruya cevap veren ayarlardan en çok soruya cevap vereni
/// (eşitlikte daha az çözümle yetineni). Yoksa null.
(int, int)? recommendSure(List<SureScore> scores, {double target = sureTarget, int minAnswered = sureMinAnswered}) {
  SureScore? best;
  for (final s in scores) {
    if (s.answered < minAnswered || s.accuracy + 1e-9 < target) continue;
    if (best == null || s.answered > best.answered || (s.answered == best.answered && s.choice.$1 < best.choice.$1)) best = s;
  }
  return best?.choice;
}

/// Sınama özeti satırı: "3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 31/50, doğru 29 (%94)".
String sureScoreLine(SureScore s) {
  final pct = s.answered == 0 ? 0 : (100 * s.correct / s.answered).round();
  return '${sureChoiceLabel(s.choice)}: cevap verdiği ${s.answered}/${s.total}, doğru ${s.correct} (%$pct)';
}

/// Tek çözümün sınama özeti: "50 sorudan 31 doğru (%62), soru başına 12 sn".
String plainScoreLine(int total, int correct, double seconds) {
  final pct = total == 0 ? 0 : (100 * correct / total).round();
  return '$total sorudan $correct doğru (%$pct), soru başına ${seconds.round()} sn';
}

/// Çoktan seçmeli soruyu şıklar kaydırılarak [runs] kez çözer. [first]: asıl sıradaki çözümün harfi (zaten çözülmüşse yeniden
/// çözülmez). Dönüş: asıl sıraya çevrilmiş harfler.
class SureVoter {
  SureVoter(this.solver);
  final QuestionSolver solver;
  bool _stopped = false;

  void stop() {
    _stopped = true;
    solver.cancel();
  }

  Future<List<String?>> letters(ParsedQuestion q, int runs,
      {String? first, bool deep = false, void Function(int done, int runs)? onProgress}) async {
    _stopped = false;
    final options = [for (final o in q.options) o.text];
    final orders = voteOrders(options.length, runs);
    final out = <String?>[];
    for (var r = 0; r < runs; r++) {
      if (_stopped) break;
      if (r == 0 && first != null) {
        out.add(first);
        onProgress?.call(1, runs);
        continue;
      }
      final order = orders[r];
      ParsedQuestion variant = q;
      var map = [for (var i = 0; i < options.length; i++) i];
      if (r > 0 && options.length >= 2) {
        final p = parseQuestion(permutedText(q.stem, options, order));
        if (p.options.length == options.length) {
          variant = p;
          map = order;
        }
      }
      String? got;
      try {
        got = (await solver.solve(variant, deepThinking: deep)).solution?.answer;
      } catch (_) {}
      if (_stopped) break;
      out.add(mapBack(map, got));
      onProgress?.call(r + 1, runs);
    }
    return out;
  }
}
