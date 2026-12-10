/// Programın sesli söylediği cümleler ve sayı sözcükleri. Windows programındaki sk/say.py ile AYNIDIR (o da eski iPhone
/// Sesli Kontrol'ün cümleleridir); özdeşlik test/sinav_say_test.dart ile denetlenir (beklenen değerleri Windows programı üretir).
library;

import 'guidance.dart' as gd;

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
    'Komutlar: Taramayı başlat. Otomatik başlat. Durdur. PDF gönder. Tekrar oku. Cevapları tekrarla. Son cevabı tekrarla. Beşinci sorunun cevabını '
    'tekrarla. Cevapsız soruları söyle. Bölümü tamamla. Testi bitir. Yeni test. Durum. Genel rapor. Sesi aç. Sesi kıs. '
    'Söylediğimi duymadıysanız bir daha söyle deyin.';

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

// ================= Otomatik zamanlı başlatma (Windows: sk/say.py; eski iPhone Sesli Kontrol: AutoStart) =================

/// Süreler (sn). Sınamada kısaltılabilsin diye değiştirilebilir alanlardır; kurallar aynıdır.
class AutoTiming {
  static int questionCountdown = 5; // soru görülünce geri sayım
  static int deadlineCountdown = 15; // en geç başlama saati dolunca geri sayım
  static double unreadSeconds = 20; // soru yapısı görünüp numarası bu kadar süre okunamazsa yine de başlanır
  static int unreadResetLooks = 3;
  static double minGap = 30; // "soruyu okutunuz" dendikten sonra en geç başlama tetiği en erken bu kadar sn sonra çalışır
  static double gateTick = 1; // kapının nabzı
  static int gapSeconds = 15; // iki tarama arasındaki boşluk
  static double sequentialMaxWait = 30; // sonraki taramalarda soru görülmese de en geç bu kadar sn sonra başlanır
  static double missingWindow = 120; // son aşamada eksik soruları okutmak için verilen süre
  static const double recentPast = 6 * 3600;
  static const int tailQuestions = 5;
  static const int tailStaleScans = 2;
  static const int firstNumberMax = 300;
  static const int questionCountMax = 300;
  static const double finalGap = 1;

  /// Art arda bu kadar taramada soru bulunamazsa tarama kendiliğinden kapanır (soru sayısı girilmişse 20, yoksa 10).
  static int Function(int count) emptyScanLimit = (count) => count > 0 ? 20 : 10;
}

const String sayAutoRetry = 'Tarama yeniden denenecek.';
const String sayAutoStopped = 'Otomatik tarama durduruldu.';
const String sayAutoNoReader =
    'Bu cihazda yazı tanıma kullanılamıyor; soru kamerada görülünce başlama çalışmaz. Tarama süre dolunca ya da başla deyince başlar.';
const String saySeriesGetReady = 'Hazır olun.';
const String saySeriesGo = 'Başladı.';

const List<String> _countOnes = ['', 'Bir', 'İki', 'Üç', 'Dört', 'Beş', 'Altı', 'Yedi', 'Sekiz', 'Dokuz'];

/// Geri sayımda söylenen sayı: "Beş", "On", "On beş", "Yirmi"; ötesi rakamla.
String countWord(int n) {
  if (n >= 1 && n <= 9) return _countOnes[n];
  if (n == 10) return 'On';
  if (n >= 11 && n <= 19) return 'On ${_countOnes[n - 10].replaceAll('İ', 'i').toLowerCase()}';
  if (n == 20) return 'Yirmi';
  return '$n';
}

/// Başlangıç sorusundan itibaren cevabı alınmamış en küçük numara.
int nextMissing(int first, Set<int> answered) {
  var number = first < 1 ? 1 : first;
  while (answered.contains(number)) {
    number++;
  }
  return number;
}

bool examComplete(int count, int nextMissingNumber) => count > 0 && nextMissingNumber > count;

/// Bakışta taramayı başlatacak soru var mı; varsa numarası. Hiç cevap yokken yalnız istenen (başlangıç) soru tetikler; sonrasında istenen
/// numara ya da daha ilerisindeki CEVAPSIZ bir soru yeter. [limit]: soru sayısı biliniyorsa ondan büyük numara soru sayılmaz (0: sınır yok).
int? acceptedQuestion(Set<int> seen, int ask, Set<int> answered, {int limit = 0}) {
  if (answered.isEmpty) return seen.contains(ask) ? ask : null;
  int? best;
  for (final n in seen) {
    if (n >= ask && !answered.contains(n) && (limit <= 0 || n <= limit) && (best == null || n < best)) best = n;
  }
  return best;
}

/// Sıradaki YENİ soru: cevabı alınmış en büyük numaranın bir fazlası; hiç cevap yoksa başlangıç sorusu.
int nextNew(int first, Set<int> answered) {
  final start = first < 1 ? 1 : first;
  if (answered.isEmpty) return start;
  final next = answered.reduce((a, b) => a > b ? a : b) + 1;
  return next > start ? next : start;
}

List<int> missingBetween(int first, int upTo, Set<int> answered) {
  final start = first < 1 ? 1 : first;
  return [for (var n = start; n <= upTo; n++) if (!answered.contains(n)) n];
}

int missingLimit(int count, Set<int> answered) {
  var highest = 0;
  for (final n in answered) {
    if ((count <= 0 || n <= count) && n > highest) highest = n;
  }
  return highest;
}

/// Son aşama mı: soru sayısı belli, sona gelinmiş (ya da sona yakınken art arda tarama yeni cevap getirmemiş) ama eksik var.
bool autoClosingPhase(int count, int first, Set<int> answered, {int staleScans = 0}) {
  if (count <= 0) return false;
  final highest = missingLimit(count, answered);
  final reached = highest >= count ||
      (highest >= 1 && highest >= count - AutoTiming.tailQuestions && staleScans >= AutoTiming.tailStaleScans);
  return reached && missingBetween(first, count, answered).isNotEmpty;
}

/// Gün içi dakikanın (0–1439) kastettiği ana şimdiden kaç saniye var (eksi: geçmişte). Bugün henüz gelmediyse bugünkü saat; son 6 saat
/// içinde geçtiyse o geçmiş an (saati gelmiş sayılır); daha eskiyse yarınki saat.
int momentSeconds(int minutes, int nowSecondsOfDay) {
  final target = minutes.clamp(0, 24 * 60 - 1).toInt() * 60;
  final delta = target - nowSecondsOfDay;
  if (delta > 0) return 86400 - delta <= AutoTiming.recentPast ? delta - 86400 : delta;
  return -delta <= AutoTiming.recentPast ? delta : delta + 86400;
}

/// Söylenen saat: "9:05"
String clockText(int minutes) {
  final m = minutes.clamp(0, 24 * 60 - 1).toInt();
  return '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
}

String autoWaiting(String clock) => 'Kamera açılış saati $clock.';

String autoShow([int? number]) => number == null
    ? 'Kameranın başlaması için lütfen sıradaki soruyu okutunuz.'
    : 'Kameranın başlaması için lütfen $number. soruyu okutunuz.';

String autoMissing(List<int> numbers) => '${numbers.length == 1 ? 'Eksik soru: ' : 'Eksik sorular: '}${compactList(numbers)}.';

String autoGap(int seconds, int next, [List<int> missing = const []]) {
  final ask = 'Yeni iki sayfalık tarama için $next. soruyu ya da istediğiniz bir soruyu kameraya gösterin. '
      'Soru görülünce, en geç ${seconds + AutoTiming.sequentialMaxWait.toInt()} saniye sonra başlar.';
  return missing.isEmpty ? ask : '${autoMissing(missing)} İsterseniz sonra okutabilirsiniz. $ask';
}

String autoCompleted(List<int> done, [List<int> remaining = const []]) {
  final lead = done.length == 1 ? 'Eksik olan ${done.first}. soru tamamlandı.' : 'Eksik sorulardan ${compactList(done)} tamamlandı.';
  if (remaining.isEmpty) return '$lead Eksik soru kalmadı.';
  return '$lead${remaining.length == 1 ? ' Kalan eksik soru: ' : ' Kalan eksik sorular: '}${compactList(remaining)}.';
}

String autoClosing(List<int> missing, int seconds, {required bool section}) {
  final time = seconds % 60 == 0 ? '${seconds ~/ 60} dakikanız' : '$seconds saniyeniz';
  return '${autoMissing(missing)} Tamamlamak için $time var; soruyu kameraya gösterin. '
      'Göstermezseniz ${section ? 'bölüm' : 'sınav'} kendiliğinden tamamlanır.';
}

String autoWindowOver({required bool section}) => section ? 'Süre doldu. Bölüm tamamlanıyor.' : 'Süre doldu. Sınav tamamlanıyor.';

String autoSeen(int number) => '$number. soru görüldü.';

String autoLost([int? number]) =>
    number == null ? 'Soru görünmüyor. Lütfen yeniden okutunuz.' : '$number. soru görünmüyor. Lütfen yeniden okutunuz.';

String autoDeadline(int? number, int seconds) =>
    '${number == null ? 'Soru okutulmadı.' : '$number. soru okutulmadı.'} Kayıt $seconds saniye sonra kendiliğinden başlayacak.';

String autoUnread([int? number]) =>
    number == null ? 'Sorunun numarası okunamadı, yine de başlıyorum.' : '$number. soru okunamadı, yine de başlıyorum.';

String autoResumeReport(int answered, int total, [int? last]) {
  var text = 'Önceki sınav yarıda kalmış. ';
  text += total > 0 ? '$total sorudan $answered soru cevaplandı' : '$answered soru cevaplandı';
  if (last != null) text += '; son cevaplanan $last. soru';
  return '$text. Kaldığı yerden devam ediyorum.';
}

String autoEmptyStop(int scans) => 'Art arda $scans taramada soru bulunamadı. Sınav kapatılıyor.';

// ================= Taramada süre anonsu ve sayfa denetimi (Windows: sk/say.py; eski iPhone Sesli Kontrol: SeriesRhythm) =================

/// Süreler ve eşikler (sınamada kısaltılabilsin diye değiştirilebilir).
class SeriesTiming {
  static int slotSeconds = 10; // her bu kadar saniyede geçen süre söylenir
  static int reviewSeconds = 30; // bir sayfalık tarama: sonunda o sürede alınan karelere bakılır
  static int minGoodFrames = 10; // sayfada en az bu kadar geçerli kare olmalı
  static const double minGoodShare = 0.5; // geçerli kareler karelerin yarısından azsa sayfa bir kez yeniden taratılır
  static const int confirmFrames = 2; // bir soru numarası en az bu kadar bakışta okunduysa "görüldü" sayılır
  static const int minSpokenRun = 3; // "görülen sorular" yalnız en az bu kadar ardışık numaraysa söylenir
}

String slotText(int seconds) => '$seconds saniye.';

/// Bir sayfalık taramanın kareleri kötü mü? Hiç kare yoksa da kötüdür.
bool pageIsBad(int valid, int damaged, int blurry) {
  final total = valid + damaged + blurry;
  if (valid < SeriesTiming.minGoodFrames) return true;
  return valid < total * SeriesTiming.minGoodShare;
}

/// Sayfada görülen soru numaraları: en az iki bakışta okunanlar, küçükten büyüğe.
List<int> confirmedNumbers(Map<int, int> counts) => [
      for (final e in counts.entries)
        if (e.key > 0 && e.value >= SeriesTiming.confirmFrames) e.key,
    ]..sort();

/// Söylenecek "görülen sorular": en az üç numaralık bütün ardışık diziler (tek tük okunan sayılar söylenmez).
List<int> solidRuns(Iterable<int> numbers) {
  final result = <int>[];
  var current = <int>[];
  for (final number in numbers.toSet().toList()..sort()) {
    if (current.isNotEmpty && number == current.last + 1) {
      current.add(number);
    } else {
      if (current.length >= SeriesTiming.minSpokenRun) result.addAll(current);
      current = [number];
    }
  }
  if (current.length >= SeriesTiming.minSpokenRun) result.addAll(current);
  return result;
}

// "Görüntü bozuk geliyor" uyarısı (eski SeriesRhythm.isRough / roughText; Windows: say.is_rough, rough_text)
const double roughShare = 0.5;
const int minRoughFrames = 8;
const int slowDownEvery = 20;
const String saySlowDown = 'Görüntüde blok bozulmaları var; kamerayı daha yavaş kaydırın.';
const String sayHoldStill = 'Görüntüde blok bozulmaları var; kamerayı her yerde bir iki saniye sabit tutun.';
const int earlyFinishAfter = 20;

String roughText(bool fast) => fast ? saySlowDown : sayHoldStill;

bool isRough(int valid, int damaged, int blurry, int dirty) {
  final total = valid + damaged + blurry;
  if (total < minRoughFrames) return false;
  return damaged + dirty >= total * roughShare;
}

/// Sayfa işe yaradıysa (ya da ikinci taramada da zayıf kaldıysa) söylenen yönlendirme (Windows: say.next_page_text).
String nextPageText(int page, {required bool good, List<int> seen = const [], bool barelyMoved = false, String? hint, String? fault}) {
  final name = ordinalCapital(page);
  if (!good) return '$name sayfa yine zayıf${fault != null ? ' (${gd.issueName[fault]})' : ''}; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.';
  var text = '$name sayfa tamam.';
  if (seen.isNotEmpty) text += ' Görülen sorular: ${compactList(seen)}.';
  if (barelyMoved) text += ' Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir.';
  if (hint != null) text += ' ${gd.issueSentence(hint)}';
  return '$text Sonraki sayfaya geçin.';
}

/// Sayfa kötüyse söylenen cümle (nedenler sayıyla).
String reviewText(int page, int damaged, int blurry, {bool fast = false}) {
  String why;
  if (damaged > 0 && blurry > 0) {
    why = damaged >= blurry ? 'blok bozulmaları ve bulanıklık var' : 'bulanıklık ve blok bozulmaları var';
  } else if (damaged > 0) {
    why = 'blok bozulmaları var';
  } else if (blurry > 0) {
    why = 'bulanıklık var';
  } else {
    why = 'yeterli görüntü gelmedi';
  }
  if (fast && blurry > 0) why += '; kamera hızlı kaydırıldı';
  return '${ordinalCapital(page)} sayfa okunamadı: $why. Bu sayfayı yeniden, ${fast && blurry > 0 ? 'daha yavaş' : 'yavaşça'} tarayın.';
}

/// Sayfa kötüyse: en çok görülen sorun ADIYLA (Windows: say.review_quality_text).
String reviewQualityText(int page, {required int valid, required int damaged, required int blurry, required Map<String, int> issues, bool fast = false}) {
  final invalid = damaged + blurry;
  final starved = valid + invalid < SeriesTiming.minGoodFrames && invalid <= valid;
  final main = starved ? null : gd.mainFaults(issues);
  if (main == null) return reviewText(page, issues.isEmpty ? damaged : 0, issues.isEmpty ? blurry : 0, fast: fast);
  return '${ordinalCapital(page)} sayfa okunamadı. ${gd.faultText(main.$1, second: main.$2, fast: fast)} Bu sayfayı yeniden tarayın.';
}

// Sayfanın cevaplarından sonra (eski CaptureSay.missingAnswers / incompleteAnswers)
const int maxListedMissing = 6;
const String sayManyMissing = 'Aradaki birkaç soru cevaplanamadı. İsterseniz o sayfayı yeniden tarayın.';

String missingAfterPage(List<int> numbers) {
  if (numbers.isEmpty) return '';
  if (numbers.length > maxListedMissing) return sayManyMissing;
  return 'Soru ${gd.numberList(numbers)} cevaplanamadı. İsterseniz yeniden tarayın.';
}

String incompleteAfterPage(List<int> numbers) {
  if (numbers.isEmpty) return '';
  if (numbers.length == 1) return 'Taramada tam görünmeyen soru: ${gd.numberList(numbers)}. Cevabı kesin olmayabilir; isterseniz yeniden tarayın.';
  return 'Taramada tam görünmeyen sorular: ${gd.numberList(numbers)}. Cevapları kesin olmayabilir; isterseniz yeniden tarayın.';
}

String pageNote(List<int> answered, List<int> incomplete, {bool auto = false}) {
  final inc = incompleteAfterPage(gd.incompleteAnswers(incomplete, answered));
  if (auto) return inc;
  final missing = missingAfterPage(gd.gaps(answered));
  return [missing, inc].where((t) => t.isNotEmpty).join(' ');
}

// Tek soru çekimi: sesle konumlandırma (eski CameraSay)
const String sayCameraReady = 'Kamera hazır. Soruyu kadraja alın.';
const String sayCameraReadyPassage = 'Kamera hazır. Ortak paragrafı kadraja alın.';
const String sayFramingStatus = 'Soruyu kadraja alın';
const String sayFramingStatusPassage = 'Paragrafı kadraja alın';
const String sayShooting = 'Çekiyorum, kamerayı sabit tutun.';
const String sayShootingForced = 'Yine de çekiyorum, kamerayı sabit tutun.';
const String sayCameraLost = 'Kamera görüntüsü kesildi.';

// ================= Sesle soru okuma ve ortak paragraf (Windows: sk/say.py; eski iPhone Sesli Kontrol: Say.swift, ReadingModes.swift) =================
const String sayListeningNow = 'Dinliyorum.';
const String sayNoQuestionHeard = 'Soruyu duymadım. Lütfen soruyu okuyup Cevapla deyin.';
const String sayNextQuestion = 'Lütfen sonraki soruyu okuyun.';
const String sayPassagePrompt = 'Lütfen ortak paragrafı okuyun, bitince Tamam deyin.';
const String sayPassageTaken = 'Paragraf metnini aldım. Bu paragraf hangi sorular için? Soru numaralarını söyleyip Tamam deyin.';
const String sayPassageTargetsAgain = 'Numaraları anlayamadım, ikinci defa soruyorum. Örneğin beş altı yedi deyip Tamam deyin.';
const String sayPassageEmpty = 'Paragraf metni boş kaldı. Ortak paragraf deyip paragrafı yeniden okuyun.';
const String sayNothingToDeleteLast = 'Silinecek kayıtlı soru yok.';
const String sayDeleteCancelled = 'Tamam, kayıt silinmedi. Soruyu okuyabilirsiniz.';
const String sayNothingHeard = 'Henüz okunan bir soru yok.';
const String sayNoListener = 'Mikrofon ya da ses tanıma hazır değil; soru sesle okunamıyor.';
const List<String> sendWords = ['cevapla', 'gönder']; // soruyu bitirip gönderen sözcükler
const List<String> finishWords = ['tamam', 'tamamlandı']; // paragrafı / numaraları bitiren sözcükler
const int heardLimit = 30;

String passageFallback(int next) =>
    'Numaraları anlayamadım. Paragraf yalnız sıradaki soru, yani $next. soru için kaydedildi. Şimdi soruyu okuyabilirsiniz.';

String passageReady(List<int> numbers) => 'Ortak paragraf ${listText(numbers)} numaralı sorular için kaydedildi. Şimdi soruları okuyabilirsiniz.';

String questionPhrase(int number, [int section = 0]) => section > 0 ? '${ordinalCapital(section)} bölümdeki soru $number' : 'Soru $number';

String confirmDeleteLast(int number, [int section = 0]) =>
    '${questionPhrase(number, section)} kaydı silinecek: cevabı ve ses kaydı kalmayacak. Emin misiniz? Silmek için evet, vazgeçmek için hayır deyin.';

String confirmDeleteLastAgain(int number, [int section = 0]) =>
    'Cevap alamadım, ikinci defa soruyorum. ${questionPhrase(number, section)} kaydı silinsin mi? Evet ya da hayır deyin.';

String lastQuestionDeleted(int number) => 'Soru $number kaydı silindi. Soruyu yeniden okuyabilirsiniz.';

List<String> _spaceWords(String text) => [for (final w in text.split(RegExp(r'\s+'))) if (w.isNotEmpty) w];

/// "Ne duydun": okunan sorunun yazıya dökülmüş hâli (uzunsa son 30 sözcük).
String heardText(String text, [int limit = heardLimit]) {
  final words = _spaceWords(text);
  if (words.length <= limit) return 'Duyduğum: ${words.join(' ')}.';
  return 'Metin uzun. Duyduğum son $limit sözcük: ${words.sublist(words.length - limit).join(' ')}.';
}

const Map<String, String> _foldMap = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u'};
const Map<String, String> _soundMap = {'p': 'b', 'k': 'g', 't': 'd'}; // tanıyıcının karıştırdığı yakın sesler

/// Sözcüğün karşılaştırma biçimi: küçük harf, Türkçe harfler sadeleşir, harf ve rakam dışı atılır.
String foldWord(String word) {
  final lower = word.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
  final b = StringBuffer();
  for (final r in lower.runes) {
    final ch = String.fromCharCode(r);
    final c = _foldMap[ch] ?? ch;
    if (RegExp(r'^[\p{L}\p{N}]$', unicode: true).hasMatch(c)) b.write(c);
  }
  return b.toString();
}

String soundWord(String word) => foldWord(word).split('').map((c) => _soundMap[c] ?? c).join();

/// Metnin başındaki "ortak paragraf" ifadesinin kapladığı sözcük sayısı (0: yok).
int passageStartLength(String text) {
  final head = [for (final w in _spaceWords(text).take(3)) soundWord(w)];
  if (head.isEmpty) return 0;
  if (head.length >= 2 && head[0] == 'ordag' && head[1].startsWith('baragraf')) return 2;
  if (head.length >= 3 && head[0] == 'ordag' && (head[1] + head[2]).startsWith('baragraf')) return 3;
  if (head[0].startsWith('ordagbaragraf')) return 1;
  return 0;
}

String stripPassageStart(String text) => _spaceWords(text).skip(passageStartLength(text)).join(' ').trim();

/// Metnin sonundaki bitirme sözcüğünü ("Cevapla", "Gönder", "Tamam") atar.
String stripEndWord(String text, [List<String> words = const [...sendWords, ...finishWords]]) {
  final parts = _spaceWords(text);
  final ends = {for (final w in words) foldWord(w)};
  while (parts.isNotEmpty && ends.contains(foldWord(parts.last))) {
    parts.removeLast();
  }
  return parts.join(' ');
}

/// Metin bir bitirme sözcüğüyle mi bitiyor (dinleme bununla sonlanır).
bool endsWithEndWord(String text, [List<String> words = const [...sendWords, ...finishWords]]) {
  final parts = _spaceWords(text);
  return parts.isNotEmpty && {for (final w in words) foldWord(w)}.contains(foldWord(parts.last));
}

const List<String> _onesWords = ['', 'bir', 'iki', 'uc', 'dort', 'bes', 'alti', 'yedi', 'sekiz', 'dokuz'];
const List<String> _tensWords = ['', 'on', 'yirmi', 'otuz', 'kirk', 'elli', 'altmis', 'yetmis', 'seksen', 'doksan'];

/// Söylenen soru numaraları: "beş altı yedi" -> [5, 6, 7]; "yirmi bir, 22 ve otuz" -> [21, 22, 30]; "yüz on iki" -> [112].
List<int> spokenNumbers(String text, [int limit = 300]) {
  final out = <int>[];
  var value = 0;
  var last = '';
  void flush() {
    if (value > 0) out.add(value);
    value = 0;
    last = '';
  }

  for (final raw in _spaceWords(text.replaceAll(',', ' ').replaceAll('.', ' ').replaceAll('-', ' '))) {
    final w = foldWord(raw);
    if (w.isNotEmpty && RegExp(r'^[0-9]+$').hasMatch(w)) {
      flush();
      out.add(int.parse(w));
      continue;
    }
    final one = w.isEmpty ? -1 : _onesWords.indexOf(w);
    final ten = w.isEmpty ? -1 : _tensWords.indexOf(w);
    if (w == 'yuz') {
      if (last == 'one' && value < 10) {
        value *= 100;
        last = 'hundred';
      } else {
        flush();
        value = 100;
        last = 'hundred';
      }
    } else if (ten > 0) {
      if (last == 'one' || last == 'ten') flush();
      value += ten * 10;
      last = 'ten';
    } else if (one > 0) {
      if (last == 'one') flush();
      value += one;
      last = 'one';
    } else {
      flush();
    }
  }
  flush();
  final seen = <int>{};
  return [
    for (final n in out)
      if (n >= 1 && n <= limit && seen.add(n)) n,
  ];
}

/// Sesle okunan soru için kullanıcı mesajı. [english]: aynı sesin İngilizce tanıyıcıdan geçmiş hâli (eski "İngilizce dikte de yap").
String spokenUserText(String question, int expected, {bool hasAudio = false, String english = ''}) {
  final hint = 'İpucu: soru numarası okunmadıysa bu soruyu Soru $expected say. Numara okunduysa sıraya değil okunan numaraya uy.';
  var text = hasAudio
      ? '$hint\n\nBu mesajda soruyu okuyanın ses kaydı var (asıl kaynak). Dikte metni yalnız ipucudur, hatalı olabilir:\n$question'
      : '$hint\n\nOkunan soru (dikte çıktısı):\n$question';
  final second = english.trim();
  if (second.isNotEmpty) {
    text += '\n\nAynı sesin İngilizce tanıyıcıdan geçmiş hâli (İngilizce cümleleri Türkçe metinden daha doğru yazmış olabilir; '
        'Türkçe cümleleri bozuk yazar):\n$second';
  }
  return text;
}

/// Ortak paragraf soruyla birlikte gider.
String withPassage(String question, String passage, List<int> numbers) =>
    'Ortak paragraf (${listText(numbers)} numaralı sorular için ortaktır; soruyu bu paragrafa göre çöz):\n$passage\n\nŞimdi sorulan soru:\n$question';

// ================= Tek soru çekimi (Windows: sk/say.py; eski iPhone Sesli Kontrol: kamera ile çekilen soru) =================
const String sayCaptureSending = 'Soru çekildi. Gönderiliyor.';

String captureStarted(int seconds) => 'Soru çekiliyor. $seconds saniye. Soruyu görüntünün ortasında tutun.';

/// Sesle okutulan ortak paragraf, kamerayla çekilen soruyla birlikte gider.
String passageForCapture(String passage, List<int> numbers) =>
    'Kullanıcı bu paragrafı sesle okuttu; ${listText(numbers)} numaralı sorular için ortaktır. Çekilen soru bu numaralardan biriyse '
    'paragrafa göre çöz, değilse paragrafı yok say.\nOrtak paragraf (dikte metni, hatalı olabilir; fotoğraftaki yazı varsa onu esas al):\n$passage';

// ================= Eski kayıtları silme (Windows: sk/say.py; eski iPhone Sesli Kontrol: Ayarlar > Eski kayıtları sil) =================
/// (anahtar, başlık, geriye doğru süre sn; null: sınırsız)
const List<(String, String, int?)> cleanupWindows = [
  ('1h', 'Son 1 saat', 3600),
  ('6h', 'Son 6 saat', 6 * 3600),
  ('24h', 'Son 24 saat', 24 * 3600),
  ('all', 'Tüm kayıtlar', null),
];
const String sayCleanupBusy = 'Test sürerken kayıtlar silinmez. Önce süren işlemi bitirin ya da durdurun.';

String cleanupQuestion(int count) =>
    count > 0 ? '$count sınav kaydı silinecek (cevaplar, taramalar, okunan sorular). Emin misiniz?' : 'Bu sürede silinecek kayıt yok.';

String cleanupResult(int count) => count > 0 ? '$count sınav kaydı silindi.' : 'Silinecek kayıt yok.';

// ================= Numara düzeltme, seçilen soruyu silme, okunan soruyu iptal (Windows: sk/say.py; eski iPhone: Say.swift) =================
const String sayNothingToEdit = 'Kayıtlı soru yok.';
const String sayAskDeleteNumber = 'Lütfen silinecek sorunun numarasını söyleyin.';
const String sayAskRenumberFrom = 'Lütfen düzeltilecek sorunun numarasını söyleyin.';
const String sayNumberAgain = 'Numarayı anlayamadım, ikinci defa soruyorum. Lütfen numarayı söyleyip Tamam deyin.';
const String sayEditGivenUp = 'Numara alınamadı, işlem iptal edildi. Hiçbir kayıt değiştirilmedi.';
const String sayEditCancelled = 'Tamam, işlem iptal edildi. Hiçbir kayıt değiştirilmedi.';
const String sayRenumberCancelled = 'Tamam, numara değiştirilmedi. Soruyu okuyabilirsiniz.';
const String sayQuestionCancelled = 'Okunan soru silindi. Lütfen soruyu baştan okuyun.';
const List<String> cancelWords = ['soruyu iptal et']; // soru okunurken söylenirse okunan soru gönderilmez
const List<String> skipWords = ['soruyu atla']; // soru okunurken söylenirse okunan soru bırakılır, sıradaki soru okunur
const List<String> passageCancelWords = ['paragrafı iptal et', 'paragrafı sil']; // okunan paragraf vazgeçilir; değilse kayıtlı silinir
const String sayQuestionSkipped = 'Soru atlandı. Sıradaki soruyu okuyabilirsiniz.';
const String sayPassageCancelled = 'Ortak paragraf iptal edildi. Lütfen sonraki soruyu okuyun.';
const String sayStoredPassageCancelled = 'Kayıtlı ortak paragraf silindi. Lütfen sonraki soruyu okuyun.';
const String sayNoPassageToCancel = 'Silinecek ortak paragraf yok. Lütfen sonraki soruyu okuyun.';
const Map<String, String> passageCancelCommands = {'cancel_passage': 'ortak paragrafı iptal et, paragrafı iptal et, paragrafı sil'};

String askRenumberTo(int number) => 'Soru $number. Lütfen bu soruya verdiğiniz yeni numarayı söyleyin.';

String noSuchRecord(int number) => 'Soru $number kayıtlı değil.';

String sameNumber(int number) => 'Yeni numara eski numarayla aynı: $number.';

String confirmRenumber(int old, int next, {required bool overwrite}) {
  final warning = overwrite ? ' Dikkat: şu an kayıtlı olan soru $next silinecek, yerine bu soru geçecek.' : '';
  return 'Soru $old, soru $next olarak değiştirilecek.$warning Onaylıyor musunuz? Evet ya da hayır deyin.';
}

String confirmRenumberAgain(int old, int next) =>
    'Cevap alamadım, ikinci defa soruyorum. Soru $old, soru $next olarak değiştirilsin mi? Evet ya da hayır deyin.';

String questionRenumbered(int old, int next) => '$old olan soru numarası $next olarak değiştirildi. Lütfen sonraki soruyu okuyun.';

String chosenQuestionDeleted(int number) => 'Soru $number kaydı silindi. Lütfen sonraki soruyu okuyun.';

/// Okunan söz hangi vazgeçme sözüyle bitiyor: 'passage' ("paragrafı iptal et"), 'skip' ("soruyu atla"), 'question' ("soruyu iptal et")
/// ya da null.
String? cancelKind(String text) {
  if (_endsWithAny(text, passageCancelWords)) return 'passage';
  if (_endsWithAny(text, skipWords)) return 'skip';
  if (_endsWithAny(text, cancelWords)) return 'question';
  return null;
}

/// Okunan söz bir vazgeçme sözüyle mi bitiyor ("soruyu iptal et", "soruyu atla", "paragrafı iptal et"): kayıt hemen biter.
bool endsWithCancel(String text) => cancelKind(text) != null;

bool _endsWithAny(String text, List<String> phrases) {
  final words = [for (final w in _spaceWords(text)) if (foldWord(w).isNotEmpty) foldWord(w)];
  for (final phrase in phrases) {
    final tail = [for (final w in _spaceWords(phrase)) foldWord(w)];
    if (words.length < tail.length) continue;
    var same = true;
    for (var i = 0; i < tail.length; i++) {
      if (words[words.length - tail.length + i] != tail[i]) same = false;
    }
    if (same) return true;
  }
  return false;
}

/// Kaydın okunan cümlesindeki numarayı değiştirir ("Soru 5, B şıkkı…" -> "Soru 7, B şıkkı…").
String renumberSpoken(String spoken, int next) => spoken.replaceFirst(RegExp(r'^Soru \d+'), 'Soru $next');


// ================= Sesli raporlar ve sesle ayar (eski iPhone Sesli Kontrol: SayReports, SettingCommands) =================
// Cümleler Windows programındaki sk/say.py ile aynıdır; özdeşlik test/rapor_test.dart ile denetlenir.
const int lowMemoryMb = 250; // kalan bellek bunun altındaysa "Bellek az."
const int lowDiskMb = 200; // boş depolama bunun altındaysa "Depolama az."
const int lowVolume = 30; // konuşma sesi bu yüzdenin altındaysa "Çok düşük" denir
const int minVolume = 20; // konuşma sesi en az bu yüzde olabilir
const int volumeStep = 10; // "sesi aç / kıs" adımı (yüzde)
const List<String> reportKinds = [
  'internet', 'microphone', 'headphones', 'sound', 'camera', 'camera_battery', 'battery', 'thermal', 'memory', 'general', //
];
const String sayCameraBatteryUnknown = 'Kameranın şarjı okunamıyor. Bu bilgiyi yalnız Wi-Fi kamera, görüntü verirken gönderir.';

/// Rapor komutları: ad -> söylenişler (Windows'taki REPORT_COMMANDS).
const Map<String, String> reportCommands = {
  'report:internet': 'internet raporu, internet durumu, internet var mı, bağlantı durumu, bağlantı raporu',
  'report:microphone': 'mikrofon durumu, mikrofon raporu, mikrofon çalışıyor mu, beni duyuyor musun',
  'report:headphones': 'kulaklık durumu, kulaklık raporu, kulaklık bağlı mı',
  'report:camera': 'kamera durumu, kamera raporu, kamera ayarları',
  'report:camera_battery': 'kamera pili, kamera şarjı, kameranın pili, kameranın şarjı',
  'report:battery': 'şarj durumu, şarj raporu, şarj kaç, pil durumu, pil raporu, pil kaç',
  'report:thermal': 'ısı durumu, ısı raporu, sıcaklık durumu, ısındı mı',
  'report:memory': 'ram durumu, ram raporu, bellek durumu, bellek raporu, hafıza durumu, depolama durumu',
  'report:general': 'genel rapor, sistem raporu, rapor ver, tüm raporlar, tüm raporları söyle',
  'report:sound': 'ses seviyesi kaç, ses seviyesi, ses durumu, ses raporu',
};

/// Kamera ayarı komutları (Windows'taki SETTING_COMMANDS).
const Map<String, String> settingCommands = {
  'set:quality:1': 'görüntü kalitesini yüksek yap, kaliteyi yüksek yap, görüntü kalitesi yüksek olsun, kaliteyi yükselt',
  'set:quality:0': 'görüntü kalitesini düşük yap, kaliteyi düşük yap, görüntü kalitesi düşük olsun, kaliteyi düşür',
  'set:series_guidance:1': 'toplu çekimde konumlandırmayı aç, konumlandırma desteğini aç',
  'set:series_guidance:0': 'toplu çekimde konumlandırmayı kapat, konumlandırma desteğini kapat',
  'set:preview:1': 'canlı önizlemeyi aç, önizlemeyi aç',
  'set:preview:0': 'canlı önizlemeyi kapat, önizlemeyi kapat',
  'set:guidance_frame:1': 'kadrajı dikey yap, kadraj dikey olsun, kadrajı dikeye al',
  'set:guidance_frame:0': 'kadrajı yatay yap, kadraj yatay olsun, kadrajı yataya al',
  'set:image_orientation:rotate180':
      'görüntüyü ters çevir, görüntüyü yüz seksen derece çevir, görüntü yönünü ters yap, görüntüyü ters yap, görüntüyü tersine çevir',
  'set:image_orientation:right90': 'görüntüyü sağa çevir, görüntüyü sağa döndür, görüntü yönünü sağa çevir, görüntü yönünü sağa yap',
  'set:image_orientation:left90': 'görüntüyü sola çevir, görüntüyü sola döndür, görüntü yönünü sola çevir, görüntü yönünü sola yap',
  'set:image_orientation:normal': 'görüntüyü normal yap, görüntü yönünü normal yap, görüntüyü düz yap, görüntüyü düzelt',
  'set:enhancement:2': 'iyileştirmeyi güçlü yap, iyileştirme güçlü olsun, güçlü iyileştirme',
  'set:enhancement:1': 'iyileştirmeyi hafif yap, iyileştirme hafif olsun, iyileştirmeyi aç, hafif iyileştirme',
  'set:enhancement:0': 'iyileştirmeyi kapat, iyileştirme kapalı olsun, iyileştirme olmasın',
  'set:video:1': 'videoyu gönder, videoyu da gönder, video gönderilsin, videoyu aç, video açık olsun, videoyu kullan',
  'set:video:0': 'videoyu gönderme, videoyu kapat, video gönderilmesin, video kapalı olsun, videoyu kullanma',
};

/// Sesle söylenebilen soru videosu / tek soru çekim süresi (Windows: VIDEO_SECONDS).
const (int, int) videoSecondsRange = (3, 15);

/// {"set:video_seconds:8": "video süresini sekiz saniye yap, …"} (eski: "video süresini beş saniye yap").
Map<String, String> videoSecondsPhrases() {
  final out = <String, String>{};
  for (var n = videoSecondsRange.$2; n >= videoSecondsRange.$1; n--) {
    final name = cardinal(n);
    out['set:video_seconds:$n'] =
        ['video süresini $name saniye yap', 'video süresi $name saniye olsun', 'çekim süresini $name saniye yap'].join(', ');
  }
  return out;
}

String cameraVideoSend(bool on, {required bool already}) {
  if (already) return on ? "Video zaten Gemini'ye gönderiliyor." : "Video zaten Gemini'ye gönderilmiyor.";
  return on ? "Video Gemini'ye de gönderilecek." : "Video Gemini'ye gönderilmeyecek; yalnız fotoğraf gider.";
}

String cameraVideoSeconds(int seconds, {required bool clamped, required bool already}) {
  if (already) return 'Soru videosu zaten sayfa başına $seconds saniye.';
  final note = clamped ? 'Süre ${videoSecondsRange.$1} ile ${videoSecondsRange.$2} saniye arasında olabilir. ' : '';
  return '${note}Soru videosu sayfa başına $seconds saniye yapıldı.';
}

// Deneme çekimi (eski CaptureSay.trial*): bir tarama süresi çekilir; video, PDF ve rapor Deneme klasörüne yazılır, yapay zekaya GİTMEZ
const String sayTrialNotReady = "Deneme çekimi için kamera hazır olmalı. Başlat'tan sonra kamera bağlanınca söyleyin.";
const String sayTrialBusy = 'Deneme çekimi zaten sürüyor.';
const String sayTrialFailed = 'Deneme çekimi yapılamadı.';
const Map<String, String> trialCommands = {
  'trial': 'deneme çekimi, deneme çekimi yap, deneme çekimini başlat, deneme çekimi başlat, deneme çekelim',
};

String trialIntro(int seconds) =>
    "Deneme çekimi başlıyor: $seconds saniye. Hiçbir şey Gemini'ye gönderilmeyecek. Sayfaları gerçek çekimdeki gibi gösterin.";

// ================= Son fotoğraf (eski iPhone: SessionViewModel+LastShot.swift) =================
/// Küçük resmin uzun kenarı (piksel); tam boyutlu fotoğraf bellekte tutulmaz.
const int lastShotSide = 480;

/// Ana ekrandaki "Son fotoğraf" bilgisi: "12:30:05 · fotoğraf 85 KB · 14 kare · video var".
String lastShotLine(String clock, int photoBytes, {int frames = 1, bool video = false}) {
  var info = '$clock · fotoğraf ${photoBytes ~/ 1024} KB';
  if (frames > 1) info += ' · $frames kare';
  if (video) info += ' · video var';
  return info;
}

/// Deneme sonu. [place]: dosyaların yeri (Windows: "bilgisayarda kayıt klasöründeki"; telefon: "telefonda kayıt klasöründeki").
String trialDone(String diagnosis, {String place = 'telefonda kayıt klasöründeki'}) {
  final tail = diagnosis.isEmpty ? 'Yazı yeterince okundu; bu kadrajla çekim yapılabilir.' : diagnosis;
  return 'Deneme bitti. $tail Video, PDF ve rapor $place Deneme klasörüne yazıldı.';
}
const Map<String, String> orientationSpoken = {
  'normal': 'normal',
  'right90': 'doksan derece sağa',
  'left90': 'doksan derece sola',
  'rotate180': 'yüz seksen derece, ters',
};
const Map<int, String> enhancementNames = {0: 'kapalı', 1: 'hafif', 2: 'güçlü'};

String cameraFrame(bool vertical, String orientation, {required bool already}) {
  if (already) return 'Kadraj zaten ${vertical ? 'dikey' : 'yatay'}.';
  return 'Kadraj ${vertical ? 'dikey' : 'yatay'} yapıldı. Görüntü yönü ${orientationSpoken[orientation]}.';
}

String cameraOrientation(String orientation, {required bool already}) =>
    already ? 'Görüntü yönü zaten ${orientationSpoken[orientation]}.' : 'Görüntü yönü ${orientationSpoken[orientation]} yapıldı.';

String cameraOrientationRefused(bool verticalFrame) => verticalFrame
    ? 'Dikey kadrajda görüntü yalnızca doksan derece sağa ya da sola çevrilebilir.'
    : 'Yatay kadrajda görüntü yalnızca normal ya da yüz seksen derece olabilir. Sağa ya da sola çevirmek için önce kadrajı dikey yapın.';

String cameraEnhancement(int level, {required bool already}) {
  final name = enhancementNames[level] ?? 'hafif';
  if (already) return 'Fotoğraf iyileştirme zaten $name.';
  return level == 0 ? 'Fotoğraf iyileştirme kapatıldı.' : 'Fotoğraf iyileştirme $name yapıldı.';
}

/// Ses komutları: "sesi yüzde elli yap" (onar onar), "sesi aç", "sesi kıs" (Windows'taki volume_command_phrases).
Map<String, String> volumeCommandPhrases() {
  final out = <String, String>{};
  for (var n = 100; n > 0; n -= 10) {
    final name = cardinal(n);
    out['volume:$n'] = 'sesi yüzde $name yap, ses seviyesini yüzde $name yap, ses yüzde $name olsun';
  }
  out['volume:100'] = '${out['volume:100']}, sesi sonuna kadar aç, sesi tamamen aç';
  out['volume:up'] = 'sesi aç, sesi artır, sesi yükselt';
  out['volume:down'] = 'sesi kıs, sesi azalt, sesi düşür';
  return out;
}

/// "412 megabayt", "1,9 gigabayt" (bin megabayt ve üstü gigabayt olarak).
String megabytes(int mb) {
  if (mb < 1000) return '${mb < 0 ? 0 : mb} megabayt';
  final tenths = (mb * 20 + 1024) ~/ 2048; // onda bir gigabayta yuvarlanır (yarım yukarı)
  return '${tenths % 10 == 0 ? '${tenths ~/ 10}' : '${tenths ~/ 10},${tenths % 10}'} gigabayt';
}

String _device(bool phone, {bool genitive = false}) =>
    phone ? (genitive ? 'Telefonun' : 'Telefon') : (genitive ? 'Bilgisayarın' : 'Bilgisayar');

/// [network]: ağa bağlı mı; [reachable]: internete gerçekten çıkılıyor mu; [engines]: (firma adı, sunucusuna ulaşılıyor mu).
String reportInternet(bool network, bool reachable, {List<(String, bool)> engines = const [], bool phone = false}) {
  if (!network) return 'İnternet yok. ${_device(phone)} hiçbir ağa bağlı değil.';
  if (!reachable) return 'Ağa bağlısınız ama internete ulaşılamıyor.';
  final buf = StringBuffer('İnternet var.');
  for (final (name, ok) in engines) {
    buf.write(' $name sunucusuna ${ok ? 'ulaşılıyor' : 'ulaşılamıyor'}.');
  }
  return buf.toString();
}

/// [ok]: kulaklık bağlı mı (null: okunamadı); [outputs]: sesin çıktığı cihazların adları.
String reportHeadphones(bool? ok, [List<String> outputs = const []]) {
  final names = outputs.join(', ');
  if (ok == true) return names.isEmpty ? 'Kulaklık bağlı.' : 'Kulaklık bağlı: $names.';
  if (ok == null && names.isEmpty) return 'Ses çıkış cihazı okunamadı.';
  return names.isEmpty ? 'Kulaklık bağlı görünmüyor.' : 'Kulaklık bağlı görünmüyor. Ses şuradan çıkıyor: $names.';
}

String reportMicrophone(bool ok, [List<String> inputs = const []]) {
  final names = inputs.join(', ');
  if (ok) return names.isEmpty ? 'Mikrofon hazır. Sizi duyuyorum.' : 'Mikrofon bağlı: $names. Sizi duyuyorum.';
  return 'Mikrofon şu anda kullanılamıyor. Sesli komutlar çalışmaz; tarama ekrandaki düğmelerle sürdürülebilir.';
}

/// Programın konuşma sesi ve sesin gittiği yer.
String reportSound(int percent, [bool? headphonesOk]) {
  var text = 'Ses seviyesi yüzde $percent.';
  if (percent < lowVolume) text += ' Çok düşük; sesi aç diyebilirsiniz.';
  if (headphonesOk != null) text += headphonesOk ? ' Ses kulaklığa gidiyor.' : ' Ses kulaklığa gitmiyor.';
  return text;
}

String reportBattery(int? percent, {bool charging = false, bool lowPower = false, bool phone = false, bool hasBattery = true}) {
  if (!hasBattery) return 'Bu bilgisayarda pil yok; prize bağlı çalışıyor.';
  if (percent == null) return '${_device(phone, genitive: true)} şarj durumu okunamıyor.';
  var text = '${_device(phone, genitive: true)} şarjı yüzde $percent${charging ? ', şarjda.' : '.'}';
  if (percent <= 20 && !charging) text += ' Şarj düşük; ${phone ? 'telefonu' : 'bilgisayarı'} şarja takın.';
  if (lowPower) text += ' Düşük güç modu açık.';
  return text;
}

/// [level]: 0 normal, 1 biraz ısındı, 2 ısındı, 3 çok sıcak; null: okunamıyor.
String reportThermal(int? level, {bool phone = false}) {
  final name = _device(phone), gen = _device(phone, genitive: true);
  return switch (level) {
    0 => '$gen ısısı normal.',
    1 => '$name biraz ısındı.',
    2 => '$name ısındı ve yavaşlayabilir. Serin bir yere koyun.',
    3 => '$name çok sıcak. Hemen serin bir yere koyun; kapanabilir.',
    _ => '$gen ısısı okunamıyor.',
  };
}

String reportMemory({int? availableMb, int? footprintMb, int? freeDiskMb}) {
  final parts = <String>[];
  if (availableMb != null) {
    parts.add('Kalan bellek yaklaşık ${megabytes(availableMb)}.${availableMb < lowMemoryMb ? ' Bellek az.' : ' Bellek yeterli.'}');
  }
  if (footprintMb != null) parts.add('Program ${megabytes(footprintMb)} kullanıyor.');
  if (freeDiskMb != null) parts.add('Boş depolama ${megabytes(freeDiskMb)}.${freeDiskMb < lowDiskMb ? ' Depolama az.' : ''}');
  return parts.isEmpty ? 'Bellek bilgisi okunamadı.' : parts.join(' ');
}

/// Kamera ve görüntü ayarlarının özeti. [source]: "Wi-Fi kamera", "USB kamera", "PDF dosyası"…
String reportCamera(String source,
    {required bool live,
    required bool highQuality,
    required bool seriesGuidance,
    required int scanSeconds,
    required int captureSeconds,
    required bool preview,
    int pending = 0,
    bool guidance = false,
    Object? battery}) {
  return [
    'Kaynak: $source.',
    live ? 'Kamera bağlı.' : 'Kamera bağlı değil.',
    'Görüntü kalitesi ${highQuality ? 'yüksek' : 'düşük'}.',
    'Sesle konumlandırma ${guidance ? 'açık' : 'kapalı'}. Toplu çekimde sesli konumlandırma desteği ${seriesGuidance ? 'açık' : 'kapalı'}.',
    'Tarama süresi $scanSeconds saniye, tek soru çekimi $captureSeconds saniye.',
    'Canlı önizleme ${preview ? 'açık' : 'kapalı'}.',
    if (pending > 0) '$pending çekim gönderilmeyi bekliyor.',
    if (battery != null) 'Son çekimde ${cameraBatteryPhrase(battery)} görüldü.',
  ].join(' ');
}

/// "Genel rapor": parçalar sırayla söylenir.
String reportGeneral(List<String> parts) => 'Genel rapor. ${parts.where((p) => p.isNotEmpty).join(' ')}';

const String sayVolumeAlreadyMax = 'Ses zaten en yüksek düzeyde. Daha fazlası için cihazın ses tuşlarını kullanın.';

String volumeAlreadyMin(int percent) => 'Ses zaten en düşük sınırda, yüzde $percent. Daha fazla kısılmaz.';

String volumeSame(int percent) => 'Ses zaten yüzde $percent.';

/// [action]: "up" | "down" | "set"; [floored]: istenen değer alt sınırın altındaysa uygulanan alt sınır.
String volumeChanged(int percent, String action, {int? floored}) {
  var text = switch (action) {
    'up' => 'Ses açıldı. Ses seviyesi yüzde $percent.',
    'down' => 'Ses kısıldı. Ses seviyesi yüzde $percent.',
    _ => 'Ses seviyesi yüzde $percent yapıldı.',
  };
  if (floored != null) text = 'Ses en az yüzde $floored olabilir. $text';
  return text;
}

/// (yeni yüzde, söylenecek cümle). [action]: "up" | "down" | 0…100 arası yüzde (int). Değişmiyorsa yeni yüzde eskisiyle aynıdır.
(int, String) volumeTarget(int before, Object action) {
  if (action == 'up') {
    if (before >= 100) return (before, sayVolumeAlreadyMax);
    final target = before + volumeStep > 100 ? 100 : before + volumeStep;
    return (target, volumeChanged(target, 'up'));
  }
  if (action == 'down') {
    if (before <= minVolume) return (before, volumeAlreadyMin(before));
    final target = before - volumeStep < minVolume ? minVolume : before - volumeStep;
    return (target, volumeChanged(target, 'down'));
  }
  final asked = (action as int).clamp(0, 100).toInt();
  final floored = asked < minVolume ? minVolume : null;
  final target = floored ?? asked;
  if (target == before) return (before, volumeSame(before));
  return (target, volumeChanged(target, 'set', floored: floored));
}

const String sayCameraSettingBusy = 'Kamera çalışırken ayar değiştirilemez. Çekim bitince tekrar söyleyin.';

String cameraQuality(bool high, {required bool already}) =>
    already ? 'Görüntü kalitesi zaten ${high ? 'yüksek' : 'düşük'}.' : 'Görüntü kalitesi ${high ? 'yüksek' : 'düşük'} yapıldı.';

String cameraSeriesGuidance(bool on, {required bool already}) {
  if (already) return 'Toplu çekimde sesli konumlandırma zaten ${on ? 'açık' : 'kapalı'}.';
  return on
      ? 'Toplu çekimde sesli konumlandırma açıldı. Çekim sürerken kamera kadrajı sesle tarif edecek.'
      : 'Toplu çekimde sesli konumlandırma kapatıldı. Çekim sırasında sessiz kalınacak.';
}

String cameraPreview(bool on, {required bool already}) {
  if (already) return 'Canlı önizleme zaten ${on ? 'açık' : 'kapalı'}.';
  return on ? 'Canlı önizleme açıldı.' : 'Canlı önizleme kapatıldı. Pil tasarrufu için ekranda görüntü görünmez.';
}


// ================= Cevapsız kalan (gönderilemeyen) tarama: saklanır ve yeniden gönderilir =================
const int pendingSendAttempts = 3; // bir tarama en çok bu kadar kez başarısız olur; sonra bu testte kendiliğinden denenmez
const String sayCameraPendingSending = 'İnternet bağlantısı tekrar kuruldu, dosya gönderimi yapılıyor, lütfen biraz bekleyiniz.';
const String sayCameraPendingDone =
    'Bekleyen tüm dosyalar yapay zekaya gönderildi ve cevapları alındı. Canlı sorulara devam edebilirsiniz.';
const String sayCameraPendingParked = 'Önceki tarama birkaç kez gönderilemedi. Klasörde duruyor; bu testte kendiliğinden denenmeyecek. '
    'Göndermek için bekleyenleri gönder deyin.';
const String sayNothingPending = 'Gönderilmeyi bekleyen tarama yok.';
const String sayAutoResending = 'Evrak gösterilmedi. Önceki tarama yapay zekaya yeniden gönderiliyor.';
const Map<String, String> resendCommands = {
  'resend': 'bekleyenleri gönder, bekleyen taramaları gönder, taramayı yeniden gönder, yeniden gönder',
};

String scanSaved(int waiting) => 'Tarama saklandı. Şu an $waiting bekleyen tarama var; internet gelince eskiden yeniye sırayla gönderilecek. '
    'Sıradaki soruya geçebilirsiniz.';

String pendingSending(int count) => 'Bekleyen $count tarama gönderiliyor, lütfen biraz bekleyiniz.';

String pendingLeft(int count) => '$count tarama yine gönderilemedi; klasörde bekliyor.';

String autoGapResend(int seconds) => 'Önceki tarama cevapsız kaldı. Yeni tarama için $seconds saniye içinde evrakı kameraya gösterin; '
    'göstermezseniz önceki tarama yapay zekaya yeniden gönderilecek.';

// ================= Kadraj: beklenen soru görülmüyorsa nedeni, kadraj kontrolü ve sesle konumlandırma =================
const Map<String, String> cutText = {
  'options_below':
      'Sorunun başı görünüyor ama şıkları kadrajın altında kalıyor. Kamerayı biraz aşağı kaydırın ya da sayfadan uzaklaştırın.',
  'head_above':
      'Şıklar görünüyor ama sorunun başı kadrajın üstünde kalıyor. Kamerayı biraz yukarı kaydırın ya da sayfadan uzaklaştırın.',
  'between': 'Kamera iki sorunun arasında: üstteki sorunun şıkları ve alttaki sorunun başı görünüyor. '
      'Bir soruyu numarasıyla ve şıklarıyla kadraja alın.',
};
const int troubleLooks = 3; // aynı neden art arda bu kadar bakışta görülürse söylenir
const int troubleLimit = 3; // bir beklemede en çok bu kadar kez söylenir
const String sayViewGood = 'Kadraj iyi: yazı net okunuyor. Başlayabilirsiniz.';
const String sayViewTextOnly = 'Yazı okunuyor ama soru numarası ve şıklar görünmüyor; kamerayı soruların üzerine getirin.';
const String sayViewNoText = 'Yazı okunamıyor; sayfa kadrajda değil ya da yazı çok küçük. Sayfayı kadraja alın.';
const String sayViewNoOcr = 'Yazı tanıma çalışmadı, kadraj değerlendirilemedi.';
const String sayViewNoFrames = 'Kameradan görüntü gelmiyor.';
const Map<String, String> framingCommands = {
  'view_check': 'kadraj kontrolü, kadrajı kontrol et, kadraj nasıl, kadraj iyi mi',
  'set:guidance:1': 'sesle konumlandırmayı aç, konumlandırmayı aç, yönlendirmeyi aç',
  'set:guidance:0': 'sesle konumlandırmayı kapat, konumlandırmayı kapat, yönlendirmeyi kapat',
};

/// Sınamada kısaltılabilen süreler (Windows: TROUBLE_EVERY, POSITION_SECONDS).
class FramingTiming {
  static double troubleEvery = 20.0; // iki neden söyleyişi arasında en az bu kadar süre geçer (sn)
  static double positionSeconds = 30.0; // tek soru konumlandırması en çok bu kadar sürer; dolunca kadrajda ne varsa çekilir
}

/// Beklenen soru görülmüyorsa söylenecek neden (eski QuestionSight.trouble): önce kareyi kullanılmaz kılan kusur, sonra yarım görünen soru,
/// en son kadraj ipucu. "Kadrajda yazı yok" ve "hareket bulanıklığı" söylenmez ([quietNoText] false ise yazı yok söylenir).
(String, String)? sightTrouble(String? issue, String? cut, {bool quietNoText = true}) {
  if (issue == 'motion' || (issue == 'no_text' && quietNoText)) return null;
  if (issue != null && gd.faults.contains(issue)) return (issue, gd.issueSentence(issue));
  if (cut != null && cutText.containsKey(cut)) return (cut, cutText[cut]!);
  if (issue != null && gd.issueWhat.containsKey(issue)) return (issue, gd.issueSentence(issue));
  return null;
}

bool shouldSayTrouble(int sameLooks, int said, [double? sinceLast]) {
  if (sameLooks < troubleLooks || said >= troubleLimit) return false;
  return sinceLast == null || sinceLast >= FramingTiming.troubleEvery;
}

const String sayViewBlurry = 'Görüntü bulanık; kamera sayfaya çok yakın olabilir. Biraz uzaklaşın.';
const int viewMinChars = 25;
const double viewBlurrySharpness = 60.0;

/// "Kadraj kontrolü"nün cümlesi (eski ViewCheck.spoken; Windows: say.view_verdict). [seen]: bakış yapılabildi mi (yazı tanıma yoksa false).
String viewVerdict(bool live,
    {required bool seen, int chars = 0, bool question = false, double? sharpness, String? framing, bool correction = false}) {
  if (!live) return sayViewNoFrames;
  if (!seen) return sayViewNoOcr;
  final readable = chars >= viewMinChars;
  final String verdict;
  if (readable) {
    verdict = question ? sayViewGood : sayViewTextOnly;
  } else if (sharpness != null && sharpness < viewBlurrySharpness) {
    verdict = sayViewBlurry;
  } else {
    verdict = sayViewNoText;
  }
  if (framing != null && framing.isNotEmpty && readable) return correction ? framing : '$framing $verdict';
  return verdict;
}

String cameraGuidance(bool on, {required bool already}) {
  if (already) return 'Sesle konumlandırma zaten ${on ? 'açık' : 'kapalı'}.';
  return on
      ? 'Sesle konumlandırma açıldı. Toplu çekimde de kamera sizi sesle yönlendirecek.'
      : 'Sesle konumlandırma kapatıldı. Kamera sizi yönlendirmeyecek.';
}

// ================= Kamera pili (eski iPhone Sesli Kontrol: CameraBattery). Değer: 'charging' | 0…4 =================
String cameraBatteryShort(Object level) {
  if (level == 'charging') return 'Kamera şarjda';
  final n = level as int;
  return 'Kamera pili ≈ %${n * 20}–${n * 20 + 20}';
}

String cameraBatteryPhrase(Object level) {
  if (level == 'charging') return 'kamera şarjda';
  final n = level as int;
  if (n >= 4) return "kamera şarjı tahminen yüzde 80'in üzerinde";
  if (n == 0) return "kamera şarjı tahminen yüzde 20'nin altında, kapanabilir";
  return 'kamera şarjı tahminen yüzde ${n * 20} ile ${n * 20 + 20} arasında';
}

String cameraBatteryLow(int level) => level <= 0
    ? "Kamera şarjı tahminen yüzde 20'nin altında, kapanabilir. Kamerayı şarja takın."
    : 'Kamera şarjı tahminen yüzde 20 ile 40 arasında, düşük. Kamerayı şarja takın.';

String reportCameraBattery(Object? level) {
  if (level == null) return sayCameraBatteryUnknown;
  final phrase = cameraBatteryPhrase(level);
  return '${phrase[0].toUpperCase()}${phrase.substring(1)}.';
}

// ================= Kamerayla ortak paragraf =================
const int passagePages = 3; // paragraf çekiminden saklanan en net kare sayısı
const String sayPassageTakenCamera =
    'Paragrafın fotoğrafı alındı. Bu paragraf hangi sorular için? Soru numaralarını söyleyip Tamam deyin.';
const Map<String, String> passageCaptureCommands = {'capture_passage': 'ortak paragrafı çek, paragrafı çek, paragraf çek'};

String passageCaptureStarted(int seconds) => 'Ortak paragraf çekiliyor. Paragrafı $seconds saniye görüntünün ortasında tutun.';

String passagePagesForCapture(int pages, List<int> numbers) =>
    "PDF'in ilk $pages sayfası kamerayla çekilen ortak paragraftır; ${listText(numbers)} numaralı sorular için ortaktır. Çekilen soru bu "
    'numaralardan biriyse paragrafa göre çöz, değilse paragrafı yok say. Çekilen soru sonraki sayfalardadır.';

String withPassagePages(String question, List<int> numbers) =>
    'Ekteki görüntüler kamerayla çekilen ortak paragraftır (${listText(numbers)} numaralı sorular için ortaktır; soruyu bu paragrafa göre çöz).'
    '\n\nŞimdi sorulan soru:\n$question';

// ================= Okunan sorunun numarası (Windows: sk/say.py; eski iPhone Sesli Kontrol: SpokenNumber, Say.askNumber…) =================
// Numara, dikte metninin başından çıkarılır: "soru 7", "soru numarası 12", "7. soru", "yedinci soru", "on ikinci soru", "soru yirmi beş".
// Metnin ortasındaki sayılara (şıklar, "3 kişi" gibi) bakılmaz. Numara okunmadıysa (ayar açıkken) numara sorulur.
const String sayAskNumber = 'Lütfen okuduğunuz sorunun numarasını söyleyin.';
const String sayAskNumberAgain =
    'Soru numarasını duyamadım, ikinci defa soruyorum. Lütfen sorunun numarasını söyleyin. Numarayı bilmiyorsanız sıradaki deyin, '
    'sıradaki numara verilir.';
const int numberAttempts = 3; // numara en çok üç kez sorulur; alınamazsa soru numarasız gider
const int maxQuestionNumber = 100; // tanıyıcı "beş"i "570" yazabilir: bunun üstü soru numarası sayılmaz
const int _headWords = 5;

String askNumberAgainInSection(int questions) =>
    "Soru numarasını anlayamadım, ikinci defa soruyorum. Bu bölümde 1'den $questions'e kadar soru var. Lütfen sorunun numarasını söyleyin. "
    'Numarayı bilmiyorsanız sıradaki deyin, sıradaki numara verilir.';


/// Sonradan söylenen numara sorunun başına yazılır.
String numberedQuestion(String question, int number) => 'Soru $number. $question';

const Map<String, int> _snUnits = {'bir': 1, 'iki': 2, 'uc': 3, 'dort': 4, 'bes': 5, 'alti': 6, 'yedi': 7, 'sekiz': 8, 'dokuz': 9};
const Map<String, int> _snUnitOrd = {
  'birinci': 1, 'ikinci': 2, 'ucuncu': 3, 'dorduncu': 4, 'besinci': 5, 'altinci': 6, 'yedinci': 7, 'sekizinci': 8, 'dokuzuncu': 9,
};
const Map<String, int> _snTens = {'on': 10, 'yirmi': 20, 'otuz': 30, 'kirk': 40, 'elli': 50, 'altmis': 60, 'yetmis': 70, 'seksen': 80, 'doksan': 90};
const Map<String, int> _snTenOrd = {
  'onuncu': 10, 'yirminci': 20, 'otuzuncu': 30, 'kirkinci': 40, 'ellinci': 50, 'altmisinci': 60, 'yetmisinci': 70, 'sekseninci': 80,
  'doksaninci': 90,
};
const Set<String> _snFillers = {'numarasi', 'numara', 'no', 'nu', 'numarali'};
const Set<String> _snDigitSuffixes = {'inci', 'nci', 'uncu', 'ncu'};
const Set<String> _snReplyFillers = {
  'soru', 'sorusu', 'sorunun', 'sorular', 'sorulari', 'numarasi', 'numara', 'no', 'nu', 'numarali', 'sayisi', 'cevapla', 'gonder', 'tamam', 'evet',
};
const Set<String> _snSequence = {'siradaki', 'sirada', 'gec', 'atla', 'numarasiz'};
const Set<String> _snRangeLinks = {'ile', 'ten', 'tan', 'den', 'dan', 'e', 'a', 'ye', 'ya', 'ila', 've'};
const Set<String> _snRangeEnds = {'arasi', 'arasinda', 'kadar'};
const List<String> _snCaseSuffixes = ['ten', 'tan', 'den', 'dan', 'ye', 'ya', 'e', 'a'];
final List<String> _snWords = [..._snUnits.keys, ..._snUnitOrd.keys, ..._snTens.keys, ..._snTenOrd.keys, 'yuz', 'yuzuncu'];
final Set<String> _snProtected = {
  ..._snReplyFillers, ..._snSequence, ..._snRangeLinks, ..._snRangeEnds, ..._snDigitSuffixes, 'soru', 'ortak', 'paragraf',
};

/// Yakın seslerin ortak anahtarı: p/b, t/d, k/g, s/z.
String spokenKey(String word) =>
    word.split('').map((c) => const {'p': 'b', 't': 'd', 'k': 'g', 's': 'z'}[c] ?? c).join();

/// Tek harf ekleme, silme, değiştirme ya da bitişik iki harfin yer değiştirmesiyle birbirine dönüşüyor mu.
bool withinOneEdit(String a, String b) {
  if (a == b) return true;
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  String tail(String s, int from) => from >= s.length ? '' : s.substring(from);
  if (a.length == b.length) {
    if (tail(a, i + 1) == tail(b, i + 1)) return true;
    return i + 1 < a.length && a[i] == b[i + 1] && a[i + 1] == b[i] && tail(a, i + 2) == tail(b, i + 2);
  }
  final long = a.length > b.length ? a : b, short = a.length > b.length ? b : a;
  return tail(long, i + 1) == tail(short, i);
}

/// Sözcük sözlükte var mı: aynen, aynı sesle ya da (anahtarı beş harften uzunsa) tek harf farkla.
bool spokenMatches(String word, Set<String> vocabulary) {
  if (vocabulary.contains(word)) return true;
  final k = spokenKey(word);
  for (final entry in vocabulary) {
    final ke = spokenKey(entry);
    if (ke == k || (k.length >= 5 && ke.length >= 5 && withinOneEdit(k, ke))) return true;
  }
  return false;
}

final Map<String, String> _snPhonetic = {for (final w in _snWords) spokenKey(w): w};

/// Küçük harf, Türkçe harfler sadeleştirilmiş, noktalama atılmış sözcükler.
List<String> spokenTokens(String text) {
  final low = text.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
  final b = StringBuffer();
  for (final r in low.runes) {
    final ch = String.fromCharCode(r);
    b.write(_foldMap[ch] ?? ch);
  }
  return [for (final t in b.toString().split(RegExp(r'[^0-9a-z]+'))) if (t.isNotEmpty) t];
}

bool _isDigits(String w) => w.isNotEmpty && RegExp(r'^[0-9]+$').hasMatch(w);

String _snCanonical(String word) {
  if (_isDigits(word) || _snProtected.contains(word) || _snWords.contains(word)) return word;
  final key = spokenKey(word);
  final exact = _snPhonetic[key];
  if (exact != null) return exact;
  if (key.length < 5) return word;
  final near = [for (final e in _snPhonetic.entries) if (e.key.length >= 5 && withinOneEdit(key, e.key)) e.value];
  return near.length == 1 ? near.first : word;
}

bool _snIsNumber(String w) =>
    _snUnits.containsKey(w) || _snTens.containsKey(w) || _snUnitOrd.containsKey(w) || _snTenOrd.containsKey(w) || w == 'yuz';

/// Sayı sözcüğünün yakın sesli yazımı düzeltilmiş ve hâl eki atılmış hâli; sayı değilse sözcük olduğu gibi.
String numberWord(String word) {
  final direct = _snCanonical(word);
  if (_snIsNumber(direct)) return direct;
  for (final suffix in _snCaseSuffixes) {
    if (word.endsWith(suffix)) {
      final stem = _snCanonical(word.substring(0, word.length - suffix.length));
      if (_snUnits.containsKey(stem) || _snTens.containsKey(stem)) return stem;
    }
  }
  return word;
}

/// Sözcük dizisinin başındaki sayı: (değer, tüketilen sözcük, sıra sayısı / rakamla mı bitti) ya da null.
(int, int, bool)? _snParse(List<String> words) {
  if (words.isEmpty) return null;
  final first = words.first;
  if (_isDigits(first) && first.length <= 3) {
    final digits = int.parse(first);
    if (digits < 1) return null;
    final suffix = words.length > 1 && _snDigitSuffixes.contains(words[1]);
    return (digits, suffix ? 2 : 1, true);
  }
  var value = 0, i = 0;
  if (first == 'yuzuncu') return (100, 1, true);
  if (first == 'yuz') {
    value = 100;
    i = 1;
  } else if (_snUnits.containsKey(first) && words.length > 1 && words[1] == 'yuz') {
    value = _snUnits[first]! * 100;
    i = 2;
  }
  if (i < words.length) {
    if (_snTens.containsKey(words[i])) {
      value += _snTens[words[i]]!;
      i++;
    } else if (_snTenOrd.containsKey(words[i])) {
      return (value + _snTenOrd[words[i]]!, i + 1, true);
    }
  }
  if (i < words.length) {
    if (_snUnits.containsKey(words[i])) {
      value += _snUnits[words[i]]!;
      i++;
    } else if (_snUnitOrd.containsKey(words[i])) {
      return (value + _snUnitOrd[words[i]]!, i + 1, true);
    }
  }
  if (i == 0 || value <= 0) return null;
  return (value, i, false);
}

int _snCap(int limit) => limit > 0 && limit < maxQuestionNumber ? limit : maxQuestionNumber;

/// Dikte metninin başında okunan soru numarası ("soru 7", "yedinci soru"); yoksa ya da makul değilse null.
int? questionNumberIn(String text, [int limit = maxQuestionNumber]) {
  final tokens = spokenTokens(text);
  final words = [for (var k = 0; k < tokens.length; k++) k < _headWords + 4 ? numberWord(tokens[k]) : tokens[k]];
  int? value;
  for (var index = 0; index < words.length && index < _headWords; index++) {
    if (words[index] != 'soru') continue;
    if (index > 0) {
      final last = index - 1 < 1 ? index - 1 : 1;
      for (var start = 0; start <= last; start++) {
        final part = words.sublist(start, index);
        final parsed = _snParse(part);
        if (parsed != null && parsed.$3 && parsed.$2 == part.length) {
          value = parsed.$1;
          break;
        }
      }
    }
    if (value == null) {
      var start = index + 1, skipped = 0;
      while (start < words.length && skipped < 2 && _snFillers.contains(words[start])) {
        start++;
        skipped++;
      }
      if (start < words.length) value = _snParse(words.sublist(start))?.$1;
    }
    if (value != null) break;
  }
  if (value == null || value < 1 || value > _snCap(limit)) return null;
  return value;
}

/// "Numarayı söyleyin" yanıtı: kısa bir cümledeki tek numara ("yedi", "soru yedi", "yedinci soru"); uzun metinde null.
int? standaloneNumber(String text, [int limit = maxQuestionNumber]) {
  final words = [for (final w in spokenTokens(text)) if (!_snReplyFillers.contains(w)) numberWord(w)];
  if (words.isEmpty || words.length > 4) return null;
  final parsed = _snParse(words);
  if (parsed == null || parsed.$2 != words.length) return null;
  if (parsed.$1 < 1 || parsed.$1 > _snCap(limit)) return null;
  return parsed.$1;
}

/// Yanıt "sıradaki numarayı ver" mi ("sıradaki", "geç", "atla").
bool wantsSequence(String text) {
  final words = spokenTokens(text);
  return words.isNotEmpty && words.length <= 4 && words.any((w) => spokenMatches(w, _snSequence));
}

/// Numara beklenirken duyulan söz: numara, "sıradaki" (beklenen numara) ya da null (anlaşılmadı).
int? numberReply(String text, int limit, int expected) => standaloneNumber(text, limit) ?? (wantsSequence(text) ? expected : null);

// ================= "Son cümleyi sil", kesintiden sonra akıllı devam (eski Say.lastSentenceDeleted, continuePartial) =================
const String sayNothingToDelete = 'Silinecek cümle yok.';
const List<String> deleteSentenceWords = [
  'son cümleyi sil', 'son cümleyi silin', 'son cümleyi iptal et', 'son cümleyi temizle', 'son cümleyi unut', 'son söylediğimi sil',
  'son sözü sil', 'son kısmı sil', 'az önce söylediğimi sil',
];
const int partialMinWords = 4;
const int lastSentenceWords = 14;

String lastSentenceDeleted(List<String> removed, {required bool remaining}) {
  final shown = removed.take(8).join(' ') + (removed.length > 8 ? ' ve devamı' : '');
  return 'Son cümle silindi: $shown. ${remaining ? 'Soruyu okumaya devam edebilirsiniz.' : 'Soru metni boş kaldı, baştan okuyabilirsiniz.'}';
}

/// Söz "son cümleyi sil" (ya da benzeri) ile mi bitiyor.
bool endsWithDelete(String text) => _endsWithAny(text, deleteSentenceWords);

/// Sözün sonundaki "son cümleyi sil" ifadesi atılır.
String stripDelete(String text) {
  final words = _spaceWords(text);
  final folded = [for (final w in words) foldWord(w)];
  final phrases = [...deleteSentenceWords]..sort((a, b) => _spaceWords(b).length.compareTo(_spaceWords(a).length));
  for (final phrase in phrases) {
    final tail = [for (final w in _spaceWords(phrase)) foldWord(w)];
    if (folded.length < tail.length) continue;
    var same = true;
    for (var i = 0; i < tail.length; i++) {
      if (folded[folded.length - tail.length + i] != tail[i]) same = false;
    }
    if (same) return words.sublist(0, words.length - tail.length).join(' ').trim();
  }
  return text.trim();
}

/// Söz parçalarından ("son cümleyi sil" ile biten sonuncusu dahil) son söz silinir. Komut cümlenin ardından duraksamadan söylendiyse o
/// söz, ayrı söylendiyse bir önceki söz silinir. Dönüş: (kalan parça sayısı, söylenecek cümle).
(int, String) deleteLastSentence(List<String> parts) {
  final last = parts.isEmpty ? <String>[] : _spaceWords(stripDelete(parts.last));
  List<String> removed;
  int keep;
  if (last.isNotEmpty) {
    removed = last;
    keep = parts.length - 1;
  } else if (parts.length >= 2 && _spaceWords(parts[parts.length - 2]).isNotEmpty) {
    removed = _spaceWords(parts[parts.length - 2]);
    keep = parts.length - 2;
  } else {
    return (parts.isEmpty ? 0 : parts.length - 1, sayNothingToDelete);
  }
  final remaining = parts.take(keep).any((p) => _spaceWords(p).isNotEmpty);
  return (keep, lastSentenceDeleted(removed, remaining: remaining));
}

/// Okunan metnin son cümlesi (en çok 14 sözcük).
String lastSentence(String text) {
  var body = text.trim();
  while (body.isNotEmpty && '.?!… \t\n'.contains(body[body.length - 1])) {
    body = body.substring(0, body.length - 1);
  }
  if (body.isEmpty) return '';
  var start = 0;
  for (var index = body.length - 2; index >= 0; index--) {
    if ('.?!…'.contains(body[index]) && RegExp(r'\s').hasMatch(body[index + 1])) {
      start = index + 1;
      break;
    }
  }
  var words = _spaceWords(body.substring(start));
  if (words.length < 3 && start > 0) words = _spaceWords(body);
  return words.sublist(words.length > lastSentenceWords ? words.length - lastSentenceWords : 0).join(' ');
}

/// "üçüncü soruda" (sıra sayısı sözcüğü olmayanlar: "250 numaralı soruda").
String ordinalInQuestion(int n) {
  if (n >= 1 && n <= 100) return '${ordinal(n)} soruda';
  if (n >= 101 && n <= 199) return 'yüz ${ordinal(n - 100)} soruda';
  return '$n numaralı soruda';
}

/// Okuma yarıda kesildi (mikrofon / bağlantı): en son okunan cümle söylenir, kullanıcı oradan devam eder.
String continuePartial({required bool passage, int? number, required String sentence}) {
  var text = 'Bağlantı yeniden onarıldı. ';
  if (passage) {
    if (sentence.isEmpty) return '${text}Ortak paragraf kipindesiniz. Paragrafı okuyun, bitirince tamam deyin.';
    return '${text}Ortak paragrafta en son şu cümleyi okudunuz: $sentence. Buradan devam edebilirsiniz; bitirince tamam deyin.';
  }
  text += number != null ? 'En son ${ordinalInQuestion(number)} şu cümleyi okudunuz: $sentence. ' : 'En son şu cümleyi okudunuz: $sentence. ';
  return '${text}Buradan devam edebilirsiniz.';
}

// ================= Nöbetçi: internet ve kamera (Windows: sk/say.py; eski Say.networkLost, recovered, cameraWatching, cameraBack) =================
const String sayNetworkLost = 'İnternet bağlantısı yok. Bağlantı gelince haber vereceğim.';
const String sayRecovered = 'Bağlantı sorunu giderildi ve sistem yeniden hazır. Lütfen en son kaldığın soruyu tekrar oku.';
const String sayRecoveredShort = 'Hazır. Son soruyu tekrar oku.';
const String sayCameraStillDown = 'Kamera hâlâ kapalı, sesle devam ediyoruz.';

String cameraWatching([int minutes = 5]) =>
    'Kameraya beş denemede ulaşılamadı; sesle devam ediyoruz. Kamerayı $minutes dakikada bir kontrol edeceğim, düzelirse haber vereceğim.';

String cameraBack(int seconds) {
  final minutes = seconds ~/ 60, rest = seconds % 60;
  final parts = <String>[
    if (minutes > 0) '$minutes dakika',
    if (rest > 0 || minutes == 0) '$rest saniye',
  ];
  return 'Kameraya ${parts.join(' ')} boyunca ulaşılamıyordu. Şu an itibarıyla düzeldi ve kamera kullanılabiliyor.';
}
