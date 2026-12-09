/// Programın sesli söylediği cümleler ve sayı sözcükleri. Windows programındaki sk/say.py ile AYNIDIR (o da eski iPhone
/// Sesli Kontrol'ün cümleleridir); özdeşlik test/sinav_say_test.dart ile denetlenir (beklenen değerleri Windows programı üretir).
library;

const int reminderLimit = 2; // cevapsız kalan soru en çok bu kadar kez yeniden sorulur (toplam üç soruş)
const Duration menuWait = Duration(seconds: 10); // bir soruştan sonra cevap için beklenen süre
const Duration stillWaitingEvery = Duration(seconds: 15);
const int maxQuestion = 100;
const int sectionSlots = 4;

const String sayQuestionSent = 'Soru başarıyla alınıp yapay zekaya gönderildi, cevap bekleniyor.';
const String sayStillWaiting = 'Cevap bekleniyor.';
const String sayGapChecking = 'Sistem kontrol ediliyor, lütfen bekleyin.';
const String sayGapCameraConnect = 'Kameraya bağlanılıyor, lütfen bekleyin.';

const String sayConfirmEnd = 'Testi bitirmek istiyor musunuz? Bitirmek için evet, devam etmek için hayır deyin.';
const String sayConfirmEndAgain = 'Cevap alamadım, ikinci defa soruyorum. Testi bitirmek için evet, devam etmek için hayır deyin.';
const String sayEndCancelled = 'Tamam, test devam ediyor.';
const String sayStartingNew = 'Yeni sınav başladı.';

const String sayReviewStopped = 'Cevaplar okunamadı.';
const String sayReviewMenu = 'Ne yapmak istersiniz? Teste kaldığınız yerden devam etmek için Devam, cevapları yeniden dinlemek için Tekrar, '
    'testi tamamlamak için Bitir deyin.';
const String sayReviewMenuAgain = 'Cevap alamadım, ikinci defa soruyorum. Devam, Tekrar ya da Bitir deyin.';
const String sayReviewNoAnswer = 'Yanıt alınamadı.';
const String sayReviewBack = 'Teste devam ediyoruz.';
const String sayNothingToReplay = 'Tekrarlanacak cevap yok.';
const String sayNothingToRepeat = 'Tekrar edilecek bir şey yok.';
const String sayCommandNotUnderstood = 'Komutu anlayamadım. Lütfen komutu bir kez daha söyleyin.';

const String sayNoSections = 'Bu sınavda bölüm tanımlı değil. Bölümleri Ayarlar ekranından açabilirsiniz.';
const String sayConfirmSectionEnd = 'Bölümü tamamlamak istiyor musunuz? Tamamlamak için evet, devam etmek için hayır deyin.';
const String sayConfirmSectionEndAgain =
    'Cevap alamadım, ikinci defa soruyorum. Bölümü tamamlamak için evet, devam etmek için hayır deyin.';
const String saySectionEndCancelled = 'Tamam, bölüm devam ediyor.';
const String sayReviewMenuSection =
    'Ne yapmak istersiniz? Bölümde kaldığınız yerden devam etmek için Devam, cevapları yeniden dinlemek için Tekrar, '
    'bölümü tamamlamak için Bitir deyin.';
const String sayNextSectionDefault = 'Cevap alamadım. Yeni bölüme geçiyorum.';
const String sayAllSectionsDone = 'Bütün bölümler tamamlandı.';
const String saySectionFolderFailed = 'Yeni bölümün klasörü açılamadı. Test tamamlanıyor.';

const String sayHelpText =
    'Komutlar: Taramayı başlat. Durdur. PDF gönder. Tekrar oku. Cevapları tekrarla. Son cevabı tekrarla. Beşinci sorunun cevabını '
    'tekrarla. Cevapsız soruları söyle. Bölümü tamamla. Testi bitir. Yeni test. Durum. Söylediğimi duymadıysanız bir daha söyle deyin.';

const List<String> _ones = ['', 'bir', 'iki', 'üç', 'dört', 'beş', 'altı', 'yedi', 'sekiz', 'dokuz'];
const List<String> _tens = ['', 'on', 'yirmi', 'otuz', 'kırk', 'elli', 'altmış', 'yetmiş', 'seksen', 'doksan'];
const List<String> _ordOnes = ['', 'birinci', 'ikinci', 'üçüncü', 'dördüncü', 'beşinci', 'altıncı', 'yedinci', 'sekizinci', 'dokuzuncu'];
const List<String> _ordTens = [
  '', 'onuncu', 'yirminci', 'otuzuncu', 'kırkıncı', 'ellinci', 'altmışıncı', 'yetmişinci', 'sekseninci', 'doksanıncı',
];

/// 1…100 arası sayının okunuşu ("yirmi beş"); aralık dışında rakamla.
String cardinal(int n) {
  if (n == 100) return 'yüz';
  if (n < 1 || n > 99) return '$n';
  return '${_tens[n ~/ 10]} ${_ones[n % 10]}'.trim();
}

/// 1…100 arası sıra sayısı ("yirmi beşinci"); aralık dışında "N." yazılır.
String ordinal(int n) {
  if (n == 100) return 'yüzüncü';
  if (n < 1 || n > 99) return '$n.';
  if (n % 10 == 0) return _ordTens[n ~/ 10];
  return '${_tens[n ~/ 10]} ${_ordOnes[n % 10]}'.trim();
}

String ordinalCapital(int n) {
  final text = ordinal(n);
  if (text.isEmpty) return text;
  final first = text[0] == 'i' ? 'İ' : text[0].toUpperCase();
  return first + text.substring(1);
}

/// "3, 5 ve 8"
String listText(List<int> numbers) {
  final items = [for (final n in numbers) '$n'];
  if (items.isEmpty) return '';
  if (items.length == 1) return items.first;
  return '${items.sublist(0, items.length - 1).join(', ')} ve ${items.last}';
}

/// Ardışık dört ve daha çok numara "5 ile 9 arası" diye kısaltılır; en çok [limit] parça söylenir.
String compactList(Iterable<int> numbers, {int limit = 10}) {
  final ordered = numbers.toSet().toList()..sort();
  final parts = <String>[];
  var i = 0;
  while (i < ordered.length) {
    var end = i;
    while (end + 1 < ordered.length && ordered[end + 1] == ordered[end] + 1) {
      end++;
    }
    if (end - i >= 3) {
      parts.add('${ordered[i]} ile ${ordered[end]} arası');
    } else {
      parts.addAll([for (var k = i; k <= end; k++) '${ordered[k]}']);
    }
    i = end + 1;
  }
  final shown = parts.length > limit ? parts.sublist(0, limit) : parts;
  var text = shown.length <= 1
      ? (shown.isEmpty ? '' : shown.first)
      : '${shown.sublist(0, shown.length - 1).join(', ')} ve ${shown.last}';
  if (parts.length > shown.length) text += ' ve devamı';
  return text;
}

/// Üçüncü soruşta "ikinci defa" yerine "üçüncü defa" denir.
String reask(String text, int attempt) => attempt >= 3 ? text.replaceAll('ikinci defa', 'üçüncü defa') : text;

String reviewStart(int count, {required bool ending}) => ending
    ? '$count cevap kaydedildi. Bitirmeden önce cevaplar sırayla okunuyor.'
    : 'Cevaplar baştan sona okunuyor. Toplam $count cevap.';

String reviewStartSection(int count) => '$count cevap kaydedildi. Bölümü tamamlamadan önce cevaplar sırayla okunuyor.';

String reviewReport(int count) => '$count sorunun cevabı okundu. Başka cevap yok.';

String testCompleted(int answers, [List<int> missing = const []]) {
  final base = answers > 0 ? 'Test tamamlandı. $answers cevap kaydedildi.' : 'Test tamamlandı.';
  if (missing.isEmpty) return base;
  final shown = missing.length > 12 ? missing.sublist(0, 12) : missing;
  return '$base Cevabı olmayan sorular: ${listText(shown)}${missing.length > shown.length ? ' ve devamı.' : '.'}';
}

String missingAnswers(List<int> numbers, int highest) {
  if (highest == 0) return 'Henüz cevaplanan soru yok.';
  if (numbers.isEmpty) return 'Cevapsız soru yok. $highest numaraya kadar hepsi cevaplandı.';
  final shown = numbers.length > 12 ? numbers.sublist(0, 12) : numbers;
  return 'Cevabı olmayan sorular: ${listText(shown)}${numbers.length > shown.length ? ' ve devamı.' : '.'}';
}

String sectionMissing(List<int> numbers, int questions) => numbers.isEmpty
    ? 'Cevapsız soru yok. $questions sorunun hepsi cevaplandı.'
    : 'Cevabı olmayan sorular: ${compactList(numbers)}.';

String noAnswerFor(int number) => '$number numaralı soru için kayıtlı cevap yok.';

String statusText(int answers, int next) =>
    '${answers == 0 ? 'Henüz cevaplanan soru yok.' : '$answers soru cevaplandı.'} Sıradaki soru numarası $next.';

String sectionStart(int section, int questions) =>
    '${ordinalCapital(section)} bölüme başlıyorum.${questions > 0 ? ' Bu bölümde $questions soru var.' : ''}';

String sectionHere(int section, int questions) =>
    'Şu an ${ordinal(section)} bölümdesiniz.${questions > 0 ? ' Bu bölümde $questions soru var.' : ''}';

String sectionCompleted(int section, int answers, [List<int> missing = const []]) {
  var text = '${ordinalCapital(section)} bölüm tamamlandı.';
  if (answers > 0) text += ' $answers cevap kaydedildi.';
  if (missing.isNotEmpty) text += ' Cevabı olmayan sorular: ${compactList(missing)}.';
  return text;
}

String askNextSection(int next) =>
    'Yeni bir bölüm ile devam etmek ister misiniz, yoksa testi tamamlayalım mı? ${ordinalCapital(next)} bölüme geçmek için evet, '
    'testi tamamlamak için hayır deyin.';

String askNextSectionAgain(int next) =>
    'Cevap alamadım, ikinci defa soruyorum. ${ordinalCapital(next)} bölüme geçmek için evet, testi tamamlamak için hayır deyin.';

String testCompletedSections(List<int> counts, int current, [List<int> missing = const []]) {
  if (counts.fold<int>(0, (a, b) => a + b) <= 0) return 'Test tamamlandı.';
  final parts = [
    for (var i = 0; i < counts.length; i++)
      if (counts[i] > 0) '${ordinal(i + 1)} bölümde ${counts[i]}',
  ];
  var text = 'Test tamamlandı. ${parts.join(', ')} cevap kaydedildi.';
  if (missing.isNotEmpty) text += ' ${ordinalCapital(current)} bölümde cevabı olmayan sorular: ${compactList(missing)}.';
  return text;
}

String numberRejected(int number, int limit) => '$number numaralı cevap kaydedilmedi: bu bölümde en çok $limit soru var.';

final Map<String, int> _numberWords = () {
  final out = <String, int>{};
  String fold(String s) => s
      .replaceAll('ç', 'c').replaceAll('ğ', 'g').replaceAll('ı', 'i').replaceAll('ö', 'o').replaceAll('ş', 's').replaceAll('ü', 'u');
  for (var n = 100; n >= 1; n--) {
    out[fold(ordinal(n))] = n;
    out[fold(cardinal(n))] = n;
  }
  return out;
}();

/// Sadeleştirilmiş sözcüklerden (küçük harf, Türkçe harfsiz) soru numarası: "5", "besinci", "yirmi bir" … ; yoksa null.
/// [words] içinde numarayı oluşturan sözcükler aranır (en uzun eşleşme: "yirmi birinci", "birinci"den önce).
int? spokenNumber(List<String> words) {
  for (var size = 2; size >= 1; size--) {
    for (var i = 0; i + size <= words.length; i++) {
      final chunk = words.sublist(i, i + size).join(' ');
      final digits = int.tryParse(chunk);
      if (size == 1 && digits != null && digits >= 1 && digits <= maxQuestion) return digits;
      final value = _numberWords[chunk];
      if (value != null) return value;
    }
  }
  return null;
}
