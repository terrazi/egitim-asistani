# Kurulum rehberi — bilgisayara hiçbir şey kurmadan

Bu klasör uygulamanın **kaynak kodudur**. Telefona kurulacak dosyaları
GitHub'ın ücretsiz bulut bilgisayarı hazırlar:

- **egitim-asistani.apk** — uygulama (~120 MB)
- **egitim-asistani-modeller.tar** — yapay zeka model paketi (~1,8 GB):
  Türkçe konuşma tanıma, Türkçe ses, dil modeli (yapay zeka) ve anlam araması

Paket telefona bir kez aktarılır; sonra uygulama **tamamen internetsiz**
çalışır. Bilgisayarına Flutter, Android Studio vb. kurman gerekmez.

Toplam süre: ilk seferde yaklaşık 1 saat (bunun 30–45 dakikası GitHub'ın
hazırlamasını beklemek).

---

## 1. GitHub hesabı aç (bir kez)

1. <https://github.com> → **Sign up**.
2. E-posta, şifre ve kullanıcı adını gir; e-postana gelen kodla onayla.
   Ücretsiz hesap yeterlidir.

## 2. Boş bir depo oluştur

1. Sağ üstteki **+** → **New repository**.
2. **Repository name:** `egitim-asistani`
3. **Private** (gizli) seçeneğini işaretle.
4. Başka kutu işaretleme → **Create repository**.

## 3. Dosyaları yükle

1. `egitim_asistani.zip` dosyasını bilgisayarında aç (sağ tık → *Tümünü ayıkla*).
2. GitHub'da deponun sayfasında **uploading an existing file** bağlantısına tıkla.
3. `egitim_asistani` klasörünü aç; **içindeki her şeyi** seç (Ctrl+A, Mac'te
   Cmd+A) ve tarayıcıdaki yükleme alanına sürükle.
   > Klasörün kendisini değil, **içindekileri** sürükle. Yükleme bitince deponun
   > ana sayfasında `pubspec.yaml`, `lib`, `tools`, `KURULUM.md` doğrudan görünmeli.
4. **Commit changes**.

**Mac kullanıyorsan:** adı nokta ile başlayan `.github` klasörü gizlidir.
Finder'da **Cmd + Shift + .** (nokta) ile görünür yap, sonra sürükle.
Unuttuysan: depoda **Add file → Create new file**, ad kutusuna
`.github/workflows/apk-derle.yml` yaz, bilgisayardaki aynı adlı dosyanın
içeriğini yapıştır, **Commit changes**.

## 4. Hazırlamayı başlat

1. Depo sayfasında **Actions** sekmesi. İlk seferde *"I understand my
   workflows, go ahead and enable them"* çıkarsa bas.
2. Soldan **APK derle** → sağda **Run workflow**.
3. Seçenekler (emin değilsen olduğu gibi bırak):

   | Seçenek | Önerilen | Açıklama |
   | --- | --- | --- |
   | Dil modeli | `dengeli` | Qwen3.5 2B. 6 GB+ RAM'li telefonlar için. **8 GB ve üstü RAM'li telefonda `guclu`** (Qwen3.5 4B): test sorularını çözmede belirgin şekilde daha isabetli, paket ~3,2 GB olur. 4 GB ve altı için `hafif`. |
   | Konuşma tanıma | `base` | `tiny` daha küçük ama daha çok yanılır; `small` en doğru ama ağır. |
   | Türkçe ses | `fahrettin` | `fettah` başka bir erkek ses. |
   | Anlam araması | `evet` | Soruyu farklı kelimelerle sorsan da doğru bölümü bulur. |
   | Model paketi | `evet` | Yalnızca kod değiştiyse `hayir` seçip zaman kazanabilirsin. |

4. Yeşil **Run workflow**.

> Dosyaları yüklemek de hazırlamayı kendiliğinden başlatır (önerilen
> seçeneklerle). Actions sekmesinde zaten çalışan bir iş görebilirsin.

Sarı daire = hazırlanıyor, yeşil tik = hazır, kırmızı çarpı = hata.
Sayfayı kapatabilirsin; iş GitHub'da sürer.

## 5. Telefona indir

Telefonun tarayıcısında GitHub'a giriş yap ve deponu aç:

1. Sağ taraftaki **Releases** (veya `.../egitim-asistani/releases`) →
   en üstteki **Eğitim Asistanı surum-N**.
2. **Assets** altındaki **egitim-asistani.apk**'ya dokun → iner.
3. **egitim-asistani-modeller.tar**'a dokun → iner (~1,8 GB, `guclu` ile ~3,2 GB; Wi-Fi'de indir).
   Paket `.tar.001`, `.tar.002` diye parçalıysa **hepsini** indir.

> Bilgisayardan da indirip telefona USB kablo ile kopyalayabilirsin.

## 6. Samsung telefona kur

1. **Dosyalarım** → **İndirilenler** → `egitim-asistani.apk`'ya dokun.
2. *"Bilinmeyen uygulamalar"* uyarısı çıkarsa **Ayarlar** → **Bu kaynaktan izin ver**, geri dön.
3. **Yükle**. *Play Protect* uyarısı çıkarsa **Ayrıntılar → Yine de yükle**
   (uygulamayı kendin derlediğin için Google tanımıyor; normal).

## 7. İlk açılış: model paketini aktar

> Aktarım sırasında telefonda yaklaşık **4 GB boş alan** gerekir (`guclu` ile
> ~7 GB): indirilen paket + açılan modeller. Aktarımdan sonra paketi silince bu
> alanın yarısı geri gelir.

1. Uygulamayı aç → **Model paketini seç**.
2. İndirilenler'deki `egitim-asistani-modeller.tar` dosyasını seç
   (parçalıysa hepsini birden işaretle).
3. Aktarım birkaç dakika sürer, **internet kullanmaz**. Bitince
   *"Paketi sil"* de: modeller uygulamanın içine alındı, indirdiğin dosya
   silinir ve 1,8 GB yer açılır.
4. Mikrofon ve kamera izni istendiğinde **İzin ver**.

## 8. Kullanım

- **Belge ekle:** PDF, Word (.docx) veya metin (.txt). Taranmış PDF
  sayfaları telefonda okunur (OCR). Büyük kitaplarda dizinleme birkaç dakika sürer.
- **Asistanla konuş:** mikrofona dokun ve sorunu söyle. Sustuğunda dinleme
  biter; yapay zeka cevabı belgene dayanarak açıklar ve cümle cümle sesli okur.
  Kaynak ve sayfa her cevabın altında yazar.
- **Sohbet modu** (sağ üstteki konuşma balonu): cevap okununca asistan seni
  kendiliğinden yeniden dinler; elleri serbest konuşursun. "Peki neden?" gibi
  devam soruları önceki konuyla anlaşılır.
- **Kamera:** kitaptaki soruyu kameraya göster → *Bak ve oku* → *Bununla sor*.
- **Test sorusu çözme:** soruyu şıklarıyla birlikte yaz (`A) … B) …`), kameradan
  okut ya da sesli söyle (*"… hangisine aittir? a şıkkı mitoz, be şıkkı mayoz, ce
  şıkkı …"*). Asistan kitaplarından öğrendiği tanım ve bilgileri bulur, her şıkkı
  tek tek değerlendirir (✓ uyar / ✗ uymaz ve gerekçesi) ve *"Cevap ce şıkkı: …
  çünkü …"* diye söyler. "…değildir", "…söylenemez" gibi olumsuz sorularda uymayan
  şıkkı seçer. Öncüllü (I, II, III) ve doğru/yanlış soruları da çözer.
- **Cevap yanlışsa:** cevabın altındaki **Yanlış, düzelt** ile doğru şıkkı seç
  (istersen nedenini yaz). Asistan bunu öğrenir: aynı soru tekrar sorulursa —
  şıkların sırası değişse bile — öğrettiğin cevabı verir; benzer sorularda da bu
  bilgiyi kitaptan önce kullanır. Doğruysa **Doğru**'ya basmak çözümü hatırlatır.
- **Öğrendiklerim** (ana ekranda beyin simgesi): kitaplarından çıkarılan tanım ve
  kavramlar. Arayabilir, sesli dinleyebilir, yanlış öğrenileni silebilir,
  **Bilgi öğret** ile kendin bilgi ekleyebilirsin.
- **Sesli okuma:** ana ekranda bir belgeye dokun; bir paragrafa dokununca
  oradan itibaren okunur.
- **Ayarlar:** mikrofon (telefon / USB / kablolu / Bluetooth), ses çıkışı
  (hoparlör / kulaklık / Bluetooth / USB), kamera (telefon / USB / Wi-Fi),
  okuma hızı, cevap uzunluğu, yapay zeka seçenekleri (*Soru çözerken derin
  düşün*: zor sorularda daha isabetli ama 2-4 kat yavaş). **Mikrofonu dene** ve
  **Sesi dene** ile seçtiğin cihazı hemen sınayabilirsin.

Cevap türleri ekranda etiketlidir (test sorularında: **Soru çözümü · yapay
zeka**, **· kitaptan tahmin** (yapay zeka yokken) veya **· öğrettiğin cevap**):
**Yapay zeka · belgeye dayalı** (cümleler belgeyle karşılaştırıldı; belgede
doğrulanamayan cümle soluk görünür ve okunmaz), **Belgeden alıntı**,
**Genel bilgi · belgede yok** (ayarlardan kapatılabilir), **Belgelerde yok**.

## 9. Güncelleme

Kod değişirse aynı yolla yeniden hazırla ve yeni APK'yı üzerine kur. Her
derleme aynı imzayla yapıldığı için **eski sürümü silmen gerekmez**;
belgelerin ve kurulu model paketin korunur.

---

## Sorun giderme

**Hazırlama kırmızı çarpıyla bitti.** İşe tıkla → kırmızı adıma tıkla →
kayıtların son 50–100 satırını kopyalayıp bana gönder; düzeltip yeni dosya veririm.

**"USB kamerasız yeniden dene" adımı çalıştı.** İlk deneme USB kamera
eklentisi yüzünden başarısız olmuş; ikinci deneme USB kamerasız APK üretmiştir.
Diğer her şey çalışır. Kayıtları gönderirsen USB kamerayı da düzeltirim.

**"Uygulama yüklenmedi / paket çakışıyor".** Telefonda başka imzalı eski bir
sürüm var: eskisini kaldırıp yenisini kur.

**"Bu dosya bir model paketi değil" / "dosyalar eksik".** İndirme yarım kalmış
olabilir ya da parçalardan biri seçilmemiştir. Paketi yeniden indir; parçalıysa
hepsini birlikte seç.

**Yapay zeka yavaş, telefon ısınıyor.** Ayarlar'da *Cevap uzunluğu: Kısa* seç
veya *Yapay zeka açıklasın*'ı kapat (alıntı modu çok hafiftir). Uygulama
ısınınca kendiliğinden alıntı moduna geçer. Eski/4 GB telefonlarda paketi
`hafif` dil modeliyle hazırla.

**Test sorusu yanlış çözüldü.** *Yanlış, düzelt* ile öğret. Sık oluyorsa:
konuyu anlatan kitabı/notu ekle (asistan kitapta olmayanı bilemez), Ayarlar'da
*derin düşünme*yi aç, 8 GB+ RAM'li telefonda paketi `guclu` modelle hazırla.
Şekil veya grafik içeren sorular çözülemez.

**Ses algılanamadı.** Ayarlar → **Mikrofonu dene**. Harici mikrofon seçiliyse
takılı olduğundan emin ol.

**Yer.** Uygulama ~120 MB, modeller ~1,8 GB (`dengeli` + `base`; `guclu` ile ~3,2 GB). İndirdiğin
paket dosyasını kurulumdan sonra silersen toplam ~2 GB olur. `hafif` dil
modeliyle ~1,2 GB.

**GitHub kotası.** Gizli depolarda ücretsiz hesapla ayda 2.000 dakika
hazırlama hakkı var; bir hazırlık ~40 dakika sürer. Releases'teki dosyalar
bu kotaya sayılmaz; en son 3 sürüm saklanır.
