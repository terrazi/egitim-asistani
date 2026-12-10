// BU DOSYA ÜRETİLMİŞTİR (tools/sinav_sinama_uret.py); elle değiştirmeyin.
// Beklenen değerler Windows programının (Python) aynı girdilere verdiği sonuçlardır.
import 'package:egitim_asistani/sinav/exam_answers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cevap satırları Windows programıyla aynı ayrıştırılır', () {
    {
      final a = parseAnswer("Soru 10, Ceyhan, -39");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [10, "C şıkkı", "-39", "Soru 10, C şıkkı, -39", ""], reason: "Soru 10, Ceyhan, -39");
    }
    {
      final a = parseAnswer("Soru 4 - Denizli - 39");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [4, "D şıkkı", "39", "Soru 4, D şıkkı, 39", ""], reason: "Soru 4 - Denizli - 39");
    }
    {
      final a = parseAnswer("Soru 4-Denizli-39");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [4, "D şıkkı", "39", "Soru 4, D şıkkı, 39", ""], reason: "Soru 4-Denizli-39");
    }
    {
      final a = parseAnswer("Soru 9, Bursa, -x + 3");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [9, "B şıkkı", "-x + 3", "Soru 9, B şıkkı, -x + 3", ""], reason: "Soru 9, Bursa, -x + 3");
    }
    {
      final a = parseAnswer("Soru 3, -5");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [3, "-5", "", "Soru 3, -5", ""], reason: "Soru 3, -5");
    }
    {
      final a = parseAnswer("Soru 3-5");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [3, "5", "", "Soru 3, 5", ""], reason: "Soru 3-5");
    }
    {
      final a = parseAnswer("Soru 7, B, +, +, −");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [7, "B şıkkı", "+, +, -", "Soru 7, B şıkkı, +, +, -", ""], reason: "Soru 7, B, +, +, −");
    }
    {
      final a = parseAnswer("Soru 12, E, – Örgütsel Davranış");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [12, "E şıkkı", "Örgütsel Davranış", "Soru 12, E şıkkı, Örgütsel Davranış", ""], reason: "Soru 12, E, – Örgütsel Davranış");
    }
    {
      final a = parseAnswer("5. soru: Adana, Yönetim");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [5, "A şıkkı", "Yönetim", "Soru 5, A şıkkı, Yönetim", ""], reason: "5. soru: Adana, Yönetim");
    }
    {
      final a = parseAnswer("Soru 6, Edirne, Planlama");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [6, "E şıkkı", "Planlama", "Soru 6, E şıkkı, Planlama", ""], reason: "Soru 6, Edirne, Planlama");
    }
    {
      final a = parseAnswer("Soru 8, Ankara");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [8, "Ankara", "", "Soru 8, Ankara", ""], reason: "Soru 8, Ankara");
    }
    {
      final a = parseAnswer("**Soru 2**, C şıkkı, 1/2");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [2, "C şıkkı", "1/2", "Soru 2, C şıkkı, 1/2", ""], reason: "**Soru 2**, C şıkkı, 1/2");
    }
    {
      final a = parseAnswer("Soru no: 14, d, x");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [14, "D şıkkı", "x", "Soru 14, D şıkkı, x", ""], reason: "Soru no: 14, d, x");
    }
    {
      final a = parseAnswer("3) A, Tazminat");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [3, "A şıkkı", "Tazminat", "Soru 3, A şıkkı, Tazminat", ""], reason: "3) A, Tazminat");
    }
    {
      final a = parseAnswer("Soru 11, Erzurum.");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [11, "Erzurum.", "", "Soru 11, Erzurum.", ""], reason: "Soru 11, Erzurum.");
    }
    {
      final a = parseAnswer("Bursa, Kâr");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [null, "B şıkkı", "Kâr", "B şıkkı, Kâr", ""], reason: "Bursa, Kâr");
    }
    {
      final a = parseAnswer("SORU YOK");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [null, "SORU YOK", "", "SORU YOK", ""], reason: "SORU YOK");
    }
    {
      final a = parseAnswer("Soru 21, A şıkkı, -1/3");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [21, "A şıkkı", "-1/3", "Soru 21, A şıkkı, -1/3", ""], reason: "Soru 21, A şıkkı, -1/3");
    }
    {
      final a = parseAnswer("Soru 5, A, Yönetim || Aşağıdakilerden hangisi yönetimin || Planlama");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [5, "A şıkkı", "Yönetim", "Soru 5, A şıkkı, Yönetim", "Aşağıdakilerden hangisi yönetimin || Planlama"], reason: "Soru 5, A, Yönetim || Aşağıdakilerden hangisi yönetimin || Planlama");
    }
    {
      final a = parseAnswer("Soru 15 Ceyhan -39");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [15, "C şıkkı", "-39", "Soru 15, C şıkkı, -39", ""], reason: "Soru 15 Ceyhan -39");
    }
    {
      final a = parseAnswer("Soru 16, C,-39");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [16, "C şıkkı", "-39", "Soru 16, C şıkkı, -39", ""], reason: "Soru 16, C,-39");
    }
    {
      final a = parseAnswer("Soru 17, D, √2");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [17, "D şıkkı", "√2", "Soru 17, D şıkkı, √2", ""], reason: "Soru 17, D, √2");
    }
    {
      final a = parseAnswer("Soru 18, B, (x+1)");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [18, "B şıkkı", "(x+1)", "Soru 18, B şıkkı, (x+1)", ""], reason: "Soru 18, B, (x+1)");
    }
    {
      final a = parseAnswer("Soru 19, A, a/b");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [19, "A şıkkı", "a/b", "Soru 19, A şıkkı, a/b", ""], reason: "Soru 19, A, a/b");
    }
    {
      final a = parseAnswer("Soru 20, E, - ab");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [20, "E şıkkı", "ab", "Soru 20, E şıkkı, ab", ""], reason: "Soru 20, E, - ab");
    }
    {
      final a = parseAnswer("soru 22 , b , metin , devam");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [22, "B şıkkı", "metin , devam", "Soru 22, B şıkkı, metin , devam", ""], reason: "soru 22 , b , metin , devam");
    }
    {
      final a = parseAnswer("Soru 23; C; Hasar");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [23, "C şıkkı", "Hasar", "Soru 23, C şıkkı, Hasar", ""], reason: "Soru 23; C; Hasar");
    }
    {
      final a = parseAnswer("Soru 24: D: Prim");
      expect([a.number, a.option, a.text, a.spoken, a.trace], [24, "D şıkkı", "Prim", "Soru 24, D şıkkı, Prim", ""], reason: "Soru 24: D: Prim");
    }
  });

  test('çok satırlı cevap: düşünme kısmı atılır, aynı numaranın ilki kalır', () {
    final rows = parseAnswerLines(answersPart("Düşünüyorum...\n=== CEVAPLAR ===\nSoru 1, A, Bir\nSoru 2, B, İki\nSoru 1, C, Tekrar\nSORU YOK\n\nSoru 3, Denizli, Üç || kök || şık"));
    expect([for (final r in rows) r.spoken], ["Soru 1, A şıkkı, Bir", "Soru 2, B şıkkı, İki", "Soru 3, D şıkkı, Üç"]);
    expect(isNoQuestion("Görüntüde\nSoru yok."), true);
  });

  test('soru izi karşılaştırması Windows programıyla aynı', () {
    expect(compareTraces("Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet"), "same");
    expect(compareTraces("Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "Asagidakilerden hangisi sigortanin temel ilkelerinden || Azami iyi niyet"), "same");
    expect(compareTraces("Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "Reasüransın temel amacı aşağıdakilerden hangisidir || Riski paylaşmak"), "different");
    expect(compareTraces("Aşağıdakilerden hangisi doğrudur || Yalnız I", "Aşağıdakilerden hangisi doğrudur || I ve II"), "different");
    expect(compareTraces("Aşağıdakilerden hangisi doğrudur", "Aşağıdakilerden hangisi yanlıştır"), "same");
    expect(compareTraces("abc", "Aşağıdakilerden hangisi"), null);
    expect(compareTraces("Bankaların pasif işlemleri arasında", "Bankaların pasif işlemleri arasında yer alan kalemler hangileridir || A"), "same");
    expect(compareTraces("x + 3 = 7 ise x kaçtır || 2", "x + 3 = 9 ise x kaçtır || 4"), "different");
    expect(normalized("Çığ ŞÖ-Ü İIı 12 âî!"), "cigsouiii12ai");
    expect(normalized("Kâr payı: %5,5"), "karpayi55");
    { final r = likeness("abcdefgh", "abcdxfgh"); expect(r.$1, closeTo(0.5, 1e-9)); expect(r.$2, closeTo(0.5, 1e-9)); }
    { final r = likeness("ab", "ab"); expect(r.$1, closeTo(1.0, 1e-9)); expect(r.$2, closeTo(1.0, 1e-9)); }
    { final r = likeness("ab", "abc"); expect(r.$1, closeTo(0.0, 1e-9)); expect(r.$2, closeTo(0.0, 1e-9)); }
    { final r = likeness("sigortaninilkeleri", "sigortailkeleri"); expect(r.$1, closeTo(0.7586206896551724, 1e-9)); expect(r.$2, closeTo(0.8461538461538461, 1e-9)); }
  });

  test('aynı numaralı sorunun yeri (Başka Bölüm) Windows programıyla aynı', () {
    expect(placeAnswer("Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "A şıkkı x", []), (0, false));
    expect(placeAnswer("Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "B şıkkı y", [KnownAnswer(0, "Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "A şıkkı x")]), (0, true));
    expect(placeAnswer("Reasüransın temel amacı aşağıdakilerden hangisidir || Riski paylaşmak", "B şıkkı y", [KnownAnswer(0, "Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "A şıkkı x")]), (1, false));
    expect(placeAnswer("Reasüransın temel amacı aşağıdakilerden hangisidir || Riski paylaşmak", "C şıkkı z", [KnownAnswer(0, "Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "A şıkkı x"), KnownAnswer(1, "Reasüransın temel amacı aşağıdakilerden hangisidir || Riski paylaşmak", "B şıkkı y")]), (1, true));
    expect(placeAnswer("Enflasyonun tanımı aşağıdakilerden hangisidir || Fiyatlar genel düzeyinin", "C şıkkı z", [KnownAnswer(0, "Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "A şıkkı x"), KnownAnswer(1, "Reasüransın temel amacı aşağıdakilerden hangisidir || Riski paylaşmak", "B şıkkı y")]), (2, false));
    expect(placeAnswer("", "C şıkkı z", [KnownAnswer(0, "Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "A şıkkı x")]), (0, true));
    expect(placeAnswer("Enflasyonun tanımı aşağıdakilerden hangisidir || Fiyatlar genel düzeyinin", "D şıkkı", [KnownAnswer(0, "Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "A"), KnownAnswer(1, "Reasüransın temel amacı aşağıdakilerden hangisidir || Riski paylaşmak", "B"), KnownAnswer(2, "Faiz nedir sorusu || Bir", "C"), KnownAnswer(3, "Kur riski nedir sorusu || İki", "E")]), (0, true));
    expect(placeAnswer("Reasüransın temel amacı aşağıdakilerden hangisidir || Riski paylaşmak", "B şıkkı y", [KnownAnswer(1, "Reasüransın temel amacı aşağıdakilerden hangisidir || Riski paylaşmak", "A şıkkı q")]), (1, true));
  });

  test('kullanıcı mesajları Windows programıyla kelimesi kelimesine aynı', () {
    expect(pageText(7, 3, ['0,0–0,5 sn', '0,5–1,0 sn (bulanık kare)', '1,0–1,5 sn'], extra: 'Kısa yaz'), "İpucu: görüntülerdeki ilk sorunun numarası okunamazsa ona Soru 7 de ve sırayla devam et. Numara okunuyorsa sıraya değil okunan numaraya uy.\n\nBu mesajda 3 fotoğraflık PDF (zaman sırasıyla seçilmiş net kareler) var. Kareler zaman sırasındadır ve birbirini kısmen örter; bir soru birkaç kareye bölünmüş olabilir: parçaları ortak satırlardan ve şık harflerinden eşleyip birleştir, soruyu bütün olarak çöz. Görüntülerde görünen bütün sayfalardaki bütün soruları, her biri ayrı satırda cevapla.\n\nÇekim serbest taramaydı: kullanıcı kamerayı kitapçık sayfalarının üzerinde yakından ve yavaşça gezdirdi, saniyede İKİ kare alındı; sayfanın tamamını gösteren kare yoktur. Ardışık kareler birbirini büyük ölçüde örter: aynı satır birçok karede görünür. Her yeri en net ve bozuksuz göründüğü kareden oku; aynı soruyu ya da satırı birden çok kez sayma. Etiketinde \"(bozuk kare)\" ya da \"(bulanık kare)\" yazan kare zayıftır: yalnız başka karede olmayan yeri ondan oku. Sayfa çoğu zaman iki sütundur: sorular önce sol sütunda yukarıdan aşağı, sonra sağ sütunda akar. Bir soru birkaç kareye bölünmüşse parçaları ortak satırlardan birleştir ve soruyu bütün olarak çöz. PDF sayfalarının sırası ve programın verdiği etiketler: 1) 0,0–0,5 sn; 2) 0,5–1,0 sn (bulanık kare); 3) 1,0–1,5 sn. ETİKETLER YALNIZ İPUCUDUR, kesin değildir: kullanıcı parçaları sırasız ya da karışık göstermiş, bir parçayı atlamış ya da aynı yeri iki kez göstermiş olabilir; etiket ile içerik çelişirse İÇERİĞE güven. Her görüntünün hangi sayfaya ve sayfanın neresine ait olduğunu etiketten değil içerikten bul: sayfa numarası, soru numaraları, satırların akışı, komşu görüntülerle ortak satırlar. Aynı sayfanın karelerini önce içeriğe göre sütun sütun, yukarıdan aşağı sırala, sonra birleştir; farklı sayfaların parçalarını karıştırma.\n\nKullanıcının ek talimatı: Kısa yaz");
    expect(pageText(1, 2, const []), "İpucu: görüntülerdeki ilk sorunun numarası okunamazsa ona Soru 1 de ve sırayla devam et. Numara okunuyorsa sıraya değil okunan numaraya uy.\n\nBu mesajda 2 fotoğraflık PDF (zaman sırasıyla seçilmiş net kareler) var. Kareler zaman sırasındadır ve birbirini kısmen örter; bir soru birkaç kareye bölünmüş olabilir: parçaları ortak satırlardan ve şık harflerinden eşleyip birleştir, soruyu bütün olarak çöz. Görüntülerde görünen bütün sayfalardaki bütün soruları, her biri ayrı satırda cevapla.");
    expect(captureText(4, 9), "İpucu: soru numarası görüntüden okunamazsa bu soruyu Soru 4 say. Numara okunuyorsa sıraya değil okunan numaraya uy.\n\nBu mesajda sorunun 9 sayfalık PDF'i (saniyede bir çekilmiş ardışık fotoğraflar) var. Görüntülerin ortasındaki soruyu cevapla; kenarlardan yarım görünen diğer soruları dikkate alma.");
    expect(captureText(1, 3, extra: ' Kısa yaz ', passage: 'Paragraf notu'), "İpucu: soru numarası görüntüden okunamazsa bu soruyu Soru 1 say. Numara okunuyorsa sıraya değil okunan numaraya uy.\n\nBu mesajda sorunun 3 sayfalık PDF'i (saniyede bir çekilmiş ardışık fotoğraflar) var. Görüntülerin ortasındaki soruyu cevapla; kenarlardan yarım görünen diğer soruları dikkate alma.\n\nKullanıcının ek talimatı: Kısa yaz\n\nParagraf notu");
    expect(captureText(4, 9, video: true), "İpucu: soru numarası görüntüden okunamazsa bu soruyu Soru 4 say. Numara okunuyorsa sıraya değil okunan numaraya uy.\n\nBu mesajda sorunun 9 sayfalık PDF'i (saniyede bir çekilmiş ardışık fotoğraflar) ve aynı sürenin kısa videosu var. Görüntülerin ortasındaki soruyu cevapla; kenarlardan yarım görünen diğer soruları dikkate alma.");
    expect(captureText(2, 5, extra: 'Not', passage: 'Paragraf', video: true), "İpucu: soru numarası görüntüden okunamazsa bu soruyu Soru 2 say. Numara okunuyorsa sıraya değil okunan numaraya uy.\n\nBu mesajda sorunun 5 sayfalık PDF'i (saniyede bir çekilmiş ardışık fotoğraflar) ve aynı sürenin kısa videosu var. Görüntülerin ortasındaki soruyu cevapla; kenarlardan yarım görünen diğer soruları dikkate alma.\n\nKullanıcının ek talimatı: Not\n\nParagraf");
    expect(docText(5, name: 'deneme.pdf', extra: 'not', pages: (3, 4, 10)), "Ekteki PDF bir soru belgesidir (dosya adı: deneme.pdf). Belgedeki bütün soruları çöz ve her biri için ayrı satır yaz. İpucu: belgede soru numarası okunamıyorsa ilk soruya Soru 5 de ve sırayla devam et; numara okunuyorsa okunan numaraya uy. Bu PDF, 10 sayfalık belgenin 3-4. sayfalarıdır; yalnız bu sayfalardaki soruları cevapla. Sayfanın başında ya da sonunda yarım kalan bir soru varsa görünen kısmına göre en olası şıkkı yaz.\n\nKullanıcının ek talimatı: not");
    expect(docText(null), "Ekteki PDF bir soru belgesidir. Belgedeki bütün soruları çöz ve her biri için ayrı satır yaz. Soru numaralarını belgeden oku ve aynen yaz.");
  });
}
