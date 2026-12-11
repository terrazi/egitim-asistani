# Eğitim Asistanım — üç sürümün özellik karşılaştırması

Sürümler: **W** = Windows 6.2, **S** = Samsung (Android), **i** = iPhone. Durum: ✔ var, ✖ yok, ◐ kısmen.
Ölçü: eski programlar (Sesli Kontrol Windows 4.12, Sesli Kontrol iPhone, Eğitim Asistanı). Son güncelleme: 10.12.2026.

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
| Üç sürüm: tam, yalnız Sınav (eski Sesli Kontrol + Soru Çöz), yalnız Eğitim (eski Eğitim Asistanı + Öğrenme); öteki bölüm pakette yok | ✔ üç paket, tam pakette üç başlatıcı | ✔ üç apk | ✔ üç ipa | T (Windows: üç paket gerçek programla ve sayfayla; telefon: üç sürümle ayrı sınama) |
| Sürüm adları: Eğitim Asistanım, Eğitim Asistanım (Sınav Modülü), Eğitim Asistanım (Eğitim Modülü); kısayolda ve telefonun ana ekranında yalnız modülün adı | ✔ | ✔ | ✔ | T |
| Her sürümün kendi simgesi (tam: lacivert açık kitap ve yıldız; Sınav: kırmızı zeminde kalem; Eğitim: yeşil zeminde açık kitap) | ✔ pencere, kısayollar | ✔ | ✔ | T (Windows) |
| Görünüm eski Sesli Kontrol gibi: telefonda iPhone Sesli Kontrol (gruplu liste, alt menü yok, sağ üstte Ayarlar, tek açılan ayar bölümü); Windows'ta Windows Sesli Kontrol (koyu üst şerit, iki sütun, Ayarlar sağ sütunda) | ✔ | ✔ | ✔ | T (ekran görüntüleriyle) |
| Yerel yapay zeka listede; sırası seçilir: ilk sırada / son sırada / yalnız ötekilere ulaşılamazsa (varsayılan) / yalnız yerel model (ötekiler hiç sorulmaz) / kapalı | ✔ | ✔ | ✔ | T (kurallar Windows'tan üretilir; dört yer iki tarafta da sınandı); G |
| Yerel model resim görmez: kameradaki sorunun okunan yazısını, PDF yazısını ya da sesle okunan soruyu çözer | ✔ | ✔ | ✔ | T; G |
| Yerel model düşünürken Sınav kamerası kapanır, bitince açılır (otomatik taramada açık kalır); küçük bellekte model ardından bırakılır; yerel istekler sırayla | — gerekmez (model ayrı programda) | ✔ | ✔ | T; G |
| Yerel model: Windows'ta Samsung paketinin parçalarından kurulur (Qwen3.5 4B, llama.cpp b13141 paketin içinde); telefonda model paketiyle | ✔ | ✔ 4B | ✔ 2B | T (kurulum taklit paketle); G |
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
- Yerel model telefonda yazıyı telefonun yazı tanımasıyla, Windows'ta Windows'un yazı tanımasıyla okur; iki taraf aynı
  satırları aynı kuralla birleştirir. iPhone'daki model (2B) Samsung ve Windows'takinden (4B) küçüktür.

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

| Okurken "soruyu iptal et": okunan soru gönderilmez; "soruyu atla": soru bırakılır, sıradaki okunur | ✔ | ✔ | ✔ | T |
| "Paragrafı iptal et" (ya da "paragrafı sil"): okunan / numaraları beklenen paragraf vazgeçilir; değilse kayıtlı ortak paragraf silinir | ✔ | ✔ | ✔ | T |
| "Numarayı düzelt": bir kaydın numarası sesle değiştirilir (eski ve yeni numara sorulur, onay alınır) | ✔ | ✔ | ✔ | T |
| "Soru sil": numarası söylenen kayıt onay alınarak silinir | ✔ | ✔ | ✔ | T |

| Numarası okunmayan soruya numara sorulur (en çok 3 kez); "sıradaki" denirse sıradaki numara verilir | ✔ | ✔ | ✔ | T |
| Cevap okununca "Lütfen sonraki soruyu okuyun." denir ve hemen dinlenir (eski programdaki sürekli dinleme gibi) | ✔ | ✔ | ✔ | T |
| "Son cümleyi sil": okurken son söylenen cümle silinir | ✔ | ✔ | ✔ | T |
| Kesintiden sonra akıllı devam: son cümle söylenir, oradan sürdürülür, metinler birleştirilir | ✔ | ✔ | ✔ | T |
| İngilizce dikte: okunan soru İngilizce tanıyıcıdan da geçer, iki metin birlikte gider | ✔ Vosk İngilizce modeli (ilk kullanımda iner) | ✔ Whisper | ✔ Whisper | T; G |

Windows'ta yazıya dökme programın içindeki Vosk modeliyle, telefonlarda Whisper modeliyle yapılır (eski iPhone: Apple'ın dikte
tanıyıcısı). Bu dört ayar (Ayarlar → Soruyu sesle okuma) eski programdaki gibi açık gelir.

### 1f. Tek soru çekimi (eski iPhone Sesli Kontrol'ün "kamera ile çekilen soru"su; 9.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| "Soruyu çek" düğmesi / komutu: kameranın önündeki tek soru kısa süre (ayar: 10 sn) çekilir, yalnız o soru cevaplanır | ✔ | ✔ | ✔ | T |
| Talimat: ortadaki soru cevaplanır, kenarlardan yarım görünen komşu sorular yok sayılır (eski programdaki metin) | ✔ | ✔ | ✔ | T (üretilen metin) |
| Sesle okutulan ortak paragraf, çekilen soruyla birlikte gider | ✔ | ✔ | ✔ | T |

| Kamerayla çekilen ortak paragraf, çekilen soruyla aynı istekte (önce paragraf kareleri) gider | ✔ | ✔ | ✔ | T |
| Tek soru çekiminden önce sesle konumlandırma (ayar; bkz. 1i) | ✔ | ✔ | ✔ | T; G |

Eski programdan fark: video gönderilmez (ardışık fotoğraflar gider; bkz. 5. bölüm).

### 1g. Sesli raporlar ve sesle ayar (eski iPhone Sesli Kontrol; 10.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| "İnternet raporu": ağa bağlı mı, internete çıkılıyor mu, seçili yapay zeka firmasının sunucusuna ulaşılıyor mu | ✔ | ✔ | ✔ | T; G |
| "Mikrofon durumu", "kulaklık durumu", "ses seviyesi" | ✔ | ✔ | ✔ | T; G |
| "Şarj durumu" (yüzde, şarjda mı, düşük güç modu) | ✔ pili yoksa söyler | ✔ | ✔ | T; G |
| "Isı durumu" | ◐ Windows ısıyı vermez: "okunamıyor" der | ✔ | ✔ | T; G |
| "Ram durumu" (kalan bellek, programın kullandığı, boş depolama) | ✔ | ✔ | ◐ programın kullandığı bellek söylenmez | T; G |
| "Kamera durumu" (kaynak, bağlı mı, kalite, konumlandırma, süreler, önizleme, bekleyen çekim, kamera pili) | ✔ | ✔ | ✔ | T |
| "Genel rapor" (hepsi sırayla) ve ekranda "Genel rapor" düğmesi | ✔ | ✔ | ✔ | T |
| Raporlar iş sürerken de (tarama, gönderme) araya kısa bilgi olarak söylenir | ✔ | ✔ | ✔ | T |
| "Sesi aç", "sesi kıs", "sesi yüzde elli yap", "sesi sonuna kadar aç" (Ayarlar'da "Konuşma sesi") | ✔ | ✔ | ✔ | T |
| Sesle kamera ayarı: "görüntü kalitesini yüksek / düşük yap", "önizlemeyi aç / kapat", "konumlandırmayı aç / kapat", "toplu çekimde konumlandırmayı aç / kapat" | ✔ | ✔ | ✔ | T |
| Çekim sürerken kamera ayarı değiştirilmez ("Kamera çalışırken ayar değiştirilemez…") | ✔ | ✔ | ✔ | T |

Eski programdan farklar: "sesi aç / kıs" telefonun SİSTEM sesini değil programın KONUŞMA sesini (yüzde 20–100) değiştirir; iPhone sistem sesini
uygulamalara çoğu zaman değiştirtmediği için eski programda bu komut sık sık "değiştirilemedi" derdi. Daha yüksek ses için cihazın ses tuşları
kullanılır. Kulaklık raporu Bluetooth şartı aramaz (kablolu ve USB kulaklık da kulaklıktır). Görüntü yönü, kadraj yönü (dikey / yatay),
fotoğraf iyileştirme ve video süresi ayarları yeni sürümlerde olmadığı için sesli komutları da yoktur.

### 1h. Cevapsız kalan taramayı saklama ve yeniden gönderme (eski iPhone Sesli Kontrol'ün bekleyen çekimleri; 10.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| Gönderilemeyen tarama / çekim (internet yok, model cevap vermedi) saklanır; hata ve kaç tarama beklediği söylenir | ✔ | ✔ | ✔ | T |
| Sonraki başarılı gönderimden sonra bekleyenler eskiden yeniye kendiliğinden gönderilir ("İnternet bağlantısı tekrar kuruldu…") | ✔ | ✔ | ✔ | T |
| "Bekleyenleri gönder" komutu / düğmesi (bekleyen varken görünür) | ✔ | ✔ | ✔ | T |
| Bir tarama üç kez gönderilemezse bu testte kendiliğinden denenmez (klasörde durur; komutla yine gönderilir) | ✔ | ✔ | ✔ | T |
| Otomatik taramada: "Önceki tarama cevapsız kaldı…" denir; süre içinde evrak gösterilmezse önceki tarama yeniden gönderilir | ✔ | ✔ | ✔ | T (Windows); telefonda aynı kod yolu, ayrı sınaması yok |
| Program kapanıp açılınca bekleyenler durur; "Yeni test" listeyi boşaltır (dosyalar silinmez) | ✔ | ✔ | ✔ | T |

### 1i. Kadraj: neden görülmüyor, kadraj kontrolü, sesle konumlandırma (10.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| Otomatik taramada beklenen soru görülmüyorsa nedeni söylenir (aynı neden art arda 3 bakışta; en çok 3 kez; 20 sn arayla) | ✔ | ✔ | ✔ | T (Windows); G |
| Nedenler: sorunun başı var şıkları kadrajın altında / şıklar var başı üstte / iki sorunun arasında; yazı solda ya da sağda kesik; yazı kadraja sığmıyor; yazı çok küçük | ✔ | ✔ | ✔ | T (kural özdeşliği) |
| "Kadraj kontrolü" komutu / düğmesi: o anki görüntüye bakılır, durum söylenir (çekim başlamaz) | ✔ | ✔ | ✔ | T; G |
| "Tek soru çekiminde sesle konumlandırma" (ayar; varsayılan kapalı): çekimden önce kadraj tarif edilir, uygun olunca "Uygun." denir ve çekilir; en çok 20 sn | ✔ | ✔ | ✔ | T; G |

**Eski programdan fark (önemli):** eski iPhone programının konumlandırması görüntünün piksellerini çözümlüyordu (sayfa kenarı, eğiklik,
ışık parlaması, blok bozulması, "çok yakın", hareket takibi; yaklaşık 4.500 satır, iOS'un Vision kitaplığına bağlı). Bu, üç sürüme bire bir
taşınamadı. Yeni sürümlerdeki konumlandırma SADELEŞTİRİLMİŞTİR: hüküm yalnız yazı tanıma satırlarının konumundan verilir. Eğiklik, parlama
ve "çok yakın" ayrımı yapılmaz; yazı tanıma gerekir (Windows'ta Windows'un kendi yazı tanıması, telefonda ML Kit).

### 1j. Wi-Fi kameranın pili (eski iPhone Sesli Kontrol; 10.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| Kameranın pil kademesi her görüntü karesinin başlığından okunur (5 kademe ya da "şarjda"); bozuk tek kare sayılmaz | ✔ | ✔ | ✔ | T (aynı kod çözme); G |
| Tarama sürerken şarj düşünce (yüzde 40'ın, sonra 20'nin altı) birer kez sesle uyarılır | ✔ | ✔ | ✔ | T (Windows); G |
| "Kamera pili" komutu; kamera raporunda "Son çekimde kamera şarjı … görüldü" | ✔ | ✔ | ✔ | T |

Yalnız LookCam / tcam Wi-Fi kamerasında çalışır (öteki kameralar pil bilgisi göndermez).

### 1k. Kamerayla ortak paragraf (eski iPhone Sesli Kontrol; 10.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| "Paragrafı çek" komutu / düğmesi: paragraf kısa süre çekilir, en net 3 kare saklanır (yapay zekaya o anda gitmez) | ✔ | ✔ | ✔ | T |
| Hangi sorulara ait olduğu sorulur; mikrofon yoksa sıradaki soruya uygulanır | ✔ | ✔ | ✔ | T |
| Sonraki "soruyu çek" ve "soru oku" istekleriyle birlikte gider; bütün soruları cevaplanınca bırakılır | ✔ | ✔ | ✔ | T |
| Program kapanıp açılınca çekilen paragraf da geri gelir | ✔ | ✔ | ✔ | T |

### 1l. Eski kayıtları silme (eski iPhone Sesli Kontrol; 9.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| Ayarlar > "Eski kayıtları sil": son 1 saat / 6 saat / 24 saat / tüm kayıtlar; önce kaç klasör silineceği sorulur | ✔ | ✔ | ✔ | T |
| Test sürerken silinmez | ✔ | ✔ | ✔ | T |

### 1m. Soru videosu, büyük dosya yükleme ve deneme çekimi (eski iPhone Sesli Kontrol; 10.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| Tek soru çekiminde saniyede iki karelik video da Gemini'ye gider (sığarsa); sesle "videoyu gönder / gönderme", "video süresi" | ✔ | ✔ | ✔ | T |
| Büyük görüntüyü Gemini'ye ayrı dosya olarak yükleme (3 MB üstü) | ✔ | ✔ | ✔ | T |
| Deneme çekimi: video (saniyede 8 kare), PDF ve rapor Deneme klasörüne; yapay zekaya hiçbir şey gitmez | ✔ | ✔ | ✔ | T |

### 1n. Nöbetçi ve sistem ayarları (eski iPhone Sesli Kontrol; 10.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| Anında tespit: internet kopunca hemen söylenir, dönünce haber verilir (kısa kesintide kısa cümle) | ✔ | ✔ | ✔ | T |
| Kamera kapalıysa kontrol aralığı: 30 sn görüntü gelmezse söylenir, aralıkla yeniden bakılır, dönünce süresi söylenir | ✔ | ✔ | ✔ | T |
| Cevabı Gemini sesiyle oku (anahtar gerekir; olmazsa cihazın sesi) | ✔ | ✔ | ✔ | T; G |
| Çözüm kurallarını gönder (açılıp kapatılır) | ✔ | ✔ | ✔ | T |
| En son cevap veren model önce denenir; yavaşlayan model 5 dakika sona alınır | ✔ | ✔ | ✔ | T |
| Akış seçimi elle (ana / alt akış) ve ısıya göre düşürme | ✔ | ✔ | ✔ | T |

### 1o. Son fotoğraf (eski iPhone Sesli Kontrol; 10.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| Her çekimden sonra Sınav ekranında son çekilen sayfanın küçük resmi (480 piksel) ve bilgisi (saat, boyut, kare sayısı, video) | ✔ | ✔ | ✔ | T |
| "Son fotoğrafı ana ekranda gösterme" ayarı (açılınca eskisi de silinir) | ✔ | ✔ | ✔ | T |

### 1p. Kestirmeler ve bağlantı onarımı (eski iPhone Sesli Kontrol; 10.12.2026)

| Özellik | W | S | i | Sınandı |
|---|---|---|---|---|
| Kestirmeler uygulamasındaki kestirmeyi adıyla çalıştırma ve dönüşü bekleme (x-callback-url) | — | — | ✔ | T (kurallar); G |
| Hazır adlar: Kamera Bağlantısını Onar, Hücresel Veri, Sistemi Sıfırla, Bluetooth, Kulaklık Düzeltme, Kameraya Geç | — | — | ✔ | T |
| "Bağlantılar hep açık" (varsayılan açık) ve eski düzen (her çekimden önce Kameraya Geç, sonra Hücresel Veri) | — | — | ✔ | T (kurallar) |
| Kameraya bağlanılamazsa onarım: Wi-Fi onarımı, iki onarımdan sonra bir kez sıfırlama, en çok 5 deneme | ✔ kameranın Wi-Fi ağına yeniden bağlanır | ✔ ağı program ayarlar, kestirme gerekmez | ✔ | T; G |
| İnternet koparsa hücresel veri, gelmezse sıfırlama | — kablo / USB paylaşımı | — gerekmez | ✔ | T (kurallar); G |
| Sesle: "kamera bağlantısını onar", "interneti onar", "bağlantıları sıfırla", "bluetooth'u yenile", "kulaklığı düzelt" | ◐ yalnız ilki | ◐ "yalnız iPhone'da" der | ✔ | T |
| Kulaklık yoldan çıkınca: 1 sn sonra Kulaklık Düzeltme, düzelmezse Bluetooth, sonra Sistemi Sıfırla; dönünce söylenir | — işletim sistemi yönetir | — | ✔ | T (kurallar); G |
| Ayarlarda her kestirme için "Dene" düğmesi | — | — | ✔ | G |

Kestirmeler iPhone'un Kestirmeler uygulamasına özgüdür. Samsung'da kamera Wi-Fi'ye bağlıyken internet hücreselden gelir (program
ağı kendisi ayarlar); Windows'ta internet kablodan ya da USB paylaşımıyla gelir, kamera Wi-Fi'si düşerse program aynı ağa
`netsh` ile yeniden bağlanır.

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
| Açıköğretim sınav PDF'leri (cevap anahtarı sonda, iki sütun, kitapçık türleri) doğrudan yüklenir; düz metin (.txt) de yüklenir | ✔ | ✔ | ✔ |
| Mükerrer ayıklama: aynı ya da çok benzer (yüzde 90) soru bir kez tutulur; programla gelen sorularla da karşılaştırılır | ✔ | ✔ | ✔ |
| Programla gelen özgün setler: ALES Sayısal 285, YDS–YÖKDİL Sosyal Bilimler 100, ALES Sözel 50, Türk Dili ve Edebiyatı 30 | ✔ | ✔ | ✔ |
| Kişisel soru dosyası (kullanıcının verdiği dosyalardan 1914 soru; yalnız kullanıcının kendi kopyasında) | ✔ | ✔ | ✔ |
| Yüklenen sorular telefondaki modelin örnek bankasını da besler; 200 çözümlü özgün örnek | ✖ örnek bankası telefonun Soru Çöz ekranında | ✔ | ✔ |
| Eğitim için işaretli modeller (firma başına en çok 3, üstünlük sırasıyla) | ✔ | ✔ | ✔ |
| Öğretmen sırasında yerel model: ilk sırada ise önce, değilse en sonda (kapalıysa hiç) | ✔ | ✔ | ✔ |
| Açıklamayı kendiliğinden getir | ✔ | ✔ | ✔ |
| Soruyu sesli oku | ✔ ayar | ◐ sesli / görüntülü kipte | ◐ sesli / görüntülü kipte |
| Kitaplarım, Bilgi Bankası (kitaptan arama), Alıştırma, Soru Çöz | ✖ | ✔ | ✔ |
| İnternetsiz çalışma (dil modeli, konuşma tanıma, seslendirme) | ◐ yerel model + Vosk + Windows sesi; Kitaplarım yok | ✔ model paketiyle | ✔ model paketiyle |

| Yerel yapay zeka: "Yalnız emin olduklarını cevapla" (şıklar kaydırılarak 3 / 5 kez çözülür, yeterince uyuşmazsa soru bırakılır) | ✖ telefonun Soru Çöz ekranına bağlı | ✔ | ✔ | T (kurallar Windows'tan üretilir); G |
| "Yerel yapay zekayı sına": cevabı bilinen sorularla doğruluk, soru başına süre ve önerilen eşik | ◐ yalnız "Dene" (çalışıyor mu) | ✔ | ✔ | T; G |
| Programla gelen özgün sorular: ALES Sayısal 1562 (cevabı kodla hesaplanmış), YDS–YÖKDİL Sosyal Bilimler 140, ALES Sözel 50, TDE 30 | ✔ | ✔ | ✔ | T |

Eğitim Asistanı'ndan gelen kitaplık özellikleri (Kitaplarım, Bilgi Bankası, Soru Çöz) yalnız telefonlardadır; Windows'a
taşınmadı. Yerel model ise artık üç sürümde de var (Sınav ve Eğitim'de, sırası seçilerek).

## 5. Eski iPhone Sesli Kontrol ile karşılaştırma

Eski iPhone Sesli Kontrol'ün özellikleri üç yeni sürüme taşındı (1b–1p, Koruma). Önceki pakette "taşınmadı" ya da "sadeleştirildi"
denen özellikler bu sürümde eklendi: soru videosu ve video süresi, büyük dosya yükleme, deneme çekimi, görüntü ve kadraj yönü,
fotoğraf iyileştirme, tarih/saat damgasını gizleme, eğiklik / parlama / "çok yakın" / sayfa kenarı / hareket takibi, yazının
yönünü bulma, eğik sayfayı düzeltme, anında tespit, kamera kontrol aralığı, Gemini sesi, çözüm kuralları anahtarı, son cevap veren
model önce, numara sorma, sonraki soruyu isteme, "son cümleyi sil", akıllı devam, İngilizce dikte, son fotoğraf ve kestirmeler.

**Kalan farklar:**

- **Kestirmeler yalnız iPhone'dadır** (1p): Samsung'da gerekmez, Windows'ta kamera Wi-Fi'sine yeniden bağlanma vardır.

**Yeni sürümlerde başka biçimde var:**

- Sesle ses seviyesi ("sesi yüzde elli yap"): tasarım gereği programın kendi konuşma sesini değiştirir.

- "En iyi model denetçi olsun": çoklu (yarış) modunda üst sıradaki model sonradan cevap verirse cevap yenilenir ve yeniden okunur.
- Kesintiden sonra devam: cevaplar, bölüm, ortak paragraf ve bekleyen taramalar saklanır; program açılınca kaldığı yerden sürer.
- "Yapay zeka 3 dakikada cevap vermezse beklemeyi bırak": model başına bekleme süresi ayarı vardır.
- "Kamera: soru mu, ortak paragraf mı çekeceksiniz?" sorusu: yerine ayrı "Soruyu çek" ve "Paragrafı çek" düğmeleri / komutları vardır.
- "Başlatınca kameraya hemen bağlan": kamera Sınav ekranı açılınca bağlanır.

**Eski programda olup kullanılmayan (ölü) kod, taşınmadı:** çerçeve koçu zamanlayıcısı (FramingCoachTimer), çekim motorunun çok
kareli / yalnız belge / seri çekim kipleri (eski programda hiçbir yerden çağrılmıyordu).
