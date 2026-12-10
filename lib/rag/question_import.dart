/// Dosyadan soru yükleme (Eğitim modülü): PDF, Word ya da metin dosyasındaki
/// çoktan seçmeli sorular Öğrenme'nin soru havuzuna çevrilir.
///
/// Kullanıcı yalnız dosyayı seçer; gerisi otomatiktir:
///  1. Dosyanın metni kurallarla ayrıştırılır (numara, kök, A)-E) şıkları,
///     "Cevap: C" satırı ya da sondaki "CEVAP ANAHTARI").
///  2. Düzen karışıksa (kurallar güvenilir sonuç vermezse) metin, Eğitim için
///     işaretli yapay zekaya gönderilir; o da soruları kelimesini değiştirmeden
///     düz biçime çevirir.
///  3. Cevabı dosyada olmayan sorular yapay zekaya çözdürülür ve işaretlenir.
library;

import 'dart:convert';

import '../sinav/exam_say.dart' show foldWord;

class ImportedQuestion {
  ImportedQuestion({required this.no, required this.stem, required this.options, this.answer = '', this.byAi = false});
  final int no;
  final String stem;
  final Map<String, String> options;

  /// Doğru şık; bilinmiyorsa boş.
  String answer;

  /// Cevap dosyada yoktu, yapay zeka buldu.
  bool byAi;
}

class ImportReport {
  const ImportReport({required this.questions, required this.usedAi, required this.fromKey, required this.solved});

  /// Bulunan bütün sorular (cevabı belirlenemeyenler dahil).
  final List<ImportedQuestion> questions;

  /// Sorular yapay zekayla düzenlendi (kurallar yetmedi).
  final bool usedAi;

  /// Cevabı dosyadan alınan soru sayısı.
  final int fromKey;

  /// Yapay zekanın çözdüğü soru sayısı.
  final int solved;

  int get found => questions.length;
  int get answered => questions.where((q) => q.answer.isNotEmpty).length;
  int get unanswered => found - answered;
}

/// Yapay zekaya soran işlev; cevap alınamazsa null.
typedef AskAi = Future<String?> Function(String prompt, String system);

const importSystem = 'Sen bir sınav sorusu aktarıcısısın. Verilen metin bir sınav dosyasından çıkarılmıştır; düzeni bozuk '
    'olabilir. İçindeki ÇOKTAN SEÇMELİ soruları düz metne çevir.\n'
    'Kurallar:\n'
    '- Soru metnini ve şıkları dosyadaki gibi yaz: kelime değiştirme, kısaltma, ekleme ya da çıkarma yapma.\n'
    '- Satır sonunda bölünmüş kelimeleri birleştir; karışmış sütunları doğru sıraya koy.\n'
    '- Sayfa başlığı, altlık, sayfa numarası, kitapçık türü gibi soru dışı yazıları atla.\n'
    '- Öncülleri (I, II, III) ayrı satırlara yaz.\n'
    '- Soruları KENDİN ÇÖZME. Cevap yalnız metinde yazıyorsa (cevap anahtarı ya da işaretli şık) yazılır.\n'
    'Her soruyu tam olarak şu biçimde yaz:\n'
    '### <soru numarası>\n<soru kökü>\nA) <şık>\nB) <şık>\nC) <şık>\nD) <şık>\nE) <şık>\nCEVAP: <harf, metinde yoksa ?>\n'
    'Metinde cevap anahtarı varsa en sona tek satır ekle: ANAHTAR: 1-C 2-A 3-E ...\n'
    'Metinde soru yoksa yalnız YOK yaz. Başka hiçbir şey yazma.';

const solveSystem = 'Sen dikkatli bir sınav çözücüsün. Verilen çoktan seçmeli soruların doğru şıkkını bul.\n'
    'Her soru için yalnız bir satır yaz: <soru numarası>: <harf>\nAçıklama yazma.';

const _letters = 'ABCDE';
final _qStart = RegExp(r'^\s*(?:Soru\s*)?(\d{1,3})\s*[\.\)\-:]\s*(.*)$', caseSensitive: false);
final _option = RegExp(r'^\s*\(?([A-Ea-e])\s*[\)\.]\s*(\S.*)$');
final _inlineSplit = RegExp(r'\s+(?=\(?[B-E]\)\s*\S)');
// Aşağıdaki üç kalıp küçük harfe çevrilmiş satırla karşılaştırılır.
final _answerLine = RegExp(r'^\s*(?:do[ğg]ru\s+)?(?:cevap|yan[ıi]t)\s*[:\-]?\s*\(?([a-e])\)?\s*\.?\s*$');
final _keyHead = RegExp(r'cevap\s*anahtar|yan[ıi]t\s*anahtar|^\s*cevaplar\s*(?::|$)|^\s*anahtar\s*:');
final _pageNo = RegExp(r'^\s*(?:sayfa\s*)?\d{1,3}(?:\s*/\s*\d{1,3})?\s*$|^\s*-\s*\d{1,3}\s*-\s*$');
final _keyPair = RegExp(r'(?<!\d)(\d{1,3})\s*[\.\)\-:]?\s*([A-Ea-e])(?![A-Za-zÇĞİÖŞÜçğıöşü])');
final _keyNoise = RegExp(r'[\s,;|/\.\-–]');
final _spaces = RegExp(r'\s+');
// "1.-24. sorularda …", "6. - 10. soruları …" gibi bölüm yönergesi: soru başı sayılmaz; ardından gelen ortak parça (varsa) o aralıktaki
// soruların köküne eklenir. Yalnız çizgiden oluşan satırlar ve kısa büyük harfli başlıklar ("SORULAR") atılır (Windows: sk/qimport.py).
final _range = RegExp(r'^\s*(\d{1,3})\s*\.?\s*[-–]\s*(\d{1,3})\s*\.?\s*sorular', caseSensitive: false);
final _rule = RegExp(r'^[\s\-=_~*#·•.]{4,}$');
final _heading = RegExp(r'^[A-ZÇĞİÖŞÜ0-9 :\-–]{3,40}$');

String _clean(String text) => text
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .replaceAll(' ', ' ')
    .replaceAll('­', '')
    .replaceAllMapped(RegExp(r'([A-Za-zÇĞİÖŞÜçğıöşü])-\n(?=[a-zçğıöşü])'), (m) => m.group(1) ?? '');

String _join(Iterable<String> lines) =>
    lines.map((l) => l.trim()).where((l) => l.isNotEmpty).join(' ').replaceAll(_spaces, ' ').trim();

bool _isKeyLine(String line) =>
    _keyPair.allMatches(line).length >= 3 && line.replaceAll(_keyPair, '').replaceAll(_keyNoise, '').isEmpty;

/// Metindeki cevap anahtarı: soru numarası -> harf. "CEVAP ANAHTARI" başlığından
/// sonraki ya da yalnız "1-C 2-A 3-D" çiftlerinden oluşan satırlar okunur.
Map<int, String> findAnswerKey(String text) {
  final key = <int, String>{};
  var inKey = false;
  for (final raw in _clean(text).split('\n')) {
    var line = raw;
    if (_keyHead.hasMatch(line.toLowerCase())) {
      inKey = true;
      final i = line.indexOf(':');
      line = i >= 0 ? line.substring(i + 1) : '';
    }
    if (!inKey && !_isKeyLine(line)) continue;
    for (final m in _keyPair.allMatches(line)) {
      key.putIfAbsent(int.parse(m.group(1)!), () => m.group(2)!.toUpperCase());
    }
  }
  return key;
}

class _Draft {
  _Draft(this.no, String first) {
    if (first.trim().isNotEmpty) stem.add(first);
  }
  final int no;
  final List<String> stem = [];
  final Map<String, String> options = {};
  String answer = '';
}

/// Düz metindeki soruları ayrıştırır (cevabı bulunamayanların cevabı boştur).
List<ImportedQuestion> parseQuestionText(String text) {
  final out = <ImportedQuestion>[];
  _Draft? cur;
  String? lastOpt;
  var inKey = false;
  (int, int, List<String>)? ctx;

  void close(_Draft? c) {
    if (c == null || c.stem.isEmpty || c.options.length < 2) return;
    out.add(ImportedQuestion(
      no: c.no,
      stem: _join(c.stem),
      options: {for (final e in c.options.entries) e.key: _join([e.value])},
      answer: c.answer,
    ));
  }

  for (final raw in _clean(text).split('\n')) {
    var line = raw.trim();
    if (line.isEmpty || _pageNo.hasMatch(line.toLowerCase()) || _rule.hasMatch(line)) continue;
    final low = line.toLowerCase();
    if (_keyHead.hasMatch(low)) {
      inKey = true;
      continue;
    }
    if (inKey || _isKeyLine(line)) continue;
    final rm = _range.firstMatch(line);
    if (rm != null && (cur == null || cur!.options.length >= 2)) {
      close(cur);
      cur = null;
      lastOpt = null;
      ctx = (int.parse(rm.group(1)!), int.parse(rm.group(2)!), <String>[]);
      continue;
    }
    var c = cur;
    final am = _answerLine.firstMatch(low);
    if (am != null && c != null && c.options.isNotEmpty) {
      c.answer = am.group(1)!.toUpperCase();
      lastOpt = null;
      continue;
    }
    final qm = _qStart.firstMatch(line);
    if (qm != null) {
      final no = int.parse(qm.group(1)!);
      // Yeni soru: ilk soru ya da önceki sorunun şıkları tamamlanmışsa (kökteki
      // "1. Dünya Savaşı" gibi satırlar yeni soru sayılmaz).
      final fresh = c == null ||
          (c.options.length >= 2 &&
              (no == c.no + 1 || no == 1 || (c.options.length >= 4 && no > c.no && no - c.no <= 5)));
      if (fresh) {
        close(c);
        final x = ctx;
        final d = _Draft(no, '');
        final lead = (x != null && x.$1 <= no && no <= x.$2) ? x.$3 : const <String>[];
        d.stem.addAll(lead);
        final first = (qm.group(2) ?? '').trim();
        final om = first.isEmpty ? null : _option.firstMatch(first);
        cur = d;
        lastOpt = null;
        if (lead.isNotEmpty && om != null && om.group(1)!.toUpperCase() == 'A') {
          // Ortak parçalı soru ("3. A) collect  B) collects …"): kök ortak parçadır, satır şıklarla başlar
          if (lead.join(' ').contains('($no)')) d.stem.add('($no) numaralı boşluk');
          line = first;
          c = d;
        } else {
          if (first.isNotEmpty) d.stem.add(first);
          continue;
        }
      }
    }
    if (c == null) {
      final x = ctx;
      if (x != null && !_heading.hasMatch(line)) x.$3.add(line); // bölüm yönergesinden sonraki ortak parça
      continue;
    }
    final om = _option.firstMatch(line);
    final expected = c.options.length < 5 ? _letters[c.options.length] : null;
    if (om != null && expected != null && om.group(1)!.toUpperCase() == expected) {
      // Aynı satırda birden çok şık olabilir: "A) x   B) y   C) z"
      for (final piece in line.split(_inlineSplit)) {
        final pm = _option.firstMatch(piece);
        final next = c.options.length < 5 ? _letters[c.options.length] : null;
        final prev = lastOpt;
        if (pm != null && next != null && pm.group(1)!.toUpperCase() == next) {
          lastOpt = next;
          c.options[next] = pm.group(2)!.trim();
        } else if (prev != null) {
          c.options[prev] = '${c.options[prev] ?? ''} ${piece.trim()}';
        }
      }
      continue;
    }
    final prev = lastOpt;
    if (prev != null) {
      c.options[prev] = '${c.options[prev] ?? ''} $line';
    } else {
      c.stem.add(line);
    }
  }
  close(cur);
  final key = findAnswerKey(text);
  for (final q in out) {
    final k = key[q.no];
    if (q.answer.isEmpty && k != null && q.options.containsKey(k)) q.answer = k;
  }
  return out;
}

/// Kurallarla ayrıştırma güvenilir mi: soru var, şıklar tam, numaralar ardışık.
bool importQuality(List<ImportedQuestion> qs) {
  final n = qs.length;
  if (n == 0) return false;
  final full = qs.where((q) => q.options.length >= 4 && q.stem.length >= 10).length;
  var steps = 0;
  for (var i = 1; i < n; i++) {
    if (qs[i].no == qs[i - 1].no + 1 || qs[i].no == 1) steps++;
  }
  return full >= 0.9 * n && (n == 1 || steps >= 0.9 * (n - 1));
}

final _aiKeyLine = RegExp(r'^\s*ANAHTAR\s*:\s*(.*)$', caseSensitive: false);
final _aiHead = RegExp(r'^(?:Soru\s*)?(\d{1,3})\b[\.\):\-]?\s*(.*)$', caseSensitive: false);
final _aiAnswer = RegExp(r'^CEVAP\s*:\s*\(?([A-Ea-e\?])\)?', caseSensitive: false);
final _aiBlock = RegExp(r'^\s*#{2,}\s*', multiLine: true);

/// Yapay zekanın [importSystem] biçimindeki cevabını sorulara çevirir.
({List<ImportedQuestion> questions, Map<int, String> key}) parseAiQuestions(String text) {
  final key = <int, String>{};
  final body = <String>[];
  for (final line in text.replaceAll('\r', '\n').split('\n')) {
    final m = _aiKeyLine.firstMatch(line);
    if (m == null) {
      body.add(line);
      continue;
    }
    for (final p in _keyPair.allMatches(m.group(1) ?? '')) {
      key.putIfAbsent(int.parse(p.group(1)!), () => p.group(2)!.toUpperCase());
    }
  }
  final out = <ImportedQuestion>[];
  for (final block in body.join('\n').split(_aiBlock)) {
    final lines = block.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (lines.isEmpty) continue;
    final head = _aiHead.firstMatch(lines.first);
    if (head == null) continue;
    final first = head.group(2) ?? '';
    final stem = <String>[if (first.isNotEmpty) first];
    final options = <String, String>{};
    var answer = '';
    String? last;
    for (final line in lines.skip(1)) {
      final a = _aiAnswer.firstMatch(line);
      if (a != null) {
        final letter = a.group(1)!;
        answer = letter == '?' ? '' : letter.toUpperCase();
        last = null;
        continue;
      }
      final o = _option.firstMatch(line);
      final next = options.length < 5 ? _letters[options.length] : null;
      final prev = last;
      if (o != null && next != null && o.group(1)!.toUpperCase() == next) {
        last = next;
        options[next] = o.group(2)!.trim();
      } else if (prev != null) {
        options[prev] = '${options[prev] ?? ''} $line';
      } else {
        stem.add(line);
      }
    }
    if (stem.isNotEmpty && options.length >= 2) {
      out.add(ImportedQuestion(
        no: int.parse(head.group(1)!),
        stem: stem.join('\n'),
        options: options,
        answer: options.containsKey(answer) ? answer : '',
      ));
    }
  }
  return (questions: out, key: key);
}

String _optionLines(ImportedQuestion q) => [
      for (final l in _letters.split(''))
        if (q.options.containsKey(l)) '$l) ${q.options[l]}',
    ].join('\n');

/// Uzun metni, soru başlarından bölerek yaklaşık [size] karakterlik parçalara ayırır.
List<String> _chunks(String text, int size) {
  final out = <String>[];
  final buf = StringBuffer();
  for (final line in text.split('\n')) {
    if (buf.length >= size && _qStart.hasMatch(line) || buf.length >= size * 2) {
      out.add(buf.toString());
      buf.clear();
    }
    buf.writeln(line);
  }
  if (buf.toString().trim().isNotEmpty) out.add(buf.toString());
  return out;
}

/// Dosya metni -> sorular. [ask] verilmezse yalnız kurallarla ayrıştırılır.
Future<ImportReport> importQuestions(
  String text, {
  AskAi? ask,
  void Function(String note)? progress,
  List<ImportedQuestion>? parsed,
}) async {
  // [parsed]: sorular önceden ayrıştırıldıysa (Açıköğretim düzeni) metin yeniden ayrıştırılmaz, yapay zekayla düzenlenmez
  var questions = parsed ?? parseQuestionText(text);
  var usedAi = false;
  if (parsed == null && ask != null && !importQuality(questions)) {
    final chunks = _chunks(_clean(text), 5000);
    final ai = <ImportedQuestion>[];
    final key = findAnswerKey(text);
    for (var i = 0; i < chunks.length; i++) {
      progress?.call('Yapay zeka soruları düzenliyor: ${i + 1} / ${chunks.length}');
      final reply = await ask('Aşağıdaki metindeki soruları belirtilen biçimde yaz.\n\n${chunks[i]}', importSystem);
      if (reply == null) continue;
      final r = parseAiQuestions(reply);
      ai.addAll(r.questions);
      for (final e in r.key.entries) {
        key.putIfAbsent(e.key, () => e.value);
      }
    }
    for (final q in ai) {
      final k = key[q.no];
      if (q.answer.isEmpty && k != null && q.options.containsKey(k)) q.answer = k;
    }
    if (ai.isNotEmpty && ai.length >= questions.length) {
      questions = ai;
      usedAi = true;
    }
  }
  // Aynı soru iki kez gelmesin.
  final seen = QuestionSeen();
  final unique = <ImportedQuestion>[];
  for (final q in questions) {
    // mükerrer anahtarıyla aynı kural: kök + doğru şıkkın metni
    if (seen.add('${foldWord(q.stem)}|${foldWord(q.options[q.answer] ?? '')}')) unique.add(q);
  }
  final fromKey = unique.where((q) => q.answer.isNotEmpty).length;
  var solved = 0;
  if (ask != null) {
    final todo = unique.where((q) => q.answer.isEmpty).toList();
    final lineRe = RegExp(r'^\s*(\d{1,3})\s*[:\.\)\-]\s*\(?([A-Ea-e])\b', multiLine: true);
    for (var start = 0; start < todo.length; start += 8) {
      final end = start + 8 > todo.length ? todo.length : start + 8;
      final part = todo.sublist(start, end);
      progress?.call('Cevap anahtarı olmayan sorular çözülüyor: $end / ${todo.length}');
      final prompt = [
        for (var i = 0; i < part.length; i++) '${i + 1}. ${part[i].stem}\n${_optionLines(part[i])}',
      ].join('\n\n');
      final reply = await ask(prompt, solveSystem);
      if (reply == null) continue;
      final found = <int, String>{
        for (final m in lineRe.allMatches(reply)) int.parse(m.group(1)!): m.group(2)!.toUpperCase(),
      };
      for (var i = 0; i < part.length; i++) {
        final letter = found[i + 1];
        if (letter != null && part[i].options.containsKey(letter)) {
          part[i].answer = letter;
          part[i].byAi = true;
          solved++;
        }
      }
    }
  }
  return ImportReport(questions: unique, usedAi: usedAi, fromKey: fromKey, solved: solved);
}

// ----------------------------------------------------------- kayıt (jsonl)

/// Dosya adından ders (set) adı: "Bankacılık_Deneme 1.pdf" -> "Bankacılık Deneme 1".
String questionSetName(String fileName) {
  var name = fileName.split('/').last.split('\\').last.trim();
  name = name.replaceFirst(RegExp(r'\.(pdf|docx|txt)$', caseSensitive: false), '');
  name = name.replaceAll('_', ' ').replaceAll(_spaces, ' ').trim();
  if (name.length > 60) name = name.substring(0, 60).trim();
  return name.isEmpty ? 'Yüklediğim sorular' : name;
}

/// Sorunun havuz satırı (uygulamayla gelen sorular.jsonl ile aynı biçim).
String poolLine(ImportedQuestion q, String course) => jsonEncode({
      'course': course,
      'sinav': '',
      'answer': q.answer,
      'text': '${q.no}. ${q.stem}\n${_optionLines(q)}',
      'by': q.byAi ? 'ai' : '',
    });

String _courseOf(String line) {
  try {
    final r = jsonDecode(line);
    if (r is Map) return (r['course'] ?? '').toString();
  } catch (_) {}
  return '';
}

// ---------------------------------------------------------------- "numara ve harf ayrı satırda" düzeni (Açıköğretim çıkmış soru PDF'leri)
// Bu PDF'lerin yazısında soru numarası ("1.") ve şık harfi ("A)") kendi satırındadır: çoğu okuyucuda metinden SONRA, kimisinde ÖNCE gelir.
// Her sınavın sonunda "A Grubu Cevap Anahtarı" başlığı, numaralar satırı ve harfler bulunur; bir dosyada birkaç sınav (grup) olabilir.
// Kurallar Windows programındaki sk/qimport.py (trailing_layout, parse_trailing) ile aynıdır.
final RegExp _tNumber = RegExp(r'^(\d{1,3})\.$');
final RegExp _tOption = RegExp(r'^([A-E])\)$');
final RegExp _tKeyHead = RegExp(r'cevap\s+anahtar', caseSensitive: false);
final RegExp _tBoiler = RegExp(
  r'Anadolu Üniversitesi|AOSDESTEK|Öğretim Yılı|Bu testin sonunda açık uçlu|Bu soruları yanıtlamak için|size ayrıca verilen cevap kağıdını|^kullanınız\.(\s+[A-D])?$|'
  r'\d{4}\s*-\s*\d{4}\s+(Güz|Bahar)\s+Dönemi|^\d{4}\s*-\s*\d{4}\s+(Güz|Bahar|Yaz)\b|^\d{4}(-\d{4})?\s+(GÜZ|BAHAR|YAZ)\b|'
  r'^Bu soru iptal edilmiştir\.?$|^(\S+\s+){0,3}Sınavı(\s+[A-D])?$',
  caseSensitive: false,
);
final RegExp _tDigits = RegExp(r'^\d+$');
const int _tEdgeTop = 9;
const String _tPageEnd = '\f';

List<String> _tWords(String line) => [for (final w in line.split(RegExp(r'\s+'))) if (w.isNotEmpty) w];

/// Sayfa yazıları bu düzende mi?
bool trailingLayout(List<String> pages) {
  var options = 0, numbers = 0;
  for (final page in pages) {
    for (final raw in page.split('\n')) {
      final line = raw.trim();
      if (_tOption.hasMatch(line)) options++;
      if (_tNumber.hasMatch(line)) numbers++;
    }
  }
  return options >= 8 && numbers >= 2;
}

/// Sayfa başındaki ders adı satırı ("XVI. YÜZYIL TÜRK EDEBİYATI A"): en az iki sözcük, hiç küçük harf yok.
bool _tTitleLine(String line) =>
    _tWords(line).length >= 2 && RegExp(r'\p{L}', unicode: true).hasMatch(line) && !RegExp(r'\p{Ll}', unicode: true).hasMatch(line);

/// Köke karışan sayfa başı / sonu satırlarını atar; böyle bir satırın hemen ardındaki tek harf (grup) ya da sayfa numarası da atılır.
/// Kökün en başındaki tek harf satırı kitapçık grubunun harfidir ("B"), köke ait değildir: atılmazsa aynı soru her kitapçıkta ayrı
/// soru sanılır.
List<String> _tStemLines(List<String> buf, {bool stem = true}) {
  final out = <String>[];
  var dropped = false;
  for (final line in buf) {
    if (_tBoiler.hasMatch(line) ||
        ((dropped || (stem && out.isEmpty)) && line.length == 1 && 'ABCD'.contains(line)) ||
        (dropped && _tDigits.hasMatch(line))) {
      dropped = true;
      continue;
    }
    dropped = false;
    out.add(line);
  }
  return out;
}

List<String> _tPageLines(String text) {
  final lines = [for (final l in _clean(text).split('\n')) if (l.trim().isNotEmpty) l.trim()];
  if (lines.isNotEmpty && _tDigits.hasMatch(lines.last)) lines.removeLast(); // sayfa numarası
  return lines;
}

/// Bu düzendeki sayfalardan sorular (cevap, her sınavın kendi anahtarından; iptal edilen sorular alınmaz).
List<ImportedQuestion> parseTrailing(List<String> texts) {
  final pages = [for (final t in texts) _tPageLines(t)];
  // Sayfa başı: sayfaların en az yarısında AYNI sırada duran, en baştan kesintisiz giden satırlar (en çok 9)
  var top = 0;
  while (top < _tEdgeTop) {
    final count = <String, int>{};
    for (final lines in pages) {
      if (top < lines.length) count[lines[top]] = (count[lines[top]] ?? 0) + 1;
    }
    final best = count.values.fold<int>(0, (a, b) => a > b ? a : b);
    if (best < 2 || best * 2 < pages.length) break;
    top++;
  }
  // Sayfa sonu: sayfanın (numarasından önceki) son satırı, en az iki sayfada aynıysa
  final last = <String, int>{};
  for (final lines in pages) {
    if (lines.isNotEmpty) last[lines.last] = (last[lines.last] ?? 0) + 1;
  }
  final footers = {
    for (final e in last.entries)
      if (e.value >= 2 && !_tOption.hasMatch(e.key) && !_tNumber.hasMatch(e.key)) e.key,
  };
  final lines = <String>[];
  for (var page in pages) {
    if (page.isNotEmpty && footers.contains(page.last)) page = page.sublist(0, page.length - 1);
    var rest = page.length > top ? page.sublist(top) : <String>[];
    while (rest.isNotEmpty && page.length - rest.length < top + 2 && _tTitleLine(rest.first)) {
      rest = rest.sublist(1);
    }
    lines
      ..addAll(rest)
      ..add(_tPageEnd);
  }
  // Yazı sırası: ilk numaradan önce kök yazılıysa numara ve harf SONDA; yalnız sayfa başı varsa ÖNDE
  final before = <String>[];
  for (final line in lines) {
    if (_tNumber.hasMatch(line)) break;
    if (line != _tPageEnd && !_tKeyHead.hasMatch(line)) before.add(line);
  }
  final leading = _tStemLines(before).isEmpty;

  final out = <ImportedQuestion>[];
  var exam = <_Draft>[];
  _Draft? cur;
  var buf = <String>[];
  var slot = '';

  void closeExam(Map<int, String> key) {
    for (final q in exam) {
      final stem = _join(q.stem);
      if (stem.isEmpty || q.options.length < 4) continue;
      final letter = key[q.no] ?? '';
      out.add(ImportedQuestion(no: q.no, stem: stem, options: Map.of(q.options), answer: q.options.containsKey(letter) ? letter : ''));
    }
    exam = <_Draft>[];
  }

  void flush() {
    final text = _join(_tStemLines(buf, stem: slot == 'stem'));
    final c = cur;
    if (c != null && text.isNotEmpty) {
      if (slot == 'stem') {
        c.stem
          ..clear()
          ..add(text);
      } else if (slot.isNotEmpty && !c.options.containsKey(slot)) {
        c.options[slot] = text;
      }
    }
    buf = <String>[];
  }

  var i = 0;
  while (i < lines.length) {
    final line = lines[i++];
    if (line == _tPageEnd) continue;
    if (_tKeyHead.hasMatch(line)) {
      while (buf.length > 1 && _tTitleLine(buf.last)) {
        buf.removeLast(); // anahtar başlığından önceki ders adı satırı
      }
      final c = cur;
      if (leading) {
        flush();
      } else if (c != null && buf.isNotEmpty && c.options.length == 4 && !c.options.containsKey('E')) {
        c.options['E'] = _join(buf); // son şıkkın harfi sayfa sonunda yazılmamış olabilir
      }
      // Harfler satırından kopuk duran tek bir harfin anahtarın neresine ait olduğu bilinemez: o zaman harf sayısı numara sayısını
      // tutmaz ve bu sınavın anahtarı kullanılmaz (yanlış cevap öğretmektense cevapsız bırakılır).
      final numbers = <int>[];
      final letters = <String>[];
      var adjacent = true;
      while (i < lines.length && lines[i] != _tPageEnd) {
        final parts = _tWords(lines[i]);
        if (parts.length > 1 && parts.every(_tDigits.hasMatch) && letters.isEmpty) {
          numbers.addAll(parts.map(int.parse));
        } else if (parts.isNotEmpty &&
            numbers.isNotEmpty &&
            parts.every((p) => p.length == 1 && 'ABCDEİI'.contains(p)) &&
            (parts.length > 1 || adjacent || letters.isEmpty)) {
          letters.addAll(parts);
          adjacent = true;
        } else if (letters.isNotEmpty) {
          adjacent = false;
        }
        i++;
      }
      if (letters.length != numbers.length) {
        numbers.clear();
        letters.clear();
      }
      final key = <int, String>{};
      final cancelled = <int>{};
      for (var k = 0; k < numbers.length && k < letters.length; k++) {
        if ('ABCDE'.contains(letters[k])) {
          key[numbers[k]] = letters[k];
        } else {
          cancelled.add(numbers[k]); // "İ": iptal edilen soru
        }
      }
      exam.removeWhere((q) => cancelled.contains(q.no));
      closeExam(key);
      cur = null;
      slot = '';
      buf = <String>[];
      continue;
    }
    final nm = _tNumber.firstMatch(line);
    if (nm != null) {
      if (leading) {
        flush();
        cur = _Draft(int.parse(nm.group(1)!), '');
        slot = 'stem';
      } else {
        cur = _Draft(int.parse(nm.group(1)!), _join(_tStemLines(buf)));
        buf = <String>[];
      }
      exam.add(cur);
      continue;
    }
    final om = _tOption.firstMatch(line);
    final c = cur;
    if (om != null && c != null) {
      if (leading) {
        flush();
        slot = om.group(1)!;
      } else {
        if (!c.options.containsKey(om.group(1)) && buf.isNotEmpty) c.options[om.group(1)!] = _join(buf);
        buf = <String>[];
      }
      continue;
    }
    buf.add(line);
  }
  if (leading) flush();
  closeExam(const {});
  return out;
}

final RegExp _keyNumber = RegExp(r'^\s*\d{1,3}\s*[.)]\s*');
final RegExp _keyOption = RegExp(r'^\s*([A-E])\)\s*(.*)$');

/// Mükerrer soruyu tanımak için anahtar: soru kökü + doğru şıkkın metni (küçük harf, Türkçe harfler sade, noktalama ve boşluk
/// atılmış). Soru numarası ve şıkların sırası anahtara girmez: aynı soru başka numarayla ya da şıkları karışık gelse de aynı
/// sayılır (Windows: qimport.question_key ile aynı kural).
String questionKey(String text, String answer) {
  final stem = <String>[];
  final options = <String, String>{};
  for (final line in text.replaceFirst(_keyNumber, '').split('\n')) {
    final m = _keyOption.firstMatch(line);
    if (m != null) {
      options.putIfAbsent(m.group(1)!, () => m.group(2)!);
    } else if (options.isEmpty) {
      stem.add(line);
    }
  }
  return '${foldWord(stem.join(' '))}|${foldWord(options[answer.trim().toUpperCase()] ?? '')}';
}

/// Kök ve doğru şık bu oranda benziyorsa aynı soru sayılır (yazım / okuma farkı, kitapçıklar arası küçük değişiklik).
const double nearDuplicate = 0.9;
const int _nearEdge = 12; // yakın eş adayları: kökün ilk ya da son 12 harfi aynı olanlar

/// İki sadeleştirilmiş metnin benzerliği (ikili harf öbekleri üzerinden Dice katsayısı, 0..1). Windows: qimport.similarity.
double questionSimilarity(String a, String b) {
  if (a == b) return 1.0;
  if (a.length < 2 || b.length < 2) return 0.0;
  Map<String, int> bag(String t) {
    final m = <String, int>{};
    for (var i = 0; i < t.length - 1; i++) {
      final k = t.substring(i, i + 2);
      m[k] = (m[k] ?? 0) + 1;
    }
    return m;
  }

  final x = bag(a), y = bag(b);
  var common = 0;
  x.forEach((k, n) {
    final o = y[k] ?? 0;
    common += n < o ? n : o;
  });
  return 2.0 * common / ((a.length - 1) + (b.length - 1));
}

/// Görülen sorular: [add] yeni soruysa true döner. Aynı anahtar ya da çok benzer kök + doğru şık mükerrerdir. Windows: qimport.Seen.
class QuestionSeen {
  final Set<String> _keys = {};
  final Map<String, List<String>> _head = {};
  final Map<String, List<String>> _tail = {};

  static (String, String) _split(String key) {
    final at = key.indexOf('|');
    return at < 0 ? (key, '') : (key.substring(0, at), key.substring(at + 1));
  }

  bool add(String key) {
    if (_keys.contains(key)) return false;
    final (stem, answer) = _split(key);
    // Yakın eş adayları: kökünün ilk 12 harfi aynı olanlar ve (kökünün son 12 harfi + doğru şıkkı) aynı olanlar; kök uzunlukları
    // yüzde 20'den fazla ayrılıyorsa benzerliğe bakılmaz (kökler çoğunlukla aynı sözlerle bittiği için yalnız son harflere bakılmaz).
    final head = stem.length > _nearEdge ? stem.substring(0, _nearEdge) : stem;
    final tail = '${stem.length > _nearEdge ? stem.substring(stem.length - _nearEdge) : stem}|$answer';
    for (final other in [...?_head[head], ...?_tail[tail]]) {
      final (stem2, answer2) = _split(other);
      final longer = stem.length > stem2.length ? stem.length : stem2.length;
      if ((stem.length - stem2.length).abs() * 5 > longer) continue;
      if (questionSimilarity(answer, answer2) >= nearDuplicate && questionSimilarity(stem, stem2) >= nearDuplicate) return false;
    }
    _keys.add(key);
    (_head[head] ??= []).add(key);
    (_tail[tail] ??= []).add(key);
    return true;
  }
}

String _lineKey(String line) {
  try {
    final r = jsonDecode(line);
    if (r is Map) return questionKey('${r['text'] ?? ''}', '${r['answer'] ?? ''}');
  } catch (_) {}
  return line;
}

/// Kayıtlı sorulara [course] adlı seti ekler; aynı adlı eski set değişir. Daha önce (başka sette ya da aynı dosyada) bulunan sorular
/// yeniden eklenmez; eski kayıtlardaki mükerrerler de ayıklanır. `duplicates`: mükerrer olduğu için eklenmeyen soru sayısı.
/// [builtin]: programla gelen sorular (gömülü havuzun satırları); bunlarla aynı olan sorular da yeniden eklenmez.
({String text, int added, int duplicates}) mergeUserQuestionsReport(
  String existing,
  String course,
  List<ImportedQuestion> questions, {
  String builtin = '',
}) {
  final seen = QuestionSeen();
  for (final line in builtin.split('\n')) {
    if (line.trim().isNotEmpty) seen.add(_lineKey(line));
  }
  final kept = [
    for (final line in existing.split('\n'))
      if (line.trim().isNotEmpty && _courseOf(line) != course && seen.add(_lineKey(line))) line,
  ];
  final added = <String>[];
  var duplicates = 0;
  for (final q in questions) {
    if (q.answer.isEmpty) continue;
    final line = poolLine(q, course);
    if (seen.add(_lineKey(line))) {
      added.add(line);
    } else {
      duplicates++;
    }
  }
  return (text: [...kept, ...added].join('\n'), added: added.length, duplicates: duplicates);
}

String mergeUserQuestions(String existing, String course, List<ImportedQuestion> questions) =>
    mergeUserQuestionsReport(existing, course, questions).text;

/// Kayıtlı sorulardan [course] adlı seti siler.
String removeUserQuestionSet(String existing, String course) => [
      for (final line in existing.split('\n'))
        if (line.trim().isNotEmpty && _courseOf(line) != course) line,
    ].join('\n');

/// Kayıtlı setler: ad -> soru sayısı.
Map<String, int> userQuestionSets(String existing) {
  final out = <String, int>{};
  for (final line in existing.split('\n')) {
    if (line.trim().isEmpty) continue;
    final c = _courseOf(line);
    if (c.isNotEmpty) out[c] = (out[c] ?? 0) + 1;
  }
  return out;
}
