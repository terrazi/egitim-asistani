// BU DOSYA ÜRETİLMİŞTİR (tools/say_sinama_uret.py); elle değiştirmeyin.
import 'package:egitim_asistani/sinav/exam_commands.dart';
import 'package:egitim_asistani/sinav/exam_say.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cümle sabitleri Windows programıyla aynı', () {
    expect(sayQuestionSent, "Soru başarıyla alınıp yapay zekaya gönderildi, cevap bekleniyor.");
    expect(sayStillWaiting, "Cevap bekleniyor.");
    expect(sayGapChecking, "Sistem kontrol ediliyor, lütfen bekleyin.");
    expect(sayGapCameraConnect, "Kameraya bağlanılıyor, lütfen bekleyin.");
    expect(sayConfirmEnd, "Testi bitirmek istiyor musunuz? Bitirmek için evet, devam etmek için hayır deyin.");
    expect(sayConfirmEndAgain, "Cevap alamadım, ikinci defa soruyorum. Testi bitirmek için evet, devam etmek için hayır deyin.");
    expect(sayEndCancelled, "Tamam, test devam ediyor.");
    expect(sayStartingNew, "Yeni sınav başladı.");
    expect(sayReviewStopped, "Cevaplar okunamadı.");
    expect(sayReviewMenu, "Ne yapmak istersiniz? Teste kaldığınız yerden devam etmek için Devam, cevapları yeniden dinlemek için Tekrar, testi tamamlamak için Bitir deyin.");
    expect(sayReviewMenuAgain, "Cevap alamadım, ikinci defa soruyorum. Devam, Tekrar ya da Bitir deyin.");
    expect(sayReviewNoAnswer, "Yanıt alınamadı.");
    expect(sayReviewBack, "Teste devam ediyoruz.");
    expect(sayNothingToReplay, "Tekrarlanacak cevap yok.");
    expect(sayNothingToRepeat, "Tekrar edilecek bir şey yok.");
    expect(sayCommandNotUnderstood, "Komutu anlayamadım. Lütfen komutu bir kez daha söyleyin.");
    expect(sayNoSections, "Bu sınavda bölüm tanımlı değil. Bölümleri Ayarlar ekranından açabilirsiniz.");
    expect(sayConfirmSectionEnd, "Bölümü tamamlamak istiyor musunuz? Tamamlamak için evet, devam etmek için hayır deyin.");
    expect(sayConfirmSectionEndAgain, "Cevap alamadım, ikinci defa soruyorum. Bölümü tamamlamak için evet, devam etmek için hayır deyin.");
    expect(saySectionEndCancelled, "Tamam, bölüm devam ediyor.");
    expect(sayReviewMenuSection, "Ne yapmak istersiniz? Bölümde kaldığınız yerden devam etmek için Devam, cevapları yeniden dinlemek için Tekrar, bölümü tamamlamak için Bitir deyin.");
    expect(sayNextSectionDefault, "Cevap alamadım. Yeni bölüme geçiyorum.");
    expect(sayAllSectionsDone, "Bütün bölümler tamamlandı.");
    expect(saySectionFolderFailed, "Yeni bölümün klasörü açılamadı. Test tamamlanıyor.");
    expect(sayHelpText, "Komutlar: Taramayı başlat. Otomatik başlat. Durdur. PDF gönder. Tekrar oku. Cevapları tekrarla. Son cevabı tekrarla. Beşinci sorunun cevabını tekrarla. Cevapsız soruları söyle. Bölümü tamamla. Testi bitir. Yeni test. Durum. Genel rapor. Sesi aç. Sesi kıs. Söylediğimi duymadıysanız bir daha söyle deyin.");
    expect(reminderLimit, 2);
    expect(menuWait.inSeconds, 10);
    expect(stillWaitingEvery.inSeconds, 15);
    expect(maxQuestion, 100);
    expect(sectionSlots, 4);
  });

  test('sayı sözcükleri aynı', () {
    expect([for (var n = 0; n <= 101; n++) cardinal(n)], ["0", "bir", "iki", "üç", "dört", "beş", "altı", "yedi", "sekiz", "dokuz", "on", "on bir", "on iki", "on üç", "on dört", "on beş", "on altı", "on yedi", "on sekiz", "on dokuz", "yirmi", "yirmi bir", "yirmi iki", "yirmi üç", "yirmi dört", "yirmi beş", "yirmi altı", "yirmi yedi", "yirmi sekiz", "yirmi dokuz", "otuz", "otuz bir", "otuz iki", "otuz üç", "otuz dört", "otuz beş", "otuz altı", "otuz yedi", "otuz sekiz", "otuz dokuz", "kırk", "kırk bir", "kırk iki", "kırk üç", "kırk dört", "kırk beş", "kırk altı", "kırk yedi", "kırk sekiz", "kırk dokuz", "elli", "elli bir", "elli iki", "elli üç", "elli dört", "elli beş", "elli altı", "elli yedi", "elli sekiz", "elli dokuz", "altmış", "altmış bir", "altmış iki", "altmış üç", "altmış dört", "altmış beş", "altmış altı", "altmış yedi", "altmış sekiz", "altmış dokuz", "yetmiş", "yetmiş bir", "yetmiş iki", "yetmiş üç", "yetmiş dört", "yetmiş beş", "yetmiş altı", "yetmiş yedi", "yetmiş sekiz", "yetmiş dokuz", "seksen", "seksen bir", "seksen iki", "seksen üç", "seksen dört", "seksen beş", "seksen altı", "seksen yedi", "seksen sekiz", "seksen dokuz", "doksan", "doksan bir", "doksan iki", "doksan üç", "doksan dört", "doksan beş", "doksan altı", "doksan yedi", "doksan sekiz", "doksan dokuz", "yüz", "101"]);
    expect([for (var n = 0; n <= 101; n++) ordinal(n)], ["0.", "birinci", "ikinci", "üçüncü", "dördüncü", "beşinci", "altıncı", "yedinci", "sekizinci", "dokuzuncu", "onuncu", "on birinci", "on ikinci", "on üçüncü", "on dördüncü", "on beşinci", "on altıncı", "on yedinci", "on sekizinci", "on dokuzuncu", "yirminci", "yirmi birinci", "yirmi ikinci", "yirmi üçüncü", "yirmi dördüncü", "yirmi beşinci", "yirmi altıncı", "yirmi yedinci", "yirmi sekizinci", "yirmi dokuzuncu", "otuzuncu", "otuz birinci", "otuz ikinci", "otuz üçüncü", "otuz dördüncü", "otuz beşinci", "otuz altıncı", "otuz yedinci", "otuz sekizinci", "otuz dokuzuncu", "kırkıncı", "kırk birinci", "kırk ikinci", "kırk üçüncü", "kırk dördüncü", "kırk beşinci", "kırk altıncı", "kırk yedinci", "kırk sekizinci", "kırk dokuzuncu", "ellinci", "elli birinci", "elli ikinci", "elli üçüncü", "elli dördüncü", "elli beşinci", "elli altıncı", "elli yedinci", "elli sekizinci", "elli dokuzuncu", "altmışıncı", "altmış birinci", "altmış ikinci", "altmış üçüncü", "altmış dördüncü", "altmış beşinci", "altmış altıncı", "altmış yedinci", "altmış sekizinci", "altmış dokuzuncu", "yetmişinci", "yetmiş birinci", "yetmiş ikinci", "yetmiş üçüncü", "yetmiş dördüncü", "yetmiş beşinci", "yetmiş altıncı", "yetmiş yedinci", "yetmiş sekizinci", "yetmiş dokuzuncu", "sekseninci", "seksen birinci", "seksen ikinci", "seksen üçüncü", "seksen dördüncü", "seksen beşinci", "seksen altıncı", "seksen yedinci", "seksen sekizinci", "seksen dokuzuncu", "doksanıncı", "doksan birinci", "doksan ikinci", "doksan üçüncü", "doksan dördüncü", "doksan beşinci", "doksan altıncı", "doksan yedinci", "doksan sekizinci", "doksan dokuzuncu", "yüzüncü", "101."]);
    expect([for (var n = 1; n <= 100; n++) ordinalCapital(n)], ["Birinci", "İkinci", "Üçüncü", "Dördüncü", "Beşinci", "Altıncı", "Yedinci", "Sekizinci", "Dokuzuncu", "Onuncu", "On birinci", "On ikinci", "On üçüncü", "On dördüncü", "On beşinci", "On altıncı", "On yedinci", "On sekizinci", "On dokuzuncu", "Yirminci", "Yirmi birinci", "Yirmi ikinci", "Yirmi üçüncü", "Yirmi dördüncü", "Yirmi beşinci", "Yirmi altıncı", "Yirmi yedinci", "Yirmi sekizinci", "Yirmi dokuzuncu", "Otuzuncu", "Otuz birinci", "Otuz ikinci", "Otuz üçüncü", "Otuz dördüncü", "Otuz beşinci", "Otuz altıncı", "Otuz yedinci", "Otuz sekizinci", "Otuz dokuzuncu", "Kırkıncı", "Kırk birinci", "Kırk ikinci", "Kırk üçüncü", "Kırk dördüncü", "Kırk beşinci", "Kırk altıncı", "Kırk yedinci", "Kırk sekizinci", "Kırk dokuzuncu", "Ellinci", "Elli birinci", "Elli ikinci", "Elli üçüncü", "Elli dördüncü", "Elli beşinci", "Elli altıncı", "Elli yedinci", "Elli sekizinci", "Elli dokuzuncu", "Altmışıncı", "Altmış birinci", "Altmış ikinci", "Altmış üçüncü", "Altmış dördüncü", "Altmış beşinci", "Altmış altıncı", "Altmış yedinci", "Altmış sekizinci", "Altmış dokuzuncu", "Yetmişinci", "Yetmiş birinci", "Yetmiş ikinci", "Yetmiş üçüncü", "Yetmiş dördüncü", "Yetmiş beşinci", "Yetmiş altıncı", "Yetmiş yedinci", "Yetmiş sekizinci", "Yetmiş dokuzuncu", "Sekseninci", "Seksen birinci", "Seksen ikinci", "Seksen üçüncü", "Seksen dördüncü", "Seksen beşinci", "Seksen altıncı", "Seksen yedinci", "Seksen sekizinci", "Seksen dokuzuncu", "Doksanıncı", "Doksan birinci", "Doksan ikinci", "Doksan üçüncü", "Doksan dördüncü", "Doksan beşinci", "Doksan altıncı", "Doksan yedinci", "Doksan sekizinci", "Doksan dokuzuncu", "Yüzüncü"]);
  });

  test('numara listeleri ve tamamlanma cümleleri aynı', () {
    expect(listText([]), "");
    expect(compactList([]), "");
    expect(missingAnswers([], 0), "Henüz cevaplanan soru yok.");
    expect(sectionMissing([], 40), "Cevapsız soru yok. 40 sorunun hepsi cevaplandı.");
    expect(testCompleted(7, []), "Test tamamlandı. 7 cevap kaydedildi.");
    expect(sectionCompleted(2, 5, []), "İkinci bölüm tamamlandı. 5 cevap kaydedildi.");
    expect(testCompletedSections([3, 0, 4], 3, []), "Test tamamlandı. birinci bölümde 3, üçüncü bölümde 4 cevap kaydedildi.");
    expect(listText([4]), "4");
    expect(compactList([4]), "4");
    expect(missingAnswers([4], 4), "Cevabı olmayan sorular: 4.");
    expect(sectionMissing([4], 40), "Cevabı olmayan sorular: 4.");
    expect(testCompleted(7, [4]), "Test tamamlandı. 7 cevap kaydedildi. Cevabı olmayan sorular: 4.");
    expect(sectionCompleted(2, 5, [4]), "İkinci bölüm tamamlandı. 5 cevap kaydedildi. Cevabı olmayan sorular: 4.");
    expect(testCompletedSections([3, 0, 4], 3, [4]), "Test tamamlandı. birinci bölümde 3, üçüncü bölümde 4 cevap kaydedildi. Üçüncü bölümde cevabı olmayan sorular: 4.");
    expect(listText([3, 5]), "3 ve 5");
    expect(compactList([3, 5]), "3 ve 5");
    expect(missingAnswers([3, 5], 5), "Cevabı olmayan sorular: 3 ve 5.");
    expect(sectionMissing([3, 5], 40), "Cevabı olmayan sorular: 3 ve 5.");
    expect(testCompleted(7, [3, 5]), "Test tamamlandı. 7 cevap kaydedildi. Cevabı olmayan sorular: 3 ve 5.");
    expect(sectionCompleted(2, 5, [3, 5]), "İkinci bölüm tamamlandı. 5 cevap kaydedildi. Cevabı olmayan sorular: 3 ve 5.");
    expect(testCompletedSections([3, 0, 4], 3, [3, 5]), "Test tamamlandı. birinci bölümde 3, üçüncü bölümde 4 cevap kaydedildi. Üçüncü bölümde cevabı olmayan sorular: 3 ve 5.");
    expect(listText([1, 2, 3]), "1, 2 ve 3");
    expect(compactList([1, 2, 3]), "1, 2 ve 3");
    expect(missingAnswers([1, 2, 3], 3), "Cevabı olmayan sorular: 1, 2 ve 3.");
    expect(sectionMissing([1, 2, 3], 40), "Cevabı olmayan sorular: 1, 2 ve 3.");
    expect(testCompleted(7, [1, 2, 3]), "Test tamamlandı. 7 cevap kaydedildi. Cevabı olmayan sorular: 1, 2 ve 3.");
    expect(sectionCompleted(2, 5, [1, 2, 3]), "İkinci bölüm tamamlandı. 5 cevap kaydedildi. Cevabı olmayan sorular: 1, 2 ve 3.");
    expect(testCompletedSections([3, 0, 4], 3, [1, 2, 3]), "Test tamamlandı. birinci bölümde 3, üçüncü bölümde 4 cevap kaydedildi. Üçüncü bölümde cevabı olmayan sorular: 1, 2 ve 3.");
    expect(listText([1, 2, 3, 4]), "1, 2, 3 ve 4");
    expect(compactList([1, 2, 3, 4]), "1 ile 4 arası");
    expect(missingAnswers([1, 2, 3, 4], 4), "Cevabı olmayan sorular: 1, 2, 3 ve 4.");
    expect(sectionMissing([1, 2, 3, 4], 40), "Cevabı olmayan sorular: 1 ile 4 arası.");
    expect(testCompleted(7, [1, 2, 3, 4]), "Test tamamlandı. 7 cevap kaydedildi. Cevabı olmayan sorular: 1, 2, 3 ve 4.");
    expect(sectionCompleted(2, 5, [1, 2, 3, 4]), "İkinci bölüm tamamlandı. 5 cevap kaydedildi. Cevabı olmayan sorular: 1 ile 4 arası.");
    expect(testCompletedSections([3, 0, 4], 3, [1, 2, 3, 4]), "Test tamamlandı. birinci bölümde 3, üçüncü bölümde 4 cevap kaydedildi. Üçüncü bölümde cevabı olmayan sorular: 1 ile 4 arası.");
    expect(listText([9, 1, 2, 3, 4, 7, 10, 11, 12, 13, 20]), "9, 1, 2, 3, 4, 7, 10, 11, 12, 13 ve 20");
    expect(compactList([9, 1, 2, 3, 4, 7, 10, 11, 12, 13, 20]), "1 ile 4 arası, 7, 9 ile 13 arası ve 20");
    expect(missingAnswers([9, 1, 2, 3, 4, 7, 10, 11, 12, 13, 20], 20), "Cevabı olmayan sorular: 9, 1, 2, 3, 4, 7, 10, 11, 12, 13 ve 20.");
    expect(sectionMissing([9, 1, 2, 3, 4, 7, 10, 11, 12, 13, 20], 40), "Cevabı olmayan sorular: 1 ile 4 arası, 7, 9 ile 13 arası ve 20.");
    expect(testCompleted(7, [9, 1, 2, 3, 4, 7, 10, 11, 12, 13, 20]), "Test tamamlandı. 7 cevap kaydedildi. Cevabı olmayan sorular: 9, 1, 2, 3, 4, 7, 10, 11, 12, 13 ve 20.");
    expect(sectionCompleted(2, 5, [9, 1, 2, 3, 4, 7, 10, 11, 12, 13, 20]), "İkinci bölüm tamamlandı. 5 cevap kaydedildi. Cevabı olmayan sorular: 1 ile 4 arası, 7, 9 ile 13 arası ve 20.");
    expect(testCompletedSections([3, 0, 4], 3, [9, 1, 2, 3, 4, 7, 10, 11, 12, 13, 20]), "Test tamamlandı. birinci bölümde 3, üçüncü bölümde 4 cevap kaydedildi. Üçüncü bölümde cevabı olmayan sorular: 1 ile 4 arası, 7, 9 ile 13 arası ve 20.");
    expect(listText([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31, 33, 35, 37, 39]), "1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31, 33, 35, 37 ve 39");
    expect(compactList([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31, 33, 35, 37, 39]), "1, 3, 5, 7, 9, 11, 13, 15, 17 ve 19 ve devamı");
    expect(missingAnswers([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31, 33, 35, 37, 39], 39), "Cevabı olmayan sorular: 1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21 ve 23 ve devamı.");
    expect(sectionMissing([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31, 33, 35, 37, 39], 40), "Cevabı olmayan sorular: 1, 3, 5, 7, 9, 11, 13, 15, 17 ve 19 ve devamı.");
    expect(testCompleted(7, [1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31, 33, 35, 37, 39]), "Test tamamlandı. 7 cevap kaydedildi. Cevabı olmayan sorular: 1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21 ve 23 ve devamı.");
    expect(sectionCompleted(2, 5, [1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31, 33, 35, 37, 39]), "İkinci bölüm tamamlandı. 5 cevap kaydedildi. Cevabı olmayan sorular: 1, 3, 5, 7, 9, 11, 13, 15, 17 ve 19 ve devamı.");
    expect(testCompletedSections([3, 0, 4], 3, [1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31, 33, 35, 37, 39]), "Test tamamlandı. birinci bölümde 3, üçüncü bölümde 4 cevap kaydedildi. Üçüncü bölümde cevabı olmayan sorular: 1, 3, 5, 7, 9, 11, 13, 15, 17 ve 19 ve devamı.");
    expect(listText([5, 5, 6, 7, 8, 30]), "5, 5, 6, 7, 8 ve 30");
    expect(compactList([5, 5, 6, 7, 8, 30]), "5 ile 8 arası ve 30");
    expect(missingAnswers([5, 5, 6, 7, 8, 30], 30), "Cevabı olmayan sorular: 5, 5, 6, 7, 8 ve 30.");
    expect(sectionMissing([5, 5, 6, 7, 8, 30], 40), "Cevabı olmayan sorular: 5 ile 8 arası ve 30.");
    expect(testCompleted(7, [5, 5, 6, 7, 8, 30]), "Test tamamlandı. 7 cevap kaydedildi. Cevabı olmayan sorular: 5, 5, 6, 7, 8 ve 30.");
    expect(sectionCompleted(2, 5, [5, 5, 6, 7, 8, 30]), "İkinci bölüm tamamlandı. 5 cevap kaydedildi. Cevabı olmayan sorular: 5 ile 8 arası ve 30.");
    expect(testCompletedSections([3, 0, 4], 3, [5, 5, 6, 7, 8, 30]), "Test tamamlandı. birinci bölümde 3, üçüncü bölümde 4 cevap kaydedildi. Üçüncü bölümde cevabı olmayan sorular: 5 ile 8 arası ve 30.");
    expect(missingAnswers(const [], 9), "Cevapsız soru yok. 9 numaraya kadar hepsi cevaplandı.");
    expect(missingAnswers([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19], 30), "Cevabı olmayan sorular: 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 ve 12 ve devamı.");
    expect(testCompleted(0), "Test tamamlandı.");
    expect(testCompleted(3, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]), "Test tamamlandı. 3 cevap kaydedildi. Cevabı olmayan sorular: 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 ve 12 ve devamı.");
    expect(testCompletedSections([0, 0], 1), "Test tamamlandı.");
    expect(sectionCompleted(1, 0), "Birinci bölüm tamamlandı.");
  });

  test('değişkenli cümleler aynı', () {
    expect(reask(sayConfirmEndAgain, 1), "Cevap alamadım, ikinci defa soruyorum. Testi bitirmek için evet, devam etmek için hayır deyin.");
    expect(reask(sayConfirmEndAgain, 2), "Cevap alamadım, ikinci defa soruyorum. Testi bitirmek için evet, devam etmek için hayır deyin.");
    expect(reask(sayConfirmEndAgain, 3), "Cevap alamadım, üçüncü defa soruyorum. Testi bitirmek için evet, devam etmek için hayır deyin.");
    expect(reask(sayConfirmEndAgain, 4), "Cevap alamadım, üçüncü defa soruyorum. Testi bitirmek için evet, devam etmek için hayır deyin.");
    expect(reviewStart(0, ending: true), "0 cevap kaydedildi. Bitirmeden önce cevaplar sırayla okunuyor.");
    expect(reviewStart(0, ending: false), "Cevaplar baştan sona okunuyor. Toplam 0 cevap.");
    expect(reviewStartSection(0), "0 cevap kaydedildi. Bölümü tamamlamadan önce cevaplar sırayla okunuyor.");
    expect(reviewReport(0), "0 sorunun cevabı okundu. Başka cevap yok.");
    expect(statusText(0, 1), "Henüz cevaplanan soru yok. Sıradaki soru numarası 1.");
    expect(noAnswerFor(1), "1 numaralı soru için kayıtlı cevap yok.");
    expect(reviewStart(1, ending: true), "1 cevap kaydedildi. Bitirmeden önce cevaplar sırayla okunuyor.");
    expect(reviewStart(1, ending: false), "Cevaplar baştan sona okunuyor. Toplam 1 cevap.");
    expect(reviewStartSection(1), "1 cevap kaydedildi. Bölümü tamamlamadan önce cevaplar sırayla okunuyor.");
    expect(reviewReport(1), "1 sorunun cevabı okundu. Başka cevap yok.");
    expect(statusText(1, 2), "1 soru cevaplandı. Sıradaki soru numarası 2.");
    expect(noAnswerFor(2), "2 numaralı soru için kayıtlı cevap yok.");
    expect(reviewStart(12, ending: true), "12 cevap kaydedildi. Bitirmeden önce cevaplar sırayla okunuyor.");
    expect(reviewStart(12, ending: false), "Cevaplar baştan sona okunuyor. Toplam 12 cevap.");
    expect(reviewStartSection(12), "12 cevap kaydedildi. Bölümü tamamlamadan önce cevaplar sırayla okunuyor.");
    expect(reviewReport(12), "12 sorunun cevabı okundu. Başka cevap yok.");
    expect(statusText(12, 13), "12 soru cevaplandı. Sıradaki soru numarası 13.");
    expect(noAnswerFor(13), "13 numaralı soru için kayıtlı cevap yok.");
    expect(sectionStart(1, 0), "Birinci bölüme başlıyorum.");
    expect(sectionHere(1, 0), "Şu an birinci bölümdesiniz.");
    expect(sectionStart(1, 40), "Birinci bölüme başlıyorum. Bu bölümde 40 soru var.");
    expect(sectionHere(1, 40), "Şu an birinci bölümdesiniz. Bu bölümde 40 soru var.");
    expect(askNextSection(1), "Yeni bir bölüm ile devam etmek ister misiniz, yoksa testi tamamlayalım mı? Birinci bölüme geçmek için evet, testi tamamlamak için hayır deyin.");
    expect(askNextSectionAgain(1), "Cevap alamadım, ikinci defa soruyorum. Birinci bölüme geçmek için evet, testi tamamlamak için hayır deyin.");
    expect(sectionStart(2, 0), "İkinci bölüme başlıyorum.");
    expect(sectionHere(2, 0), "Şu an ikinci bölümdesiniz.");
    expect(sectionStart(2, 40), "İkinci bölüme başlıyorum. Bu bölümde 40 soru var.");
    expect(sectionHere(2, 40), "Şu an ikinci bölümdesiniz. Bu bölümde 40 soru var.");
    expect(askNextSection(2), "Yeni bir bölüm ile devam etmek ister misiniz, yoksa testi tamamlayalım mı? İkinci bölüme geçmek için evet, testi tamamlamak için hayır deyin.");
    expect(askNextSectionAgain(2), "Cevap alamadım, ikinci defa soruyorum. İkinci bölüme geçmek için evet, testi tamamlamak için hayır deyin.");
    expect(sectionStart(3, 0), "Üçüncü bölüme başlıyorum.");
    expect(sectionHere(3, 0), "Şu an üçüncü bölümdesiniz.");
    expect(sectionStart(3, 40), "Üçüncü bölüme başlıyorum. Bu bölümde 40 soru var.");
    expect(sectionHere(3, 40), "Şu an üçüncü bölümdesiniz. Bu bölümde 40 soru var.");
    expect(askNextSection(3), "Yeni bir bölüm ile devam etmek ister misiniz, yoksa testi tamamlayalım mı? Üçüncü bölüme geçmek için evet, testi tamamlamak için hayır deyin.");
    expect(askNextSectionAgain(3), "Cevap alamadım, ikinci defa soruyorum. Üçüncü bölüme geçmek için evet, testi tamamlamak için hayır deyin.");
    expect(sectionStart(4, 0), "Dördüncü bölüme başlıyorum.");
    expect(sectionHere(4, 0), "Şu an dördüncü bölümdesiniz.");
    expect(sectionStart(4, 40), "Dördüncü bölüme başlıyorum. Bu bölümde 40 soru var.");
    expect(sectionHere(4, 40), "Şu an dördüncü bölümdesiniz. Bu bölümde 40 soru var.");
    expect(askNextSection(4), "Yeni bir bölüm ile devam etmek ister misiniz, yoksa testi tamamlayalım mı? Dördüncü bölüme geçmek için evet, testi tamamlamak için hayır deyin.");
    expect(askNextSectionAgain(4), "Cevap alamadım, ikinci defa soruyorum. Dördüncü bölüme geçmek için evet, testi tamamlamak için hayır deyin.");
    expect(numberRejected(45, 40), "45 numaralı cevap kaydedilmedi: bu bölümde en çok 40 soru var.");
  });

  test('numaralı cevap komutu: Windows tablosundaki her söyleniş aynı numarayı verir', () {
    const cases = <(String, int)>[
      ("yüzüncü sorunun cevabını tekrarla", 100),
      ("yüzüncü sorunun cevabını oku", 100),
      ("yüz numaralı sorunun cevabını tekrarla", 100),
      ("soru yüz cevabını tekrarla", 100),
      ("doksan dokuzuncu sorunun cevabını tekrarla", 99),
      ("doksan dokuzuncu sorunun cevabını oku", 99),
      ("doksan dokuz numaralı sorunun cevabını tekrarla", 99),
      ("soru doksan dokuz cevabını tekrarla", 99),
      ("doksan sekizinci sorunun cevabını tekrarla", 98),
      ("doksan sekizinci sorunun cevabını oku", 98),
      ("doksan sekiz numaralı sorunun cevabını tekrarla", 98),
      ("soru doksan sekiz cevabını tekrarla", 98),
      ("doksan yedinci sorunun cevabını tekrarla", 97),
      ("doksan yedinci sorunun cevabını oku", 97),
      ("doksan yedi numaralı sorunun cevabını tekrarla", 97),
      ("soru doksan yedi cevabını tekrarla", 97),
      ("doksan altıncı sorunun cevabını tekrarla", 96),
      ("doksan altıncı sorunun cevabını oku", 96),
      ("doksan altı numaralı sorunun cevabını tekrarla", 96),
      ("soru doksan altı cevabını tekrarla", 96),
      ("doksan beşinci sorunun cevabını tekrarla", 95),
      ("doksan beşinci sorunun cevabını oku", 95),
      ("doksan beş numaralı sorunun cevabını tekrarla", 95),
      ("soru doksan beş cevabını tekrarla", 95),
      ("doksan dördüncü sorunun cevabını tekrarla", 94),
      ("doksan dördüncü sorunun cevabını oku", 94),
      ("doksan dört numaralı sorunun cevabını tekrarla", 94),
      ("soru doksan dört cevabını tekrarla", 94),
      ("doksan üçüncü sorunun cevabını tekrarla", 93),
      ("doksan üçüncü sorunun cevabını oku", 93),
      ("doksan üç numaralı sorunun cevabını tekrarla", 93),
      ("soru doksan üç cevabını tekrarla", 93),
      ("doksan ikinci sorunun cevabını tekrarla", 92),
      ("doksan ikinci sorunun cevabını oku", 92),
      ("doksan iki numaralı sorunun cevabını tekrarla", 92),
      ("soru doksan iki cevabını tekrarla", 92),
      ("doksan birinci sorunun cevabını tekrarla", 91),
      ("doksan birinci sorunun cevabını oku", 91),
      ("doksan bir numaralı sorunun cevabını tekrarla", 91),
      ("soru doksan bir cevabını tekrarla", 91),
      ("doksanıncı sorunun cevabını tekrarla", 90),
      ("doksanıncı sorunun cevabını oku", 90),
      ("doksan numaralı sorunun cevabını tekrarla", 90),
      ("soru doksan cevabını tekrarla", 90),
      ("seksen dokuzuncu sorunun cevabını tekrarla", 89),
      ("seksen dokuzuncu sorunun cevabını oku", 89),
      ("seksen dokuz numaralı sorunun cevabını tekrarla", 89),
      ("soru seksen dokuz cevabını tekrarla", 89),
      ("seksen sekizinci sorunun cevabını tekrarla", 88),
      ("seksen sekizinci sorunun cevabını oku", 88),
      ("seksen sekiz numaralı sorunun cevabını tekrarla", 88),
      ("soru seksen sekiz cevabını tekrarla", 88),
      ("seksen yedinci sorunun cevabını tekrarla", 87),
      ("seksen yedinci sorunun cevabını oku", 87),
      ("seksen yedi numaralı sorunun cevabını tekrarla", 87),
      ("soru seksen yedi cevabını tekrarla", 87),
      ("seksen altıncı sorunun cevabını tekrarla", 86),
      ("seksen altıncı sorunun cevabını oku", 86),
      ("seksen altı numaralı sorunun cevabını tekrarla", 86),
      ("soru seksen altı cevabını tekrarla", 86),
      ("seksen beşinci sorunun cevabını tekrarla", 85),
      ("seksen beşinci sorunun cevabını oku", 85),
      ("seksen beş numaralı sorunun cevabını tekrarla", 85),
      ("soru seksen beş cevabını tekrarla", 85),
      ("seksen dördüncü sorunun cevabını tekrarla", 84),
      ("seksen dördüncü sorunun cevabını oku", 84),
      ("seksen dört numaralı sorunun cevabını tekrarla", 84),
      ("soru seksen dört cevabını tekrarla", 84),
      ("seksen üçüncü sorunun cevabını tekrarla", 83),
      ("seksen üçüncü sorunun cevabını oku", 83),
      ("seksen üç numaralı sorunun cevabını tekrarla", 83),
      ("soru seksen üç cevabını tekrarla", 83),
      ("seksen ikinci sorunun cevabını tekrarla", 82),
      ("seksen ikinci sorunun cevabını oku", 82),
      ("seksen iki numaralı sorunun cevabını tekrarla", 82),
      ("soru seksen iki cevabını tekrarla", 82),
      ("seksen birinci sorunun cevabını tekrarla", 81),
      ("seksen birinci sorunun cevabını oku", 81),
      ("seksen bir numaralı sorunun cevabını tekrarla", 81),
      ("soru seksen bir cevabını tekrarla", 81),
      ("sekseninci sorunun cevabını tekrarla", 80),
      ("sekseninci sorunun cevabını oku", 80),
      ("seksen numaralı sorunun cevabını tekrarla", 80),
      ("soru seksen cevabını tekrarla", 80),
      ("yetmiş dokuzuncu sorunun cevabını tekrarla", 79),
      ("yetmiş dokuzuncu sorunun cevabını oku", 79),
      ("yetmiş dokuz numaralı sorunun cevabını tekrarla", 79),
      ("soru yetmiş dokuz cevabını tekrarla", 79),
      ("yetmiş sekizinci sorunun cevabını tekrarla", 78),
      ("yetmiş sekizinci sorunun cevabını oku", 78),
      ("yetmiş sekiz numaralı sorunun cevabını tekrarla", 78),
      ("soru yetmiş sekiz cevabını tekrarla", 78),
      ("yetmiş yedinci sorunun cevabını tekrarla", 77),
      ("yetmiş yedinci sorunun cevabını oku", 77),
      ("yetmiş yedi numaralı sorunun cevabını tekrarla", 77),
      ("soru yetmiş yedi cevabını tekrarla", 77),
      ("yetmiş altıncı sorunun cevabını tekrarla", 76),
      ("yetmiş altıncı sorunun cevabını oku", 76),
      ("yetmiş altı numaralı sorunun cevabını tekrarla", 76),
      ("soru yetmiş altı cevabını tekrarla", 76),
      ("yetmiş beşinci sorunun cevabını tekrarla", 75),
      ("yetmiş beşinci sorunun cevabını oku", 75),
      ("yetmiş beş numaralı sorunun cevabını tekrarla", 75),
      ("soru yetmiş beş cevabını tekrarla", 75),
      ("yetmiş dördüncü sorunun cevabını tekrarla", 74),
      ("yetmiş dördüncü sorunun cevabını oku", 74),
      ("yetmiş dört numaralı sorunun cevabını tekrarla", 74),
      ("soru yetmiş dört cevabını tekrarla", 74),
      ("yetmiş üçüncü sorunun cevabını tekrarla", 73),
      ("yetmiş üçüncü sorunun cevabını oku", 73),
      ("yetmiş üç numaralı sorunun cevabını tekrarla", 73),
      ("soru yetmiş üç cevabını tekrarla", 73),
      ("yetmiş ikinci sorunun cevabını tekrarla", 72),
      ("yetmiş ikinci sorunun cevabını oku", 72),
      ("yetmiş iki numaralı sorunun cevabını tekrarla", 72),
      ("soru yetmiş iki cevabını tekrarla", 72),
      ("yetmiş birinci sorunun cevabını tekrarla", 71),
      ("yetmiş birinci sorunun cevabını oku", 71),
      ("yetmiş bir numaralı sorunun cevabını tekrarla", 71),
      ("soru yetmiş bir cevabını tekrarla", 71),
      ("yetmişinci sorunun cevabını tekrarla", 70),
      ("yetmişinci sorunun cevabını oku", 70),
      ("yetmiş numaralı sorunun cevabını tekrarla", 70),
      ("soru yetmiş cevabını tekrarla", 70),
      ("altmış dokuzuncu sorunun cevabını tekrarla", 69),
      ("altmış dokuzuncu sorunun cevabını oku", 69),
      ("altmış dokuz numaralı sorunun cevabını tekrarla", 69),
      ("soru altmış dokuz cevabını tekrarla", 69),
      ("altmış sekizinci sorunun cevabını tekrarla", 68),
      ("altmış sekizinci sorunun cevabını oku", 68),
      ("altmış sekiz numaralı sorunun cevabını tekrarla", 68),
      ("soru altmış sekiz cevabını tekrarla", 68),
      ("altmış yedinci sorunun cevabını tekrarla", 67),
      ("altmış yedinci sorunun cevabını oku", 67),
      ("altmış yedi numaralı sorunun cevabını tekrarla", 67),
      ("soru altmış yedi cevabını tekrarla", 67),
      ("altmış altıncı sorunun cevabını tekrarla", 66),
      ("altmış altıncı sorunun cevabını oku", 66),
      ("altmış altı numaralı sorunun cevabını tekrarla", 66),
      ("soru altmış altı cevabını tekrarla", 66),
      ("altmış beşinci sorunun cevabını tekrarla", 65),
      ("altmış beşinci sorunun cevabını oku", 65),
      ("altmış beş numaralı sorunun cevabını tekrarla", 65),
      ("soru altmış beş cevabını tekrarla", 65),
      ("altmış dördüncü sorunun cevabını tekrarla", 64),
      ("altmış dördüncü sorunun cevabını oku", 64),
      ("altmış dört numaralı sorunun cevabını tekrarla", 64),
      ("soru altmış dört cevabını tekrarla", 64),
      ("altmış üçüncü sorunun cevabını tekrarla", 63),
      ("altmış üçüncü sorunun cevabını oku", 63),
      ("altmış üç numaralı sorunun cevabını tekrarla", 63),
      ("soru altmış üç cevabını tekrarla", 63),
      ("altmış ikinci sorunun cevabını tekrarla", 62),
      ("altmış ikinci sorunun cevabını oku", 62),
      ("altmış iki numaralı sorunun cevabını tekrarla", 62),
      ("soru altmış iki cevabını tekrarla", 62),
      ("altmış birinci sorunun cevabını tekrarla", 61),
      ("altmış birinci sorunun cevabını oku", 61),
      ("altmış bir numaralı sorunun cevabını tekrarla", 61),
      ("soru altmış bir cevabını tekrarla", 61),
      ("altmışıncı sorunun cevabını tekrarla", 60),
      ("altmışıncı sorunun cevabını oku", 60),
      ("altmış numaralı sorunun cevabını tekrarla", 60),
      ("soru altmış cevabını tekrarla", 60),
      ("elli dokuzuncu sorunun cevabını tekrarla", 59),
      ("elli dokuzuncu sorunun cevabını oku", 59),
      ("elli dokuz numaralı sorunun cevabını tekrarla", 59),
      ("soru elli dokuz cevabını tekrarla", 59),
      ("elli sekizinci sorunun cevabını tekrarla", 58),
      ("elli sekizinci sorunun cevabını oku", 58),
      ("elli sekiz numaralı sorunun cevabını tekrarla", 58),
      ("soru elli sekiz cevabını tekrarla", 58),
      ("elli yedinci sorunun cevabını tekrarla", 57),
      ("elli yedinci sorunun cevabını oku", 57),
      ("elli yedi numaralı sorunun cevabını tekrarla", 57),
      ("soru elli yedi cevabını tekrarla", 57),
      ("elli altıncı sorunun cevabını tekrarla", 56),
      ("elli altıncı sorunun cevabını oku", 56),
      ("elli altı numaralı sorunun cevabını tekrarla", 56),
      ("soru elli altı cevabını tekrarla", 56),
      ("elli beşinci sorunun cevabını tekrarla", 55),
      ("elli beşinci sorunun cevabını oku", 55),
      ("elli beş numaralı sorunun cevabını tekrarla", 55),
      ("soru elli beş cevabını tekrarla", 55),
      ("elli dördüncü sorunun cevabını tekrarla", 54),
      ("elli dördüncü sorunun cevabını oku", 54),
      ("elli dört numaralı sorunun cevabını tekrarla", 54),
      ("soru elli dört cevabını tekrarla", 54),
      ("elli üçüncü sorunun cevabını tekrarla", 53),
      ("elli üçüncü sorunun cevabını oku", 53),
      ("elli üç numaralı sorunun cevabını tekrarla", 53),
      ("soru elli üç cevabını tekrarla", 53),
      ("elli ikinci sorunun cevabını tekrarla", 52),
      ("elli ikinci sorunun cevabını oku", 52),
      ("elli iki numaralı sorunun cevabını tekrarla", 52),
      ("soru elli iki cevabını tekrarla", 52),
      ("elli birinci sorunun cevabını tekrarla", 51),
      ("elli birinci sorunun cevabını oku", 51),
      ("elli bir numaralı sorunun cevabını tekrarla", 51),
      ("soru elli bir cevabını tekrarla", 51),
      ("ellinci sorunun cevabını tekrarla", 50),
      ("ellinci sorunun cevabını oku", 50),
      ("elli numaralı sorunun cevabını tekrarla", 50),
      ("soru elli cevabını tekrarla", 50),
      ("kırk dokuzuncu sorunun cevabını tekrarla", 49),
      ("kırk dokuzuncu sorunun cevabını oku", 49),
      ("kırk dokuz numaralı sorunun cevabını tekrarla", 49),
      ("soru kırk dokuz cevabını tekrarla", 49),
      ("kırk sekizinci sorunun cevabını tekrarla", 48),
      ("kırk sekizinci sorunun cevabını oku", 48),
      ("kırk sekiz numaralı sorunun cevabını tekrarla", 48),
      ("soru kırk sekiz cevabını tekrarla", 48),
      ("kırk yedinci sorunun cevabını tekrarla", 47),
      ("kırk yedinci sorunun cevabını oku", 47),
      ("kırk yedi numaralı sorunun cevabını tekrarla", 47),
      ("soru kırk yedi cevabını tekrarla", 47),
      ("kırk altıncı sorunun cevabını tekrarla", 46),
      ("kırk altıncı sorunun cevabını oku", 46),
      ("kırk altı numaralı sorunun cevabını tekrarla", 46),
      ("soru kırk altı cevabını tekrarla", 46),
      ("kırk beşinci sorunun cevabını tekrarla", 45),
      ("kırk beşinci sorunun cevabını oku", 45),
      ("kırk beş numaralı sorunun cevabını tekrarla", 45),
      ("soru kırk beş cevabını tekrarla", 45),
      ("kırk dördüncü sorunun cevabını tekrarla", 44),
      ("kırk dördüncü sorunun cevabını oku", 44),
      ("kırk dört numaralı sorunun cevabını tekrarla", 44),
      ("soru kırk dört cevabını tekrarla", 44),
      ("kırk üçüncü sorunun cevabını tekrarla", 43),
      ("kırk üçüncü sorunun cevabını oku", 43),
      ("kırk üç numaralı sorunun cevabını tekrarla", 43),
      ("soru kırk üç cevabını tekrarla", 43),
      ("kırk ikinci sorunun cevabını tekrarla", 42),
      ("kırk ikinci sorunun cevabını oku", 42),
      ("kırk iki numaralı sorunun cevabını tekrarla", 42),
      ("soru kırk iki cevabını tekrarla", 42),
      ("kırk birinci sorunun cevabını tekrarla", 41),
      ("kırk birinci sorunun cevabını oku", 41),
      ("kırk bir numaralı sorunun cevabını tekrarla", 41),
      ("soru kırk bir cevabını tekrarla", 41),
      ("kırkıncı sorunun cevabını tekrarla", 40),
      ("kırkıncı sorunun cevabını oku", 40),
      ("kırk numaralı sorunun cevabını tekrarla", 40),
      ("soru kırk cevabını tekrarla", 40),
      ("otuz dokuzuncu sorunun cevabını tekrarla", 39),
      ("otuz dokuzuncu sorunun cevabını oku", 39),
      ("otuz dokuz numaralı sorunun cevabını tekrarla", 39),
      ("soru otuz dokuz cevabını tekrarla", 39),
      ("otuz sekizinci sorunun cevabını tekrarla", 38),
      ("otuz sekizinci sorunun cevabını oku", 38),
      ("otuz sekiz numaralı sorunun cevabını tekrarla", 38),
      ("soru otuz sekiz cevabını tekrarla", 38),
      ("otuz yedinci sorunun cevabını tekrarla", 37),
      ("otuz yedinci sorunun cevabını oku", 37),
      ("otuz yedi numaralı sorunun cevabını tekrarla", 37),
      ("soru otuz yedi cevabını tekrarla", 37),
      ("otuz altıncı sorunun cevabını tekrarla", 36),
      ("otuz altıncı sorunun cevabını oku", 36),
      ("otuz altı numaralı sorunun cevabını tekrarla", 36),
      ("soru otuz altı cevabını tekrarla", 36),
      ("otuz beşinci sorunun cevabını tekrarla", 35),
      ("otuz beşinci sorunun cevabını oku", 35),
      ("otuz beş numaralı sorunun cevabını tekrarla", 35),
      ("soru otuz beş cevabını tekrarla", 35),
      ("otuz dördüncü sorunun cevabını tekrarla", 34),
      ("otuz dördüncü sorunun cevabını oku", 34),
      ("otuz dört numaralı sorunun cevabını tekrarla", 34),
      ("soru otuz dört cevabını tekrarla", 34),
      ("otuz üçüncü sorunun cevabını tekrarla", 33),
      ("otuz üçüncü sorunun cevabını oku", 33),
      ("otuz üç numaralı sorunun cevabını tekrarla", 33),
      ("soru otuz üç cevabını tekrarla", 33),
      ("otuz ikinci sorunun cevabını tekrarla", 32),
      ("otuz ikinci sorunun cevabını oku", 32),
      ("otuz iki numaralı sorunun cevabını tekrarla", 32),
      ("soru otuz iki cevabını tekrarla", 32),
      ("otuz birinci sorunun cevabını tekrarla", 31),
      ("otuz birinci sorunun cevabını oku", 31),
      ("otuz bir numaralı sorunun cevabını tekrarla", 31),
      ("soru otuz bir cevabını tekrarla", 31),
      ("otuzuncu sorunun cevabını tekrarla", 30),
      ("otuzuncu sorunun cevabını oku", 30),
      ("otuz numaralı sorunun cevabını tekrarla", 30),
      ("soru otuz cevabını tekrarla", 30),
      ("yirmi dokuzuncu sorunun cevabını tekrarla", 29),
      ("yirmi dokuzuncu sorunun cevabını oku", 29),
      ("yirmi dokuz numaralı sorunun cevabını tekrarla", 29),
      ("soru yirmi dokuz cevabını tekrarla", 29),
      ("yirmi sekizinci sorunun cevabını tekrarla", 28),
      ("yirmi sekizinci sorunun cevabını oku", 28),
      ("yirmi sekiz numaralı sorunun cevabını tekrarla", 28),
      ("soru yirmi sekiz cevabını tekrarla", 28),
      ("yirmi yedinci sorunun cevabını tekrarla", 27),
      ("yirmi yedinci sorunun cevabını oku", 27),
      ("yirmi yedi numaralı sorunun cevabını tekrarla", 27),
      ("soru yirmi yedi cevabını tekrarla", 27),
      ("yirmi altıncı sorunun cevabını tekrarla", 26),
      ("yirmi altıncı sorunun cevabını oku", 26),
      ("yirmi altı numaralı sorunun cevabını tekrarla", 26),
      ("soru yirmi altı cevabını tekrarla", 26),
      ("yirmi beşinci sorunun cevabını tekrarla", 25),
      ("yirmi beşinci sorunun cevabını oku", 25),
      ("yirmi beş numaralı sorunun cevabını tekrarla", 25),
      ("soru yirmi beş cevabını tekrarla", 25),
      ("yirmi dördüncü sorunun cevabını tekrarla", 24),
      ("yirmi dördüncü sorunun cevabını oku", 24),
      ("yirmi dört numaralı sorunun cevabını tekrarla", 24),
      ("soru yirmi dört cevabını tekrarla", 24),
      ("yirmi üçüncü sorunun cevabını tekrarla", 23),
      ("yirmi üçüncü sorunun cevabını oku", 23),
      ("yirmi üç numaralı sorunun cevabını tekrarla", 23),
      ("soru yirmi üç cevabını tekrarla", 23),
      ("yirmi ikinci sorunun cevabını tekrarla", 22),
      ("yirmi ikinci sorunun cevabını oku", 22),
      ("yirmi iki numaralı sorunun cevabını tekrarla", 22),
      ("soru yirmi iki cevabını tekrarla", 22),
      ("yirmi birinci sorunun cevabını tekrarla", 21),
      ("yirmi birinci sorunun cevabını oku", 21),
      ("yirmi bir numaralı sorunun cevabını tekrarla", 21),
      ("soru yirmi bir cevabını tekrarla", 21),
      ("yirminci sorunun cevabını tekrarla", 20),
      ("yirminci sorunun cevabını oku", 20),
      ("yirmi numaralı sorunun cevabını tekrarla", 20),
      ("soru yirmi cevabını tekrarla", 20),
      ("on dokuzuncu sorunun cevabını tekrarla", 19),
      ("on dokuzuncu sorunun cevabını oku", 19),
      ("on dokuz numaralı sorunun cevabını tekrarla", 19),
      ("soru on dokuz cevabını tekrarla", 19),
      ("on sekizinci sorunun cevabını tekrarla", 18),
      ("on sekizinci sorunun cevabını oku", 18),
      ("on sekiz numaralı sorunun cevabını tekrarla", 18),
      ("soru on sekiz cevabını tekrarla", 18),
      ("on yedinci sorunun cevabını tekrarla", 17),
      ("on yedinci sorunun cevabını oku", 17),
      ("on yedi numaralı sorunun cevabını tekrarla", 17),
      ("soru on yedi cevabını tekrarla", 17),
      ("on altıncı sorunun cevabını tekrarla", 16),
      ("on altıncı sorunun cevabını oku", 16),
      ("on altı numaralı sorunun cevabını tekrarla", 16),
      ("soru on altı cevabını tekrarla", 16),
      ("on beşinci sorunun cevabını tekrarla", 15),
      ("on beşinci sorunun cevabını oku", 15),
      ("on beş numaralı sorunun cevabını tekrarla", 15),
      ("soru on beş cevabını tekrarla", 15),
      ("on dördüncü sorunun cevabını tekrarla", 14),
      ("on dördüncü sorunun cevabını oku", 14),
      ("on dört numaralı sorunun cevabını tekrarla", 14),
      ("soru on dört cevabını tekrarla", 14),
      ("on üçüncü sorunun cevabını tekrarla", 13),
      ("on üçüncü sorunun cevabını oku", 13),
      ("on üç numaralı sorunun cevabını tekrarla", 13),
      ("soru on üç cevabını tekrarla", 13),
      ("on ikinci sorunun cevabını tekrarla", 12),
      ("on ikinci sorunun cevabını oku", 12),
      ("on iki numaralı sorunun cevabını tekrarla", 12),
      ("soru on iki cevabını tekrarla", 12),
      ("on birinci sorunun cevabını tekrarla", 11),
      ("on birinci sorunun cevabını oku", 11),
      ("on bir numaralı sorunun cevabını tekrarla", 11),
      ("soru on bir cevabını tekrarla", 11),
      ("onuncu sorunun cevabını tekrarla", 10),
      ("onuncu sorunun cevabını oku", 10),
      ("on numaralı sorunun cevabını tekrarla", 10),
      ("soru on cevabını tekrarla", 10),
      ("dokuzuncu sorunun cevabını tekrarla", 9),
      ("dokuzuncu sorunun cevabını oku", 9),
      ("dokuz numaralı sorunun cevabını tekrarla", 9),
      ("soru dokuz cevabını tekrarla", 9),
      ("sekizinci sorunun cevabını tekrarla", 8),
      ("sekizinci sorunun cevabını oku", 8),
      ("sekiz numaralı sorunun cevabını tekrarla", 8),
      ("soru sekiz cevabını tekrarla", 8),
      ("yedinci sorunun cevabını tekrarla", 7),
      ("yedinci sorunun cevabını oku", 7),
      ("yedi numaralı sorunun cevabını tekrarla", 7),
      ("soru yedi cevabını tekrarla", 7),
      ("altıncı sorunun cevabını tekrarla", 6),
      ("altıncı sorunun cevabını oku", 6),
      ("altı numaralı sorunun cevabını tekrarla", 6),
      ("soru altı cevabını tekrarla", 6),
      ("beşinci sorunun cevabını tekrarla", 5),
      ("beşinci sorunun cevabını oku", 5),
      ("beş numaralı sorunun cevabını tekrarla", 5),
      ("soru beş cevabını tekrarla", 5),
      ("dördüncü sorunun cevabını tekrarla", 4),
      ("dördüncü sorunun cevabını oku", 4),
      ("dört numaralı sorunun cevabını tekrarla", 4),
      ("soru dört cevabını tekrarla", 4),
      ("üçüncü sorunun cevabını tekrarla", 3),
      ("üçüncü sorunun cevabını oku", 3),
      ("üç numaralı sorunun cevabını tekrarla", 3),
      ("soru üç cevabını tekrarla", 3),
      ("ikinci sorunun cevabını tekrarla", 2),
      ("ikinci sorunun cevabını oku", 2),
      ("iki numaralı sorunun cevabını tekrarla", 2),
      ("soru iki cevabını tekrarla", 2),
      ("birinci sorunun cevabını tekrarla", 1),
      ("birinci sorunun cevabını oku", 1),
      ("bir numaralı sorunun cevabını tekrarla", 1),
      ("soru bir cevabını tekrarla", 1),
    ];
    for (final (phrase, n) in cases) {
      expect(examAnswerNumber(phrase), n, reason: phrase);
      expect(examCommandOf(phrase), ExamCommand.answer, reason: phrase);
    }
    expect(examAnswerNumber('5. sorunun cevabını tekrarla'), 5);
    expect(examAnswerNumber('Beşinci sorunun cevabı'), 5);
    expect(examAnswerNumber('cevapları tekrarla'), isNull);
    expect(examAnswerNumber('Soru 5, A şıkkı'), isNull);
  });
}
