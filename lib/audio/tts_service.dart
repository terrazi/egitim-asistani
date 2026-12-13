import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:piper_phonemize/piper_phonemize.dart' as piper;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../core/app_log.dart';
import '../core/background_worker.dart';
import '../core/model_pack.dart';
import '../core/system_channel.dart';
import '../rag/exam_domain.dart' show isEnglishSentence;
import 'speech_text.dart';

/// Uygulamanın içindeki Türkçe ses modeliyle (Piper, sherpa-onnx)
/// seslendirme. Telefonda hiçbir ses paketi gerekmez, internet kullanılmaz.
///
/// Konuşma bir kuyruktur: yapay zeka cevabı üretirken her biten cümle
/// kuyruğa eklenir ve hemen okunmaya başlar; bir cümle çalarken sonraki
/// arka planda hazırlanır. Ses, Ayarlar'da seçilen çıkışa yerel kodla
/// yönlendirilir. Model ayrı bir isolate'te çalışır; ekran donmaz.
class TtsService {
  TtsService(
    this.models, {
    required this.speed,
    required this.outputDeviceId,
    this.threads = 2,
    this.volume,
    this.headphonesOnly,
  });

  /// Konuşma sesi (yüzde 20–100); null ya da 100: ses aynen çalınır.
  final int Function()? volume;

  /// true dönerse ses yalnız kulaklıktan çıkar (hoparlör kullanılmaz; kulaklık yoksa cümle çalınmaz).
  /// Her cümlede yeniden sorulur: ayar ya da açık bölüm değişince hemen uyulur.
  final bool Function()? headphonesOnly;

  /// Kulaklık yokken (yalnız-kulaklık kuralıyla) çalınmayan son cümle sayısı (ekran uyarısı/günlük için).
  int skippedNoHeadphones = 0;

  Future<bool> _play(Uint8List pcm, int sampleRate, int? deviceId) async {
    final only = headphonesOnly?.call() ?? false;
    final ok = await SystemChannel.playPcm(scalePcm16(pcm, volume?.call() ?? 100), sampleRate, deviceId, headphonesOnly: only);
    if (!ok && only && !await _headphonesPresent()) {
      skippedNoHeadphones++;
      if (skippedNoHeadphones == 1 || skippedNoHeadphones % 20 == 0) {
        AppLog.add('Ses: kulaklık yok, yalnız kulaklık kuralıyla okunmadı ($skippedNoHeadphones)');
      }
    }
    return ok;
  }

  static Future<bool> _headphonesPresent() async {
    try {
      final outs = (await SystemChannel.deviceStatus())['outputs'];
      if (outs is! List) return true;
      return outs.any((o) => o is Map && const {'wired', 'usb', 'bluetooth'}.contains(o['type']));
    } catch (_) {
      return true;
    }
  }

  final ModelPack models;
  final double Function() speed;
  final Future<int?> Function() outputDeviceId;
  final int threads;

  final ValueNotifier<bool> speaking = ValueNotifier(false);

  BackgroundWorker? _worker;
  Future<BackgroundWorker>? _starting;

  /// İngilizce ses ilk İngilizce cümlede yüklenir (bellek için).
  Future<void>? _englishReady;
  bool _englishFailed = false;
  static bool _phonemizerReady = false;

  final List<String> _queue = [];
  int _generation = 0;
  int? _activeGeneration;
  Completer<void>? _idle;

  /// Modeli önceden yükler (soru ekranı açılınca); ilk cevap hızlanır.
  Future<void> warmUp() => _ensureReady();

  Future<BackgroundWorker> _ensureReady() {
    final w = _worker;
    if (w != null && !w.isClosed) return Future.value(w);
    return _starting ??= _start();
  }

  Future<BackgroundWorker> _start() async {
    try {
      await _initPhonemizer(models.espeakDir);
      final w = await BackgroundWorker.spawn(_ttsWorkerMain, name: 'Seslendirme');
      try {
        await w.call('init', {
          'lang': 'tr',
          'model': models.ttsModel,
          'tokens': models.ttsTokens,
          'threads': threads,
        });
      } catch (_) {
        await w.dispose();
        rethrow;
      }
      _worker = w;
      return w;
    } finally {
      _starting = null;
    }
  }

  /// espeak-ng sesletim verisi: önce paketteki Türkçe veri, olmazsa
  /// eklentinin kendi verisi denenir.
  static Future<void> _initPhonemizer(String espeakDir) async {
    if (_phonemizerReady) return;
    await piper.initBindingsAsync();
    var ret = piper.PiperPhonemize.initialize(espeakDir);
    if (ret < 0) {
      final fallback = await piper.extractEspeakNgData();
      ret = piper.PiperPhonemize.initialize(fallback);
    }
    if (ret < 0) {
      throw StateError('Türkçe sesletim verisi yüklenemedi (kod $ret).');
    }
    _phonemizerReady = true;
  }

  /// Hazır 16 bit PCM sesi (Gemini sesi) öncekini keserek, ses düzeyi ve çıkış cihazına uyarak çalar; bitince tamamlanır.
  Future<void> playPcm(Uint8List pcm, int sampleRate) async {
    await stop();
    speaking.value = true;
    try {
      await _play(pcm, sampleRate, await outputDeviceId());
    } finally {
      speaking.value = false;
    }
  }

  /// Öncekini keser ve [text]'i baştan okur; okuma bitince tamamlanır.
  Future<void> speak(String text) async {
    await stop();
    enqueue(text);
    await whenIdle();
  }

  // ---- söz kesme (kullanıcı araya girince okuma bekletilir) ----
  final List<String> _held = [];
  bool _holding = false;
  String? _playing;
  String? _prefetched;

  /// Okuma kullanıcı araya girdiği için bekletiliyor mu?
  bool get isHeld => _holding;

  /// Bekletilen (henüz okunmamış) cümleler; yankı denetimi için.
  List<String> get heldSentences => List.unmodifiable(_held);

  /// Okumayı hemen keser ama kaldığı yeri saklar: yarıda kalan cümle başa
  /// alınır, kuyruktakiler korunur. Bu sırada gelen yeni cümleler de saklanır.
  Future<void> hold() async {
    if (_holding) return;
    final playing = _playing, prefetched = _prefetched;
    final rest = <String>[?playing, ?prefetched, ..._queue];
    _holding = true;
    _held
      ..clear()
      ..addAll(rest);
    await _halt();
  }

  /// "Kaldığın yerden devam et": bekletilen cümleler okunmaya devam eder.
  void resumeHeld() {
    if (!_holding) return;
    _holding = false;
    final items = List<String>.of(_held);
    _held.clear();
    _addChunks(items);
  }

  /// Kullanıcı yeni bir şey söyledi: bekletilen okuma atılır.
  void dropHeld() {
    _holding = false;
    _held.clear();
  }

  /// Metni kuyruğun sonuna ekler (öncekini kesmez).
  void enqueue(String text) {
    final parts = speechChunks(text);
    if (parts.isEmpty) return;
    if (_holding) {
      _held.addAll(parts);
      return;
    }
    _addChunks(parts);
  }

  void _addChunks(List<String> parts) {
    if (parts.isEmpty) return;
    _queue.addAll(parts);
    if (_activeGeneration != _generation) {
      final gen = _generation;
      _activeGeneration = gen;
      _idle ??= Completer<void>();
      unawaited(_run(gen));
    }
  }

  /// Kuyruk boşalıp okuma bitince (veya durdurulunca) tamamlanır.
  Future<void> whenIdle() => _idle?.future ?? Future<void>.value();

  Future<void> _run(int gen) async {
    speaking.value = true;
    Future<_Pcm?>? next;
    try {
      final worker = await _ensureReady();
      final deviceId = await outputDeviceId();
      String? nextText;
      while (gen == _generation) {
        String? curText;
        Future<_Pcm?>? current;
        if (next != null) {
          current = next;
          curText = nextText;
        } else if (_queue.isNotEmpty) {
          curText = _queue.removeAt(0);
          current = _synth(worker, curText);
        }
        next = null;
        nextText = null;
        _prefetched = null;
        if (current == null) break;
        _playing = curText;
        final pcm = await current;
        if (gen != _generation) break;
        // Bu cümle çalarken bir sonrakini hazırla.
        if (_queue.isNotEmpty) {
          nextText = _queue.removeAt(0);
          _prefetched = nextText;
          next = _synth(worker, nextText);
        }
        if (pcm != null) {
          final played = await _play(pcm.bytes, pcm.sampleRate, deviceId);
          // Yalnız kulaklık kuralı: kulaklık yoksa bekleyenler de atılır (eskiyen cümle sonra okunmasın; eski Sesli Kontrol gibi).
          if (!played && (headphonesOnly?.call() ?? false) && gen == _generation && !await _headphonesPresent()) {
            _queue.clear();
            break;
          }
        }
      }
    } catch (e) {
      debugPrint('Seslendirme hatası: $e');
      if (gen == _generation) _queue.clear();
    } finally {
      next?.ignore();
      if (_activeGeneration == gen) {
        _activeGeneration = null;
        _playing = null;
        _prefetched = null;
        speaking.value = false;
        final idle = _idle;
        _idle = null;
        if (idle != null && !idle.isCompleted) idle.complete();
      }
    }
  }

  Future<_Pcm?> _synth(BackgroundWorker worker, String sentence) async {
    var english = models.hasEnglishVoice && !_englishFailed && isEnglishSentence(sentence);
    if (english) {
      try {
        await (_englishReady ??= worker.call('init', {
          'lang': 'en',
          'model': models.ttsEnModel,
          'tokens': models.ttsEnTokens,
          'threads': threads,
        }));
      } catch (e) {
        debugPrint('İngilizce ses yüklenemedi: $e');
        _englishFailed = true; // Türkçe sesle okunur
        english = false;
      }
    }
    final raw = piper.PiperPhonemize.phonemize(sentence, voice: english ? models.espeakVoiceEn : models.espeakVoice);
    final codepoints = <List<int>>[
      for (final s in raw)
        if (s.isNotEmpty) List<int>.from(s),
    ];
    if (codepoints.isEmpty) return null;
    final r = await worker.call('synth', {'cps': codepoints, 'speed': speed(), 'lang': english ? 'en' : 'tr'});
    if (r is! List || r.length != 2) return null;
    final bytes = (r[0] as TransferableTypedData).materialize().asUint8List();
    return _Pcm(bytes, r[1] as int);
  }

  /// Okumayı hemen durdurur ve kuyruğu boşaltır (bekletilen okuma da atılır).
  Future<void> stop() async {
    dropHeld();
    await _halt();
  }

  Future<void> _halt() async {
    _playing = null;
    _prefetched = null;
    _generation++;
    _queue.clear();
    _activeGeneration = null;
    speaking.value = false;
    final idle = _idle;
    _idle = null;
    if (idle != null && !idle.isCompleted) idle.complete();
    try {
      await SystemChannel.stopPlayback();
    } catch (_) {}
  }

  /// Belleği bırakır (uygulama uzun süre arka planda kalınca).
  Future<void> release() async {
    await stop();
    final w = _worker;
    _worker = null;
    _englishReady = null;
    await w?.dispose();
  }
}

class _Pcm {
  const _Pcm(this.bytes, this.sampleRate);
  final Uint8List bytes;
  final int sampleRate;
}

// ---------------------------------------------------------------------------
// Arka plan isolate'i (model burada yüklenir ve çalışır)
// ---------------------------------------------------------------------------

@pragma('vm:entry-point')
void _ttsWorkerMain(SendPort main) {
  final engines = <String, sherpa.OfflineTts>{}; // 'tr', 'en'
  serveWorker(main, (op, arg) {
    switch (op) {
      case 'init':
        final a = arg as Map;
        final lang = (a['lang'] as String?) ?? 'tr';
        sherpa.initBindings(); // her isolate'te ayrıca gerekir
        engines.remove(lang)?.free();
        final engine = sherpa.OfflineTts(
          sherpa.OfflineTtsConfig(
            model: sherpa.OfflineTtsModelConfig(
              vits: sherpa.OfflineTtsVitsModelConfig(
                model: a['model'] as String,
                tokens: a['tokens'] as String,
              ),
              numThreads: a['threads'] as int,
              debug: false,
            ),
            maxNumSentences: 1,
          ),
        );
        engines[lang] = engine;
        return engine.sampleRate;

      case 'synth':
        final a = arg as Map;
        final engine = engines[(a['lang'] as String?) ?? 'tr'] ?? engines['tr'];
        if (engine == null) throw StateError('Seslendirme modeli hazır değil.');
        final cps = <List<int>>[
          for (final s in a['cps'] as List) List<int>.from(s as List),
        ];
        final audio = engine.generateWithConfig(
          text: '',
          config: sherpa.OfflineTtsGenerationConfig(
            sid: 0,
            speed: (a['speed'] as num).toDouble(),
            silenceScale: 0.2,
            phonemeCodepoints: cps,
          ),
        );
        if (audio.samples.isEmpty) return null;
        return [
          TransferableTypedData.fromList([floatToPcm16(audio.samples)]),
          audio.sampleRate,
        ];

      case 'free':
        for (final e in engines.values) {
          e.free();
        }
        engines.clear();
        return null;
    }
    throw ArgumentError('Bilinmeyen istek: $op');
  });
}


/// 16 bit sesi konuşma sesi yüzdesine göre kısar (yüzde 100 ve üstü: aynen).
Uint8List scalePcm16(Uint8List pcm, int percent) {
  if (percent >= 100 || pcm.isEmpty) return pcm;
  final k = (percent < 0 ? 0 : percent) / 100.0;
  final src = ByteData.sublistView(pcm);
  final out = ByteData(pcm.length - pcm.length % 2);
  for (var i = 0; i + 1 < pcm.length; i += 2) {
    out.setInt16(i, (src.getInt16(i, Endian.little) * k).truncate(), Endian.little);
  }
  return out.buffer.asUint8List();
}
