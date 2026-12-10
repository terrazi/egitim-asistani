/// Sınav cevapları: yapay zekaya giden kullanıcı mesajı, cevap satırlarının ayrıştırılması
/// ve aynı numaralı soruların ayrılması ("Başka Bölüm"). Windows programındaki
/// sk/answers.py ile AYNI kurallar (o da iPhone Sesli Kontrol'den uyarlanmıştır).
library;

import 'exam_prompts.dart';

const String _dashes = '-–—−'; // tire, uzun tireler ve eksi işareti
const String _separators = ',-–—−:;';
final RegExp _junk = RegExp(r'[*`\[\]#_]');
final RegExp _head = RegExp(
  r'^\s*(?:soru(?:\s*(?:no|numara|numarası))?\s*[:\.\-–—]?\s*)?(\d+)\s*[\.\)]?(?:\s*soru(?:su)?\b)?',
  caseSensitive: false,
);
final RegExp _digit = RegExp(r'[0-9]');
final RegExp _letter = RegExp(r'\p{L}', unicode: true);
final RegExp _space = RegExp(r'\s');

const Map<String, String> optionWords = {'a': 'A şıkkı', 'b': 'B şıkkı', 'c': 'C şıkkı', 'd': 'D şıkkı', 'e': 'E şıkkı'};
const Map<String, String> _cityLetter = {'adana': 'a', 'bursa': 'b', 'ceyhan': 'c', 'denizli': 'd', 'erzurum': 'e'};
const Map<String, String> _strayCities = {
  'ankara': 'a', 'antalya': 'a', 'aydın': 'a', 'amasya': 'a', 'balıkesir': 'b', 'bolu': 'b', 'bilecik': 'b', 'burdur': 'b',
  'diyarbakır': 'd', 'düzce': 'd', 'edirne': 'e', 'eskişehir': 'e', 'elazığ': 'e', 'erzincan': 'e',
};

const int otherLimit = 3; // "Başka Bölüm 1…3"
const int _minStem = 4;
const int _gram = 3;
const double _sameAbove = 0.6, _differentBelow = 0.3;
const double _containedAbove = 0.85, _containedBelow = 0.45;
const int _containedMin = 10;
const double _optionDifferentBelow = 0.3;
const int _shortOption = 4;

String _sw(String text, Map<String, Object> values) {
  var out = text;
  values.forEach((name, value) => out = out.replaceAll('\\($name)', '$value'));
  return out;
}

/// Kamera taraması için kullanıcı mesajı (görüntülerden sonra gelir).
String pageText(int expected, int pages, List<String> labels, {String extra = ''}) {
  const s = pageTextStrings;
  var text = _sw(s[0], {'expectedNumber': expected});
  text += _sw(s[4], {'pages': pages}) + s[1] + s[5];
  if (pages > 0 && labels.length == pages && !labels.contains('')) {
    final listing = [for (var i = 0; i < labels.length; i++) '${i + 1}) ${labels[i]}'].join('; ');
    text += s[11] + s[12] + s[13] + listing + s[14] + s[15] + s[16] + s[17];
  }
  final note = extra.trim();
  if (note.isNotEmpty) text += _sw(s[18], {'note': note});
  return text;
}

/// Kamerayla çekilen tek soru için kullanıcı mesajı (Windows: capture_text).
String captureText(int expected, int pages, {String extra = '', String passage = '', bool video = false}) {
  var text = 'İpucu: soru numarası görüntüden okunamazsa bu soruyu Soru $expected say. Numara okunuyorsa sıraya değil okunan numaraya uy.';
  if (video) {
    text += "\n\nBu mesajda sorunun $pages sayfalık PDF'i (saniyede bir çekilmiş ardışık fotoğraflar) ve aynı sürenin kısa videosu var. "
        'Görüntülerin ortasındaki soruyu cevapla; kenarlardan yarım görünen diğer soruları dikkate alma.';
  } else {
    text += "\n\nBu mesajda sorunun $pages sayfalık PDF'i (saniyede bir çekilmiş ardışık fotoğraflar) var. Görüntülerin ortasındaki soruyu cevapla; "
        'kenarlardan yarım görünen diğer soruları dikkate alma.';
  }
  if (extra.trim().isNotEmpty) text += '\n\nKullanıcının ek talimatı: ${extra.trim()}';
  if (passage.trim().isNotEmpty) text += '\n\n${passage.trim()}';
  return text;
}

/// PDF dosyası için kullanıcı mesajı. [pages]: (ilk, son, toplam) verilirse bu PDF'in belgenin
/// bir parçası olduğu söylenir.
String docText(int? expected, {String name = '', String extra = '', (int, int, int)? pages}) {
  var text = 'Ekteki PDF bir soru belgesidir${name.isEmpty ? '' : ' (dosya adı: $name)'}. '
      'Belgedeki bütün soruları çöz ve her biri için ayrı satır yaz. ';
  if (expected != null && expected > 0) {
    text += 'İpucu: belgede soru numarası okunamıyorsa ilk soruya Soru $expected de ve sırayla devam et; '
        'numara okunuyorsa okunan numaraya uy.';
  } else {
    text += 'Soru numaralarını belgeden oku ve aynen yaz.';
  }
  if (pages != null && pages.$3 > pages.$2 - pages.$1 + 1) {
    text += ' Bu PDF, ${pages.$3} sayfalık belgenin ${pages.$1}-${pages.$2}. sayfalarıdır; yalnız bu sayfalardaki soruları '
        'cevapla. Sayfanın başında ya da sonunda yarım kalan bir soru varsa görünen kısmına göre en olası şıkkı yaz.';
  }
  final note = extra.trim();
  if (note.isNotEmpty) text += '\n\nKullanıcının ek talimatı: $note';
  return text;
}

/// Modelin düşünme kısmını atar: "=== CEVAPLAR ===" işaretinden sonrası ayrıştırılır.
String answersPart(String raw) {
  var text = raw.replaceAll(RegExp(r'<think>[\s\S]*?</think>', caseSensitive: false), '');
  final i = text.lastIndexOf(answersMark);
  if (i >= 0) text = text.substring(i + answersMark.length);
  return text;
}

String _lower(String text) => text.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

String _stripChars(String text, String chars, {bool left = true, bool right = true}) {
  var a = 0, b = text.length;
  if (left) {
    while (a < b && chars.contains(text[a])) {
      a++;
    }
  }
  if (right) {
    while (b > a && chars.contains(text[b - 1])) {
      b--;
    }
  }
  return text.substring(a, b);
}

/// Şık gösterimini "A şıkkı"…"E şıkkı" biçimine getirir: tek harf ya da (eski alışkanlık) şehir adı.
String fixOption(String option, String text) {
  var word = _lower(_stripChars(option.trim(), '.)', left: false));
  if (word.endsWith(' şıkkı')) word = word.substring(0, word.length - 6).trim();
  if (text.isEmpty) return option;
  final direct = optionWords[word];
  if (direct != null) return direct;
  final letter = _cityLetter[word] ?? _strayCities[word];
  return letter == null ? option : optionWords[letter]!;
}

bool _signedStart(String text) {
  if (text.isEmpty) return false;
  final first = text[0];
  if (_digit.hasMatch(first) || first == '√' || first == '(') return true;
  return _letter.hasMatch(first) && !(text.length > 1 && _letter.hasMatch(text[1]));
}

final RegExp _signList = RegExp(r'^[+\-–—−](?:\s*[,;]?\s*[+\-–—−])+$');

/// Cevap bir işaret dizisi mi ("+, +, −")? Öyleyse eksiler "-" olur, işaretler virgülle ayrılır.
String? _signs(String tail) {
  final body = _stripChars(tail, ' \t\r\n,:;');
  if (!_signList.hasMatch(body)) return null;
  return [
    for (final c in body.split(''))
      if (c == '+' || _dashes.contains(c)) c == '+' ? '+' : '-',
  ].join(', ');
}

/// Şık sözcüğünden sonraki cevap metni: baştaki ve sondaki ayraçlar atılır; değerin hemen
/// önündeki tire eksi işaretidir ve korunur ("Soru 10, C, -39" -> "-39").
String _answerText(String rest, int cut) {
  final tail = rest.substring(cut + 1);
  final signs = _signs(tail);
  if (signs != null) return signs;
  const strip = ' \t\r\n$_separators';
  final text = _stripChars(tail, strip);
  if (!_signedStart(text)) return text;
  final lead = tail.substring(0, tail.length - _stripChars(tail, strip, right: false).length);
  if (lead.isNotEmpty && _dashes.contains(lead[lead.length - 1])) return '-$text';
  if (lead.isEmpty && _dashes.contains(rest[cut]) && cut > 0 && _space.hasMatch(rest[cut - 1])) return '-$text';
  return text;
}

/// Ayrıştırılmış tek cevap satırı.
class ParsedAnswer {
  ParsedAnswer({this.number, required this.option, required this.text, required this.spoken, this.trace = ''});
  final int? number;
  final String option;
  final String text;
  final String spoken;

  /// Soru izi (sorunun ilk sözcükleri ve A şıkkının başı): okunmaz, aynı numaralı soruları ayırır.
  String trace;
}

(String, String) traceParts(String trace) {
  final pieces = [for (final p in trace.split(traceSep)) p.trim()];
  return (pieces[0], pieces.length > 1 ? pieces[1] : '');
}

String makeTrace(String stem, String option) => option.isEmpty ? stem : '$stem $traceSep $option';

ParsedAnswer _parseAnswer(String line) {
  int? number;
  var rest = line;
  final m = _head.firstMatch(line);
  if (m != null) {
    number = int.parse(m.group(1)!);
    rest = line.substring(m.end);
  }
  const strip = ' \t$_separators';
  final trimmed = _stripChars(rest, strip, right: false);
  final lead = rest.substring(0, rest.length - trimmed.length);
  rest = trimmed;
  if (rest.isNotEmpty && _digit.hasMatch(rest[0]) && lead.length > 1 && _dashes.contains(lead[lead.length - 1])) {
    final option = '-$rest'.trim(); // şıksız sorunun eksi cevabı: "Soru 3, -5"
    return ParsedAnswer(number: number, option: option, text: '', spoken: number != null ? 'Soru $number, $option' : option);
  }
  var option = rest.trim();
  var text = '';
  for (var i = 0; i < rest.length; i++) {
    if (_separators.contains(rest[i])) {
      option = rest.substring(0, i).trim();
      text = _answerText(rest, i);
      break;
    }
  }
  option = fixOption(option, text);
  var spoken = line;
  if (number != null && option.isNotEmpty) {
    spoken = 'Soru $number, $option${text.isEmpty ? '' : ', $text'}';
  } else if (number == null && option.isNotEmpty && text.isNotEmpty) {
    spoken = '$option, $text';
  }
  return ParsedAnswer(number: number, option: option, text: text, spoken: spoken);
}

/// Tek cevap satırı. Satırın sonundaki soru izi ("… || sorunun başı || A şıkkının başı") cevaptan ayrılır.
ParsedAnswer parseAnswer(String raw) {
  final whole = raw.replaceAll(_junk, '').trim().split('\n').first.trim();
  final i = whole.indexOf(traceSep);
  if (i < 0) return _parseAnswer(whole);
  final item = _parseAnswer(whole.substring(0, i).trim());
  final parts = traceParts(whole.substring(i + traceSep.length));
  item.trace = makeTrace(parts.$1, parts.$2);
  return item;
}

bool isNoQuestionLine(String line) => _stripChars(line, ' \t.,;:!?"\'()-–—').toLowerCase() == 'soru yok';

bool isNoQuestion(String raw) => raw.replaceAll(_junk, '').split('\n').any(isNoQuestionLine);

/// Çok satırlı cevap: her dolu satır ayrı çözülür; aynı numara ikinci kez gelirse ilki kalır.
List<ParsedAnswer> parseAnswerLines(String raw) {
  final out = <ParsedAnswer>[];
  final seen = <int>{};
  for (final part in raw.replaceAll(_junk, '').split('\n')) {
    final line = part.trim();
    if (line.isEmpty || isNoQuestionLine(line)) continue;
    final item = parseAnswer(line);
    if (item.spoken.isEmpty) continue;
    final n = item.number;
    if (n != null && !seen.add(n)) continue;
    out.add(item);
  }
  return out;
}

// ----------------------------------------------------------- aynı numaralı sorular

const Map<String, String> _plain = {
  'ç': 'c', 'ğ': 'g', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u', 'é': 'e', 'ı': 'i',
};
final RegExp _alnum = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Karşılaştırma için sadeleştirme: küçük harf, Türkçe harfler düzleştirilir, yalnız harf ve rakam kalır.
String normalized(String text) {
  final lower = text.replaceAll('ı', 'i').replaceAll('İ', 'i').replaceAll('I', 'i').toLowerCase();
  final buf = StringBuffer();
  for (final ch in lower.split('')) {
    final c = _plain[ch] ?? ch;
    if (_alnum.hasMatch(c)) buf.write(c);
  }
  return buf.toString();
}

/// Ortak üç harflik öbeklerin oranı: (iki metnin toplamına göre, kısa olana göre).
(double, double) likeness(String a, String b) {
  if (a.length < _gram || b.length < _gram) {
    final equal = (a.isNotEmpty && a == b) ? 1.0 : 0.0;
    return (equal, equal);
  }
  final counts = <String, int>{};
  for (var i = 0; i + _gram <= a.length; i++) {
    final k = a.substring(i, i + _gram);
    counts[k] = (counts[k] ?? 0) + 1;
  }
  var shared = 0;
  for (var i = 0; i + _gram <= b.length; i++) {
    final k = b.substring(i, i + _gram);
    final c = counts[k] ?? 0;
    if (c > 0) {
      counts[k] = c - 1;
      shared++;
    }
  }
  final first = a.length - _gram + 1, second = b.length - _gram + 1;
  return (2.0 * shared / (first + second), shared / (first < second ? first : second));
}

/// İki iz aynı soruya mı ait: "same" / "different" / "unsure"; izlerden biri yoksa null.
String? compareTraces(String a, String b) {
  final pa = traceParts(a), pb = traceParts(b);
  final stemA = normalized(pa.$1), stemB = normalized(pb.$1);
  final optA = normalized(pa.$2), optB = normalized(pb.$2);
  if (stemA.length < _minStem || stemB.length < _minStem) return null;
  final like = likeness(stemA, stemB);
  var optionDiffers = false;
  if (optA.isNotEmpty && optB.isNotEmpty) {
    final shorter = optA.length < optB.length ? optA.length : optB.length;
    optionDiffers = shorter < _shortOption ? optA != optB : likeness(optA, optB).$1 < _optionDifferentBelow;
  }
  final shorterStem = stemA.length < stemB.length ? stemA.length : stemB.length;
  if (like.$1 >= _sameAbove || (like.$2 >= _containedAbove && shorterStem >= _containedMin)) {
    return optionDiffers ? 'different' : 'same';
  }
  if (optionDiffers || (like.$1 < _differentBelow && like.$2 < _containedBelow)) return 'different';
  return 'unsure';
}

/// Bu numarayla kayıtlı bir cevap (yer kararı için).
class KnownAnswer {
  const KnownAnswer(this.other, this.trace, this.answer);
  final int other;
  final String trace;
  final String answer;
}

/// Yeni gelen cevabın yeri: (sıra, yeniliyor). Sıra 0 bölümün kendi cevabı, 1…3 başka bölüm kaydıdır.
(int, bool) placeAnswer(String trace, String answer, List<KnownAnswer> known) {
  final others = [for (final k in known) if (k.other > 0) k]..sort((a, b) => a.other.compareTo(b.other));
  KnownAnswer? main;
  for (final k in known) {
    if (k.other == 0) {
      main = k;
      break;
    }
  }
  String? verdict(KnownAnswer item) => (trace.isNotEmpty && item.trace.isNotEmpty) ? compareTraces(trace, item.trace) : null;
  bool sameAnswer(KnownAnswer item) {
    final mine = normalized(answer);
    return mine.isNotEmpty && mine == normalized(item.answer);
  }

  KnownAnswer? first(bool Function(KnownAnswer) test) {
    for (final k in others) {
      if (test(k)) return k;
    }
    return null;
  }

  var match = first((k) => verdict(k) == 'same');
  if (main == null) return match != null ? (match.other, true) : (0, false);
  final judged = verdict(main);
  if (judged == 'same') return (0, true);
  if (match != null) return (match.other, true);
  if (judged == null) return (0, true); // iz yok: eski davranış
  if (judged == 'unsure' && sameAnswer(main)) return (0, true);
  match = first((k) => verdict(k) != 'different' && sameAnswer(k));
  if (match != null) return (match.other, true);
  final used = {for (final k in others) k.other};
  for (var slot = 1; slot <= otherLimit; slot++) {
    if (!used.contains(slot)) return (slot, false);
  }
  return (0, true); // üç sıra da dolu: eski davranış
}

String otherTitle(int slot) => 'Başka Bölüm $slot';

String spokenSuffix(int slot) => ', başka bölüm $slot';
