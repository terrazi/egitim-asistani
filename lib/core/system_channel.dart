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

  /// Ses çıkış cihazları. Her öğe: {id: int, name: String, type: String}.
  static Future<List<Map<String, Object?>>> listOutputs() async {
    final raw = await _ch.invokeMethod<List<Object?>>('listOutputs') ?? const [];
    return raw.whereType<Map>().map((m) => m.cast<String, Object?>()).toList();
  }

  /// 16 bit mono PCM sesi çalar; ses bitince (true) veya durdurulunca
  /// (false) tamamlanır. [deviceId] verilirse ses o cihaza yönlendirilir.
  static Future<bool> playPcm(Uint8List pcm16, int sampleRate, int? deviceId) async =>
      (await _ch.invokeMethod<bool>('playPcm', {
        'pcm': pcm16,
        'sampleRate': sampleRate,
        'deviceId': deviceId ?? -1,
      })) ??
      false;

  static Future<void> stopPlayback() => _ch.invokeMethod<void>('stopPlayback');

  /// Telefonun seslendirme motoru (Android; Samsung'unki varsa o): Türkçe ve İngilizce ses var mı.
  static Future<({bool tr, bool en, String engine})?> systemTtsInfo() async {
    try {
      final m = await _ch.invokeMapMethod<String, Object?>('systemTtsInfo');
      if (m == null || m['available'] != true) return null;
      return (tr: m['tr'] == true, en: m['en'] == true, engine: (m['engine'] as String?) ?? '');
    } catch (_) {
      return null;
    }
  }

  /// Cümleyi telefonun sesiyle WAV dosyasına yazar; dosya yolunu döndürür.
  static Future<String?> systemTtsSynth(String text, String lang, double rate) =>
      _ch.invokeMethod<String>('systemTtsSynth', {'text': text, 'lang': lang, 'rate': rate});

  /// Uygulamanın bir önceki kapanışının nedeni (Android 11+); bilinmiyorsa null.
  static Future<Map<String, Object?>?> lastExit() async {
    try {
      return await _ch.invokeMapMethod<String, Object?>('lastExit');
    } catch (_) {
      return null;
    }
  }

  /// Uzun işlerde (alıştırma) ekranın kapanmasını engeller.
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
}
