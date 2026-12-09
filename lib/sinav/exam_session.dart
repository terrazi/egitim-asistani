/// Sınav oturumu: cevap kayıtları, sıradaki soru numarası, "Başka Bölüm" kayıtları,
/// cevaplar.txt satırları ve kısa (tekrar) okuma cümleleri. Windows programındaki
/// sk/flow.py kayıt kurallarıyla AYNI.
library;

import 'dart:convert';

import 'exam_answers.dart';
import 'exam_say.dart';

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

  /// Test tamamlandı: sıradaki tarama yeni sınavı başlatır.
  bool finished = false;

  /// Bu sınavın ilk taraması yapıldı (bölüm düzeni sınav başlarken ayarlardan alınır).
  bool started = false;

  /// Bölümler: [section] 0 = bölümsüz sınav; [sectionPlan] etkin bölümlerin soru sayıları; [sectionCounts] tamamlanan
  /// bölümlerin cevap sayıları.
  int section = 0;
  List<int> sectionPlan = [];
  List<int> sectionCounts = [];

  /// Kabul edilen en büyük soru numarası: bölümün soru sayısı (yazılmışsa 0 değil); bölümsüz sınavda sınır yok (0).
  int get numberLimit =>
      section > 0 && section <= sectionPlan.length ? (sectionPlan[section - 1] > 0 ? sectionPlan[section - 1] : 100) : 0;

  int get sectionQuestions => section > 0 && section <= sectionPlan.length ? sectionPlan[section - 1] : 0;

  /// (cevapsız numaralar, bakılan en büyük numara): 1'den en yüksek cevaplanan numaraya (bölümde soru sayısına) kadar.
  (List<int>, int) get unanswered {
    final done = answers.keys.toSet();
    var highest = done.isEmpty ? 0 : done.reduce((a, b) => a > b ? a : b);
    if (sectionQuestions > highest) highest = sectionQuestions;
    return ([for (var n = 1; n <= highest; n++) if (!done.contains(n)) n], highest);
  }

  /// Bölüm klasörünün adı (bölümsüz sınavda boş).
  String get sectionFolder => section > 0 ? 'bolum_$section' : '';

  static String _key(int number, int slot) => '$number:$slot';

  /// Bütün kayıtlar: numara sırasıyla, her numaranın başka bölüm kayıtları hemen ardında.
  List<ExamRow> get rows => [...answers.values, ...others.values]
    ..sort((a, b) => a.number != b.number ? a.number.compareTo(b.number) : a.other.compareTo(b.other));

  /// Yapay zekadan gelen cevapları kaydeder. Aynı numaranın kayıtlı cevabı varsa: aynı soruysa
  /// cevabı yenilenir, başka bölümün aynı numaralı sorusuysa ayrıca saklanır. Dönüş: kaydedilen satırlar.
  List<ExamRow> record(List<ParsedAnswer> items, {required String origin, required String model, required String time}) {
    final out = <ExamRow>[];
    notes.clear(); // notlar yalnız bu kayda aittir
    var number = expected;
    for (final item in items) {
      final n = item.number ?? number;
      final limit = numberLimit;
      if (limit > 0 && n > limit) {
        // bölümün soru sayısından büyük numara kabul edilmez
        final note = numberRejected(n, limit);
        if (!notes.contains(note)) notes.add(note);
        continue;
      }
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
    expected = answers.isEmpty ? 1 : answers.keys.reduce((a, b) => a > b ? a : b) + 1;
    return out;
  }

  /// cevaplar.txt içeriği.
  String get fileText => '${[for (final r in rows) '${r.fileLine}\t(${r.origin}, ${r.model}, ${r.time})'].join('\n')}\n';

  /// Kayıtlı ortak paragraf: sesle okunanın metni ya da kamerayla çekilenin kare dosyaları ([passageJpegs]), ait olduğu numaralar ve henüz
  /// cevaplanmamış olanlar. Yoksa metin de kare listesi de boştur.
  String passageText = '';
  List<String> passageJpegs = [];
  List<int> passageAll = [];
  List<int> passageRemaining = [];
  bool get hasPassage => (passageText.isNotEmpty || passageJpegs.isNotEmpty) && passageRemaining.isNotEmpty;

  void setPassage(String text, List<int> numbers, {List<String> jpegs = const []}) {
    passageText = text;
    passageJpegs = [...jpegs];
    passageAll = [...numbers];
    passageRemaining = [...numbers];
  }

  void dropPassage() {
    passageText = '';
    passageJpegs = [];
    passageAll = [];
    passageRemaining = [];
  }

  /// Cevapsız kalan (gönderilemeyen) taramalar, eskiden yeniye (bkz. [PendingScan]).
  List<PendingScan> pending = [];

  /// Cevaplanan sorular paragrafın listesinden düşer; hepsi cevaplanınca (ya da paragrafın sorularının ötesine geçilince) paragraf bırakılır.
  void passageAnswered(Iterable<int> done) {
    if (passageText.isEmpty && passageJpegs.isEmpty) return;
    passageRemaining = [for (final n in passageRemaining) if (!done.contains(n)) n];
    final top = passageAll.isEmpty ? 0 : passageAll.reduce((a, b) => a > b ? a : b);
    if (passageRemaining.isEmpty || done.any((n) => n > top)) dropPassage();
  }

  /// "Son soruyu sil": en son kaydedilen cevap silinir; sıradaki numara o olur. Dönüş: silinen numara (kayıt yoksa null).
  int? get lastRecorded {
    if (answers.isEmpty) return null;
    var last = answers.values.first;
    for (final r in answers.values) {
      if (r.time.compareTo(last.time) > 0 || (r.time == last.time && r.number > last.number)) last = r;
    }
    return last.number;
  }

  /// Kaydın numarasını değiştirir (yeni numarada kayıt varsa onun yerine geçer); sıradaki numara en büyük numaradan sonradır.
  void renumber(int old, int next, String spoken) {
    final r = answers.remove(old);
    if (r == null) return;
    answers[next] = ExamRow(
      number: next,
      option: r.option,
      text: r.text,
      raw: r.raw,
      origin: r.origin,
      model: r.model,
      time: r.time,
      spoken: spoken,
      trace: r.trace,
    );
    expected = answers.keys.reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Numarasıyla seçilen kaydı siler; sıradaki numara en büyük numaradan sonradır.
  void deleteChosen(int number) {
    deleteAnswer(number);
    expected = answers.isEmpty ? 1 : answers.keys.reduce((a, b) => a > b ? a : b) + 1;
  }

  void deleteAnswer(int number) {
    answers.remove(number);
    others.removeWhere((key, row) => row.number == number);
    expected = number;
    if ((passageText.isNotEmpty || passageJpegs.isNotEmpty) && passageAll.contains(number) && !passageRemaining.contains(number)) {
      passageRemaining.add(number);
    }
  }

  /// Yeni test: cevaplar silinir, soru sayacı 1'e döner (dosyalar yerinde kalır).
  void clear() {
    dropPassage();
    pending = [];
    answers.clear();
    others.clear();
    notes.clear();
    expected = 1;
    folder = '';
    finished = false;
    started = false;
    section = 0;
    sectionPlan = [];
    sectionCounts = [];
  }

  /// Sıradaki bölüme geçer: biten bölümün cevap sayısı saklanır, numara 1'den başlar.
  void nextSection() {
    sectionCounts.add(answers.length);
    section++;
    answers.clear();
    others.clear();
    expected = 1;
  }

  /// Kaldığı yerden devam için saklanan hâl.
  String encode() => jsonEncode({
        'expected': expected,
        'folder': folder,
        'finished': finished,
        'started': started,
        'section': section,
        'sectionPlan': sectionPlan,
        'sectionCounts': sectionCounts,
        'passageText': passageText,
        'passageJpegs': passageJpegs,
        'pending': [for (final p in pending) p.toJson()],
        'passageAll': passageAll,
        'passageRemaining': passageRemaining,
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
      s.finished = j['finished'] == true;
      s.started = j['started'] == true || s.answers.isNotEmpty;
      s.section = ((j['section'] ?? 0) as num).toInt();
      s.sectionPlan = [for (final v in (j['sectionPlan'] as List? ?? const [])) (v as num).toInt()];
      s.sectionCounts = [for (final v in (j['sectionCounts'] as List? ?? const [])) (v as num).toInt()];
      s.passageText = (j['passageText'] ?? '').toString();
      s.passageJpegs = [for (final v in (j['passageJpegs'] as List? ?? const [])) '$v'];
      s.pending = [
        for (final v in (j['pending'] as List? ?? const []))
          if (v is Map && (v['paths'] as List? ?? const []).isNotEmpty) PendingScan.fromJson(v.cast<String, dynamic>()),
      ];
      s.passageAll = [for (final v in (j['passageAll'] as List? ?? const [])) (v as num).toInt()];
      s.passageRemaining = [for (final v in (j['passageRemaining'] as List? ?? const [])) (v as num).toInt()];
      if (!s.hasPassage) s.dropPassage();
    } catch (_) {}
    return s;
  }
}


/// Cevapsız kalan (gönderilemeyen) tarama: karelerinin dosyaları, türü ("page" | "capture"), mesajı, kökeni ve başarısız gönderim sayısı.
class PendingScan {
  PendingScan({required this.paths, required this.kind, required this.text, required this.origin, this.failures = 0});

  final List<String> paths;
  final String kind;
  final String text;
  final String origin;
  int failures;

  Map<String, dynamic> toJson() => {'paths': paths, 'kind': kind, 'text': text, 'origin': origin, 'failures': failures};

  static PendingScan fromJson(Map<String, dynamic> j) => PendingScan(
        paths: [for (final v in (j['paths'] as List? ?? const [])) '$v'],
        kind: '${j['kind'] ?? 'page'}',
        text: '${j['text'] ?? ''}',
        origin: '${j['origin'] ?? 'kamera'}',
        failures: ((j['failures'] ?? 0) as num).toInt(),
      );
}
