import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart' show AudioEncoder, AudioRecorder, InputDevice, RecordConfig;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../core/background_worker.dart';
import '../core/model_pack.dart';
import '../rag/exam_domain.dart' show isEnglishSentence;
import 'speech_text.dart';

enum SttOutcome { text, noSpeech, error }

class SttResult {
  const SttResult._(this.outcome, this.text);
  const SttResult.recognized(String t) : this._(SttOutcome.text, t);
  const SttResult.silence() : this._(SttOutcome.noSpeech, '');
  const SttResult.failed(String message) : this._(SttOutcome.error, message);

  final SttOutcome outcome;

  /// Tanınan metin veya hata açıklaması.
  final String text;
}

/// Uygulamanın içindeki Whisper modeliyle Türkçe konuşma tanıma
/// (sherpa-onnx). Telefonda konuşma paketi gerekmez, internet kullanılmaz.
///
/// Seçilen mikrofondan (dahili, kablolu, USB, Bluetooth) 16 kHz WAV
/// kaydedilir; konuşma bitince (kısa sessizlik) kayıt durur ve model ayrı
/// bir isolate'te çalışır. Ham ses işlendikten sonra silinir.
class SttService {
  SttService(this.models, {this.threads = 2, this.releaseAfterUse = false, String Function()? language})
      : language = language ?? (() => 'tr');

  final ModelPack models;
  final int threads;

  /// Konuşma dili: 'tr', 'en' ya da '' (Whisper dili kendisi sezer).
  final String Function() language;
  String? _lang;

  /// Az RAM'li telefonlarda model her çözümlemeden sonra bellekten çıkarılır
  /// (yapay zeka modeline yer kalsın).
  final bool releaseAfterUse;

  final AudioRecorder _recorder = AudioRecorder();
  BackgroundWorker? _worker;
  Future<BackgroundWorker>? _starting;
  Completer<void>? _stopSignal;
  bool _manualStop = false;

  static const Duration maxRecording = Duration(seconds: 25); // Whisper en fazla 30 sn işler
  static const Duration noSpeechTimeout = Duration(seconds: 8);
  static const Duration endSilence = Duration(milliseconds: 1200);

  Future<void> warmUp() => _ensureReady();

  Future<BackgroundWorker> _ensureReady() async {
    final w = _worker;
    if (w != null && !w.isClosed) {
      // Ayarlardan konuşma dili değiştiyse model yeni dille yeniden kurulur.
      final lang = language();
      if (lang != _lang) {
        await w.call('init', _initArgs(lang));
        _lang = lang;
      }
      return w;
    }
    return _starting ??= _start();
  }

  Map<String, Object> _initArgs(String lang) => {
        'encoder': models.asrEncoder,
        'decoder': models.asrDecoder,
        'tokens': models.asrTokens,
        'threads': threads,
        'language': lang,
      };

  Future<BackgroundWorker> _start() async {
    try {
      final w = await BackgroundWorker.spawn(_sttWorkerMain, name: 'Konuşma tanıma');
      final lang = language();
      try {
        await w.call('init', _initArgs(lang));
      } catch (_) {
        await w.dispose();
        rethrow;
      }
      _lang = lang;
      _worker = w;
      return w;
    } finally {
      _starting = null;
    }
  }

  Future<bool> hasPermission() => _recorder.hasPermission();

  /// Bir soru dinler ve metne çevirir.
  /// [onLevel]: 0..1 ses seviyesi (ekrandaki gösterge için).
  /// [onDecoding]: kayıt bitip model çalışmaya başlayınca çağrılır.
  Future<SttResult> listenOnce({
    InputDevice? device,
    void Function(double level)? onLevel,
    void Function()? onDecoding,
    void Function(Uint8List wav)? onWav,
  }) async {
    if (!await _recorder.hasPermission()) {
      return const SttResult.failed('Mikrofon izni verilmedi. Telefon ayarlarından uygulamaya mikrofon izni ver.');
    }
    // Model, kayıt sürerken arka planda yüklenir.
    final ready = _ensureReady();
    unawaited(ready.then<void>((_) {}, onError: (Object _) {}));

    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/soru_${DateTime.now().millisecondsSinceEpoch}.wav';
    try {
      await _recorder.start(
        RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
          device: device,
          autoGain: true,
        ),
        path: path,
      );
    } catch (e) {
      return SttResult.failed('Mikrofon açılamadı: $e');
    }

    final spoke = await _waitForEndOfSpeech(onLevel);
    String? saved;
    try {
      saved = await _recorder.stop();
    } catch (_) {}
    final wavPath = saved ?? path;

    try {
      if (!spoke) return const SttResult.silence();
      onDecoding?.call();
      final worker = await ready;
      final raw = await worker.call('recognize', wavPath);
      if (releaseAfterUse) unawaited(_releaseWorker());
      final text = cleanTranscript('${raw ?? ''}');
      return text.isEmpty ? const SttResult.silence() : SttResult.recognized(text);
    } catch (e) {
      return SttResult.failed('Konuşma tanınamadı: $e');
    } finally {
      final f = File(wavPath);
      if (await f.exists()) {
        // [onWav]: sesle okunan soruda kayıt çağırana verilir (yapay zekaya gönderilmek üzere); dosya yine silinir.
        if (onWav != null && spoke) {
          try {
            onWav(await f.readAsBytes());
          } catch (_) {}
        }
        await f.delete(); // ham ses saklanmaz
      }
    }
  }

  /// Hazır bir WAV kaydını (ör. söz kesmede kaydedilen) metne çevirir; dosya silinir.
  Future<SttResult> recognizeWav(String wavPath) async {
    try {
      final worker = await _ensureReady();
      final raw = await worker.call('recognize', wavPath);
      if (releaseAfterUse) unawaited(_releaseWorker());
      final text = cleanTranscript('${raw ?? ''}');
      return text.isEmpty ? const SttResult.silence() : SttResult.recognized(text);
    } catch (e) {
      return SttResult.failed('Konuşma tanınamadı: $e');
    } finally {
      final f = File(wavPath);
      if (await f.exists()) await f.delete(); // ham ses saklanmaz
    }
  }

  /// Aynı kaydı başka dilde metne çevirir (İngilizce dikte; eski englishDictation). Model bu iş için o dille kurulur, sonra eski dile
  /// döner (bir sonraki dinlemede yeniden kurulur). Uzun kayıt 25 saniyelik parçalar hâlinde çözülür. Çözülemezse ''.
  Future<String> transcribeAs(Uint8List wav, String language) async {
    final dir = await Directory.systemTemp.createTemp('ea_dil');
    final path = '${dir.path}/kayit.wav';
    try {
      await File(path).writeAsBytes(wav, flush: true);
      final worker = await _ensureReady();
      final raw = await worker.call('recognizeAs', {'path': path, 'language': language});
      if (releaseAfterUse) unawaited(_releaseWorker());
      return cleanTranscript('${raw ?? ''}');
    } catch (_) {
      return '';
    } finally {
      try {
        await dir.delete(recursive: true); // ham ses saklanmaz
      } catch (_) {}
    }
  }

  /// Ses seviyesine bakarak konuşmanın bitişini bekler. Gürültü tabanı
  /// sürekli ölçülür; böylece sessiz odada da gürültülü sınıfta da çalışır.
  /// Dönüş: konuşma algılandı mı?
  Future<bool> _waitForEndOfSpeech(void Function(double level)? onLevel) async {
    final done = Completer<void>();
    _stopSignal = done;
    _manualStop = false;
    final started = DateTime.now();
    var spoke = false;
    var frames = 0;
    var floorDb = 0.0;
    DateTime? quietSince;

    final sub = _recorder.onAmplitudeChanged(const Duration(milliseconds: 100)).listen((a) {
      final db = a.current.isFinite ? a.current : -160.0;
      onLevel?.call(_levelFromDb(db));
      frames++;
      if (frames == 1 || db < floorDb) floorDb = db;
      final isSpeech = db > floorDb + 15 || (frames <= 3 && db > -35);
      final now = DateTime.now();
      if (isSpeech) {
        spoke = true;
        quietSince = null;
      } else if (spoke && db < floorDb + 8) {
        quietSince ??= now;
        if (now.difference(quietSince!) >= endSilence && !done.isCompleted) done.complete();
      }
      final elapsed = now.difference(started);
      if (!spoke && elapsed >= noSpeechTimeout && !done.isCompleted) done.complete();
    });

    await done.future.timeout(maxRecording, onTimeout: () {});
    await sub.cancel();
    _stopSignal = null;
    // Kullanıcı kendisi durdurduysa ve yeterince kayıt varsa yine de çözümle.
    final long = DateTime.now().difference(started) > const Duration(milliseconds: 700);
    return spoke || (_manualStop && long);
  }

  /// Dinlemeyi elle bitirir (kayıt çözümlenir).
  void stopListening() {
    _manualStop = true;
    final s = _stopSignal;
    if (s != null && !s.isCompleted) s.complete();
  }

  Future<void> release() async {
    stopListening();
    await _releaseWorker();
  }

  Future<void> _releaseWorker() async {
    final w = _worker;
    _worker = null;
    await w?.dispose();
  }

  static double _levelFromDb(double db) {
    final v = (db + 60) / 60;
    return v < 0 ? 0.0 : (v > 1 ? 1.0 : v);
  }
}

// ---------------------------------------------------------------------------
// Arka plan isolate'i
// ---------------------------------------------------------------------------

/// Otomatik dilde Whisper'ın çıktısı Türkçe ya da İngilizce mi? Değilse
/// (ör. Azerice, Rusça sanıp başka yazıyla yazdıysa) Türkçe olarak yeniden
/// çözülür.
bool plausibleTrOrEn(String text) {
  final t = text.trim();
  if (t.isEmpty) return true;
  if (RegExp(r"[^\p{Script=Latin}\p{N}\p{P}\p{S}\s]", unicode: true).hasMatch(t)) return false;
  // Türkçede ve İngilizcede olmayan harfler (Azerice ə, Almanca ä/ß, İspanyolca ñ/é…)
  if (RegExp(r'[^\x00-\x7FçğıöşüâîûÇĞİÖŞÜÂÎÛ]').hasMatch(t.replaceAll(RegExp(r'[\p{N}\p{P}\p{S}\s]', unicode: true), ''))) {
    return false;
  }
  if (RegExp('[çğıöşüÇĞİÖŞÜ]').hasMatch(t)) return true;
  return t.split(RegExp(r'\s+')).length < 3 || isEnglishSentence(t);
}

@pragma('vm:entry-point')
void _sttWorkerMain(SendPort main) {
  sherpa.OfflineRecognizer? recognizer;
  Map? config;

  sherpa.OfflineRecognizer create(Map a, String language) => sherpa.OfflineRecognizer(
        sherpa.OfflineRecognizerConfig(
          model: sherpa.OfflineModelConfig(
            whisper: sherpa.OfflineWhisperModelConfig(
              encoder: a['encoder'] as String,
              decoder: a['decoder'] as String,
              language: language,
              task: 'transcribe',
            ),
            tokens: a['tokens'] as String,
            modelType: 'whisper',
            numThreads: a['threads'] as int,
            debug: false,
          ),
        ),
      );

  String decode(sherpa.OfflineRecognizer r, Float32List samples, int rate) {
    final stream = r.createStream();
    try {
      stream.acceptWaveform(samples: samples, sampleRate: rate);
      r.decode(stream);
      return r.getResult(stream).text;
    } finally {
      stream.free();
    }
  }

  serveWorker(main, (op, arg) {
    switch (op) {
      case 'init':
        final a = arg as Map;
        sherpa.initBindings(); // her isolate'te ayrıca gerekir
        recognizer?.free();
        recognizer = create(a, (a['language'] as String?) ?? 'tr');
        config = a;
        return true;

      case 'recognize':
        final a = config;
        if (a == null) throw StateError('Konuşma tanıma modeli hazır değil.');
        final wave = sherpa.readWave(arg as String);
        if (wave.samples.isEmpty) return '';
        final samples = padForWhisper(wave.samples, wave.sampleRate);
        final language = (a['language'] as String?) ?? 'tr';
        final r = recognizer ??= create(a, language);
        final text = decode(r, samples, wave.sampleRate);
        if (language.isNotEmpty || plausibleTrOrEn(text)) return text;
        // Otomatik dil Türkçe/İngilizce dışında bir dil sandı: bellek artmasın
        // diye model bırakılır, Türkçe olarak yeniden çözülür; otomatik model
        // bir sonraki konuşmada yeniden kurulur.
        r.free();
        recognizer = null;
        final tr = create(a, 'tr');
        try {
          return decode(tr, samples, wave.sampleRate);
        } finally {
          tr.free();
        }

      case 'recognizeAs':
        // Başka dilde (İngilizce dikte): geçici tanıyıcı; asıl dil bir sonraki 'recognize' isteğinde yeniden kurulur
        final a = config;
        if (a == null) throw StateError('Konuşma tanıma modeli hazır değil.');
        final m = arg as Map;
        final wave = sherpa.readWave(m['path'] as String);
        if (wave.samples.isEmpty) return '';
        recognizer?.free();
        recognizer = null;
        final other = create(a, (m['language'] as String?) ?? 'en');
        try {
          final step = wave.sampleRate * 25;
          final texts = <String>[];
          for (var start = 0; start < wave.samples.length; start += step) {
            final end = start + step < wave.samples.length ? start + step : wave.samples.length;
            final part = Float32List.sublistView(wave.samples, start, end);
            texts.add(decode(other, padForWhisper(part, wave.sampleRate), wave.sampleRate).trim());
          }
          return texts.where((t) => t.isNotEmpty).join(' ');
        } finally {
          other.free();
        }

      case 'free':
        recognizer?.free();
        recognizer = null;
        return null;
    }
    throw ArgumentError('Bilinmeyen istek: $op');
  });
}
