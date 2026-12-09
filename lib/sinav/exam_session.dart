/// Sınav oturumu: cevap kayıtları, sıradaki soru numarası, "Başka Bölüm" kayıtları,
/// cevaplar.txt satırları ve kısa (tekrar) okuma cümleleri. Windows programındaki
/// sk/flow.py kayıt kurallarıyla AYNI.
library;

import 'dart:convert';

import 'exam_answers.dart';

/// Kayıtlı bir cevap.
class ExamRow {
  ExamRow({
    required this.number,
    this.other = 0,
    required this.option,
    required this.text,
    required this.raw,
    required this.origin,
    required this.model,
    required this.time,
    required this.spoken,
    this.trace = '',
  });

  final int number;

  /// 0: bölümün kendi cevabı; 1…3: aynı numaralı başka sorunun ("Başka Bölüm") kaydı.
  int other;

  /// Şık ("A şıkkı"); şıksız soruda boş.
  final String option;

  /// Doğru cevabın metni.
  final String text;

  /// Şık çözülemediyse modelin yazdığı satır.
  final String raw;

  /// Nereden geldi: "kamera" ya da "pdf".
  final String origin;
  final String model;
  final String time;

  /// Sesli okunan cümle.
  String spoken;
  final String trace;

  String get answerKey => option.isNotEmpty ? '$option $text' : raw;

  /// cevaplar.txt satırı: "7. Soru / B şıkkı / 1/2"; başka bölüm: "Başka Bölüm 1 - 7. Soru / …".
  String get fileLine {
    final head = other > 0 ? '${otherTitle(other)} - ' : '';
    final body = option.isNotEmpty ? option + (text.isEmpty ? '' : ' / $text') : raw;
    return '$head$number. Soru${body.isEmpty ? '' : ' / $body'}';
  }

  /// Tekrarda okunan kısa cümle: "Soru 5, B şıkkı." (başka bölüm: "Başka bölüm 2, soru 7, A şıkkı.").
  String get shortSpoken {
    final o = option.trim();
    if (o.isEmpty) return spoken;
    return other > 0 ? 'Başka bölüm $other, soru $number, $o.' : 'Soru $number, $o.';
  }

  Map<String, Object> toJson() => {
        'number': number, 'other': other, 'option': option, 'text': text, 'raw': raw,
        'origin': origin, 'model': model, 'time': time, 'spoken': spoken, 'trace': trace,
      };

  static ExamRow fromJson(Map<String, dynamic> j) => ExamRow(
        number: (j['number'] as num).toInt(),
        other: ((j['other'] ?? 0) as num).toInt(),
        option: (j['option'] ?? '').toString(),
        text: (j['text'] ?? '').toString(),
        raw: (j['raw'] ?? '').toString(),
        origin: (j['origin'] ?? '').toString(),
        model: (j['model'] ?? '').toString(),
        time: (j['time'] ?? '').toString(),
        spoken: (j['spoken'] ?? '').toString(),
        trace: (j['trace'] ?? '').toString(),
      );
}

class ExamSession {
  /// Bölümün cevapları: soru numarası -> kayıt.
  final Map<int, ExamRow> answers = {};

  /// Aynı numaralı başka sorular: "numara:sıra" -> kayıt.
  final Map<String, ExamRow> others = {};

  /// Sıradaki soru numarası.
  int expected = 1;

  /// Kayıt klasörünün adı (yyyyMMddHHmmss); ilk kayıtta verilir.
  String folder = '';

  final List<String> notes = [];

  static String _key(int number, int slot) => '$number:$slot';

  /// Bütün kayıtlar: numara sırasıyla, her numaranın başka bölüm kayıtları hemen ardında.
  List<ExamRow> get rows => [...answers.values, ...others.values]
    ..sort((a, b) => a.number != b.number ? a.number.compareTo(b.number) : a.other.compareTo(b.other));

  /// Yapay zekadan gelen cevapları kaydeder. Aynı numaranın kayıtlı cevabı varsa: aynı soruysa
  /// cevabı yenilenir, başka bölümün aynı numaralı sorusuysa ayrıca saklanır. Dönüş: kaydedilen satırlar.
  List<ExamRow> record(List<ParsedAnswer> items, {required String origin, required String model, required String time}) {
    final out = <ExamRow>[];
    var number = expected;
    for (final item in items) {
      final n = item.number ?? number;
      final spoken = item.option.isNotEmpty
          ? 'Soru $n, ${item.option}${item.text.isEmpty ? '' : ', ${item.text}'}'
          : 'Soru $n, ${item.spoken}';
      final row = ExamRow(
        number: n,
        option: item.option,
        text: item.text,
        raw: item.option.isNotEmpty ? '' : item.spoken,
        origin: origin,
        model: model,
        time: time,
        spoken: spoken,
        trace: item.trace,
      );
      final known = <KnownAnswer>[];
      final main = answers[n];
      if (main != null) known.add(KnownAnswer(0, main.trace, main.answerKey));
      for (var k = 1; k <= otherLimit; k++) {
        final o = others[_key(n, k)];
        if (o != null) known.add(KnownAnswer(k, o.trace, o.answerKey));
      }
      final placed = placeAnswer(row.trace, row.answerKey, known);
      if (placed.$1 == 0) {
        answers[n] = row;
      } else {
        row.other = placed.$1;
        row.spoken = spoken + spokenSuffix(placed.$1);
        others[_key(n, placed.$1)] = row;
      }
      out.add(row);
      number = n + 1;
    }
    if (answers.isNotEmpty) expected = answers.keys.reduce((a, b) => a > b ? a : b) + 1;
    return out;
  }

  /// cevaplar.txt içeriği.
  String get fileText => '${[for (final r in rows) '${r.fileLine}\t(${r.origin}, ${r.model}, ${r.time})'].join('\n')}\n';

  /// Yeni test: cevaplar silinir, soru sayacı 1'e döner (dosyalar yerinde kalır).
  void clear() {
    answers.clear();
    others.clear();
    notes.clear();
    expected = 1;
    folder = '';
  }

  /// Kaldığı yerden devam için saklanan hâl.
  String encode() => jsonEncode({
        'expected': expected,
        'folder': folder,
        'rows': [for (final r in rows) r.toJson()],
      });

  static ExamSession decode(String? text) {
    final s = ExamSession();
    if (text == null || text.trim().isEmpty) return s;
    try {
      final j = jsonDecode(text) as Map<String, dynamic>;
      for (final raw in (j['rows'] as List? ?? const [])) {
        final r = ExamRow.fromJson((raw as Map).cast<String, dynamic>());
        if (r.other > 0) {
          s.others[_key(r.number, r.other)] = r;
        } else {
          s.answers[r.number] = r;
        }
      }
      s.expected = ((j['expected'] ?? 1) as num).toInt();
      s.folder = (j['folder'] ?? '').toString();
    } catch (_) {}
    return s;
  }
}
