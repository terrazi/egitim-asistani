/// Sınav sürerken nöbetçi (Windows: sk/watch.py; eski iPhone Sesli Kontrol: "Anında tespit" ve "Kamera kapalıysa kontrol aralığı").
///
/// * [NetWatch]: internet kısa aralıklarla yoklanır (bağlıyken 5 sn'de bir, kopukken 2 sn'de bir). Art arda iki yoklama başarısızsa kopma
///   söylenir; dönünce kısa kesintide (8 sn'den az) "Hazır. Son soruyu tekrar oku.", uzunda "Bağlantı sorunu giderildi…" denir.
/// * [CameraWatch]: Wi-Fi kameradan görüntü gelmiyorsa 30 sn sonra "Kameraya … ulaşılamadı" söylenir; sonra ayardaki aralıkta bakılır:
///   hâlâ kapalıysa söylenir, dönünce ne kadar süre ulaşılamadığı söylenir.
/// Sınıflar saftır (saat saniye olarak dışarıdan verilir).
library;

import 'exam_say.dart';

const double netEvery = 5.0;
const double netDownEvery = 2.0;
const int netMisses = 2;
const double briefOutage = 8.0;
const double cameraDownAfter = 30.0;

class NetWatch {
  int misses = 0;
  double? downSince;
  double? _firstMiss;
  double nextAt = 0;

  bool due(double now) => now >= nextAt;

  /// Yoklamanın sonucu. Dönüş: söylenecek cümle ya da null.
  String? update(bool online, double now) {
    String? phrase;
    if (online) {
      misses = 0;
      _firstMiss = null;
      final since = downSince;
      if (since != null) {
        phrase = now - since < briefOutage ? sayRecoveredShort : sayRecovered;
        downSince = null;
      }
    } else {
      misses++;
      _firstMiss ??= now;
      if (misses >= netMisses && downSince == null) {
        downSince = _firstMiss;
        phrase = sayNetworkLost;
      }
    }
    nextAt = now + (misses > 0 ? netDownEvery : netEvery);
    return phrase;
  }
}

class CameraWatch {
  double? lostSince;
  bool down = false;
  double nextCheck = 0;

  /// Kameradan görüntü geliyor mu. Dönüş: söylenecek cümle ya da null.
  String? update(bool live, double now, int minutes) {
    final m = minutes < 1 ? 1 : (minutes > 60 ? 60 : minutes);
    if (live) {
      if (down) {
        final seconds = (now - lostSince!).toInt();
        down = false;
        lostSince = null;
        return cameraBack(seconds);
      }
      lostSince = null;
      return null;
    }
    lostSince ??= now;
    if (!down) {
      if (now - lostSince! >= cameraDownAfter) {
        down = true;
        nextCheck = now + m * 60;
        return cameraWatching(m);
      }
      return null;
    }
    if (now >= nextCheck) {
      nextCheck = now + m * 60;
      return sayCameraStillDown;
    }
    return null;
  }
}
