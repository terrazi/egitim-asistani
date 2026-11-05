import 'package:record/record.dart' show AudioRecorder, InputDevice;

import '../core/system_channel.dart';

enum AudioDeviceKind { dahili, kablolu, usb, bluetooth, hoparlor, diger }

extension AudioDeviceKindLabel on AudioDeviceKind {
  String get label => switch (this) {
        AudioDeviceKind.dahili => 'Dahili',
        AudioDeviceKind.kablolu => 'Kablolu',
        AudioDeviceKind.usb => 'USB',
        AudioDeviceKind.bluetooth => 'Bluetooth',
        AudioDeviceKind.hoparlor => 'Hoparlör',
        AudioDeviceKind.diger => 'Diğer',
      };
}

class MicOption {
  const MicOption({required this.id, required this.label, required this.kind, required this.device});
  final String id;
  final String label;
  final AudioDeviceKind kind;

  /// `record` paketine verilecek cihaz.
  final InputDevice device;
}

class SpeakerOption {
  const SpeakerOption({required this.id, required this.label, required this.kind});

  /// Android AudioDeviceInfo kimliği; cihaz yeniden takılınca değişebilir.
  final int id;
  final String label;
  final AudioDeviceKind kind;

  /// Kalıcı saklanan anahtar (tür + ad); yeniden takılınca da eşleşir.
  String get key => '${kind.name}|$label';
}

/// Mikrofon ve ses çıkışı cihazlarını listeler ve seçimi çözümler.
/// Seçili cihaz çıkarılmışsa telefonun kendi mikrofonuna/hoparlörüne döner.
class AudioDeviceService {
  final AudioRecorder _probe = AudioRecorder();

  // ----------------------------------------------------------- mikrofonlar

  Future<List<MicOption>> listInputs() async {
    final devices = await _probe.listInputDevices();
    return [
      for (final d in devices)
        MicOption(
          id: d.id,
          label: d.label.trim().isEmpty ? d.id : d.label.trim(),
          kind: _kindOfInput(d),
          device: d,
        ),
    ];
  }

  /// Ayarlardaki seçimi bugünkü cihaz listesinde bulur. null = sistem
  /// varsayılanı (telefonun mikrofonu).
  MicOption? resolveMic(List<MicOption> options, String? id, String? label) {
    if (id == null) return null;
    return options.where((o) => o.id == id).firstOrNull ??
        options.where((o) => label != null && o.label == label).firstOrNull;
  }

  static AudioDeviceKind _kindOfInput(InputDevice d) {
    var type = '';
    try {
      // record 7'de InputDevice.type var; eski sürümlerde yoksa etikete bakılır.
      final dynamic dyn = d;
      type = '${dyn.type}'.toLowerCase();
    } catch (_) {}
    final s = '$type ${d.label}'.toLowerCase();
    if (s.contains('builtin') || s.contains('built-in') || s.contains('dahili') || s.contains('iphone')) {
      return AudioDeviceKind.dahili;
    }
    if (s.contains('bluetooth') || s.contains('airpods') || s.contains('buds')) return AudioDeviceKind.bluetooth;
    if (s.contains('usb')) return AudioDeviceKind.usb;
    if (s.contains('wired') || s.contains('headset') || s.contains('linein') || s.contains('line in')) {
      return AudioDeviceKind.kablolu;
    }
    return AudioDeviceKind.diger;
  }

  // ----------------------------------------------------------- çıkışlar

  /// Android: seçilebilir çıkışlar. iOS'ta uygulama çıkışı kendisi seçemez;
  /// boş liste döner (çıkış Denetim Merkezi'nden seçilir).
  Future<List<SpeakerOption>> listOutputs() async {
    try {
      final raw = await SystemChannel.listOutputs();
      final seen = <String>{};
      final out = <SpeakerOption>[];
      for (final m in raw) {
        final opt = SpeakerOption(
          id: (m['id'] as num).toInt(),
          label: '${m['name'] ?? ''}',
          kind: _kindOfOutput('${m['type']}'),
        );
        if (seen.add(opt.key)) out.add(opt);
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Kayıtlı çıkış anahtarını bugünkü cihaz kimliğine çevirir.
  /// null = otomatik (sistem seçer: takılı kulaklık varsa oraya).
  Future<int?> resolveOutputId(String? key) async {
    if (key == null) return null;
    final outs = await listOutputs();
    return outs.where((o) => o.key == key).firstOrNull?.id;
  }

  static AudioDeviceKind _kindOfOutput(String t) => switch (t) {
        'speaker' => AudioDeviceKind.hoparlor,
        'wired' => AudioDeviceKind.kablolu,
        'usb' => AudioDeviceKind.usb,
        'bluetooth' => AudioDeviceKind.bluetooth,
        _ => AudioDeviceKind.diger,
      };

  Future<void> dispose() => _probe.dispose();
}
