import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path_provider/path_provider.dart';

import 'system_channel.dart';
import 'tar_extract.dart';

/// Telefona bir kez aktarılan model paketi (konuşma tanıma, seslendirme,
/// dil modeli, anlam arama modeli). Paket uygulama klasöründe açılır;
/// sonra hiçbir işlem internet kullanmaz.
class ModelPack {
  ModelPack(this.dir, this.manifest);

  static const int supportedVersion = 2;

  final String dir;
  final Map<String, dynamic> manifest;

  // --- dosya yolları
  String get ttsModel => '$dir/tts.onnx';
  String get ttsTokens => '$dir/tts-tokens.txt';
  String get espeakDir => '$dir/espeak-ng-data';
  String get ttsEnModel => '$dir/${_section('ttsEn')['model'] ?? 'tts-en.onnx'}';
  String get ttsEnTokens => '$dir/${_section('ttsEn')['tokens'] ?? 'tts-en-tokens.txt'}';
  String get asrEncoder => '$dir/asr-encoder.onnx';
  String get asrDecoder => '$dir/asr-decoder.onnx';
  String get asrTokens => '$dir/asr-tokens.txt';
  String get llmModel => '$dir/llm.gguf';
  String get embedModel => '$dir/embed.gguf';

  Map<String, dynamic> _section(String key) =>
      (manifest[key] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};

  bool get hasLlm => manifest['llm'] is Map;
  bool get hasEmbed => manifest['embed'] is Map;

  /// İngilizce cümleler için ayrı ses var mı?
  bool get hasEnglishVoice => manifest['ttsEn'] is Map;
  String get englishVoiceName => '${_section('ttsEn')['voice'] ?? '?'} · ${_section('ttsEn')['license'] ?? ''}';
  String get espeakVoiceEn => (_section('ttsEn')['espeakVoice'] as String?) ?? 'en-us';

  String get voiceName => (_section('tts')['voice'] as String?) ?? '?';
  String get voiceLicense => (_section('tts')['license'] as String?) ?? '';
  String get espeakVoice => (_section('tts')['espeakVoice'] as String?) ?? 'tr';
  String get whisperSize => (_section('asr')['size'] as String?) ?? '?';
  String get llmName => (_section('llm')['name'] as String?) ?? '';
  int get llmContext => (_section('llm')['contextSize'] as num?)?.toInt() ?? 4096;
  String get embedName => (_section('embed')['name'] as String?) ?? '';
  int get embedDims => (_section('embed')['dims'] as num?)?.toInt() ?? 256;

  static List<({String name, int bytes, String label})> files(Map<String, dynamic> manifest) => [
        for (final f in (manifest['files'] as List? ?? const []))
          if (f is Map)
            (
              name: '${f['name']}',
              bytes: (f['bytes'] as num?)?.toInt() ?? 0,
              label: (f['label'] as String?) ?? '${f['name']}',
            ),
      ];

  int get totalMb => (files(manifest).fold<int>(0, (s, f) => s + f.bytes) / (1024 * 1024)).round();

  // ------------------------------------------------------------------ kurulum

  static Future<String> installDir() async =>
      '${(await getApplicationSupportDirectory()).path}/modeller';

  /// Kurulu ve eksiksiz paket varsa döndürür.
  static Future<ModelPack?> installed() async {
    final dir = await installDir();
    final marker = File('$dir/manifest.json');
    if (!await marker.exists()) return null;
    try {
      final manifest = jsonDecode(await marker.readAsString()) as Map<String, dynamic>;
      if (!_compatible(manifest)) return null;
      for (final f in files(manifest)) {
        if (f.name.endsWith('/')) {
          if (!await Directory('$dir/${f.name}').exists()) return null;
          continue;
        }
        final file = File('$dir/${f.name}');
        if (!await file.exists() || await file.length() != f.bytes) return null;
      }
      return ModelPack(dir, manifest);
    } catch (_) {
      return null;
    }
  }

  static bool _compatible(Map<String, dynamic> manifest) =>
      (manifest['packVersion'] as num?)?.toInt() == supportedVersion;

  /// Eski kurulumu siler (yeniden kurulumdan önce).
  static Future<void> removeInstalled() async {
    final dir = Directory(await installDir());
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// iPhone: bilgisayardan (Windows'ta Apple Aygıtları / iTunes dosya
  /// paylaşımı) ya da Dosyalar uygulamasıyla uygulamanın kendi klasörüne
  /// kopyalanmış paket. Birden çok paket varsa [prefer] adını içeren seçilir.
  static Future<List<PickedFile>> findCopiedParts({String prefer = '', String kind = 'modeller'}) async {
    final groups = <String, List<PickedFile>>{};
    try {
      final docs = await getApplicationDocumentsDirectory();
      final re = RegExp('^(.*$kind.*\\.tar)(\\.\\d{3})?\$', caseSensitive: false);
      await for (final e in docs.list()) {
        if (e is! File) continue;
        final name = e.uri.pathSegments.last;
        final m = re.firstMatch(name);
        if (m == null) continue;
        groups.putIfAbsent(m.group(1)!.toLowerCase(), () => []).add(
              PickedFile(uri: Uri.file(e.path).toString(), name: name, size: await e.length()),
            );
      }
    } catch (_) {}
    if (groups.isEmpty) return const [];
    final keys = groups.keys.toList()..sort();
    final key = keys.firstWhere((k) => prefer.isNotEmpty && k.contains(prefer), orElse: () => keys.first);
    return groups[key]!..sort((a, b) => a.name.compareTo(b.name));
  }

  /// Seçilen paket dosyalarını açar. Android'de akış hâlinde yerel kodla
  /// (kopya yok); diğer platformlarda dosya yollarıyla Dart'ta açılır.
  static Future<ModelPack> importParts(List<PickedFile> parts) async {
    final dir = await installDir();
    await Directory(dir).create(recursive: true);
    if (Platform.isAndroid) {
      // Parçalar ad sırasıyla (.001, .002 …) tek akış olarak açılır; dosya seçici seçim sırasıyla verebilir
      final ordered = [...parts]..sort((a, b) => a.name.compareTo(b.name));
      await SystemChannel.importModelPack([for (final p in ordered) p.uri], dir);
    } else {
      // iPhone: paket yerinde (kopyalanmadan) okunur; ilerleme ekrana iletilir.
      final paths = [for (final p in parts) p.uri.startsWith('file://') ? Uri.parse(p.uri).toFilePath() : p.uri]
        ..sort();
      final port = ReceivePort();
      final sub = port.listen((m) {
        if (m is List && m.length == 2) SystemChannel.reportPackProgress(m[0] as int, m[1] as int);
      });
      final send = port.sendPort;
      try {
        await Isolate.run(() => extractTarFiles(paths, dir, onProgress: (d, t) => send.send([d, t])));
      } finally {
        await sub.cancel();
        port.close();
      }
    }
    final pack = await installed();
    if (pack != null) return pack;

    // Neden kurulamadığını açıkla.
    final marker = File('$dir/manifest.json');
    if (!await marker.exists()) throw StateError('Seçilen dosya bir model paketi değil.');
    final manifest = jsonDecode(await marker.readAsString()) as Map<String, dynamic>;
    if (!_compatible(manifest)) {
      throw StateError('Model paketi bu uygulama sürümüyle uyumlu değil. '
          'Aynı derlemeden çıkan paketi kullan.');
    }
    throw StateError('Paketteki bazı dosyalar eksik. Paket birden çok parçaysa '
        'parçaların hepsini birlikte seç.');
  }
}
