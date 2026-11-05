/// Soru çözümleyici: yazılı, kameradan okunmuş (OCR) veya sesli sorulmuş bir
/// soruyu kök, seçenekler (A–E), öncüller (I, II, III…) ve olumsuzluk
/// bilgisine ayırır.
///
///   "Fotosentez nedir? A) Solunum B) Besin üretimi C) Boşaltım"
///   "… tanımı hangisine aittir? a şıkkı mitoz, be şıkkı mayoz, ce şıkkı …"   (sesli)
///   "I. … II. … III. … ifadelerinden hangileri doğrudur? A) Yalnız I  B) I ve II …"
///   "… hangisi fotosentezin özelliklerinden biri değildir?"                 (olumsuz)
///   "Fotosentez kloroplastta gerçekleşir. Doğru mu yanlış mı?"             (D/Y)
library;

import '../core/turkish_text.dart';

enum QuestionKind {
  /// Seçenekli soru (A, B, C…).
  coktanSecmeli,

  /// Öncüllü seçenekli soru: "I. … II. … III. …", seçenekler "I ve II" gibi.
  oncullu,

  /// Doğru / yanlış sorusu (bir veya birkaç ifade).
  dogruYanlis,

  /// Seçeneksiz açık uçlu soru (normal cevaplayıcıya gider).
  acik,
}

class QuestionOption {
  const QuestionOption(this.letter, this.text);

  /// 'A'…'E'
  final String letter;
  final String text;

  @override
  String toString() => '$letter) $text';
}

class ParsedQuestion {
  const ParsedQuestion({
    required this.raw,
    required this.kind,
    this.stem = '',
    this.question = '',
    this.options = const [],
    this.statements = const [],
    this.negative = false,
  });

  final String raw;
  final QuestionKind kind;

  /// Seçenekler hariç soru metni (öncüller dahil).
  final String stem;

  /// Asıl soru cümlesi ("… hangisidir?"); olumsuzluk buna bakılarak bulunur.
  final String question;

  final List<QuestionOption> options;

  /// Öncüller (I, II, III…) veya doğru/yanlış sorusundaki ifadeler.
  final List<String> statements;

  /// "değildir", "yanlıştır", "olamaz", "söylenemez"… ile sorulan soru:
  /// cevap, uymayan / yanlış olan seçenektir.
  final bool negative;

  bool get isSolvable => kind != QuestionKind.acik;

  QuestionOption? option(String letter) {
    for (final o in options) {
      if (o.letter == letter) return o;
    }
    return null;
  }

  /// Soru kökünün öncüller çıkarılmış, tanım/bilgi taşıyan kısmı.
  String get context {
    if (statements.isEmpty || kind == QuestionKind.dogruYanlis) return stem;
    final i = stem.indexOf(RegExp(r'(?:^|\s)I\s?[.)]'));
    return i > 0 ? stem.substring(0, i).trim() : question;
  }

  /// Öncüllü sorularda seçeneğin gösterdiği öncüller ("I ve III" → {1, 3}).
  Set<int>? optionStatements(QuestionOption o) => romanSet(o.text);
}

// ---------------------------------------------------------------------------

/// Seçenek işaretleri: "A)", "(A)", "a )", "A.", "A-", "A:".
final RegExp _writtenMarker = RegExp(
  r'(?<![\p{L}\p{N}])(?:\(?([A-Ea-e])\s?\)|([A-E])\s?[.:\-–](?=\s))\s*',
  unicode: true,
);

/// Sesli seçenekler: "a şıkkı", "be şıkkı", "C seçeneği"…
final RegExp _spokenMarker = RegExp(
  r'(?<![\p{L}])(a|be|b|ce|c|de|d|e)\s+(?:şıkkı|şıkı|şık|seçeneği|seçenek)(?=[\s,.:;!?\-–]|$)\s*[:,\-–]?\s*',
  caseSensitive: false,
  unicode: true,
);

/// Öncül işaretleri: "I.", "II)", "III -".
final RegExp _romanMarker = RegExp(r'(?<![\p{L}\p{N}])(IV|V|I{1,3})\s?[.)\-–](?=\s)\s*', unicode: true);

final RegExp _trueFalse = RegExp(
  r'doğru\s*mu(dur)?\b|yanlış\s*mı(dır)?|doğru\s*(mu|veya|ya\s*da)\s*yanlış|\bD\s*/\s*Y\b|doğru\s*ise\s*D',
  caseSensitive: false,
  unicode: true,
);

const List<String> _letters = ['A', 'B', 'C', 'D', 'E'];
const List<String> _romans = ['I', 'II', 'III', 'IV', 'V'];

ParsedQuestion parseQuestion(String input) {
  final raw = input.replaceAll('\r', '').trim();
  if (raw.isEmpty) return const ParsedQuestion(raw: '', kind: QuestionKind.acik);

  final chain = _optionChain(raw);
  if (chain.length >= 2) {
    final stemText = raw.substring(0, chain.first.start).trim();
    final options = <QuestionOption>[];
    for (var i = 0; i < chain.length; i++) {
      final from = chain[i].end;
      var to = i + 1 < chain.length ? chain[i + 1].start : raw.length;
      if (i + 1 == chain.length) to = from + _lastOptionLength(raw.substring(from));
      final text = _cleanOption(raw.substring(from, to));
      options.add(QuestionOption(chain[i].letter, text));
    }
    if (options.where((o) => o.text.isNotEmpty).length >= 2) {
      final st = _statements(stemText);
      final question = st.question.isNotEmpty ? st.question : _questionSentence(stemText);
      final allRoman = st.items.length >= 2 && options.every((o) => romanSet(o.text) != null);
      return ParsedQuestion(
        raw: raw,
        kind: allRoman ? QuestionKind.oncullu : QuestionKind.coktanSecmeli,
        stem: _oneLine(stemText),
        question: question,
        options: options,
        statements: allRoman ? st.items : const [],
        negative: isNegativeQuestion(question.isEmpty ? stemText : question),
      );
    }
  }

  if (_trueFalse.hasMatch(raw)) {
    final items = _trueFalseItems(raw);
    if (items.isNotEmpty) {
      return ParsedQuestion(
        raw: raw,
        kind: QuestionKind.dogruYanlis,
        stem: _oneLine(raw),
        question: _questionSentence(raw),
        statements: items,
      );
    }
  }
  return ParsedQuestion(raw: raw, kind: QuestionKind.acik, stem: _oneLine(raw), question: _oneLine(raw));
}

class _Marker {
  const _Marker(this.start, this.end, this.letter);
  final int start;
  final int end;
  final String letter;
}

/// A'dan başlayıp ardışık giden (A, B, C…) en uzun işaret zinciri.
List<_Marker> _optionChain(String text) {
  final markers = <_Marker>[
    for (final m in _writtenMarker.allMatches(text)) _Marker(m.start, m.end, (m.group(1) ?? m.group(2)!).toUpperCase()),
    for (final m in _spokenMarker.allMatches(text)) _Marker(m.start, m.end, _spokenLetter(m.group(1)!)),
  ]..sort((a, b) => a.start.compareTo(b.start));

  var best = <_Marker>[];
  for (var i = 0; i < markers.length; i++) {
    if (markers[i].letter != 'A') continue;
    final chain = [markers[i]];
    for (var j = i + 1; j < markers.length && chain.length < _letters.length; j++) {
      final m = markers[j];
      if (m.start < chain.last.end) continue;
      if (m.letter == _letters[chain.length]) chain.add(m);
    }
    if (chain.length > best.length) best = chain;
  }
  return best;
}

String _spokenLetter(String s) => switch (trLower(s)) {
      'a' => 'A',
      'b' || 'be' => 'B',
      'c' || 'ce' => 'C',
      'd' || 'de' => 'D',
      _ => 'E',
    };

/// Son seçenek metninin sonu: boş satır, yeni bir soru numarası ("5.") veya
/// en fazla 300 karakter (kamerada sayfanın geri kalanı da okunabilir).
int _lastOptionLength(String rest) {
  final m = RegExp(r'\n\s*\n|\n\s*\d{1,3}\s?[.)]\s').firstMatch(rest);
  var n = m?.start ?? rest.length;
  if (n > 300) {
    final cut = rest.lastIndexOf(RegExp(r'[.!?\n]'), 300);
    n = cut > 0 ? cut + 1 : 300;
  }
  return n;
}

String _cleanOption(String s) =>
    _oneLine(s).replaceAll(RegExp(r'^[\s,;:\-–]+|[\s,;\-–]+$'), '').trim();

String _oneLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

/// Kökteki öncüller ve öncüllerden sonra gelen soru cümlesi.
({List<String> items, String question}) _statements(String stem) {
  final markers = _romanMarker.allMatches(stem).toList();
  final chain = <RegExpMatch>[];
  for (final m in markers) {
    if (chain.length < _romans.length && m.group(1) == _romans[chain.length]) chain.add(m);
  }
  if (chain.length < 2) return (items: const <String>[], question: '');
  final items = <String>[];
  var question = '';
  for (var i = 0; i < chain.length; i++) {
    final to = i + 1 < chain.length ? chain[i + 1].start : stem.length;
    var text = _oneLine(stem.substring(chain[i].end, to));
    if (i + 1 == chain.length) {
      // "III. Oksijen açığa çıkar. ifadelerinden hangileri doğrudur?"
      final sentences = splitSentences(text);
      final qi = sentences.indexWhere((s) => s.endsWith('?') || trFold(s).contains('hangi'));
      if (qi > 0) {
        text = sentences.take(qi).join(' ');
        question = sentences.skip(qi).join(' ');
      }
    }
    items.add(text);
  }
  return (items: items, question: question);
}

/// Kökün asıl soru cümlesi: "?" ile biten veya "hangi" geçen son cümle.
String _questionSentence(String stem) {
  final sentences = splitSentences(stem);
  if (sentences.isEmpty) return '';
  for (final s in sentences.reversed) {
    if (s.endsWith('?') || trFold(s).contains('hangi')) return s;
  }
  return sentences.last;
}

/// Doğru/yanlış sorusundaki ifadeler: "( ) …" veya "1. …" satırları; yoksa
/// "doğru mu yanlış mı" kısmı atılmış metnin kendisi.
List<String> _trueFalseItems(String raw) {
  final lines = raw.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final marked = <String>[];
  final mark = RegExp(r'^(?:\(\s*[DYdy]?\s*\)|\d{1,2}\s?[.)\-])\s*(.+)$');
  for (final l in lines) {
    final m = mark.firstMatch(l);
    if (m != null && m.group(1)!.length > 5) marked.add(_oneLine(m.group(1)!));
  }
  if (marked.isNotEmpty) return marked;
  final cut = raw.replaceAll(_trueFalse, ' ').replaceAll(RegExp(r'(?<![\p{L}])(bu|şu)\s+(ifade|cümle|bilgi)\s*', caseSensitive: false, unicode: true), ' ');
  final text = _cleanOption(cut.replaceAll(RegExp(r'[?]+'), ' ').replaceAll(RegExp(r'[,;:\s]+$'), ''));
  return text.length >= 8 ? [text] : const [];
}

/// Seçenek metni yalnızca öncül numaralarından mı oluşuyor? ("Yalnız I",
/// "I ve II", "I, II ve III") → {1}, {1, 2}, {1, 2, 3}; değilse null.
Set<int>? romanSet(String text) {
  final found = RegExp(r'\b(IV|V|I{1,3})\b').allMatches(text).map((m) => _romans.indexOf(m.group(1)!) + 1).toSet();
  if (found.isEmpty) return null;
  final rest = trFold(text.replaceAll(RegExp(r'\b(IV|V|I{1,3})\b'), ' '))
      .split(' ')
      .where((w) => w.isNotEmpty && !const {'yalniz', 'sadece', 've', 'ile', 'veya'}.contains(w));
  return rest.isEmpty ? found : null;
}

const Set<String> _negativeWords = {
  'degil', 'degildir', 'degildi', 'yanlis', 'yanlistir', 'yok', 'yoktur', 'hatali', 'hatalidir', //
  'olmayan', 'bulunmayan', 'gorulmeyen', 'uymayan', 'icermeyen', 'gerekmeyen', 'olamaz',
};
const Set<String> _mazExceptions = {'namaz', 'pekmez', 'beyaz', 'temmuz', 'kirmaz'};

/// Soru cümlesi olumsuz mu? ("… değildir?", "… yanlıştır?", "… söylenemez?",
/// "… hangisinde görülmez?", "… olmayan …")
bool isNegativeQuestion(String sentence) {
  // Tırnak içindeki örnek cümle soruyu olumsuz yapmaz:
  // "“… hazz-etmezler.” cümlesi yapısına göre hangisidir?"
  final noQuotes = sentence.replaceAll(RegExp(r'"[^"]*"|“[^”]*”|«[^»]*»'), ' ');
  // İngilizce: "Which of the following is NOT …", "… EXCEPT …"
  if (RegExp(r'\b(NOT|EXCEPT|LEAST)\b').hasMatch(noQuotes) ||
      RegExp(r'which of the following\b[^.?!]*\b(not|except)\b', caseSensitive: false).hasMatch(noQuotes)) {
    return true;
  }
  final words = trFold(noQuotes).split(' ').where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return false;
  // 1) Soru olumsuz bir yüklemle biter: "… değildir?", "… görülmez?", "… söylenemez?"
  final tail = words.length <= 3 ? words : words.sublist(words.length - 3);
  if (tail.any(_negativeWord)) return true;
  // 2) Sorulan şey olumsuz bir sıfat-fiille nitelenir: "kullanılmayan nazım biçimi
  // aşağıdakilerden hangisidir?". Uzun tanımlardaki olumsuzluk ("İstanbul'a hiç
  // gelemeyen … tanınan şair") daha yakındaki olumlu nitelemeyle sona erer.
  final anchor = words.lastIndexWhere((w) => w == 'asagidakilerden' || w == 'asagidakilerin' || w.startsWith('hangi'));
  if (anchor > 0) {
    for (var i = anchor - 1; i >= 0 && i >= anchor - 4; i--) {
      if (_negativeWord(words[i])) return true;
      if (_positiveParticiple(words[i])) break;
    }
  }
  return false;
}

bool _negativeWord(String w) {
  if (w.length < 3) return false;
  if (_negativeWords.contains(w)) return true;
  if (_mazExceptions.contains(w)) return false;
  if (w.length >= 5 && RegExp(r'(maz|mez)(dir|lar|ler|lardir|lerdir)?$').hasMatch(w)) return true;
  if (w.length >= 6 && RegExp(r'(mayan|meyen)(lar|ler)?(dan|den)?$').hasMatch(w)) return true;
  // "kullanılmamıştır", "bulunmamaktadır"
  if (w.length >= 8 && RegExp(r'(mamis|memis|mamus|memus)(tir|tur)?$|(mamakta|memekte)(dir)?$').hasMatch(w)) return true;
  return false;
}

/// "tanınan", "yazan", "eleştiren" gibi olumlu sıfat-fiiller (ayrılma hâli
/// "-dan/-den" ve sık isimler hariç).
bool _positiveParticiple(String w) =>
    w.length >= 5 &&
    RegExp(r'(an|en)$').hasMatch(w) &&
    !RegExp(r'(dan|den|tan|ten)$').hasMatch(w) &&
    !_negativeWord(w) &&
    !const {
      'zaman', 'insan', 'vatan', 'beden', 'neden', 'meydan', 'divan', 'roman', 'destan', 'ozan', 'kervan', 'sultan',
      'turan', 'sinan', 'hasan', 'osman', 'kenan', 'orhan', 'ercan', 'erkan', 'tufan', 'mekan', 'lisan', 'ferman',
      'kuran', 'harman', 'hayvan', 'kalkan', 'yaban', 'erken', 'iken', 'giden', 'heyecan', 'ramazan', 'rehberden',
    }.contains(w);
