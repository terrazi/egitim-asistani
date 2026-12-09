/// Sesli raporların cihazdan okuduğu bilgiler (Windows programındaki SystemReport'un karşılığı).
library;

import 'dart:io';

import '../app_services.dart';
import '../audio/audio_devices.dart';
import '../camera/camera_source.dart';
import '../core/system_channel.dart';

/// Pil bilgisi. [percent] null: okunamadı.
typedef BatteryInfo = ({int? percent, bool charging, bool lowPower, bool hasBattery});

/// Raporların bilgi kaynağı. Okunamayan bilgi null döner (rapor bunu söyler). Sınamalarda sahtesi verilir.
abstract class ExamSystem {
  /// Cümlelerde "telefon" mu denir ("bilgisayar" değil).
  bool get phone => true;

  /// (ağa bağlı mı, internete çıkılıyor mu, [(firma adı, sunucusuna ulaşılıyor mu)])
  Future<(bool, bool, List<(String, bool)>)> internet();

  /// (mikrofon kullanılabiliyor mu, adları)
  Future<(bool, List<String>)> microphone();

  /// (kulaklık bağlı mı — okunamadıysa null, sesin çıktığı cihazların adları)
  Future<(bool?, List<String>)> outputs();

  Future<BatteryInfo?> battery();

  /// 0 normal … 3 çok sıcak; okunamıyorsa null.
  Future<int?> thermal();

  /// (kalan bellek MB, programın kullandığı MB, boş depolama MB)
  Future<(int?, int?, int?)> memory();

  /// Kamera şu anda açık ve görüntü veriyor mu.
  bool get cameraLive;
}

/// Kamera kaynağının sesli adı.
String cameraSourceName(CameraKind kind) => switch (kind) {
      CameraKind.dahili => 'telefon kamerası',
      CameraKind.usb => 'USB kamera',
      CameraKind.lookcam => 'Wi-Fi kamera',
      _ => 'ağ kamerası',
    };

const Map<String, (String, String)> engineHosts = {
  'gemini': ('Gemini', 'generativelanguage.googleapis.com'),
  'claude': ('Claude', 'api.anthropic.com'),
  'openai': ('ChatGPT', 'api.openai.com'),
};

/// Seçili çözücüye göre yoklanacak sunucular ('multi': üç firma).
List<(String, String)> enginesFor(String solver) => [
      for (final name in solver == 'multi' ? const ['gemini', 'claude', 'openai'] : [solver])
        if (engineHosts[name] != null) engineHosts[name]!,
    ];

/// Yerel koddan gelen cihaz durumunu rapor bilgisine çevirir (alan yoksa ya da -1 ise null).
BatteryInfo? batteryOf(Map<String, Object?> status) {
  if (!status.containsKey('battery')) return null;
  final level = (status['battery'] as num?)?.toInt() ?? -1;
  return (
    percent: level < 0 ? null : level.clamp(0, 100).toInt(),
    charging: status['charging'] == true,
    lowPower: status['lowPower'] == true,
    hasBattery: true,
  );
}

int? thermalOf(Map<String, Object?> status) {
  final t = (status['thermal'] as num?)?.toInt() ?? -1;
  return t < 0 ? null : t.clamp(0, 3).toInt();
}

int? _mb(Object? v) {
  final n = (v as num?)?.toInt() ?? -1;
  return n < 0 ? null : n;
}

/// (kulaklık bağlı mı, söylenecek adlar): kulaklık (kablolu, USB, Bluetooth) varsa yalnız onlar, yoksa öteki çıkışlar söylenir.
(bool?, List<String>) outputsOf(Map<String, Object?> status) {
  final raw = status['outputs'];
  if (raw is! List) return (null, const []);
  final head = <String>[], other = <String>[];
  for (final e in raw.whereType<Map>()) {
    final name = '${e['name'] ?? ''}'.trim(), type = '${e['type']}';
    if (name.isEmpty) continue;
    final list = (type == 'wired' || type == 'usb' || type == 'bluetooth') ? head : other;
    if (!list.contains(name)) list.add(name);
  }
  if (head.isNotEmpty) return (true, head);
  return (other.isEmpty ? null : false, other);
}

/// Telefondaki gerçek bilgi kaynağı.
class PhoneSystem extends ExamSystem {
  PhoneSystem(this.s, {required bool Function() live}) : _live = live;

  final AppServices s;
  final bool Function() _live;

  @override
  bool get cameraLive => _live();

  static Future<bool> _reachable(String host) async {
    try {
      final socket = await Socket.connect(host, 443, timeout: const Duration(seconds: 4));
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<(bool, bool, List<(String, bool)>)> internet() async {
    var network = false;
    try {
      network = (await NetworkInterface.list()).any((i) => i.addresses.any((a) => !a.isLoopback));
    } catch (_) {}
    if (!network) return (false, false, const <(String, bool)>[]);
    final engines = enginesFor(s.settings.examSolver);
    final results = await Future.wait([for (final (_, host) in engines) _reachable(host), _reachable('www.google.com')]);
    final found = [for (var i = 0; i < engines.length; i++) (engines[i].$1, results[i])];
    final reachable = results.any((r) => r);
    return (true, reachable, reachable ? found : const <(String, bool)>[]);
  }

  @override
  Future<(bool, List<String>)> microphone() async {
    final stt = s.stt;
    if (stt == null) return (false, const <String>[]);
    try {
      if (!await stt.hasPermission()) return (false, const <String>[]);
      final MicOption? mic = await s.resolveMic();
      return (true, mic == null ? const <String>[] : [mic.label]);
    } catch (_) {
      return (false, const <String>[]);
    }
  }

  @override
  Future<(bool?, List<String>)> outputs() async => outputsOf(await SystemChannel.deviceStatus());

  @override
  Future<BatteryInfo?> battery() async => batteryOf(await SystemChannel.deviceStatus());

  @override
  Future<int?> thermal() async => thermalOf(await SystemChannel.deviceStatus());

  @override
  Future<(int?, int?, int?)> memory() async {
    final status = await SystemChannel.deviceStatus();
    int? disk;
    try {
      disk = await SystemChannel.freeStorageMb();
    } catch (_) {}
    return (_mb(status['availRamMb']), _mb(status['usedRamMb']), disk);
  }
}
