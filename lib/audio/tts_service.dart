import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:piper_phonemize/piper_phonemize.dart' as piper;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../core/background_worker.dart';
import '../core/model_pack.dart';
import '../core/system_channel.dart';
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
  });

  final ModelPack models;
  final double Function() speed;
  final Future<int?> Function() outputDeviceId;
  final int threads;

  final ValueNotifier<bool> speaking = ValueNotifier(false);

  BackgroundWorker? _worker;
  Future<BackgroundWorker>? _starting;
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

  /// Öncekini keser ve [text]'i baştan okur; okuma bitince tamamlanır.
  Future<void> speak(String text) async {
    await stop();
    enqueue(text);
    await whenIdle();
  }

  /// Metni kuyruğun sonuna ekler (öncekini kesmez).
  void enqueue(String text) {
    final parts = speechChunks(text);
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
      while (gen == _generation) {
        final current = next ?? (_queue.isEmpty ? null : _synth(worker, _queue.removeAt(0)));
        next = null;
        if (current == null) break;
        final pcm = await current;
        if (gen != _generation) break;
        // Bu cümle çalarken bir sonrakini hazırla.
        if (_queue.isNotEmpty) next = _synth(worker, _queue.removeAt(0));
        if (pcm != null) await SystemChannel.playPcm(pcm.bytes, pcm.sampleRate, deviceId);
      }
    } catch (e) {
      debugPrint('Seslendirme hatası: $e');
      if (gen == _generation) _queue.clear();
    } finally {
      next?.ignore();
      if (_activeGeneration == gen) {
        _activeGeneration = null;
        speaking.value = false;
        final idle = _idle;
        _idle = null;
        if (idle != null && !idle.isCompleted) idle.complete();
      }
    }
  }

  Future<_Pcm?> _synth(BackgroundWorker worker, String sentence) async {
    final raw = piper.PiperPhonemize.phonemize(sentence, voice: models.espeakVoice);
    final codepoints = <List<int>>[
      for (final s in raw)
        if (s.isNotEmpty) List<int>.from(s),
    ];
    if (codepoints.isEmpty) return null;
    final r = await worker.call('synth', {'cps': codepoints, 'speed': speed()});
    if (r is! List || r.length != 2) return null;
    final bytes = (r[0] as TransferableTypedData).materialize().asUint8List();
    return _Pcm(bytes, r[1] as int);
  }

  /// Okumayı hemen durdurur ve kuyruğu boşaltır.
  Future<void> stop() async {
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
  sherpa.OfflineTts? tts;
  serveWorker(main, (op, arg) {
    switch (op) {
      case 'init':
        final a = arg as Map;
        sherpa.initBindings(); // her isolate'te ayrıca gerekir
        tts?.free();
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
        tts = engine;
        return engine.sampleRate;

      case 'synth':
        final engine = tts;
        if (engine == null) throw StateError('Seslendirme modeli hazır değil.');
        final a = arg as Map;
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
        tts?.free();
        tts = null;
        return null;
    }
    throw ArgumentError('Bilinmeyen istek: $op');
  });
}
