# Telefona kurulum

Uygulama tamamen **telefonda ve internetsiz** çalışır. Her telefona üç şey
kurulur: **uygulama**, bir kez aktarılan **yapay zeka model paketi** (Türkçe
konuşma tanıma, Türkçe ve İngilizce ses, dil modeli ve anlam araması) ve isteğe bağlı
**kütüphane paketleri** (hazır öğrenilmiş kitaplar, MEB kitapları,
İngilizce–Türkçe sözlük, Vikipedi).

| Telefon | Uygulama | Model paketi |
| --- | --- | --- |
| Samsung Galaxy S25 FE | `egitim-asistani.apk` | `egitim-asistani-modeller-samsung.tar.001`, `.002`, … (parçaların **hepsi**, ~3 GB; güçlü Qwen3.5 4B) |
| iPhone 12 mini | `egitim-asistani-iphone.ipa` | `egitim-asistani-modeller-iphone.tar` (parçalıysa hepsi, ~1,7 GB; dengeli Qwen3.5 2B) |

Kütüphane paketleri (iki telefonda da aynı):

| Paket | İçerik |
| --- | --- |
| `egitim-asistani-kutuphane-kitaplar.tar` (~160 MB) | Hazır öğrenilmiş 8 AÖF kitabın (Kitaplarım'a ve Bilgi Bankası'na eklenir), MEB Açık Öğretim Lisesi / Ortaokulu kitapları (90 kitap) ve İngilizce–Türkçe sözlük (235 bin madde) |
| `egitim-asistani-kutuphane-vikipedi.tar` (~1 GB) | Türkçe Vikipedi (422 bin maddenin giriş bölümleri; genel kültür) |

> Bir paketi açarken telefonda paketin kendisi kadar **ek boş alan** gerekir.
> Aktarımdan sonra paket dosyaları silinebilir; uygulama bunu sorar.

---

## Samsung Galaxy S25 FE

1. `egitim-asistani.apk` ve model paketi parçalarını telefona al (Wi-Fi'de
   indir ya da bilgisayardan USB kabloyla **İndirilenler** klasörüne kopyala).
2. **Dosyalarım → İndirilenler** → `egitim-asistani.apk`'ya dokun.
   *"Bilinmeyen uygulamalar"* uyarısında **Ayarlar → Bu kaynaktan izin ver**,
   geri dön → **Yükle**. *Play Protect* uyarısı çıkarsa **Ayrıntılar → Yine de
   yükle** (uygulama Play Store'dan gelmediği için; normal).
3. Uygulamayı aç → **Model paketini seç** → İndirilenler'de paket parçalarının
   **hepsini** işaretle (birine uzun bas, sonra diğerlerine dokun) → **Seç**.
4. Aktarım birkaç dakika sürer, internet kullanmaz. Bitince **Paketi sil**
   de (modeller uygulamaya alındı; dosyalar gereksiz).
5. Mikrofon ve kamera izni istendiğinde **İzin ver**.

## iPhone 12 mini (Windows bilgisayarla, ücretsiz)

Apple, App Store dışındaki uygulamaların bir Apple kimliğiyle imzalanmasını
ister. Bunu ücretsiz **Sideloadly** yapar.

1. Windows bilgisayara **iTunes** (Apple'ın sitesinden ya da Microsoft
   Store'dan *Apple Aygıtları*) ve **Sideloadly**'yi (sideloadly.io) kur.
2. iPhone'u kabloyla bağla, telefonda *"Bu bilgisayara güven"* de.
3. `egitim-asistani-iphone.ipa`'yı Sideloadly penceresine sürükle, Apple
   kimliğini (e-posta) yaz → **Start**. İstendiğinde şifreni ve gelen
   doğrulama kodunu gir.
4. iPhone'da **Ayarlar → Gizlilik ve Güvenlik → Geliştirici Modu**'nu aç
   (telefon yeniden başlar), sonra **Ayarlar → Genel → VPN ve Cihaz Yönetimi**
   → Apple kimliğin → **Güven**.
5. **Model paketini iPhone'a kopyala:** iTunes'ta (ya da Apple Aygıtları'nda)
   iPhone → **Dosya Paylaşımı / Dosyalar** → **Eğitim Asistanı** →
   `egitim-asistani-modeller-iphone.tar` dosyasını (parçalıysa hepsini) bu
   alana sürükle. Kopyalama birkaç dakika sürer.
   *(Alternatif: dosyayı iCloud Drive'a koyup iPhone'da Dosyalar uygulamasıyla
   indirmek.)*
6. Uygulamayı aç → **Kopyaladığın paketi kur** (iCloud'dan aldıysan **Model
   paketini seç** → Dosyalar'dan seç). Bitince **Paketi sil**.
7. Mikrofon ve kamera izni istendiğinde **İzin ver**.

> **7 gün kuralı:** ücretsiz Apple kimliğiyle imza 7 gün geçerlidir. Haftada
> bir iPhone'u bağlayıp Sideloadly ile aynı `.ipa`'yı yeniden yükle
> (Sideloadly bilgisayar açıkken Wi-Fi üzerinden kendiliğinden de
> yenileyebilir). Yenilemek kitapları, öğrenilenleri ve modelleri **silmez**.

---

## Kütüphane paketleri (iki telefonda da)

Model paketi kurulduktan sonra:

- **Samsung:** paket dosyalarını İndirilenler'e al → uygulamada **Ayarlar →
  Kütüphaneler → Kütüphane paketi kur** → bir paketin **bütün parçalarını**
  birlikte seç. Diğer paket için aynısını tekrarla.
- **iPhone:** paket dosyalarını model paketi gibi iTunes / Apple Aygıtları ile
  **Eğitim Asistanı** klasörüne sürükle → **Ayarlar → Kütüphaneler →
  Kopyaladığın kütüphane paketlerini kur** (hepsi sırayla kurulur).

Kurulunca asistan önce senin kitaplarında arar; orada yoksa MEB kitaplarında,
sonra Vikipedi'de arar ve cevabın altında kaynağı gösterir (ör. *Vikipedi ·
Yunus Emre*). Sözlük genel aramaya karışmaz: *"meticulous ne demek?"*,
*"undermine kelimesinin anlamı nedir?"* gibi sorularda ve İngilizce kelime
sorularında kullanılır. Bir kütüphaneyi Ayarlar'dan kapatabilir ya da
kaldırabilirsin.

---

## Kullanım

Alttaki menü: **Asistan** (soru sor), **Kitaplarım** (kitap ekle, sesli
oku), **Bilgi Bankası** (kitaplardan öğrenilen tanımlar), **Ayarlar**.

- **Kitap ekle:** Kitaplarım → **Kitap ekle**. PDF, Word (.docx) veya metin
  (.txt). Taranmış PDF sayfaları telefonda okunur (OCR). Kitap hemen
  aranabilir olur; anlam dizini arka planda hazırlanır (ekranın üstünde
  ilerleme görünür).
- **Asistanla konuş:** mikrofona dokun ve sorunu söyle. Sustuğunda dinleme
  biter; yapay zeka cevabı belgene dayanarak açıklar ve cümle cümle sesli okur.
  Kaynak ve sayfa her cevabın altında yazar.
- **Sohbet modu** (Asistan ekranında sağ üstteki konuşma balonu): cevap
  okununca asistan seni kendiliğinden yeniden dinler; elleri serbest
  konuşursun. "Peki neden?" gibi devam soruları önceki konuyla anlaşılır.
- **Sözünü kesme:** sohbet modunda asistan konuşurken sen konuşmaya başlarsan susar ve
  seni dinler. *"Kaldığın yerden devam et"* dersen anlatmayı sürdürür; başka
  bir şey sorarsan yeni soruna cevap verir. *"Dur"*, *"yeter"* dersen bekler.
  (Ayarlar → *Konuşurken sözümü kesebileyim*.) Kulaklıkla en iyi çalışır.
- **Kamera:** kitaptaki soruyu kameraya göster → *Bak ve oku* → *Bununla sor*.
  Sayfada birden çok soru varsa hangisini istediğini sorar (dokun ya da numarasını
  söyle). Az önce çözdüğü soruyu yeniden gösterirsen tekrar çözmez, önceki cevabı söyler.
- **Okuma parçası:** "31-34. soruları parçaya göre cevaplayınız" gibi bir metni
  kameraya gösterince parça saklanır; sonra gösterdiğin parça sorularına
  kendiliğinden eklenir (parça başka sayfada olsa bile).
- **Toplu tarama:** *"Kamerayı aç"*, *"sorulara bak"* ya da Asistan ekranındaki
  toplu tarama düğmesi. Kamera açık kalır, sayfaları sırayla göster (her 4 saniyede
  bir kendiliğinden okur ya da *"çek"* de). Sayfa sonunda bölünen soru sonraki
  sayfayla birleştirilir. *"Çekim bitti"*, *"soruları cevaplamaya başla"* ya da
  *"kamerayı kapat"* deyince sorular sırayla çözülür ve her cevap sesli söylenir.
  Aralarda *"dur"*, *"devam et"*, *"tekrar söyle"*, *"neden"*, *"12. soruya dön"*
  diyebilirsin. Telefon ısınırsa ya da pil azalırsa mola verir; bitince bildirim
  gösterir.
- **Sesli komutlar:** *"Ayarları aç"*, *"hata defterini göster"*, *"geçmişi aç"*,
  *"hızlı çözümü kapat"*, *"derin düşünmeyi aç"*, *"daha yavaş oku"*, *"sohbet
  modunu aç"*, *"çevrimiçi yardımı kapat"*… Soru gibi söylenen cümleler
  (*"Ayarlar nedir?"*) komut sayılmaz.
- **Geçmiş:** Asistan ekranının üstündeki saat simgesi. Sorduğun bütün sorular
  ve cevaplar; arayabilir, *Yeniden sor* diyebilirsin.
- **Ana ekran kısayolları:** uygulama simgesine uzun bas → *Kamerayla soru çöz*,
  *Testi tara*, *Geçmiş*.
- **Emin olmadığında söyler:** *"Emin değilim: B ile D arasında kaldım"*.
- **Çevrimiçi yardım (isteğe bağlı, Ayarlar → Çevrimiçi yardım):** internet
  varken kitaplarında bulunmayan bilgiyi Vikipedi'de ve web'de arar (anahtar
  gerekmez); bulduklarını kaynağıyla Bilgi Bankası'na kaydeder, sonra internetsiz
  de kullanır. Bir API anahtarı girersen (ör. Gemini: aistudio.google.com → *Get
  API key*; anahtarı kopyala, yapıştır düğmesine bas, *Bağlantıyı dene*) emin
  olmadığı sınav sorusunu büyük modele de çözdürür ve iki cevabı karşılaştırır.
  *Her soruda* seçilirse her soruda karşılaştırır. Anahtar yalnızca telefonda
  kalır, yedeğe konmaz. İnternet yoksa uygulama her zamanki gibi çalışır.
- **Yedek ve eğitim verisi (Ayarlar):** *Yedekle* bilgi bankasını, Hata
  defterini, geçmişi ve ayarları tek dosyaya kaydeder (Drive'a ya da
  bilgisayara); *Yedekten geri yükle* ile geri alırsın. *Eğitim verisini dışa
  aktar* doğrulanmış çözümleri (onayladıkların, düzelttiklerin, çevrimiçi modelin
  aynı bulduğu cevaplar) Kaggle'daki eğitim defterine verilecek dosya olarak kaydeder.
- **Test sorusu çözme:** soruyu şıklarıyla birlikte yaz (`A) … B) …`), kameradan
  okut ya da sesli söyle (*"… hangisine aittir? a şıkkı mitoz, be şıkkı mayoz, ce
  şıkkı …"*). Asistan kitaplarından öğrendiği tanım ve bilgileri bulur, her şıkkı
  tek tek değerlendirir (✓ uyar / ✗ uymaz ve gerekçesi) ve *"Cevap ce şıkkı: …
  çünkü …"* diye söyler. "…değildir", "…söylenemez" gibi olumsuz sorularda uymayan
  şıkkı seçer. Öncüllü (I, II, III) ve doğru/yanlış soruları da çözer.
- **Sınav soruları (YDS / YÖKDİL / ALES):** asistan sorunun türünü kendisi
  tanır (YDS/YÖKDİL'de kelime, dil bilgisi, bağlaç, cümle tamamlama, çeviri,
  paragraf tamamlama, ilgisiz cümle, diyalog, durum, okuma; ALES'te sayısal alt
  türler, sözel mantık ve paragraf türleri) ve o türün uzman çözüm yöntemini,
  konu notunu, uygulamayla gelen çözümlü örneklerden en benzerini ve Hata
  defterindeki benzer hatayı kullanarak çözer; kitaplarda aramaz.
  - **ALES sayısal:** asistan denklemi kurar, hesabı uygulama yapar (yanlış
    hesap olmaz) ve sonucu şıklarla eşler. Sorunun konusuna göre formül
    sayfası (ör. yüzde-kâr-karışım, hız-işçi, sayma-olasılık, üçgen, çember)
    kullanılır. Bulunan sonuç hiçbir şıkka uymazsa **şıklardan gider**: her
    şıkkı denkleme koyup sağlayanı seçer.
  - **Sözel mantık:** asistan bilgileri koşullara çevirir (*"Ahmet = Cansu − 1"*,
    *"yan yana"*, *"aralarında tam 2 kişi"*, *"A birinciyse B üçüncü"*), uygulama
    bütün yerleşimleri dener. "Kesinlikle doğrudur" bütün olası yerleşimlerde,
    "olabilir" en az birinde, "olamaz" hiçbirinde doğru olanı seçer.
  - **Paragraf ve İngilizce:** yalnızca verilen metne dayanır; kelime
    sorularında şıkların sözlük anlamları da kullanılır.
  - **Hız ve doğruluk:** 40 soruluk zor denemede Samsung'daki 4B model 39
    sorunun 35'ini doğru çözdü (İngilizce 18/19, sayısal 12/13); soru başına
    birkaç dakika sürebilir. **Ayarlar → Soru çözme kipi:** *Otomatik*
    (Samsung'da varsayılan) kelime, dil bilgisi ve paragraf sorularını hızlı,
    sayısal ve mantık sorularını en isabetli kipte çözer; *Hızlı* her soruda
    yaklaşık 2,5 kat hızlıdır, doğruluk biraz düşer (denemede 33/40); *Tam* en
    isabetli ve en yavaştır. iPhone'daki 2B modelde *Hızlı* varsayılandır
    (denemede 27/40, sayısal ve mantıkta zayıf). **Soru çözerken derin düşün**
    daha da yavaştır; çok zor sorularda dene.
- **Kelime anlamı:** *"precipitate ne demek?"* → sözlükteki Türkçe anlamlar,
  İngilizce tanım ve eş anlamlılar (Türkçe anlamı sesli okunur). İngilizce
  cümleler İngilizce sesle okunur.
- **Cevap yanlışsa:** cevabın altındaki **Yanlış, düzelt** ile doğru şıkkı seç.
  Nedenini yazmana gerek yok: asistan doğru cevabın neden doğru, kendi
  cevabının neden yanlış olduğunu kendisi çıkarır (sayısal soruda doğru cevaba
  götüren denklemi kurup kodla doğrular) ve bunu **Hata defteri**ne yazar.
  Aynı soru tekrar sorulursa — şıkların sırası değişse bile — öğrettiğin cevabı
  verir; **aynı türden** yeni bir soruda (ör. YDS bağlaç sorusu, ALES yüzde
  problemi) en benzer düzeltmeyi modele "daha önce yapılan hata" olarak
  gösterir, böylece aynı hatayı tekrarlamaz. Ders kitabı sorularında düzeltme
  kitaptan önce kullanılır. Doğruysa **Doğru**'ya basmak çözümü hatırlatır.
- **Alıştırma:** Bilgi Bankası → Hata defteri → **Alıştırma**. Cevap anahtarı
  olan bir test dosyası seç (TXT, Word ya da PDF; sorular numaralı, şıklar
  A)–E), her sorunun altında "Cevap: C" ya da sonda "CEVAP ANAHTARI" ve
  "1-C 2-A …"). Asistan soruları kendi kendine çözer, anahtarla karşılaştırır,
  yanlışlarının nedenini çıkarıp Hata defterine yazar ve hangi türde kaç doğru
  yaptığını gösterir. Ne kadar çok test çözdürürsen o kadar çok ders birikir.
  Uzun sürer: telefon şarjdayken çalıştır (ekran açık kalır).
- **Hata defteri:** Bilgi Bankası → **Hata defteri**. Düzeltilen sorular
  türüne göre (YDS/YÖKDİL kelime, ALES sayısal yüzde…) listelenir; hangi türde
  zorlandığını görür, kayıtları gözden geçirir ya da silersin.
- **Bilgi Bankası:** kitaplarından çıkarılan tanım ve kavramlar. Arayabilir, sesli dinleyebilir, yanlış öğrenileni silebilir,
  **Bilgi öğret** ile kendin bilgi ekleyebilirsin.
- **Sesli okuma:** Kitaplarım'da bir kitaba dokun; bir paragrafa dokununca
  oradan itibaren okunur.
- **Ayarlar:** mikrofon (telefon / USB / kablolu / Bluetooth), **konuşma dili**
  (Türkçe / İngilizce / Otomatik — İngilizce soruları sesle soracaksan), ses çıkışı
  (hoparlör / kulaklık / Bluetooth / USB), kamera (telefon / USB / Wi-Fi),
  okuma hızı, cevap uzunluğu, yapay zeka seçenekleri (*Soru çözerken derin
  düşün*: zor sorularda daha isabetli ama 2-4 kat yavaş). **Mikrofonu dene** ve
  **Sesi dene** ile seçtiğin cihazı hemen sınayabilirsin.

Cevap türleri ekranda etiketlidir (test sorularında: **Soru çözümü · yapay
zeka**, **· kitaptan tahmin** (yapay zeka yokken) veya **· öğrettiğin cevap**):
**Yapay zeka · belgeye dayalı** (cümleler belgeyle karşılaştırıldı; belgede
doğrulanamayan cümle soluk görünür ve okunmaz), **Belgeden alıntı**,
**Genel bilgi · belgede yok** (ayarlardan kapatılabilir), **Belgelerde yok**.

## Güncelleme

Yeni bir sürüm verildiğinde yalnızca uygulama dosyasını (APK / IPA) eskisinin
üzerine kur; **eskisini silme**. Kitapların, Bilgi Bankası ve kurulu model
paketi korunur. Model paketi ancak ayrıca yenisi verilirse yeniden aktarılır
(Ayarlar → Model paketi → *Model paketini değiştir*).

---

## Sorun giderme

**"Uygulama yüklenmedi / paket çakışıyor".** Telefonda başka imzalı eski bir
sürüm var: eskisini kaldırıp yenisini kur.

**"Bu dosya bir model paketi değil" / "dosyalar eksik".** Kopyalama yarım
kalmış olabilir ya da parçalardan biri seçilmemiştir. Paketi yeniden kopyala;
parçalıysa hepsini birlikte seç.

**"Dil modeli yüklenirken uygulama kapandı".** Telefonun belleği o an
yetmemiş olabilir (diğer uygulamaları kapatıp yeniden dene). Art arda iki kez
olursa uygulama yapay zekayı kapatır ve soruları kitaplardan arayarak
cevaplamaya devam eder; Ayarlar → Yapay zeka → **Dil modelini yeniden dene**
ile tekrar açabilirsin.

**Yapay zeka yavaş, telefon ısınıyor.** Ayarlar'da *Cevap uzunluğu: Kısa* seç
veya *Yapay zeka açıklasın*'ı kapat (alıntı modu çok hafiftir). Uygulama
ısınınca kendiliğinden alıntı moduna geçer.

**Test sorusu yanlış çözüldü.** *Yanlış, düzelt* ile öğret. Sık oluyorsa:
konuyu anlatan kitabı/notu ekle (asistan kitapta olmayanı bilemez), Ayarlar'da
*derin düşünme*yi aç. Şekil veya grafik içeren sorular çözülemez.

**Ses algılanamadı.** Ayarlar → **Mikrofonu dene**. Harici mikrofon seçiliyse
takılı olduğundan emin ol.

**Yer.** Samsung'da uygulama ~120 MB + modeller ~3 GB; iPhone'da uygulama
~60 MB + modeller ~1,7 GB. Kurulumdan sonra paket dosyasını silersen ek yer
kalmaz.
