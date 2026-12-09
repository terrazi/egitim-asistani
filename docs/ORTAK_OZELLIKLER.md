# Eğitim Asistanım — üç sürümün özellik karşılaştırması

Sürümler: **W** = Windows 5.7, **S** = Samsung (Android), **i** = iPhone. Durum: ✔ var, ✖ yok, ◐ kısmen.
Ölçü: eski programlar (Sesli Kontrol Windows 4.12, Sesli Kontrol iPhone, Eğitim Asistanı). Son güncelleme: 9.12.2026.

"Sınandı" sütunu: **T** = otomatik sınamayla doğrulandı (Windows: test_win takımları; telefon: derleme sunucusundaki
sınamalar), **G** = gerçek cihazda denenmesi gerekiyor (bu ortamda telefon, kamera ve gerçek anahtar yok).

## 1. Sınav bölümü — ortak motor (üç sürümde aynı kurallar)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| Serbest tarama: süre (vars. 60 sn), saniyede kare, 30/10 sn anonsu | ✔ | ✔ | ✔ | T |
| Kare ölçümü ve seçimi (netlik, bozuk kare, tekrar, kayma; saniyede 1/2 kare) | ✔ | ✔ | ✔ | T (Windows ile sayısal özdeşlik) |
| "Gönderilmeyecek kadar kötü tarama" reddi (art arda en çok 2) | ✔ | ✔ | ✔ | T |
| Talimat metinleri (sayfa, belge, çözüm kuralları, kaynak talimatı) | ✔ | ✔ | ✔ | T (metinler Windows'tan üretilir) |
| Cevap satırı ayrıştırma, şık düzeltme (Adana…Erzurum), soru izi, "Başka Bölüm 1–3" | ✔ | ✔ | ✔ | T (özdeşlik) |
| Kayıt: tarih-saat klasörü, tarama_*.pdf, gonderilmeyen_*.pdf, cevaplar.txt | ✔ | ✔ | ✔ | T |
| Cevapları sesli okuma, cevaplar arası bekleme, "tekrar oku" (kısa), "yeni test" | ✔ | ✔ | ✔ | T |
| Kaldığı yerden devam (program kapanıp açılınca cevaplar ve sıradaki soru) | ✔ | ✔ | ✔ | T |
| PDF'i gönder (parçalı: istek başına sayfa, 3 parça aynı anda, belge sırasıyla) | ✔ | ✔ | ✔ | T |
| Sınav sorularını kim çözsün: tek firma (modeller sırayla) / çoklu (yarış) | ✔ | ✔ | ✔ | T |
| Dört firma (Gemini, Claude, ChatGPT, Modal), firma başına 6 model, üstünlük sırası | ✔ | ✔ | ✔ | T |
| Yarış ayarları: değerlendirilecek cevap sayısı, üst model gelince değiştir / yeniden oku, bekleme | ✔ | ✔ | ✔ | T |
| Bir modelin cevabı için bekleme süresi; yüksek düşünme düzeyi; yüksek çözünürlük (Gemini) | ✔ | ✔ | ✔ | T |
| Yüksek düşünmede süre dolunca kalan modeller olağan düzeyde sorulur | ✔ | ✔ | ✔ | T |
| ChatGPT / Modal'a en çok 6 görüntü | ✔ | ✔ | ✔ | T |
| Ek talimat | ✔ | ✔ | ✔ | T |
| Kaynaklara göre cevaplama (Gemini dosya deposu), bölüm kaynağı | ✔ | ✔ | ✔ | T (sahte sunucu); G |
| Sesli komutlar: taramayı başlat, durdur, PDF gönder, tekrar oku, yeni test, durum | ✔ | ✔ | ✔ | T (söylenişler); G |
| Zamanlayıcı: her gün saatinde Sınav'ı aç; saat gelince taramayı da başlat | ✔ | ✔ | ✔ | T |
| Program kapalıyken saatinde açma | ✔ Görev Zamanlayıcı | ◐ Modlar ve Rutinler | ◐ Kestirmeler | G |

Farklar (bilerek):
- Windows PDF'i Gemini'ye PDF olarak, öteki firmalara sayfa görüntüsü + metin olarak verir; telefonlar dört firmaya da
  sayfa görüntüsü + metin verir (telefonda PDF bölme kitaplığı yok; sonuç aynı sorulara aynı talimatla cevaptır).
- Kaynak dosyaları Windows'ta "Kaynaklar" klasöründen eşitlenir; telefonda "Kaynakları yönet" ekranından tek tek yüklenir.
  Depo Google'da, Gemini anahtarına bağlıdır ve adı üç sürümde aynıdır: bir sürümden yüklenen kaynak ötekilerde de kullanılır.
- Telefonda Gemini için tek anahtar vardır; Windows'ta ayrıca model başına özel anahtar ve "ortak anahtarlar" bulunur.

### 1b. Okuma komutları ve bölümler (eski iPhone Sesli Kontrol'den taşındı; 9.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| "Testi bitir": onay (evet / hayır), "Testi bitirince cevapları oku", Devam / Tekrar / Bitir | ✔ | ✔ | ✔ | T |
| "Cevapları tekrarla" (kısa okuma + menü), tekrar boşluğu ayarı | ✔ | ✔ | ✔ | T |
| "Son cevabı tekrarla", "Beşinci sorunun cevabını tekrarla" (1–100) | ✔ | ✔ | ✔ | T |
| "Cevapsız soruları söyle", "Durum", "Yardım", "Bir daha söyle" | ✔ | ✔ | ✔ | T |
| Cevapsız kalan soruda iki hatırlatma ("ikinci / üçüncü defa soruyorum") ve güvenli varsayılan | ✔ | ✔ | ✔ | T |
| Sınav bölümleri (1–4) ve soru sayıları; "Bölümü tamamla"; bolum_N klasörleri; numara sınırı | ✔ | ✔ | ✔ | T |
| Test tamamlanınca cevap sayısı ve cevapsız sorular söylenir; sonraki tarama yeni sınavı başlatır | ✔ | ✔ | ✔ | T |
| Yapay zeka beklerken bilgi ver ("… gönderildi, cevap bekleniyor", 15 sn'de bir "Cevap bekleniyor") | ✔ | ✔ | ✔ | T |
| Boşluklarda kısa bilgi ver, uyarıları sesli söyle | ✔ | ✔ | ✔ | T (Windows) |
| Kaldığı yerden devam (Windows'ta oturum.json) | ✔ | ✔ | ✔ | T |

Cümleler eski iPhone programındakilerle aynıdır ("Gemini" yerine "yapay zeka" denir); telefon ile Windows arasındaki özdeşlik
üretilen sınamayla denetlenir. Bilerek taşınmayan: "yapay zeka 3 dakikada cevap vermezse beklemeyi bırak" sınırı (yeni
sürümlerde model başına bekleme süresi ayarı var).

### 1c. Otomatik tarama (eski iPhone Sesli Kontrol'ün "otomatik zamanlı başlatma"sı; 9.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| "Otomatik tarama" düğmesi / "otomatik başlat" komutu; "Durdur" ile biter | ✔ | ✔ | ✔ | T |
| "Kameranın başlaması için lütfen N. soruyu okutunuz"; soru kamerada görülünce "N. soru görüldü" + beşten geri sayım | ✔ | ✔ | ✔ | T (kural özdeş); yazı tanıma **G** |
| Soru görme kuralı: satır başında numara + soru metni + en az iki şık (başlık, sayfa numarası soru sayılmaz) | ✔ | ✔ | ✔ | T (özdeşlik) |
| Kamera açılış saati; en geç başlama saati (on beşten geri sayım); "Başla" ile beklemeden başlama | ✔ | ✔ | ✔ | T |
| Numarası okunamayan soru 20 sn görünürse "okunamadı, yine de başlıyorum" | ✔ | ✔ | ✔ | T |
| Sıradaki taramalar: "Yeni iki sayfalık tarama için N. soruyu … gösterin", görülünce ya da en geç 45 sn sonra | ✔ | ✔ | ✔ | T |
| Eksik soru hatırlatma ("Eksik sorular: 7 ve 12"), sonradan okutulunca "tamamlandı" | ✔ | ✔ | ✔ | T |
| Sınavın soru sayısı ve başlangıç sorusu; ulaşılınca cevaplar baştan okunur, sınav tamamlanır | ✔ | ✔ | ✔ | T |
| Son aşama: eksikler için 2 dakika; gösterilmezse kendiliğinden tamamlama | ✔ | ✔ | ✔ | T |
| Art arda 10 (soru sayısı girilmişse 20) boş taramada kapanma; yeniden başlatınca kaldığı yerden | ✔ | ✔ | ✔ | T |
| Bölümlü sınavda bölüm sonunda sormadan sonraki bölüme geçme | ✔ | ✔ | ✔ | T |

Soruyu görmek için cihazdaki yazı tanıma kullanılır: Windows'ta Windows'un kendi OCR'ı (PowerShell köprüsü), telefonlarda ML Kit.
İkisi de gerçek cihazda denenmedi; yazı tanıma çalışmazsa program bunu söyler ve tarama süre dolunca / "Başla" ile başlar.
Henüz taşınmayan parçalar: cevapsız kalan taramayı yeniden gönderme penceresi, "soru neden görülmüyor" anonsları (bozulma, netlik, kadraj).

### 1d. Taramada süre anonsu ve sayfa denetimi (eski iPhone Sesli Kontrol'ün toplu çekim ritmi; 9.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| Ayar "Taramada süre anonsu ve sayfa denetimi" (varsayılan kapalı; kapalıyken kalan süre 30 ve 10 sn'de söylenir) | ✔ | ✔ | ✔ | T |
| Her 10 saniyede geçen süre söylenir | ✔ | ✔ | ✔ | T |
| Her 30 saniyede sayfa denetimi: "Birinci sayfa tamam. Görülen sorular: … Sonraki sayfaya geçin." | ✔ | ✔ | ✔ | T (kural özdeş) |
| Sayfa kötüyse neden adıyla söylenir (bulanıklık / blok bozulmaları / yeterli görüntü gelmedi) ve o sayfa için bir kez 30 sn daha verilir | ✔ | ✔ | ✔ | T |

### 1e. Soruyu sesle okuma ve ortak paragraf (eski iPhone Sesli Kontrol; 9.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| "Soruyu sesle oku" düğmesi / "soru oku" komutu: soru sesli okunur, "Cevapla" ya da "Gönder" denince yapay zekaya gider | ✔ | ✔ | ✔ | T; mikrofon ve yazıya dökme **G** |
| "Cevapla" denmese de ayardaki süre (15 sn) kadar sessizlikte okuma biter | ✔ | ✔ | ✔ | G |
| Yazıya dökülen metin her zaman gider; ses kaydı da gider (ayar; yalnız Sınav için tek firma Gemini seçiliyken) | ✔ | ✔ | ✔ | T |
| Sistem talimatı eski programdakiyle aynı (dikte hatalarına ve İngilizce telaffuza hoşgörü; şık sözcükleri) | ✔ | ✔ | ✔ | T (üretilen metin) |
| "Ortak paragraf": paragraf okunur ("Tamam"), hangi sorulara ait olduğu sorulur ("beş altı yedi, Tamam"); o sorularla birlikte gider | ✔ | ✔ | ✔ | T |
| Numaralar iki kez anlaşılmazsa paragraf sıradaki soru için kaydedilir; bütün soruları cevaplanınca paragraf bırakılır | ✔ | ✔ | ✔ | T |
| Program kapanıp açılınca kayıtlı ortak paragraf da geri gelir | ✔ | ✔ | ✔ | T |
| "Ne duydun": okunan sorunun yazıya dökülmüş hâli (uzunsa son 30 sözcük) | ✔ | ✔ | ✔ | T |
| "Son soruyu sil": onay sorulur; silinince aynı numara yeniden okunabilir | ✔ | ✔ | ✔ | T |

Eski programdan farklar (bilerek sadeleştirildi): mikrofon sürekli açık durmaz, her soru için "soru oku" denir (ya da düğmeye basılır);
numarası okunmayan soruya ayrıca "numarasını söyleyin" diye sorulmaz, sıradaki numara verilir; "soruyu iptal et", "soruyu atla",
"son cümleyi sil" ve numara düzeltme (bir kaydın numarasını değiştirme) yoktur; İngilizce için ikinci tanıyıcı yoktur (ses kaydı gider).
Windows'ta yazıya dökme programın içindeki Vosk modeliyle, telefonlarda Whisper modeliyle yapılır.

### 1f. Tek soru çekimi (eski iPhone Sesli Kontrol'ün "kamera ile çekilen soru"su; 9.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| "Soruyu çek" düğmesi / komutu: kameranın önündeki tek soru kısa süre (ayar: 10 sn) çekilir, yalnız o soru cevaplanır | ✔ | ✔ | ✔ | T |
| Talimat: ortadaki soru cevaplanır, kenarlardan yarım görünen komşu sorular yok sayılır (eski programdaki metin) | ✔ | ✔ | ✔ | T (üretilen metin) |
| Sesle okutulan ortak paragraf, çekilen soruyla birlikte gider | ✔ | ✔ | ✔ | T |

Eski programdan farklar: video gönderilmez (ardışık fotoğrafların PDF'i gider), ortak paragraf kamerayla çekilmez (sesle okutulur),
çekimden önce kadrajı sesle tarif eden konumlandırma yoktur.

## 2. Kamera

| Kaynak | W | S | i | Sınandı |
|---|---|---|---|---|
| LookCam / tcam Wi-Fi kamerası (UID, parola, adres, yüksek/düşük görüntü) | ✔ | ✔ | ✔ | W: gerçek kamerada; S, i: T (protokol özdeşliği + sahte kamera), **G** |
| Bilgisayar / telefon kamerası | ✔ web kamerası | ✔ | ✔ | G |
| USB (UVC) kamera | ✔ | ✔ | ✖ iPhone USB kamera desteklemez | G |
| RTSP ve HTTP-JPEG Wi-Fi kameraları | ✖ | ✔ | ✔ | G |

Telefonda LookCam görüntüsü: protokol Dart'ta (Windows'un bayt bayt aynısı), H.264 akışı media_kit oynatıcısına verilir.
Gerçek kamerayla denenmedi; ilk denemede sorun çıkarsa günlükle birlikte bildirilmelidir.

## 3. Koruma

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| Ekranı kilitle (dokunma/fare/klavye kapalı; 3 sn basılı tutunca açılır), karartma | ✔ | ✔ | ✔ | T |
| "Programı kapat" düğmesi | ✔ | ✔ | ✔ | T |
| Kapanma engeli (yalnız "Programı kapat" ile kapanır) | ✔ pencere kapatılamaz | ✔ geri tuşu + ekran sabitleme | ◐ iOS uygulamanın kapatılmasını engelletmez | T; G |
| Canlı ön izlemeyi kapat (pil tasarrufu; tercih, varsayılan kapalı): görüntü ekrana çizilmez, tarama ve çekim aynen çalışır | ✔ | ✔ | ✔ | T (Windows); G |
| Kapanınca yeniden açma | ✔ gözcü süreç (çökmede) | ◐ Modlar ve Rutinler | ◐ Kestirmeler otomasyonu + "Yeniden açılsın mı" eylemi | T (Windows); G |

## 4. Eğitim bölümü

| Özellik | W | S | i |
|---|---|---|---|
| Yapay zekanın soru sorması, yanlışı açıklaması, ek soru | ✔ | ✔ | ✔ |
| Kendi sorularını PDF'ten yükleme (program metne çevirir, düzenler) | ✔ | ✔ | ✔ |
| Eğitim için işaretli modeller (firma başına en çok 3, üstünlük sırasıyla) | ✔ | ✔ | ✔ |
| Açıklamayı kendiliğinden getir | ✔ | ✔ | ✔ |
| Soruyu sesli oku | ✔ ayar | ◐ sesli / görüntülü kipte | ◐ sesli / görüntülü kipte |
| Kitaplarım, Bilgi Bankası (kitaptan arama), Alıştırma, Soru Çöz | ✖ | ✔ | ✔ |
| İnternetsiz çalışma (telefondaki dil modeli, konuşma tanıma, seslendirme) | ✖ | ✔ model paketiyle | ✔ model paketiyle |

Eğitim Asistanı'ndan gelen kitaplık özellikleri (Kitaplarım, Bilgi Bankası, telefondaki model) yalnız telefonlardadır;
Windows'a taşınmadı.

## 5. Eski iPhone Sesli Kontrol'de olup üç yeni sürümde olmayan özellikler

Taşınanlar yukarıda (1b–1f, Koruma). Aşağıdakiler üç yeni sürümde yoktur:

**Henüz taşınmadı:**

- Sesle konumlandırma: kadrajı tarif et, parlama uyarısı, sayfa kenarı algılama, yalnız belge çek, belgeyi otomatik düzelt ve kırp,
  yazının yönünü bul, birkaç net kareyi birleştir, hareket takibi.
- Sesli soru okumada: sürekli açık mikrofon, eksik numarayı sor, soruyu iptal et / atla, "son cümleyi sil", numara düzeltme, İngilizce dikte.
- Sesli raporlar (internet, mikrofon, kulaklık, ses, kamera, şarj, ısı, bellek) ve sesle ayar komutları.
- Anında tespit (mikrofon ve internet nabzı), kamera denetim aralığı, kamera pili bilgisi.
- Bağlantı onarma kestirmeleri (kamera Wi-Fi'si, hücresel veri, Bluetooth, sistemi sıfırla, kulaklık düzeltme): iPhone'un Kestirmeler
  uygulamasına özgüdür; Windows ve Samsung'da karşılığı yoktur.
- Videoyu yapay zekaya gönderme, kamerayla ortak paragraf çekimi, eski kayıtları silme.
- Cevapsız taramayı yeniden gönderme penceresi, "soru neden görülmüyor" anonsları.

**Yeni sürümlerde başka biçimde var:**

- "En iyi model denetçi olsun": çoklu (yarış) modunda üst sıradaki model sonradan cevap verirse cevap yenilenir ve yeniden okunur.
- Kesintiden sonra devam: cevaplar, bölüm ve ortak paragraf saklanır; program açılınca kaldığı yerden sürer.

**Bilerek taşınmadı:**

- "Son fotoğrafı ana ekranda gösterme": çekilen soruyu ekrandan gizlemekten başka işlevi yoktur (pil etkisi yok).
- "Yapay zeka 3 dakikada cevap vermezse beklemeyi bırak": yeni sürümlerde model başına bekleme süresi ayarı vardır.
