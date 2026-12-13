import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Seçilen bir dosya (model paketi parçası).
class PickedFile {
  const PickedFile({required this.uri, required this.name, required this.size});
  final String uri;
  final String name;
  final int size; // bayt; bilinmiyorsa -1
}

/// Yerel (Android Kotlin / iOS Swift) kodla konuşan kanal.
/// Android tarafı: android_ekleri/MainActivity.kt
/// iOS tarafı: native/ios/AppDelegate.swift
class SystemChannel {
  SystemChannel._();
  static const _ch = MethodChannel('egitim/system');

  static final StreamController<({int done, int total})> _packProgress =
      StreamController<({int done, int total})>.broadcast();
  static bool _handlerSet = false;

  static void _ensureHandler() {
    if (_handlerSet) return;
    _handlerSet = true;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'packProgress') {
        final m = (call.arguments as Map).cast<String, Object?>();
        _packProgress.add((
          done: (m['done'] as num?)?.toInt() ?? 0,
          total: (m['total'] as num?)?.toInt() ?? 0,
        ));
      }
      return null;
    });
  }

  /// Toplam RAM (MB).
  static Future<int> totalRamMb() async =>
      (await _ch.invokeMethod<int>('totalRamMb')) ?? 0;

  /// Uygulama diskindeki boş alan (MB).
  static Future<int> freeStorageMb() async =>
      (await _ch.invokeMethod<int>('freeStorageMb')) ?? 0;

  /// İşlemci çekirdek sayısı.
  static Future<int> cpuCores() async =>
      (await _ch.invokeMethod<int>('cpuCores')) ?? 4;

  /// Isı yükü. 0 = serin, 1.0 = ağır kısıtlama eşiği (Android
  /// getThermalHeadroom ölçeği). Desteklenmiyorsa -1 döner.
  static Future<double> thermalLoad() async =>
      (await _ch.invokeMethod<double>('thermalLoad')) ?? -1;

  /// Android'in kaydettiği son kapanmalar (Android 11+; iPhone'da boş): zaman, neden kodu, açıklama, bellek.
  static Future<List<Map<String, Object?>>> exitReasons() async {
    if (!Platform.isAndroid) return const [];
    final raw = await _ch.invokeMethod<List<Object?>>('exitReasons');
    return [
      for (final e in raw ?? const [])
        if (e is Map) {for (final kv in e.entries) '${kv.key}': kv.value},
    ];
  }

  /// Programı kim açtı (Android): {referrer: açan paket, fromHistory: son uygulamalardan mı, action, how}. iPhone'da boş
  /// (orada Kestirmeler otomasyonunun "Yeniden açılsın mı" sorusu zaten günlüğe yazılır).
  static Future<Map<String, Object?>> launchInfo() async {
    if (!Platform.isAndroid) return const {};
    try {
      return (await _ch.invokeMapMethod<String, Object?>('launchInfo')) ?? const {};
    } catch (_) {
      return const {};
    }
  }

  /// Sesli raporlar için cihazın durumu: {battery: 0–100 | -1, charging: bool, lowPower: bool, availRamMb: int | -1,
  /// usedRamMb: int | -1, thermal: 0–3 | -1, outputs: [{name: String, type: speaker|wired|usb|bluetooth|other}]}.
  /// Yerel kod yanıt vermezse boş eşlem döner (rapor "okunamadı" der).
  static Future<Map<String, Object?>> deviceStatus() async {
    try {
      return (await _ch.invokeMapMethod<String, Object?>('deviceStatus')) ?? const {};
    } catch (_) {
      return const {};
    }
  }

  /// Ses çıkış cihazları. Her öğe: {id: int, name: String, type: String}.
  static Future<List<Map<String, Object?>>> listOutputs() async {
    final raw = await _ch.invokeMethod<List<Object?>>('listOutputs') ?? const [];
    return raw.whereType<Map>().map((m) => m.cast<String, Object?>()).toList();
  }

  /// JPEG karelerinden H.264 MP4 yazar (soru videosu ve deneme çekimi; Android MediaCodec, iPhone AVAssetWriter). [frames] ya da
  /// [paths] verilir. Dönüş: yazılan bayt sayısı; yazılamazsa (kodlayıcı yok, hata) 0.
  static Future<int> encodeMp4({
    List<Uint8List>? frames,
    List<String>? paths,
    required double fps,
    required int maxBitrate,
    required int maxSide,
    required String out,
  }) async {
    try {
      return (await _ch.invokeMethod<int>('encodeMp4', {
            if (frames != null) 'frames': frames,
            if (paths != null) 'paths': paths,
            'fps': fps,
            'maxBitrate': maxBitrate,
            'maxSide': maxSide,
            'out': out,
          })) ??
          0;
    } catch (_) {
      return 0;
    }
  }

  /// 16 bit mono PCM sesi çalar; ses bitince (true) veya durdurulunca
  /// (false) tamamlanır. [deviceId] verilirse ses o cihaza yönlendirilir.
  /// [headphonesOnly]: ses yalnız kulaklıktan (kablolu, USB, Bluetooth) çıkar; telefonun hoparlörü
  /// kullanılmaz. Kulaklık yoksa hiç çalınmaz, çalarken koparsa hemen kesilir (false döner).
  static Future<bool> playPcm(Uint8List pcm16, int sampleRate, int? deviceId, {bool headphonesOnly = false}) async =>
      (await _ch.invokeMethod<bool>('playPcm', {
        'pcm': pcm16,
        'sampleRate': sampleRate,
        'deviceId': deviceId ?? -1,
        'headphonesOnly': headphonesOnly,
      })) ??
      false;

  static Future<void> stopPlayback() => _ch.invokeMethod<void>('stopPlayback');

  /// Uzun işlerde (alıştırma) ekranın kapanmasını engeller.
  /// Android: ekran sabitleme (açıkken Ana ekran / Son uygulamalar çalışmaz). iPhone'da etkisizdir.
  static Future<void> lockTask(bool on) async {
    try {
      await _ch.invokeMethod<void>('lockTask', {'on': on});
    } catch (_) {}
  }

  /// "Programı kapat": uygulamayı bilerek kapatır.
  /// iPhone: yeniden açma engeli ("Yeniden açılsın mı" eylemi bunu okur). Boş: program kapanınca yeniden açılabilir.
  static Future<void> reopenBlock(String reason) async {
    if (!Platform.isIOS) return;
    try {
      await _ch.invokeMethod<void>('reopenBlock', {'reason': reason});
    } catch (_) {}
  }

  static Future<void> exitApp() async {
    try {
      await _ch.invokeMethod<void>('exitApp');
    } catch (_) {}
  }

  static Future<void> keepScreenOn(bool on) async {
    try {
      await _ch.invokeMethod<void>('keepScreenOn', {'on': on});
    } catch (_) {}
  }

  /// PDF, Word (.docx) veya metin (.txt) dosyası seçtirir; dosya uygulamanın
  /// geçici klasörüne kopyalanır. Vazgeçilirse null.
  static Future<({String path, String name, String ext})?> pickDocument() async {
    final m = await _ch.invokeMapMethod<String, Object?>('pickDocument');
    if (m == null) return null;
    final path = m['path'] as String?;
    if (path == null) return null;
    return (
      path: path,
      name: (m['name'] as String?) ?? 'Doküman',
      ext: ((m['ext'] as String?) ?? 'pdf').toLowerCase(),
    );
  }

  /// Model paketini (bir veya birden çok parça) seçtirir. Vazgeçilirse null.
  static Future<List<PickedFile>?> pickModelPack() async {
    final raw = await _ch.invokeMethod<List<Object?>>('pickModelPack');
    if (raw == null) return null;
    return [
      for (final e in raw.whereType<Map>())
        PickedFile(
          uri: '${e['uri']}',
          name: '${e['name']}',
          size: (e['size'] as num?)?.toInt() ?? -1,
        ),
    ];
  }

  /// Seçilen paket parçalarını [dest] klasörüne açar; manifest.json içeriğini
  /// döndürür. İlerleme [packProgress] akışından izlenir.
  static Future<String> importModelPack(List<String> uris, String dest) async {
    _ensureHandler();
    final manifest = await _ch.invokeMethod<String>('importModelPack', {'uris': uris, 'dest': dest});
    if (manifest == null) throw StateError('Paket açılamadı.');
    return manifest;
  }

  static Stream<({int done, int total})> get packProgress {
    _ensureHandler();
    return _packProgress.stream;
  }

  static Future<void> cancelImport() => _ch.invokeMethod<void>('cancelImport');

  /// Paketi Dart tarafında açan platformlar (iPhone) ilerlemeyi buradan bildirir.
  static void reportPackProgress(int done, int total) => _packProgress.add((done: done, total: total));

  /// iPhone: yerinde okunan paket dosyasının erişim iznini kapatır.
  static Future<void> releasePack() async {
    if (!Platform.isIOS) return;
    try {
      await _ch.invokeMethod<void>('releasePack');
    } catch (_) {}
  }

  /// Seçilen dosyaları siler (içe aktarıldıktan sonra yer açmak için).
  static Future<int> deleteDocuments(List<String> uris) async =>
      (await _ch.invokeMethod<int>('deleteDocuments', {'uris': uris})) ?? 0;

  /// Android: internetsiz kamera Wi-Fi ağına süreci bağla, böylece
  /// RTSP/HTTP istekleri mobil veriye kaçmaz. iOS'ta etkisizdir.
  static Future<bool> bindToWifi(bool bind) async =>
      (await _ch.invokeMethod<bool>('bindToWifi', {'bind': bind})) ?? false;

  /// iPhone: Kestirmeler'deki kestirmeyi x-callback-url ile çalıştırır ve dönüşü bekler. Sonuç: "ok", "iptal", "hata:<ileti>",
  /// "zaman"; iPhone dışında "desteklenmiyor" (Samsung'da kamera Wi-Fi'ye bağlıyken internet hücreselden gelir).
  /// Program bilerek başka uygulamaya geçmeden önce çağrılır (koruma katmanı kurar: yeniden açma bayrağını indirir).
  static Future<void> Function()? beforeLeave;

  static Future<String> runShortcut(String url) async {
    if (!Platform.isIOS) return 'desteklenmiyor';
    // program bilerek Kestirmeler'e geçiyor: "kapanınca yeniden aç" otomasyonu onu hemen geri açmasın (eski Sesli Kontrol: ONARIM)
    await beforeLeave?.call();
    try {
      return (await _ch.invokeMethod<String>('runShortcut', {'url': url})) ?? 'zaman';
    } catch (e) {
      return 'hata:$e';
    }
  }
}
