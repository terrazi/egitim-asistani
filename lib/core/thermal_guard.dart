import 'system_channel.dart';

/// Telefon ısınınca ağır işleri yavaşlatır veya durdurur.
///
/// Ölçek (Android getThermalHeadroom ile aynı): 0 serin, 1.0 ağır
/// kısıtlama eşiği. Eşikler bilinçli olarak temkinlidir.
class ThermalGuard {
  ThermalGuard._();

  static const double slowDownAt = 0.70; // üretken cevabı kısalt, GPU yerine NPU/CPU
  static const double pauseAt = 0.85; // indekslemeyi duraklat, alıntı moduna geç

  static Future<double> load() async {
    try {
      return await SystemChannel.thermalLoad();
    } catch (_) {
      return -1; // bilinmiyor
    }
  }

  /// Ağır iş (indeksleme, uzun üretim) şimdi duraklamalı mı?
  static Future<bool> shouldPause() async => (await load()) >= pauseAt;

  /// Üretken cevap yerine alıntı moduna düşülmeli mi?
  static Future<bool> preferLightMode() async => (await load()) >= slowDownAt;

  /// Telefon soğuyana kadar bekler (en fazla [maxWait]).
  static Future<void> waitUntilCool({
    Duration step = const Duration(seconds: 10),
    Duration maxWait = const Duration(minutes: 3),
  }) async {
    var waited = Duration.zero;
    while (waited < maxWait && await shouldPause()) {
      await Future<void>.delayed(step);
      waited += step;
    }
  }
}
