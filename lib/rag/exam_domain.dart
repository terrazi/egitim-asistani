import '../core/turkish_text.dart';
import 'math_expr.dart';
import 'question_parser.dart';

/// Sorunun türü: kitap bilgisi mi, yoksa beceri mi (YDS/YÖKDİL İngilizce,
/// ALES sayısal/mantık/sözel)? Beceri sorularında kitaplarda arama yapılmaz;
/// her tür kendi yöntemiyle çözülür.
enum ExamDomain {
  /// Ders kitabı bilgisi (kitaplarda ve kütüphanelerde aranır).
  kitap,

  /// İngilizce dil sorusu (kelime, dil bilgisi, çeviri, okuma).
  ingilizce,

  /// Sayısal soru (problem, işlem, oran, olasılık…).
  matematik,

  /// Sözel mantık (koşullu yerleştirme, sıralama).
  mantik,

  /// Yalnızca verilen parçaya/cümleye dayanan Türkçe sözel soru.
  paragraf,
}

/// İngilizce işlev kelimeleri (Türkçede de kelime olanlar — on, an, her, can,
/// at, it, not (sınav notu) — ve matematikteki "a" değişkeni sayılmaz).
const Set<String> _englishWords = {
  'the', 'of', 'to', 'in', 'and', 'is', 'are', 'was', 'were', 'be', 'been', 'that', 'which', 'for', 'with', 'by',
  'this', 'these', 'their', 'they', 'have', 'has', 'had', 'will', 'would', 'from', 'or', 'but', 'its', 'could',
  'should', 'may', 'might', 'than', 'there', 'what', 'who', 'whom', 'whose', 'following', 'passage', 'sentence',
  'because', 'although', 'however', 'since', 'unless', 'while', 'when', 'into', 'about', 'more', 'most', 'some',
  'many', 'such', 'only', 'also', 'being', 'does', 'did', 'you', 'she', 'we', 'our', 'your', 'his', 'them', 'after',
  'before', 'during', 'between', 'despite', "it's", "don't", 'how', 'why', 'where', 'whether',
};

/// Metindeki kelimelerin ne kadarı İngilizce işlev kelimesi (0..1).
double englishRatio(String text) {
  // Kelimeler bütün hâlinde alınır: "aşağıdakilerden" içindeki "a" sayılmaz.
  final words = [
    for (final w in text.split(RegExp(r'\s+')))
      if (w.isNotEmpty) w.replaceAll(RegExp(r"^[^\p{L}']+|[^\p{L}']+$", unicode: true), '').toLowerCase(),
  ].where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return 0;
  return words.where(_englishWords.contains).length / words.length;
}

final RegExp _turkishLetter = RegExp('[çğıöşüÇĞİÖŞÜ]');

/// Türkçede olmayan harf grupları ve İngilizce ekler ("th", "w", "-tion",
/// "-ing", "-ly", ünsüz + y sonu…).
final RegExp _englishShape =
    RegExp(r"th|w|sh|ck|ee|oo|ea|ou|ph|qu|x|ing$|tions?$|ness$|ment$|ed$|ly$|[^aeiouy]y$|'s$", caseSensitive: false);

/// İşlev kelimelerine ek olarak kısa İngilizce kelimeler (Türkçede de kelime
/// olan on, can, her, at hariç).
const Set<String> _shortEnglish = {'a', 'an', 'as', 'if', 'it', 'out', 'up', 'all', 'any', 'each', 'so', 'do', 'no', 'yes', 'i'};

/// Seslendirmede İngilizce sesle okunacak cümle mi? Türkçe harf neredeyse
/// hiç yoksa ve kelimelerin üçte birinden fazlası İngilizce görünüyorsa
/// (Türkçe kitap cümlelerinde yanlış sezme oranı ~%0,2).
bool isEnglishSentence(String text) {
  final words = [
    for (final w in text.split(RegExp(r'\s+')))
      if (w.replaceAll(RegExp(r"[^\p{L}']", unicode: true), '') case final c when c.isNotEmpty) c,
  ];
  if (words.length < 3) return false;
  final turkish = words.where(_turkishLetter.hasMatch).length;
  if (turkish > words.length * 0.1) return false;
  final english = words.where((w) {
    final l = w.toLowerCase();
    return _englishWords.contains(l) || _shortEnglish.contains(l) || _englishShape.hasMatch(l);
  }).length;
  return english * 3 > words.length;
}

final RegExp _mathCue = RegExp(
  r'\b(kac|kactir|kacinci|toplam|toplami|carpim|carpimi|fark|farki|oran|orani|yuzde|olasilik|olasiligi|sayi|sayisi|'
  r'sayinin|bolen|bolenleri|kati|katidir|hiz|hizi|km|tl|yas|yasi|alan|alani|cevre|cevresi|deger|degeri|ortalama|'
  r'ortalamasi|kar|zarar|indirim|zam|faiz|terim|dizi|denklem|esit|kesir|metre|cm|saat|dakika|gun|isci|havuz|ucgen|'
  r'ucgenin|aci|acisi|kenar|kenari|yaricap|yaricapi|daire|cember|kare|karenin|dikdortgen|dikdortgenin|hacim|hacmi|kup|'
  r'kombinasyon|permutasyon|ebob|ekok|kalan|bolum|fonksiyon|islem|kume|kumesi|eleman|uslu|koklu|carpimi|toplamlari|'
  r'basamakli|rakam|rakamlari|katsayi|oranla|yuzdesi)\b',
);
final RegExp _paragraphCue = RegExp(
  r'(bu parcada|bu parcaya gore|bu parcadan|parcada bos birakilan|numaralanmis cumlelerden|dusuncenin akisini|'
  r'asagidaki cumlelerin hangisinde|cumlesindeki|sozuyle anlatilmak istenen|anlamca en uygun|asil anlatilmak istenen|'
  r'bu cumle asagidakilerden hangisiyle tamamlanirsa)',
);
/// Parça verilmişse (uzun soru kökü) sözel paragraf sorusu olduğunu gösteren ifadeler.
final RegExp _weakParagraphCue = RegExp(
  r'(parcanin|yazarin|metne gore|metinde|cikarilabilir|cikarilamaz|ana dusunce|anlatilmak istenen|deginilmemistir|'
  r'deginilmistir|bos birakilan|akisini bozan|butunlugunu bozan|ikinci paragraf|iki paragrafa|siralandiginda|siralanirsa|'
  r'soylenebilir|soylenemez|ulasilabilir|ulasilamaz|vurgulanmak istenen|yer verilmemistir)',
);
final RegExp _logicCue = RegExp(r'(bilinenler sunlardir|asagidaki bilgilere gore|kesinlikle dogrudur|kesinlikle yanlistir)');

ExamDomain detectDomain(ParsedQuestion q) {
  final stem = q.kind == QuestionKind.oncullu ? '${q.context} ${q.statements.join(' ')} ${q.question}' : q.stem;
  final options = q.options.map((o) => o.text).where((t) => romanSet(t) == null).join(' ');
  final words = stem.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final turkishShare = words.isEmpty ? 0 : words.where((w) => RegExp('[çğıöşüÇĞİÖŞÜ]').hasMatch(w)).length / words.length;
  if ((englishRatio(stem) >= 0.12 && turkishShare < 0.2) || (options.isNotEmpty && englishRatio(options) >= 0.18)) {
    return ExamDomain.ingilizce;
  }
  final folded = trFold(stem);
  final conditionLines = RegExp(r'^\s*[-•–]\s+\S', multiLine: true).allMatches(q.raw).length;
  if (_logicCue.hasMatch(folded) || (conditionLines >= 2 && folded.contains('buna gore'))) return ExamDomain.mantik;
  final numeric = q.options.isNotEmpty && q.options.where((o) => parseNumber(o.text) != null).length >= q.options.length - 1;
  if (numeric && RegExp(r'\d').hasMatch(stem) && _mathCue.hasMatch(folded)) return ExamDomain.matematik;
  if (_paragraphCue.hasMatch(folded)) return ExamDomain.paragraf;
  if (_weakParagraphCue.hasMatch(folded) && stem.split(RegExp(r'\s+')).length >= 35) return ExamDomain.paragraf;
  return ExamDomain.kitap;
}

/// "660", "660 TL", "%40", "2/5", "3,5", "1.250", "−4", "54 cm²" → sayı; değilse null.
double? parseNumber(String text) {
  var s = text.trim().replaceAll('−', '-').replaceAll('–', '-');
  s = s.replaceAll(RegExp(r'\s*(tl|TL|cm²|cm2|cm|km|kg|m²|m|metre|saat|gün|yıl|yaş|tane|adet|derece|°)\.?$'), '');
  s = s.replaceAll('%', '').trim();
  final frac = RegExp(r'^(-?\d+)\s*/\s*(\d+)$').firstMatch(s);
  if (frac != null) {
    final d = double.parse(frac.group(2)!);
    return d == 0 ? null : double.parse(frac.group(1)!) / d;
  }
  if (RegExp(r'^-?\d{1,3}(\.\d{3})+$').hasMatch(s)) s = s.replaceAll('.', ''); // binlik ayırıcı
  s = s.replaceAll(',', '.');
  if (RegExp(r'^-?\d+(\.\d+)?$').hasMatch(s)) return double.tryParse(s);
  // "4√3", "2π", "√5/2", "3+√2"
  if (RegExp(r'^[\d\s√π.+\-*/()]+$').hasMatch(s) && RegExp(r'[√π]').hasMatch(s)) {
    final v = Equation.parse('x = $s')?.solve();
    return v != null && v.isFinite ? v : null;
  }
  return null;
}

/// Modelin "SONUÇ: …" satırındaki değer (son eşittirden sonraki son sayı).
double? resultValue(String line) {
  var s = line;
  final eq = s.lastIndexOf('=');
  if (eq >= 0) s = s.substring(eq + 1);
  final frac = RegExp(r'-?\d+\s*/\s*\d+').allMatches(s).toList();
  if (frac.isNotEmpty) return parseNumber(frac.last.group(0)!);
  final nums = RegExp(r'-?\d+(?:[.,]\d+)*').allMatches(s.replaceAll('−', '-')).toList();
  if (nums.isEmpty) return null;
  return parseNumber(nums.last.group(0)!);
}

/// Sonuç değerine eşit tek seçenek varsa harfi.
String? optionForValue(double value, List<QuestionOption> options) {
  final hits = [
    for (final o in options)
      if (parseNumber(o.text) case final v? when (v - value).abs() <= 1e-6 * (1 + value.abs())) o.letter,
  ];
  return hits.length == 1 ? hits.first : null;
}
