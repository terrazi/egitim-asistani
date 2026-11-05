import 'dart:math' as math;

import 'system_channel.dart';

/// Telefonun belleği, çekirdek sayısı ve boş alanı. Model ayarları buna göre
/// seçilir: az iş parçacığı ve küçük bağlam = daha az ısınma ve takılma.
class DeviceProfile {
  DeviceProfile({required this.totalRamMb, required this.freeStorageMb, required this.cores});

  final int totalRamMb;
  int freeStorageMb;
  final int cores;

  static Future<DeviceProfile> detect() async => DeviceProfile(
        totalRamMb: await _try(SystemChannel.totalRamMb, 0),
        freeStorageMb: await _try(SystemChannel.freeStorageMb, 0),
        cores: await _try(SystemChannel.cpuCores, 4),
      );

  static Future<int> _try(Future<int> Function() f, int fallback) async {
    try {
      return await f();
    } catch (_) {
      return fallback;
    }
  }

  Future<void> refreshStorage() async {
    try {
      freeStorageMb = await SystemChannel.freeStorageMb();
    } catch (_) {}
  }

  /// 4 GB ve altı telefonlar: modeller daha tutumlu kullanılır.
  bool get lowMemory => totalRamMb > 0 && totalRamMb < 5 * 1024;

  /// 3 GB'tan az: yapay zeka modeli zorlanır; hafif paket önerilir.
  bool get veryLowMemory => totalRamMb > 0 && totalRamMb < 3 * 1024;

  /// Konuşma tanıma için iş parçacığı sayısı.
  int get asrThreads => totalRamMb >= 6 * 1024 && cores >= 8 ? 4 : 2;

  /// Seslendirme hafif olduğu için 2 iş parçacığı yeterli.
  int get ttsThreads => 2;

  /// Dil modeli: büyük çekirdek sayısı kadar. 10 çekirdekli işlemcilerde
  /// (ör. Galaxy S25 FE, Exynos 2400: 1+5 büyük çekirdek) 6, çoğu telefonda 4.
  int get llmThreads => cores >= 10 ? 6 : (cores >= 8 ? 4 : math.max(2, cores - 2));

  String get summary {
    if (totalRamMb == 0) return 'Cihaz bilgisi alınamadı';
    return 'RAM: ${(totalRamMb / 1024).toStringAsFixed(1)} GB · '
        'Çekirdek: $cores · '
        'Boş alan: ${(freeStorageMb / 1024).toStringAsFixed(1)} GB';
  }
}
