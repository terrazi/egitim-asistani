/// Wi-Fi kameranın pil bilgisi (eski iPhone Sesli Kontrol: CameraBattery; Windows: sk/cambattery.py). Kamera yüzde vermez; her görüntü
/// karesinin başlığında 5 kademe ve "şarjda" kodu gönderir. Değer: null (bilinmiyor) | 'charging' | 0 (bitmek üzere) … 4 (dolu).
library;

import 'dart:typed_data';

const int batteryHeaderOffset = 25; // kare başlığında pil değerinin (float32, küçük sonlu) yeri
const int batteryChargingCode = 99; // şarjda / dış güç kodu
const int batteryStableFrames = 8; // aynı değer art arda bu kadar karede görülmeden kabul edilmez
const double batteryMaxAge = 60.0; // bu süreden eski değer güncel sayılmaz (kamera kopmuş olabilir)

/// Kod 1…5 -> kademe 0…4, 99 -> şarjda; başka değer -> null.
Object? decodeBatteryCode(int code) {
  if (code == batteryChargingCode) return 'charging';
  if (code >= 1 && code <= 5) return code - 1;
  return null;
}

Object? decodeBattery(Uint8List header) {
  if (header.length < batteryHeaderOffset + 4) return null;
  final value = ByteData.sublistView(header).getFloat32(batteryHeaderOffset, Endian.little);
  if (!value.isFinite || value < 0 || value >= 1000) return null;
  return decodeBatteryCode(value.truncate()); // kesirli kısım atılır (kameranın kendi uygulaması gibi)
}

/// Her karenin başlığından gelen pil değerini süzer (bozuk tek kare yanlış uyarı vermesin).
class BatteryMonitor {
  Object? _candidate;
  int _count = 0;
  Object? _stable;
  double _seen = 0;

  void reset() {
    _candidate = null;
    _count = 0;
    _stable = null;
    _seen = 0;
  }

  /// Kabul edilen değer değiştiyse yeni değeri döndürür, yoksa null.
  Object? feed(Uint8List header, double now) {
    final value = decodeBattery(header);
    if (value == null) return null;
    _seen = now;
    if (value == _candidate) {
      if (_count < 1000) _count++;
    } else {
      _candidate = value;
      _count = 1;
    }
    if (_count >= batteryStableFrames && value != _stable) {
      _stable = value;
      return value;
    }
    return null;
  }

  /// Şu an geçerli (yeterince yeni) pil bilgisi.
  Object? current(double now) => _stable == null || now - _seen > batteryMaxAge ? null : _stable;
}

/// Kamera şarjı düşünce her kademede (1, sonra 0) yalnız bir kez uyarmak için karar verir; şarja takılınca ya da kademe 2'ye çıkınca sıfırlanır.
class LowBatteryWatcher {
  int announced = 5;

  /// Uyarılacaksa kademeyi (0 ya da 1) döndürür.
  int? update(Object? level) {
    if (level == null) return null;
    if (level == 'charging') {
      announced = 5;
      return null;
    }
    final n = level as int;
    if (n >= 2) {
      announced = 5;
      return null;
    }
    if (n < announced) {
      announced = n;
      return n;
    }
    return null;
  }
}
