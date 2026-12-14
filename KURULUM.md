# Telefona kurulum

Uygulama tamamen **telefonda ve internetsiz** çalışır. Her telefona üç şey
kurulur: **uygulama**, bir kez aktarılan **yapay zeka model paketi** (Türkçe
konuşma tanıma, Türkçe ve İngilizce ses, dil modeli ve anlam araması) ve isteğe bağlı
**kütüphane paketleri** (hazır öğrenilmiş kitaplar, MEB kitapları,
İngilizce–Türkçe sözlük, Vikipedi).

| Telefon | Uygulama | Model paketi |
| --- | --- | --- |
| Samsung Galaxy S25 FE | `egitim-asistani.apk` | `egitim-asistani-modeller-egitimli.tar` (parçalıysa `.001`, `.002`, … **hepsi**; ~1,8 GB) |
| iPhone 12 mini | `egitim-asistani-iphone.ipa` | aynı paket: `egitim-asistani-modeller-egitimli.tar` |

Paketteki dil modeli, programın 6.672 açıklamalı sorusuyla (1000 sözel mantık ve 1000 yeni YDS sorusu dahil)
**eğitilmiş Qwen3.5 2B**'dir; iki telefonda ve Windows'ta aynı model çalışır. Eğitimde hiç görülmemiş 116 deneme
sorusunda eğitilmemiş 2B 69, eğitilmiş 2B 90 soruyu doğru çözdü (sayısalda ve İngilizcede en büyük artış). Boyutu eski 2B ile aynıdır (dil modeli ~1,2 GB), bellek
kuralları değişmedi. Eski paketler (`-samsung` 4B, `-iphone` 2B) telefonda kuruluysa çalışmaya devam eder;
yeni paket Ayarlar → *Model paketini değiştir / yeniden kur* ile kurulur.

Kütüphane paketleri (iki telefonda da aynı):

| Paket | İçerik |
| --- | --- |
| `egitim-asistani-kutuphane-kitaplar.tar` (~160 MB) | Hazır öğrenilmiş 8 AÖF kitabın (Kitaplarım'a ve Bilgi Bankası'na eklenir), MEB Açık Öğretim Lisesi / Ortaokulu kitapları (90 kitap) ve İngilizce–Türkçe sözlük (235 bin madde) |
| `egitim-asistani-kutuphane-vikipedi.tar` (~1 GB) | Türkçe Vikipedi (422 bin maddenin giriş bölümleri; genel kültür) |

> Bir paketi açarken telefonda paketin kendisi kadar **ek boş alan** gerekir.
> Aktarımdan sonra paket dosyaları silinebilir; uygulama bunu sorar.

---

## Üç sürüm: tam, yalnız Sınav, yalnız Eğitim

Uygulamanın üç ayrı dosyası vardır; hangisi gerekiyorsa onu kur (üçü yan yana da durabilir):

| Sürüm | Samsung | iPhone | İçinde |
| --- | --- | --- | --- |
| Tam ("Eğitim Asistanım") | `egitim-asistanim.apk` | `egitim-asistanim-iphone.ipa` | Sınav ve Eğitim |
| Yalnız Sınav ("Eğitim Asistanım (Sınav Modülü)"; ana ekranda "Sınav Modülü") | `egitim-asistanim-sinav.apk` | `egitim-asistanim-iphone-sinav.ipa` | eski Sesli Kontrol'ün bütün özellikleri + Soru Çöz |
| Yalnız Eğitim ("Eğitim Asistanım (Eğitim Modülü)"; ana ekranda "Eğitim Modülü") | `egitim-asistanim-egitim.apk` | `egitim-asistanim-iphone-egitim.ipa` | eski Eğitim Asistanı: Asistan, Kitaplarım, Bilgi Bankası + Öğrenme |

- Tek bölümlü sürümde öteki bölüm derlenmiş uygulamaya hiç girmez; açılınca doğrudan o bölüm açılır.
- Her uygulamanın verisi ayrıdır: model paketini her birine ayrı kur.
- iPhone'da ücretsiz Apple kimliğiyle aynı anda en çok 3 uygulama kurulabilir; iki bölümü birlikte kullanacaksan tam sürümü kur.
- Yalnız Sınav sürümünün iPhone kestirme dönüş adresi `egitimasistanimsinav://` (tam sürüm `egitimasistanim://`): kestirmeler
  aynıdır, program adresi kendisi verir.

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
   iPhone → **Dosya Paylaşımı / Dosyalar** → **Eğitim Asistanım** →
   `egitim-asistani-modeller-egitimli.tar` dosyasını (parçalıysa hepsini) bu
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
  **Eğitim Asistanım** klasörüne sürükle → **Ayarlar → Kütüphaneler →
  Kopyaladığın kütüphane paketlerini kur** (hepsi sırayla kurulur).

Kurulunca asistan önce senin kitaplarında arar; orada yoksa MEB kitaplarında,
sonra Vikipedi'de arar ve cevabın altında kaynağı gösterir (ör. *Vikipedi ·
Yunus Emre*). Sözlük genel aramaya karışmaz: *"meticulous ne demek?"*,
*"undermine kelimesinin anlamı nedir?"* gibi sorularda ve İngilizce kelime
sorularında kullanılır. Bir kütüphaneyi Ayarlar'dan kapatabilir ya da
kaldırabilirsin.

---

## Kullanım

Uygulamanın adı **Eğitim Asistanım**. Görünümü eski iPhone **Sesli Kontrol** gibidir: açık gri zemin, beyaz
gruplar, mavi düğmeler; altta sekme çubuğu yoktur. Açılışta **ana ekran** gelir: **Sınav** ya da **Eğitim**
satırına dokunup o bölüme girersin; **Ayarlar** sağ üsttedir, **Ekranı kilitle** ve **Programı kapat** ana
ekrandadır. Her bölümün tek ana ekranı vardır; öteki ekranlar ana ekrandaki satırlardan açılır, sol üstteki
geri tuşu (ya da telefonun geri hareketi) bir önceki ekrana döndürür.

- **Sınav:** ana ekranı Sesli Kontrol ekranıdır (durum, kamera, komut düğmeleri, cevaplar); en altta **Soru Çöz**
  satırı: soruyu kameradan okut, söyle ya da yaz; yapay zeka çözer ve cevabı okur.
- **Eğitim:** ana ekranda **Öğrenme** (uygulama sana soru sorar, yanlışını açıklar), **Kitaplarım** (kitap ekle,
  sesli oku), **Bilgi Bankası** (kitaplardan öğrenilen tanımlar) satırları. Eğitim bölümü yalnız elle açılır.
- Tek bölümlü sürümler doğrudan o bölümün ana ekranıyla açılır. Simgeleri farklıdır: tam sürüm lacivert zeminde
  açık kitap ve yıldız, **Sınav** sürümü kırmızı zeminde kalem ve cevap kâğıdı, **Eğitim** sürümü yeşil zeminde
  açık kitap.
- **Ayarlar** dokununca açılan başlıklardan oluşur (biri açılınca öteki kapanır): **Yapay zeka** (firmalar, modeller, anahtarlar; telefondaki
  internetsiz model), **Sınav** (soru sorma biçimi, kamera, zamanlayıcı), **Eğitim**, **Ses**, **Model paketi**,
  **Hakkında**.
- **Yapay zeka firmaları ve modelleri** (Ayarlar → Yapay zeka): Gemini, Claude, ChatGPT ve Modal aynı ekranda,
  aynı düzende durur. Firmanın anahtarını gir, modelleri **Sınav** ve/veya **Eğitim** için işaretle.
- **Kendi sorularını yükle** (Eğitim → Öğrenme → sağ üstteki yükleme simgesi → **Dosya seç**): soruların olduğu
  PDF, Word ya da metin dosyasını seç. Uygulama soruları kendisi ayırır ve düzenler; dosyada cevap anahtarı
  (sonda "CEVAP ANAHTARI 1-C 2-A …" ya da her sorunun altında "Cevap: C") varsa onu kullanır. Düzeni karışık
  dosyaları ve cevabı olmayan soruları, Eğitim için işaretlediğin yapay zeka düzenler / çözer (bu sorularda
  "Cevabı yapay zeka buldu" yazar). Sorular dosyanın adıyla bir ders olur ve hemen sorulmaya başlar; aynı
  yerden silebilirsin.
- **Zamanlayıcı** (Ayarlar → Sınav): seçtiğin saatte uygulama açıksa Sınav bölümüne geçer.
- **Sınav ana ekranı (seri tarama):** Windows programındaki Sınav bölümünün aynısıdır. **Taramayı başlat** → kamerayı
  sayfaların üzerinde yavaşça gezdir → süre dolunca (varsayılan 60 sn) uygulama en net kareleri seçer, Sınav için
  işaretli modellere gönderir, cevapları kaydeder ve "Soru 5, B şıkkı, …" diye sırayla okur. **Durdur**, **Cevapları
  yeniden oku** (yalnız numara ve şık), **Sustur**, **Yeni test**. Okunamayan tarama gönderilmez; aynı soru yeniden
  taranırsa cevabı yenilenir, aynı numaralı başka soru "Başka Bölüm" diye ayrı saklanır. Kayıtlar `Sinav/<tarih-saat>`
  klasörüne yazılır (`cevaplar.txt`, `tarama_*.pdf`): **Samsung'da** Dâhili depolama → Documents → EgitimAsistanim → Sinav
  ("Dosyalarım"da ve bilgisayarda görünür; eski kayıtlar ilk açılışta buraya taşınır), **iPhone'da** Dosyalar → iPhone'umda →
  Eğitim Asistanım → Sinav. Uygulama kapanıp açılınca kaldığı yerden devam eder. Tarama ayarları: Ayarlar → Sınav → Tarama.
- **PDF'i gönder:** Sınav ana ekranında soru PDF'ini seçersin; belge az sayfalı parçalar hâlinde (Ayarlar > Sınav >
  "PDF: istek başına sayfa") yapay zekaya gider, cevaplar belge sırasıyla kaydedilir ve okunur.
- **Yerel model listede** (Ayarlar → Yapay zeka → Yapay zeka firmaları ve modelleri → en altta **Yerel model**):
  telefondaki internetsiz model öteki modellerle aynı listededir. **Yerel yapay zekanın sırası**:
  - *Yalnız ötekilere ulaşılamazsa* (varsayılan): internet yoksa, anahtar girilmemişse ya da modeller cevap veremezse
    yerel model cevaplar.
  - *İlk sırada*: önce yerel modelin cevabı okunur; ötekilerin cevabı gelince cevap onunla yenilenir (farklıysa ve
    "Cevap değişince yeniden sesli oku" açıksa yeniden okunur).
  - *Son sırada*: önce ötekilerin cevabı okunur; en son yerel modelin cevabı beklenir, farklı dediği sorular söylenir
    ("Yerel model 3. soruda B dedi"). Ötekiler cevap veremezse yerel cevap kullanılır.
  - *Yalnız yerel model*: Gemini, Claude, ChatGPT ve Modal hiç sorulmaz; her şey
    telefonda, internetsiz yapılır (yerel modelin göremediği şekilli sorular çözülemez).
  - *Kapalı*: yerel model kullanılmaz.
  Sınav (seri tarama, tek soru çekimi, sesle okunan soru, PDF, Soru Çöz) ve Eğitim (öğretmen) bölümlerinde geçerlidir.
  **Yerel model resim göremez:** kameradaki sorunun telefonda okunan yazısını, PDF'in yazısını ya da sesle okunan soruyu
  çözer; şekilli / grafikli soruyu ve yazısı okunamayan kareyi çözemez. Windows programında da aynı ayar vardır.
  Kameradan okunan yazıda program soruları ayırır: ortak paragrafı ("1. - 3. soruları aşağıdaki parçaya göre…") ilgili her
  soruya ekler, yan yana şıkları, iki sütunu, iki sayfayı, ardışık yarım kareleri (üst yarı + alt yarı) birleştirir; önceden
  "Paragrafı çek" ile çekilen paragraf da eklenir. En iyi sonuç için: telefonu sayfaya paralel ve dik tutun, tek sayfa ya da
  tek sütun çekin, ışık yeterli olsun (ters ya da yan tutulan kareyi program çevirmeyi dener).
  Yerel model Sınav sorusunu düşünürken kamera kapanır, bitince kendiliğinden açılır (otomatik taramada açık kalır).
  Küçük bellekli telefonda (iPhone 12 mini) model işini bitirince bellekten çıkarılır; bu yüzden orada yerel cevap birkaç
  saniye geç gelir. iPhone'da varsayılan "Yalnız ötekilere ulaşılamazsa" en güvenlisidir.
- **Sınav sorularını kim çözsün** (Ayarlar > Yapay zeka firmaları): "Yalnız Gemini / Claude / ChatGPT / Modal" seçiliyken
  o firmanın anahtarı ve kimliği dolu modelleri yuva sırasıyla denenir; "Çoklu"da "Sınav" işaretli modellerin hepsine
  aynı anda sorulur. Varsayılan, Windows programındaki gibi "Yalnız Gemini"dir.
- **Sesli komutlar** (Sınav ana ekranı açıkken; model paketi kurulu olmalı): "taramayı başlat", "durdur", "PDF gönder",
  "tekrar oku", "yeni test", "durum" ve aşağıda anlatılan öteki komutlar. Ayarlar > Sınav > "Sesli komutlar" ile kapatılır.
- **Kaynaklara göre cevaplama:** Ayarlar > Sınav > "Soruları verilen kaynaklara göre cevapla" > "Kaynakları yönet".
  Kitaplarını ve notlarını (PDF, .docx, .txt, .md) yüklersin; Gemini soruları bu kaynaklara bakarak cevaplar.
  Kaynaklar Gemini anahtarına bağlı depoda durur: Windows programından yüklediklerin telefonda da görünür.
- **LookCam Wi-Fi kamerası:** Ayarlar > Sınav > Kamera > "Wi-Fi kamera (LookCam)". Kameranın kimliğini (UID) ve
  parolasını gir (parola boşsa 123456). Önce telefonun Wi-Fi ayarlarından kameranın kendi ağına bağlan; "internet yok"
  uyarısında "bağlı kal" de. iPhone ilk bağlantıda "yerel ağdaki cihazları bulma" izni ister: izin ver. Bu kamera
  telefonlarda gerçek kamerayla denenemedi; görüntü gelmezse önizlemenin altındaki durum yazısını bildir.
- **Zamanlayıcı:** saat gelince Sınav açılır; "Saat gelince taramayı da başlat" açıksa kamera görüntüsü gelince tarama
  kendiliğinden başlar.
- **Okuma komutları ve bölümler** (eski iPhone Sesli Kontrol'deki gibi; düğmeleri Sınav ana ekranındadır, sesle de söylenir):
  "Cevapları tekrarla" (kısa okur, sonra "Devam, Tekrar ya da Bitir" diye sorar), "Son cevabı tekrarla", "Beşinci sorunun
  cevabını tekrarla", "Cevapsız soruları söyle", "Testi bitir" (önce onay ister; cevapları okur; tamamlayınca cevap sayısını
  ve cevapsızları söyler), "Bölümü tamamla", "Yardım", "Bir daha söyle". Program soru sorduğunda ekranda düğmeleri çıkar.
  Bölümler: Ayarlar > Sınav > Sınav bölümleri (her bölümün cevapları ayrı klasöre yazılır, numara 1'den başlar).
- **Otomatik tarama** (Sınav ana ekranı > "Otomatik tarama"; sesle "otomatik başlat"): program "Kameranın başlaması için lütfen
  1. soruyu okutunuz" der; soru kamerada görülünce "1. soru görüldü" deyip beşten geri sayar ve taramayı başlatır. Cevaplar
  okununca sıradaki soruyu ister; soru görülünce, en geç 45 saniye sonra yeni tarama başlar. Eksik kalan soruları hatırlatır;
  soru sayısı girilmişse (Ayarlar > Sınav > Otomatik tarama) o sayıya ulaşınca cevapları baştan okur ve sınavı tamamlar.
  "Başla" beklemeden başlatır, "Durdur" bitirir. Soruyu görmek için telefondaki yazı tanıma kullanılır (internet gerekmez).
- **Taramada süre anonsu ve sayfa denetimi** (Ayarlar > Sınav > Tarama; varsayılan kapalı): açıkken her 10 saniyede geçen süre
  söylenir; her 30 saniyede o sayfanın görüntülerine bakılır ("Birinci sayfa tamam. Sonraki sayfaya geçin."); sayfa bulanık ya da
  bozuksa nedeni söylenir ve o sayfa için bir kez 30 saniye daha verilir.
- **Soruyu sesle oku** (Sınav ana ekranındaki düğme; sesle "soru oku"): program "Dinliyorum" der. Soruyu şıklarıyla sesli oku, bitince
  **"Cevapla"** de (demesen de 15 saniye sessizlikte biter). Yazıya dökülen metin yapay zekaya gider; Sınav için yalnız Gemini
  seçiliyse ses kaydı da gider (Ayarlar > Sınav > Soruyu sesle okuma). Okumaya **"Ortak paragraf"** diye başlarsan paragrafı okuyup
  "Tamam" de; program hangi sorular için olduğunu sorar ("beş altı yedi, Tamam"); paragraf o sorularla birlikte gider.
  **"Ne duydun"** okuduğun sorunun yazıya dökülmüş hâlini söyler; **"Son soruyu sil"** en son cevabı onay alarak siler.
- **Soruyu çek** (düğme; sesle "soruyu çek"): kameranın önündeki tek soruyu 10 saniye çeker (Ayarlar > Sınav > Tarama: *Tek soru
  çekim süresi*) ve yalnız o soruyu cevaplar. Soruyu görüntünün ortasında tut.
- **Paragrafı çek** (düğme; sesle "paragrafı çek"): ortak paragrafı kamerayla çeker (en net 3 kare saklanır), hangi sorular
  için olduğunu sorar; paragraf sonraki "soruyu çek" ve "soru oku" istekleriyle birlikte gider.
- **Numarayı düzelt / Soru sil / "soruyu iptal et" / "soruyu atla" / "paragrafı iptal et":** bir kaydın numarası sesle
  değiştirilir; numarası söylenen kayıt onayla silinir; soru okunurken "soruyu iptal et" ya da "soruyu atla" denirse okunan soru
  gönderilmez; "paragrafı iptal et" okunan paragrafı bırakır, soru okunmuyorsa kayıtlı ortak paragrafı siler.
- **Kadraj kontrolü** (düğme; sesle "kadraj kontrolü"): kameranın o anki görüntüsüne bakılır ve durum söylenir ("Kadraj iyi…",
  "Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın."). Ayarlar → Sınav → Tarama → *Tek soru çekiminde sesle
  konumlandırma* açıkken "Soruyu çek"ten önce kadraj sesle tarif edilir, uygun olunca "Uygun." denir ve çekilir (en çok 20 sn).
  Otomatik taramada beklenen soru görülmüyorsa nedeni söylenir. Eski iPhone programındaki gibi eğiklik, parlama, "çok yakın",
  kâğıdın kenarları ve kameranın hızlı kaydırılması da söylenir (Ayarlar → Sınav → *Sesle konumlandırmanın ayrıntıları*);
  *Eğik sayfayı düzelt* ve *Yazının yönünü kendiliğinden bul* ayarları sayfayı PDF'e düz ve dik koyar.
- **Gönderilemeyen tarama:** internet yokken ya da yapay zeka cevap vermediğinde tarama saklanır; sonraki başarılı gönderimden
  sonra kendiliğinden, ya da **Bekleyenleri gönder** düğmesiyle (sesle "bekleyenleri gönder") yeniden gönderilir.
- **Sesli raporlar:** "internet raporu", "mikrofon durumu", "kulaklık durumu", "ses seviyesi", "kamera durumu", "kamera pili",
  "şarj durumu", "ısı durumu", "ram durumu", "genel rapor" (ekranda **Genel rapor** düğmesi). **Ses:** "sesi aç", "sesi kıs",
  "sesi yüzde elli yap" (programın konuşma sesi; Ayarlar → Ses → *Konuşma sesi*; daha yükseği için telefonun ses tuşları).
  **Kamera ayarı:** "görüntü kalitesini yüksek / düşük yap", "önizlemeyi aç / kapat", "konumlandırmayı aç / kapat".
- **Soru videosu ve deneme çekimi:** *Soru videosunu da gönder* açıkken (varsayılan) tek soru çekiminde saniyede iki karelik
  kısa video da Gemini'ye gider (sığarsa; sesle "videoyu gönder / gönderme", "video süresini sekiz saniye yap"). **Deneme
  çekimi** (düğme; sesle "deneme çekimi") bir tarama süresi çeker, hiçbir şeyi yapay zekaya göndermez; video, PDF ve "yazı
  okundu mu, kadraj nasıldı" raporu telefondaki kayıt klasörünün *Deneme* klasörüne yazılır.
- **Son fotoğraf:** her çekimden sonra Sınav ekranında kameranın son çektiği sayfanın küçük resmi ve bilgisi (saat, boyut,
  kare sayısı, video) görünür. Gizlemek için Ayarlar → Sınav → *Son fotoğrafı ana ekranda gösterme*.
- **Soruyu sesle okurken:** numarası okunmayan soruya numara sorulur ("sıradaki" derseniz sıradaki numara verilir), cevaptan
  sonra "Lütfen sonraki soruyu okuyun." denir ve hemen dinlenir, "son cümleyi sil" son söylediğinizi siler, okuma yarıda
  kesilirse son cümleniz söylenir ve oradan devam edersiniz; soru İngilizce tanıyıcıdan da geçer (İngilizce sorularda daha
  doğru). Hepsi Ayarlar → Sınav → *Soruyu sesle okuma*'da açılıp kapatılır.
- **Nöbetçi:** *Anında tespit* açıkken (varsayılan) sınavda internet kopunca hemen söylenir, dönünce haber verilir; Wi-Fi
  kameraya ulaşılamazsa söylenir ve *Kamera kapalıysa kontrol aralığı* (5 dk) ile yeniden bakılır. *Cevabı Gemini sesiyle
  oku* açıksa cevaplar Gemini'nin sesiyle okunur (anahtar gerekir). *Çözüm kurallarını gönder* kapatılabilir. En son
  cevap veren model sonraki istekte önce denenir; yavaşlayan model beş dakika sona alınır.
- **Kestirmeler (iPhone):** program, Kestirmeler uygulamasındaki kestirmeleri adıyla çalıştırarak kopan bağlantıyı onarır
  (aşağıda *iPhone kestirmeleri*). Samsung'da gerekmez: kamera Wi-Fi'ye bağlıyken internet hücreselden gelir, program ağı
  kendisi ayarlar.
- **Wi-Fi kameranın pili:** kamera pil kademesini görüntüyle birlikte gönderir; tarama sürerken şarj düşünce bir kez uyarılır.
- **Eski kayıtları sil:** Ayarlar → *Eski kayıtları sil* (son 1 saat, 6 saat, 24 saat ya da tümü).
- **Programla gelen sorular** (Eğitim → Öğrenme): özgün setler (ALES Sayısal 1562, YDS–YÖKDİL Sosyal Bilimler 140, ALES Sözel 50,
  Türk Dili ve Edebiyatı 30; ALES Sayısal soruların cevabı kodla hesaplanmıştır), 5.000 yeni özgün soru (YDS–YÖKDİL yeni 1 ve
  yeni 2, ALES Sözel yeni 1 ve yeni 2, ALES Sayısal yeni; 1000'er) ve senin verdiğin dosyalardan hazırlanan kişisel
  sorular (8 Açıköğretim dersi, YDS çıkmış soruları, YDS 2026-2 ve ALES 2026; 2087 soru). Açıköğretim sınav PDF'lerini telefondan da doğrudan yükleyebilirsin; aynı ya da çok benzer soru bir kez
  tutulur. Yüklediğin sorular telefondaki modelin örnek bankasını da besler.
- **Pil tasarrufu:** Ayarlar → Koruma → *Canlı ön izlemeyi kapat* açıkken kamera görüntüsü ekrana çizilmez; tarama, çekim ve
  cevaplama aynen çalışır (pili çabuk biten iPhone 12 mini için uygundur). *Ekran kilitliyken ekranı karart* da aynı yerdedir.
  İkisi de tercihtir.
- **Ekran kilidi:** ana ekrandaki yuvarlak mavi **kilit** düğmesi (ya da Sınav ekranının sağ üstündeki kilit) bütün
  dokunuşları kapatır; program, ses ve tarama çalışmaya devam eder. Kilidi açmak için kilit ekranındaki **yuvarlak düğmeye
  3 saniye basılı tut** (çevresindeki halka dolar). Samsung'da kilit açıkken ekran ayrıca sabitlenir (ilk seferde Android
  onay ister); Ana ekran ve Son uygulamalar tuşları çalışmaz.
- **Programı kapat / kapanma engeli:** ana ekrandaki yuvarlak kırmızı **Programı kapat** düğmesine dokununca büyük yuvarlak
  kapatma düğmesi çıkar; program ancak ona **3 saniye basılı tutulunca** kapanır (halka dolar, "Kapanıyor… 3, 2, 1"
  sayılır; erken bırakırsan ya da **Vazgeç**'e basarsan kapanmaz). Geri tuşu programdan çıkmaz (Ayarlar → Koruma →
  *Kapanma engeli*). Başka bir yolla kapanırsa (ekranı yukarı kaydırıp kapatmak, telefonun kapatması) yeniden açılması
  için telefonda otomasyon kur. **Tam sürüm, Sınav Modülü ve Eğitim Modülü ayrı uygulamalardır: hangisini
  kullanıyorsan otomasyonu onun için kur** (üçünü de kullanıyorsan üç ayrı otomasyon):
  - **iPhone:** Kestirmeler → Otomasyon → **+** → **Uygulama** → *Eğitim Asistanım* (ya da *Sınav Modülü* / *Eğitim
    Modülü*) → yalnız **Kapatıldığında** → *Hemen Çalıştır* → eylem ekle: **Yeniden açılsın mı** (aynı uygulamanın
    eylemi) → **Eğer** *sonuç Evet ise* → **Uygulamayı Aç:** aynı uygulama. Programı düğmesiyle bilerek kapattığında,
    program bir kestirme çalıştırmak için Kestirmeler'e geçtiğinde ya da günlüğü kopyalayıp yapıştırmak için çıktığında
    eylem "Hayır" döner, program açılmaz. **Dikkat:** "Yeniden açılsın mı" eylemi Sesli Kontrol'de, Eğitim
    Asistanım'da ve iki modülde aynı adla vardır; otomasyona kurduğun uygulamanınkini seç (eylemin üstünde o
    uygulamanın adı yazar). Başka uygulamanınkini seçersen soru o uygulamaya gider ve program açılmayabilir.
    Otomasyon her sorduğunda günlüğe "[otomasyon] "Yeniden açılsın mı" soruldu: evet / hayır (nedeni)" yazılır.
    URL ile açmak istersen *Uygulamayı Aç* yerine *URL'yi Aç*: `egitimasistanim://` (tam sürüm),
    `egitimasistanimsinav://` (Sınav Modülü), `egitimasistanimegitim://` (Eğitim Modülü).
  - **Samsung:** Ayarlar → Modlar ve Rutinler → Rutinler → **+** → *Eğer:* **Uygulama kapatıldı:** Eğitim Asistanım
    (ya da Sınav Modülü / Eğitim Modülü) (yoksa saat koşulu) → *Sonra:* **Uygulama aç:** aynı uygulama.
    Rutin çalışınca günlükte "[açılış] Samsung Modlar ve Rutinler, otomatik" yazar; elle açınca "[açılış] ana ekrandan, elle".

Aşağıdaki maddelerde "Asistan" diye geçen ekran, Sınav bölümündeki **Soru Çöz** ekranıdır.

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
- **Kamera (seri okuma):** Soru Çöz'de kamera düğmesine bir kez bas ve kamerayı soruya tut. Görüntü sabitlenince
  uygulama soruyu kendiliğinden okur ve sorar, cevabı sesli söyler; cevap bitince kamera kendiliğinden yeniden
  açılır. Sıradaki soruya geçmen yeter: aynı soru ikinci kez sorulmaz. Seriyi bitirmek için kameradan geri dön.
  Kamera ekranındaki **Seri okuma** anahtarını kapatırsan eski düzen geçerli olur: *Bak ve oku* → *Bununla sor*.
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
    birkaç dakika sürebilir. **Ayarlar → Hızlı çözüm** açılırsa cevap yaklaşık
    2,5 kat hızlı gelir, doğruluk biraz düşer (denemede 33/40). iPhone'daki
    2B modelde hızlı çözüm zaten açıktır (denemede 27/40, sayısal ve mantıkta
    zayıf). **Eğitilmiş 2B** (yeni model paketi) aynı 40 soruluk zor denemede
    32/40 (sayısal 10/13), 44 soruluk denemede 39/44, kişisel ders sorularında
    19/32 doğru çözdü (aynı gün aynı kodla eğitilmemiş 2B: 22, 30, 17). Sözel
    mantık hızlı çözümde hâlâ zayıf; mantık sorusunda hızlı çözüm kapalıyken
    uygulama koşul çözücüsünü kullanır (yavaş ama daha isabetli). **Soru çözerken derin düşün**
    daha da yavaştır; çok zor sorularda dene.
- **Yalnız emin olduklarını cevapla** (Ayarlar → Yapay zeka → *Telefondaki model*): küçük model yanlış cevapta da emin
  konuşur; bu ayar güveni dışarıdan ölçer. Test sorusu şıkların yerleri kaydırılarak 3 (ya da 5) kez çözülür; ayardaki kadar
  çözümde aynı şık çıkmazsa *"Emin değilim: 3 çözümün 2 tanesinde B çıktı. Bu soruyu bırakıyorum."* denir. Cevap çözüm sayısı
  kadar geç gelir.
- **Yerel yapay zekayı sına** (aynı yerde): telefondaki model, cevabı bilinen soruları (programın özgün soruları, kişisel
  soruların ve yüklediğin dosyalar) internetsiz çözer; set ve soru sayısı (10 / 20 / 50) seçilir, sonuçta "50 sorudan 31 doğru
  (%62), soru başına 12 sn" gibi bir satır ve soru soru ✓ / ✗ görünür. *Güveni de ölç* açıksa her soru 5 kez çözülür ve
  "Yalnız emin olduklarını cevapla" ayarlarının her biri için kaç soruya cevap verdiği ve kaçını doğru bildiği hesaplanır;
  cevap verdiklerinin en az %90'ını doğru bilen en geniş ayar önerilir (**Önerilen ayarı kullan**). Sınama Hata defterine bir
  şey yazmaz. Uzun sürer: telefon şarjdayken çalıştır.
  Sınamada sorulan sorunun kendisi (numarası farklı olsa da) modele örnek olarak gösterilmez; sonuç gerçek başarıyı ölçer.
  Model açılamazsa (ör. telefonun boş belleği yetmiyorsa) sınama başlamaz ve nedeni yazar.
- **Örnek havuzu (açıklamalı çözümler):** yerel model bir soruyu çözerken programdaki en benzer çözümlü soruyu örnek alır.
  5.000 yeni sorunun 4.672'sinin çözümü bu havuzdadır: YDS–YÖKDİL 2.000 (İngilizce kısa akıl yürütme), ALES Sözel 1.937
  (Türkçe kısa akıl yürütme), 63 sözel mantık (mantık çözücüsü biçiminde), ALES Sayısal 672 (adım adım denklem).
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
- **Ses yalnız kulaklıktan** (Ayarlar → Ses): açıkken telefonun hoparlörü hiç
  kullanılmaz; ses yalnız kablolu, USB ya da Bluetooth kulaklıktan çıkar. Kulaklık
  yoksa program susar (Sınav ekranında "Kulaklık bağlı değil" uyarısı çıkar,
  söylenecekler ekranda kalır); okurken kulaklık çıkarsa ses hemen kesilir, hoparlöre
  düşmez. Sınav ve Eğitim için ayrı ayardır: Sınav'da varsayılan **açık** (eski Sesli
  Kontrol böyle çalışırdı), Eğitim'de varsayılan **kapalı**.

Cevap türleri ekranda etiketlidir (test sorularında: **Soru çözümü · yapay
zeka**, **· kitaptan tahmin** (yapay zeka yokken) veya **· öğrettiğin cevap**):
**Yapay zeka · belgeye dayalı** (cümleler belgeyle karşılaştırıldı; belgede
doğrulanamayan cümle soluk görünür ve okunmaz), **Belgeden alıntı**,
**Genel bilgi · belgede yok** (ayarlardan kapatılabilir), **Belgelerde yok**.

## iPhone kestirmeleri (bir kez)

Program bu adları Ayarlar → Sınav → *Kestirmeler (iPhone)* alanlarına kendiliğinden yazar; Kestirmeler uygulamasındaki
kestirmelerin adı bunlarla birebir aynı olmalıdır (başka ad kullanacaksan alanı değiştir; boş bırakılan adım kapalıdır).
Her alanın yanındaki **Dene** düğmesi kestirmeyi çalıştırır ve sonucu söyler ("✓ Kestirme çalıştı ve uygulamaya döndü."
ya da "… kestirmesi bulunamadı").

| Ad | Ne yapmalı | Ne zaman çalışır |
|---|---|---|
| `Kamera Bağlantısını Onar` | Wi-Fi'yi kapat, 2 sn bekle, Wi-Fi'yi aç (telefon kameranın ağına kendiliğinden döner: kameranın ağında **Otomatik Bağlan** açık olmalı) | Wi-Fi kameraya bağlanılamazsa ya da sınavda kamera düşerse |
| `Hücresel Veri` | Hücresel veriyi aç (Bağlantılar hep açık düzeninde Wi-Fi'ye dokunmasın) | İnternet koparsa; çekimden sonra internet yoksa |
| `Sistemi Sıfırla` | Uçak modunu aç, 3 sn bekle, uçak modunu kapat | Kameraya iki onarımda bağlanılamazsa (bir kez); internet hücreselle de gelmezse; kulaklık Bluetooth yenilemesiyle de dönmezse |
| `Kulaklık Düzeltme` | Sesi kulaklığa yönlendir (Çalma Hedefini Ayarla) | Sınavda kulaklık yoldan çıkınca (1 sn sonra); sesle "kulaklığı düzelt" |
| `Bluetooth` | Bluetooth'u kapat, 2 sn bekle, aç | Kulaklık Düzeltme işe yaramazsa (6 sn); sesle "bluetooth'u yenile" |
| `Kameraya Geç` | Hücresel veriyi kapat, Wi-Fi'yi aç | Yalnız *Bağlantılar hep açık* kapalıyken, her çekimden önce |

*Bağlantılar hep açık* (varsayılan açık): telefon kameranın Wi-Fi'sinde kalır, internet hücreselden gelir; kestirmeler yalnız
kopan bağlantıyı onarır. Kapalıyken eski düzen geçerlidir: her çekimden önce `Kameraya Geç`, sonra `Hücresel Veri`.
Kestirme çalışırken Kestirmeler uygulaması öne gelip geri döner; bunun için ekran açık ve kilitsiz olmalıdır. Sesle de
çalıştırılır: "kamera bağlantısını onar", "interneti onar", "bağlantıları sıfırla", "bluetooth'u yenile", "kulaklığı düzelt".
Kestirmeler bu ortamda gerçek iPhone'da sınanmadı; adların uyuşması ve kestirmelerin işi telefonunda bir kez denenmelidir.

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

**Program kendiliğinden kapanıyor.** Programı yeniden aç → Ayarlar →
**Kapanma kayıtları ve günlük** → **Kopyala** → mesaja yapıştırıp gönder.
Android'in kapanma nedeni (bellek yetmedi, çöktü…) ve programın kapanmadan
hemen önce ne yaptığı orada yazılıdır. Büyük dil modeli artık yalnız
gerektiğinde yüklenir ve Sınav kamerası açılırken bellekten bırakılır.

**"Dil modeli yüklenirken uygulama kapandı".** Telefonun belleği o an
yetmemiş olabilir (diğer uygulamaları kapatıp yeniden dene). Art arda iki kez
olursa uygulama yapay zekayı kapatır ve soruları kitaplardan arayarak
cevaplamaya devam eder; Ayarlar → Yapay zeka → **Dil modelini yeniden dene**
ile tekrar açabilirsin.

**Tarama sırasında telefon ısınıyor ya da program taramanın sonunda kapanıyor
(özellikle iPhone 12 mini).** Bu sürümde fotoğraf iyileştirme işleri sınırlandı.
Yine olursa Ayarlar → Sınav → **Fotoğraf iyileştirme: Kapalı** seç. İyileştirme
hiç yapılmaz; yapay zeka fotoğrafı genelde yine okur. Ardından günlüğü gönder:
tarama sırasında her 5 saniyede bellek durumu yazılır.

**Yerel model cevap vermiyor.** Ayarlar → Yapay zeka → *Yerel model* kartının
altındaki satıra bak. "model kurulu değil" yazıyorsa model paketi bu uygulamaya
kurulmamıştır (tam, Sınav ve Eğitim sürümleri ayrı uygulamalardır; paket her
birine ayrı kurulur). "internet ve öteki modeller çalışırken sorulmaz" yazıyorsa
sıra *Yalnız ötekilere ulaşılamazsa* seçilidir; yerel modelin cevabını görmek için
*İlk sırada* ya da *Yalnız yerel model* seç.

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
