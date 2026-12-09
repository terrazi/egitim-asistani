/// Sınav zamanlayıcısı: her gün belirlenen saatte Sınav modülü doğrudan açılır.
/// Eğitim modülü hiçbir zaman kendiliğinden açılmaz.
///
/// Telefon, kapalı bir uygulamayı kendi kendine açamaz. Bu yüzden iki yol
/// birlikte çalışır: (1) uygulama açıkken buradaki saat beklenir; (2) uygulama
/// o saatte telefonun kendi otomasyonuyla (iPhone: Kestirmeler > Otomasyon >
/// "Günün saati" > Uygulamayı Aç; Samsung: Modlar ve Rutinler > Uygulama aç)
/// açılırsa, açılış [launchWindow] içinde kaldığı sürece doğrudan Sınav'a girilir.
library;

class ExamTimer {
  const ExamTimer._();

  /// Saat geldikten sonra açılışın "zamanlayıcıyla açıldı" sayıldığı süre.
  static const launchWindow = Duration(minutes: 10);

  static int clampMinutes(int minutes) => minutes < 0 ? 0 : (minutes > 1439 ? 1439 : minutes);

  /// [now]'dan sonraki ilk tetikleme anı: bugün henüz geçmediyse bugün, geçtiyse yarın.
  static DateTime nextFire(DateTime now, int minutes) {
    final m = clampMinutes(minutes);
    final today = DateTime(now.year, now.month, now.day, m ~/ 60, m % 60);
    return today.isAfter(now) ? today : DateTime(now.year, now.month, now.day + 1, m ~/ 60, m % 60);
  }

  /// Günün anahtarı (aynı gün iki kez tetiklenmesin diye saklanır).
  static String dayKey(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  /// Şu an tetiklenmeli mi: zamanlayıcı açık, bugün henüz tetiklenmedi ve saat
  /// [launchWindow] kadar önce ile şimdi arasında geldi.
  static bool due(DateTime now, {required bool enabled, required int minutes, String? lastFiredDay}) {
    if (!enabled) return false;
    if (lastFiredDay == dayKey(now)) return false;
    final m = clampMinutes(minutes);
    final at = DateTime(now.year, now.month, now.day, m ~/ 60, m % 60);
    return !now.isBefore(at) && now.difference(at) <= launchWindow;
  }

  /// "07:05" biçimi.
  static String label(int minutes) {
    final m = clampMinutes(minutes);
    return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
  }
}
