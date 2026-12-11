/// Programın sürümü: "tam" (Sınav ve Eğitim), "sinav" (yalnız Sınav), "egitim" (yalnız Eğitim).
///
/// Derlemede `--dart-define=SURUM=sinav` gibi seçilir; verilmezse tam sürüm. Sabit olduğu için derleyici öteki bölümün
/// ekranlarını derlenmiş programa hiç koymaz: yalnız Eğitim sürümünde Sınav (kamera, seri tarama, Soru Çöz) bulunmaz, yalnız Sınav
/// sürümünde Eğitim (Öğrenme, Kitaplarım, Bilgi Bankası) bulunmaz. Üç sürüm ayrı uygulama kimliğiyle kurulur, yan yana durabilir.
/// Windows'taki karşılığı sk/surum.py (orada bölüm, dosyası paketteyse vardır).
library;

const String kEdition = String.fromEnvironment('SURUM', defaultValue: 'tam');

/// Sınav bölümü bu sürümde var mı.
const bool kSinav = kEdition != 'egitim';

/// Eğitim bölümü bu sürümde var mı.
const bool kEgitim = kEdition != 'sinav';

/// Yalnız bir bölümü olan sürüm.
const bool kSingleModule = !(kSinav && kEgitim);

/// Programın adı (başlıklarda, son uygulamalar listesinde).
const String kAppName = kEdition == 'sinav'
    ? 'Eğitim Asistanım (Sınav Modülü)'
    : kEdition == 'egitim'
        ? 'Eğitim Asistanım (Eğitim Modülü)'
        : 'Eğitim Asistanım';

/// Telefonun ana ekranında simgenin altındaki kısa ad (yalnız modülün adı).
const String kShortName = kEdition == 'sinav'
    ? 'Sınav Modülü'
    : kEdition == 'egitim'
        ? 'Eğitim Modülü'
        : 'Eğitim Asistanım';
