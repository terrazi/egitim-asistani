# Eğitim Asistanım (Flutter; Sınav + Eğitim modülleri)

> **Sürüm 2.1 — "Eğitim Asistanım".** "Sesli Kontrol"ün sınav bölümü ile "Eğitim Asistanı"nın
> eğitim bölümü tek uygulamada birleşti.
>
> - **Ana ekranda modül seçimi:** *Sınav* (Soru Çöz · Ayarlar) ve *Eğitim* (Öğrenme · Kitaplarım ·
>   Bilgi Bankası · Ayarlar). Alt menüdeki **Ana ekran** düğmesi bölüm seçimine döner. Her bölümün kendi rengi
>   vardır (Sınav mavi, Eğitim yeşil). Ayarlar, dokununca açılan başlıklar hâlindedir: Yapay zeka · Sınav ·
>   Eğitim · Ses · Model paketi · Hakkında.
> - **Dosyadan soru yükleme** (`lib/rag/question_import.dart`; Öğrenme ekranında sağ üstteki yükleme simgesi):
>   PDF, Word ya da metin dosyasındaki çoktan seçmeli sorular kurallarla ayrıştırılır (numara, kök, şıklar,
>   cevap anahtarı); düzen karışıksa Eğitim için işaretli yapay zeka soruları düz biçime çevirir, cevabı
>   dosyada olmayan soruları çözer. Sorular dosyanın adıyla bir ders olarak havuza eklenir.
> - **Yapay zeka firmaları** (`lib/rag/cloud_engines.dart`, Ayarlar > Yapay zeka firmaları ve modelleri):
>   Gemini, Claude, ChatGPT ve Modal. Her firmanın 6 model yuvası vardır; her firmadan bölüm başına en çok
>   3 model **Sınav** ve/veya **Eğitim** için işaretlenir. Sınav'da işaretli modellere soru (ve kamera
>   karesi, görüntü olarak) aynı anda gider: ilk gelen cevap okunur; üstünlük sırası daha yüksek model
>   sonradan cevap verirse (ayara göre) cevap değişir ve yeniden okunur. Eğitim'de modeller üstünlük
>   sırasıyla denenir. Hiç model işaretli değilse uygulama eskisi gibi çalışır (Modal RAG + telefondaki model).
> - **Öğrenme** (`lib/ui/learn_screen.dart`, `lib/rag/learn_deck.dart`): karışık sırayla soru (deste bitmeden
>   tekrar yok), kalıcı ilerleme, "yalnız yanlışlarım" tekrarı, açıklama ve aynı soru hakkında ek soru.
>   Öğretmen sırası: Eğitim için işaretli modeller → Modal → telefondaki model (çevrimdışı).
> - **Sınav zamanlayıcısı** (`lib/core/exam_timer.dart`, Ayarlar > Sınav zamanlayıcısı): her gün seçilen saatte
>   Sınav modülü doğrudan açılır (uygulama açıkken kendisi; kapalıyken telefonun otomasyonu uygulamayı o saatte
>   açarsa açılış Sınav'a gider). Eğitim modülü hiçbir zaman kendiliğinden açılmaz.
>
> Aşağıdaki bölümler çevrimdışı çekirdeği anlatır; çevrimdışı çalışma aynen sürer.


Telefonda, internetsiz çalışan Türkçe yapay zeka ders asistanı:

- **Okuma:** PDF (taranmış sayfalar dahil, cihaz içi OCR), Word (.docx) ve
  metin (.txt) belgelerini telefonda dizinler; kameradan kitap sayfasını okur;
  belgeyi sesli okur.
- **Anlama:** soruyu doküman kelimeleriyle düzeltir ("foto centez" →
  "fotosentez"), kelime (FTS5) + anlam (EmbeddingGemma) aramasıyla doğru bölümü
  bulur; "peki neden?" gibi devam sorularını önceki konuyla birleştirir.
- **Yapay zeka:** cihaz içi dil modeli (Qwen3.5, llama.cpp) cevabı **yalnızca
  bulunan kaynaklara dayanarak** açıklar. Her cümle kaynakla karşılaştırılır;
  doğrulanamayan cümle soluk gösterilir ve okunmaz. Model kaynak dışına
  çıkarsa doğrudan alıntıya dönülür. Belgede olmayan sorular "belgede yok"
  diye etiketlenir (isteğe bağlı olarak genel bilgiyle, açıkça işaretli cevap).
- **Öğrenme:** eklenen her kitaptaki tanımlar ve kavramlar ("… denir",
  "X, … dır", "X ise …", "Kavram: tanım", "… nedir?" başlıkları) bir bilgi
  bankasına çıkarılır (**Öğrendiklerim** ekranı). Kullanıcı bilgi öğretebilir ve
  yanlış cevabı düzeltebilir; öğretilenler kitaplardan önce kullanılır, aynı soru
  tekrar sorulursa öğretilen cevap verilir.
- **Soru çözme:** çoktan seçmeli (A–E), öncüllü (I, II, III) ve doğru/yanlış
  soruları yazılı, kameradan (OCR) veya sesli ("a şıkkı …, be şıkkı …") alınır.
  Soru kökündeki tanıma uyan kavram bilgi bankasından bulunur; seçeneklerdeki
  kavramların kitaptaki tanımları ve ilgili kitap bölümleri toplanır. Yapay zeka
  her şıkkı tek tek "uyar / uymaz + gerekçe" diye değerlendirir; cevap bu
  değerlendirmelerden kodla seçilir (olumsuz sorularda — "…değildir",
  "…söylenemez" — uymayan şık). Öncüllü sorularda doğru bulunan öncül kümesi
  seçeneklerle eşlenir. Yapay zeka cevabı kitaptaki güçlü bir tanımla
  çelişirse uyarı verilir. İsteğe bağlı **derin düşünme** zor sorularda daha
  isabetlidir.
- **Sınav modülü:** soru türü kendiliğinden tanınır: YDS/YÖKDİL'de kelime, dil
  bilgisi, bağlaç, cümle tamamlama, çeviri / anlamca en yakın cümle, paragraf
  tamamlama, ilgisiz cümle, diyalog, okuma; ALES'te sayısal alt türler (sayı ve
  denklem, yüzde-kâr-karışım, işçi-havuz-hız, sayma-olasılık, EBOB-EKOK-kalan,
  tanımlı işlem-fonksiyon, geometri), sözel mantık ve paragraf türleri (ana
  düşünce, çıkarım, akışı bozan cümle, boşluk tamamlama, sözcük anlamı, paragraf
  bölme, cümle sıralama). Her türde modele o türün **çözüm yöntemi** ve kısa,
  **çözülmüş bir örnek** verilir (`lib/rag/exam_methods.dart`). Sayısal sorularda
  model yalnızca denklemi kurar (`DENKLEM: …`), hesabı kod yapar (C(n,k), P(n,k),
  n!, ebob, ekok, mod, kök, π, |x|, sin/cos/tan derece desteklenir) ve sonucu
  şıklarla eşler. Sonuç hiçbir şıkka uymazsa **şıklardan gidilir**: sorulan
  değer x yapılır, her şık denkleme konup sağlayan şık bulunur. **Sözel
  mantıkta** model soruyu kısa bir koşul diline çevirir (`KİŞİLER / DEĞERLER /
  KOŞUL / SORU`; yan yana, aralarında k kişi, "ise", "ancak ve ancak", "veya"),
  program bütün yerleşimleri dener (`lib/rag/logic_solver.dart`) ve "kesinlikle
  doğru / olabilir / olamaz / yanlış olabilir" ayrımını bütün senaryolara bakarak
  yapar; cevap tek değilse "belirlenemez" şıkkına gider. Model iki
  şık arasında kalırsa ya da gerekçesi kararıyla çelişirse adaylar **ikinci
  turda** düşünerek yeniden karşılaştırılır. İngilizce kelime sorularında
  şıkların sözlük tanımları da verilir.
- **Konu anlatımları ve çözümlü örnekler:** sorunun alt konusu bulunur (ör.
  koşul cümleleri, devrik yapı, edatlar, bağlaç tablosu, anlam ilişkileri,
  sözel mantık teknikleri) ve kısa konu özeti modele verilir; ALES sayısalda
  alt konuya göre **formül sayfası** (sayılar ve diziler, özdeşlik ve ikinci
  derece denklem, üslü-köklü-mutlak değer, oran-ortalama-medyan-kümeler,
  hız-işçi-havuz, yüzde-kâr-faiz-karışım, sayma-olasılık, fonksiyon, üçgen,
  dörtgen-çokgen, çember-katı cisim-analitik) eklenir (`lib/rag/exam_topics.dart`). Uygulamayla gelen **çözümlü örnek bankasından**
  (`assets/ornekler/ornekler.jsonl`, `tools/ornek_bankasi.py`: sayısal ve
  mantık örnekleri kodla doğrulanmış) aynı türden en benzer çözüm de gösterilir.
- **Hata defteri ve alıştırma:** "Yanlış, düzelt" ile seçilen doğru cevabın
  nedenini asistan kendisi çıkarır (sayısalda denklemle, kodla doğrulayarak) ve
  türüyle birlikte Hata defterine yazar; aynı türden sorularda en benzer hata
  ders olarak verilir. **Alıştırma** ekranı cevap anahtarlı test dosyalarını
  (TXT/Word/PDF) kendi kendine çözer, yanlışlarından ders çıkarır ve tür bazında
  doğruluk raporu verir.
- **Kütüphaneler:** hazır öğrenilmiş AÖF kitapları, MEB Açık Öğretim kitapları,
  Türkçe Vikipedi ve İngilizce–Türkçe sözlük ayrı paketler hâlinde kurulur;
  sorgu başına 1–70 ms'de aranır, kaynak her cevabın altında yazar.
- **Konuşma:** konuşma tanıma (Whisper; Türkçe / İngilizce / otomatik) ve
  Türkçe + İngilizce ses (Piper; cümlenin diline göre seçilir) uygulamanın
  içindedir. Cevap üretilirken biten her cümle hemen seslendirilir. Sohbet
  modunda cevap bitince asistan yeniden dinler (elleri serbest).
- **Cihazlar:** mikrofon (dahili/kablolu/USB/Bluetooth), ses çıkışı
  (hoparlör/kablolu/USB/Bluetooth) ve kamera (telefon/USB UVC/Wi-Fi RTSP/Wi-Fi
  JPEG) Ayarlar'dan seçilir; seçili cihaz çıkarılırsa dahiliye dönülür.

**Telefona kurulum** (APK / IPA ve model paketi): [KURULUM.md](KURULUM.md).
Dosyalar bu depodaki GitHub Actions iş akışıyla (`APK derle`) üretilir.

## Mimari

```
Soru ─ ses: seçili mikrofon → 16 kHz WAV → Whisper (sherpa-onnx, arka plan isolate)
     ─ kamera: seçili kaynak → en net kare → ML Kit OCR
     ─ yazı
  ▼
Soru çözümleyici: şıklı / öncüllü / doğru-yanlış mı? ── evet ──► Soru çözücü:
  │   öğretilmiş aynı soru? → kavram bilgi bankası (tanım ↔ kök, şık ↔ tanım) + kitap bölümleri
  │   → yapay zeka her şıkkı değerlendirir ("B) DOĞRU – gerekçe") → cevap kodla seçilir
  │   → kitap tanımıyla çapraz kontrol → "Cevap be şıkkı: … çünkü …" (sesli)
  ▼ hayır
Sorgu düzeltme + devam sorusu birleştirme ("… nedir?" ise önce bilgi bankasındaki tanım)
  ▼
Hibrit arama: SQLite FTS5 (Türkçe kök öneki) + EmbeddingGemma vektörleri → RRF → eşik kapısı
  ▼                                   (eşik geçilmezse: "belgede yok" / etiketli genel bilgi)
Alıntı hemen ekranda
  ▼
Dil modeli (llama.cpp, arka plan isolate): kısa kaynak bağlamı → akan cevap
  ▼  her biten cümle: kaynakla karşılaştır → doğrulandıysa ekrana + seslendirme kuyruğuna
Seslendirme: Türkçe okunuş (sayılar, kısaltmalar) → espeak-ng sesletim → Piper → AudioTrack (seçili çıkış)
```

Telefonu kasmamak için:

- Tüm modeller ayrı isolate'lerde çalışır (llamadart ve sherpa-onnx); arayüz donmaz.
- Dil modeline belgeden yalnızca soruyla ilgili cümleler gönderilir (~300 kelime):
  telefonda istem kısa olunca cevap birkaç saniyede başlar.
- Telefon ısınınca (Android `getThermalHeadroom`) yapay zeka alıntı moduna
  geçer, dizinleme soğumayı bekler.
- 4 GB ve altı telefonlarda dil modeli ilk soruda yüklenir, bağlam küçültülür,
  konuşma tanıma modeli her kullanımdan sonra bırakılır.
- Uygulama 45 sn'den uzun arka planda kalırsa tüm modeller bellekten çıkarılır.
- Model paketi telefonda tek kopya durur: paket akış hâlinde açılır (kopya yok),
  indirilen paket dosyası kurulumdan sonra silinebilir.

## Klasörler

```
lib/
  main.dart, app_services.dart   uygulama ve servislerin kurulumu
  ai/          llama_engines (dil modeli + anlam modeli, llamadart)
  audio/       mikrofon/çıkış seçimi, Whisper konuşma tanıma, Piper seslendirme kuyruğu
  camera/      telefon / USB (UVC) / RTSP / HTTP JPEG kaynakları, kare seçici, OCR
  core/        Türkçe metin, model paketi, arka plan isolate, tar açıcı, cihaz profili, ısı koruması
  rag/         belge okuma (PDF/Word/TXT), parçalama, dizin (SQLite FTS5 + vektör),
               kavram çıkarma (concepts), sorgu düzeltme, arama, cevaplayıcı (alıntı +
               doğrulamalı yapay zeka), soru çözümleyici (question_parser) ve çözücü (solver)
  settings/    kalıcı ayarlar
  ui/          kurulum, belgeler, asistan (sohbet + soru çözümü), Öğrendiklerim, okuyucu, kamera, ayarlar
android_ekleri/  MainActivity.kt (ses çıkışı, dosya seçiciler, paket aktarma) ve PaketAcici.kt
native/ios/      iPhone için AppDelegate.swift ve Info.plist ekleri
tools/
  model_paketi_hazirla.py  modelleri indirip tek paket (tar) yapar — yalnızca derlemede
  android_yamala.py        flutter create çıktısını ayarlar (izinler, arm64, minSdk 26...)
  ios_yamala.py            iPhone projesini ayarlar (AppDelegate, izinler, iOS 16, UIScene)
  usb_kamerayi_cikar.py    USB kamera derlenemezse yedek derleme için
  imza/debug.keystore      her derlemede aynı imza (güncelleme veriyi silmesin)
.github/workflows/apk-derle.yml  bulutta APK + model paketi, GitHub Releases'e
test/            Türkçe metin, parçalama, sorgu düzeltme, arama + yapay zeka hattı (sahte modelle),
                 kavram çıkarma, soru çözümleme, soru çözücü (sahte modelle), Word/TXT okuma,
                 tar/parçalı paket, ses yardımcıları
```

## Modeller (model paketinde)

| Görev | Model | Boyut | Lisans |
| --- | --- | --- | --- |
| Dil modeli (güçlü, 8 GB+ RAM) | Qwen3.5 4B, GGUF Q4_0 | ~2,6 GB | Apache-2.0 |
| Dil modeli (dengeli) | Qwen3.5 2B, GGUF Q4_0 | ~1,2 GB | Apache-2.0 |
| Dil modeli (hafif) | Qwen3.5 0.8B, GGUF Q4_K_M | ~0,5 GB | Apache-2.0 |
| Anlam araması | EmbeddingGemma 300M, GGUF Q8_0 | ~0,33 GB | Gemma Kullanım Şartları |
| Konuşma tanıma | Whisper base (int8) | ~0,15 GB | MIT |
| Türkçe ses | Piper tr_TR fahrettin | ~0,06 GB | CC0 |
| İngilizce ses | Piper en_US ljspeech | ~0,06 GB | LJ Speech (kamu malı) |
| Sesletim | espeak-ng (Türkçe ve İngilizce verisi) | ~2 MB | GPL-3.0 |

## Kendi bilgisayarında derlemek (geliştiriciler için)

Flutter 3.47+, Android SDK, Java 17 ve Python 3 gerekir.

```bash
flutter create --org com.ornek --project-name egitim_asistani --platforms android .
rm -f test/widget_test.dart
python3 tools/android_yamala.py
flutter pub get
flutter test
flutter build apk --release --target-platform android-arm64
python3 tools/model_paketi_hazirla.py --yapay-zeka dengeli --whisper base --ses fahrettin --anlam evet
# cikti/egitim-asistani-modeller.tar → telefona kopyala, uygulamada seç
```

## Gerçek modelle deneme

GitHub'da **Actions → Model denemesi → Run workflow**: gerçek dil modeli ve
anlam modeli indirilir, `deneme/<veri>/kitaplar` altındaki kitaplar (PDF veya
TXT) uygulamadaki kodla öğrenilir, `deneme/<veri>/sorular.jsonl` sorular
çözülür; doğruluk, süreler ve yanlış çözülenlerin ham model çıktısı işin
özet sayfasına yazılır. Kendi kitapların ve cevap anahtarlı soruların için
`deneme/kullanici/` klasörünü kullan (depo gizli kalmalı).

Örnek veriyle (10 soru: tanım, olumsuz, öncüllü, doğru/yanlış) ilk sonuçlar:

| Model | Ayar | Doğru | Soru başına (GitHub makinesi) |
| --- | --- | --- | --- |
| Qwen3.5 2B (iPhone paketi) | bağlam 2048 | 10/10 | ~49 sn |
| Qwen3.5 4B (Samsung paketi) | bağlam 4096 | 10/10 | ~108 sn |

Zor sınav seti (`deneme/sinav2`, 40 özgün soru: YDS/YÖKDİL 19, ALES sayısal 13,
sözel 5, mantık 3; GitHub makinesi, 4 iş parçacığı, derin düşünme kapalı):

| Model | Çözüm kipi | Doğru | İngilizce | Sayısal | Sözel | Mantık | Soru başına |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 4B (Samsung) | tam (varsayılan) | 35/39* | 18/19 | 12/13 | 4/5 | 1/2 | ~268 sn |
| 4B (Samsung) | hızlı (kısa bağlam) | 33/40 | 17/19 | 11/13 | 4/5 | 1/3 | ~109 sn |
| 2B (iPhone) | hızlı (varsayılan) | 27/40 | 18/19 | 5/13 | 4/5 | 0/3 | ~62 sn |
| 2B (iPhone) | tam | 20/40 | 12/19 | 5/13 | 3/5 | 0/3 | ~152 sn |

\* Son soru 3 saatlik deneme süresine sığmadı. Tam kip: konu notu ve formül
sayfası, çözümlü örnek, son denetim, sözel mantıkta koşul dili ve sayısalda
şıklardan gitme. Uzun bağlam 2B modeli şaşırttığı için küçük modelde **hızlı
çözüm** varsayılan açıktır (Ayarlar → Hızlı çözüm). Hızlı kip ölçümleri bu
özelliklerin bir kısmı eklenmeden önceki kodla yapıldı. Telefonda süre farklı
olur (S25 FE 6 iş parçacığıyla çalışır).

İlk denemede 2B model 10'da 6 yapmıştı: doğru bulduğu şıkkın gerekçesini
"A)" satırına yazıp harfleri kaydırıyordu. Artık her satırın başı
("C) Fotosentez: …") GBNF biçim kuralıyla zorlanıyor. Örnek veri küçük ve
kolaydır; gerçek ders kitabı ve sınav sorularıyla oran düşecektir.

## Bilinen sınırlar

- **Bu ortamda derlenmedi:** kod; paket kaynak kodlarıyla, Android API 34
  (Kotlin derleyicisiyle) ve gerçek model dosyalarıyla (konuşma/ses gidiş-dönüş
  testi, paket aç-kapa testi) doğrulandı. İlk bulut derlemesinde çıkan hata
  kayıtları gönderilirse düzeltilir.
- **Telefonda hız:** 2B dil modeli orta seviye telefonlarda cevaba birkaç
  saniyede başlar ve saniyede birkaç kelime yazar; konuşma okumadan hızlı olduğu
  için sesli kullanımda bekleme hissedilmez. Eski telefonlar için `hafif` model.
- **iPhone:** GitHub'daki derleme imzasız `.ipa` üretir (macOS makinesinde,
  `tools/ios_yamala.py`). Telefona kurmak için Apple kimliğiyle imzalanması
  gerekir (KURULUM.md, iPhone bölümü; ücretsiz Sideloadly). iPhone'da USB (UVC) kamera desteklenmez.
- **Hedef telefonlar:** Samsung Galaxy S25 FE (8 GB RAM, Exynos 2400) güçlü
  Qwen3.5 4B ile, iPhone 12 mini (4 GB RAM, A14) dengeli Qwen3.5 2B ile ve
  tutumlu bellek ayarlarıyla (modeller ilk soruda yüklenir, bağlam 2048,
  konuşma tanıma her kullanımdan sonra bırakılır) çalışacak şekilde ayarlandı.
- **Bluetooth kamera:** Bluetooth yalnızca eşleştirme/kontrol içindir; görüntü
  kameranın Wi-Fi ağından (RTSP veya JPEG adresi) alınır.
- **Küçük model:** cihaz içi 2B/4B model büyük bulut modelleri kadar bilgili
  değildir; bu yüzden cevaplar belgelere bağlanır ve cümle cümle doğrulanır.
- **"Öğrenme" ne demek:** telefonda modelin kendisi yeniden eğitilmez (bu,
  telefonda mümkün değil). Uygulama kitaplardan bir bilgi bankası kurar ve
  çözerken modele ilgili bilgileri verir; düzeltmeler de bilgi bankasına
  eklenir. Bu yüzden doğruluk, sorunun konusunun yüklü kitaplarda geçmesine ve
  modelin boyutuna bağlıdır. Kitapta olmayan konularda model genel bilgisini
  kullanır ve cevap düşük güvenle işaretlenir.
- **Tanım çıkarma** yazım kalıplarına dayanır; kalıp dışı yazılmış tanımlar
  bilgi bankasına girmez (ama kitap bölümü olarak aramada yine bulunur).
  Yanlış öğrenilen kavram Öğrendiklerim ekranından silinebilir.
- **Sınav soruları:** ÖSYM'nin YDS / YÖKDİL / ALES soru kitapçıkları telif
  korumalıdır ("çoğaltılamaz, dağıtılamaz"); uygulamaya soru yüklenmedi.
  Asistan soru çözme becerisiyle çalışır; denemeler, gerçek sınav biçiminde
  yazılmış özgün sorularla (`deneme/sinav/`, `deneme/sinav2/`) yapıldı. 2B
  model sayısal ve sözel mantıkta zayıftır (yukarıdaki tablo); bu sorular
  için Samsung'daki 4B model önerilir. 4B tam kipte soru başına birkaç dakika
  sürebilir; acele edilecekse Ayarlar → Hızlı çözüm.
- **Sesle İngilizce:** konuşma dili "Türkçe" iken İngilizce söylenen cümle
  anlaşılmaz; Ayarlar'dan "İngilizce" ya da "Otomatik" seçilmeli. Türkçe
  cümle içinde söylenen tek İngilizce kelime ("precipitate ne demek")
  Türkçe yazıya dökülebilir; kelime sorularını yazarak sormak daha sağlamdır.
- **Şekil, grafik ve tablo** içeren sorular: kamera yalnızca yazıyı okur;
  şekle dayalı sorular çözülemez.
- **Lisans:** espeak-ng GPL-3.0'dır; uygulamayı dağıtacaksan koşullarına uy.
  `dfki` sesi ticari olmayan kullanım içindir.
