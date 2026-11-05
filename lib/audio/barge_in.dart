import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Asistan konuşurken mikrofonu açık tutar; kullanıcı konuşmaya başlarsa
/// hemen haber verir (okuma durdurulur) ve kullanıcının sözünü, başı
/// kesilmeden (~0,6 sn ön kayıtla) WAV olarak kaydeder.
///
/// Telefonun yankı engelleyicisi kullanılır (iletişim mikrofonu). Hoparlörden
/// gelen kendi sesimiz yine de tetiklerse, çözümlenen metin okunan cümleyle
/// karşılaştırılıp yok sayılır (bkz. looksLikeEcho). Kulaklıkla en iyi sonuç.
class BargeInMonitor {
  BargeInMonitor({this.device});

  final InputDevice? device;
  final AudioRecorder _rec = AudioRecorder();
  Completer<String?>? _done;
  StreamSubscription<Uint8List>? _sub;

  bool get running => _done != null;

  static const int _rate = 16000;
  static const int _frameBytes = _rate * 2 * 20 ~/ 1000; // 20 ms, 16 bit mono

  /// Kullanıcı konuşursa sözünün WAV yolunu, konuşmadan [stop] edilirse null döndürür.
  Future<String?> watch({
    required void Function() onSpeechStart,
    Duration maxUtterance = const Duration(seconds: 15),
    Duration endSilence = const Duration(milliseconds: 900),
  }) async {
    if (_done != null) return null;
    final done = _done = Completer<String?>();
    try {
      if (!await _rec.hasPermission()) {
        _done = null;
        return null;
      }
      final stream = await _rec.startStream(RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: _rate,
        numChannels: 1,
        device: device,
        echoCancel: true,
        noiseSuppress: true,
        androidConfig: const AndroidRecordConfig(audioSource: AndroidAudioSource.voiceCommunication),
        audioInterruption: AudioInterruptionMode.none,
      ));

      final pending = BytesBuilder(copy: false);
      final preRoll = <Uint8List>[]; // son ~0,6 sn
      final speech = _speech = BytesBuilder(copy: false);
      var frames = 0;
      var floor = -60.0; // ortam + yankı tabanı (dB)
      final recent = <bool>[];
      var inSpeech = false;
      var speechAvg = -30.0;
      var quietMs = 0;
      var speechMs = 0;

      void frame(Uint8List f) {
        final db = _db(f);
        frames++;
        if (!inSpeech) {
          // İlk 0,4 sn taban ölçülür; sonra yavaşça izlenir.
          if (frames <= 20) {
            floor = frames == 1 ? db : floor + (db - floor) / frames;
          } else {
            floor += (db - floor) * 0.02;
          }
          preRoll.add(f);
          if (preRoll.length > 30) preRoll.removeAt(0);
          recent.add(frames > 20 && db > floor + 14 && db > -45);
          if (recent.length > 15) recent.removeAt(0);
          if (recent.where((x) => x).length >= 12) {
            inSpeech = true;
            for (final p in preRoll) {
              speech.add(p);
            }
            speechAvg = db;
            speechMs = preRoll.length * 20;
            onSpeechStart();
          }
          return;
        }
        speech.add(f);
        speechMs += 20;
        final quiet = db < speechAvg - 15 || db < -55;
        if (quiet) {
          quietMs += 20;
        } else {
          quietMs = 0;
          speechAvg += (db - speechAvg) * 0.1;
        }
        if (quietMs >= endSilence.inMilliseconds || speechMs >= maxUtterance.inMilliseconds) {
          unawaited(_finish(speech.takeBytes()));
        }
      }

      _sub = stream.listen((chunk) {
        if (done.isCompleted) return;
        pending.add(chunk);
        var buf = pending.takeBytes();
        var off = 0;
        while (buf.length - off >= _frameBytes) {
          frame(Uint8List.sublistView(buf, off, off + _frameBytes));
          off += _frameBytes;
          if (done.isCompleted) return;
        }
        if (off < buf.length) pending.add(Uint8List.fromList(buf.sublist(off)));
        buf = Uint8List(0);
      }, onError: (Object _) => unawaited(_finish(null)));
    } catch (_) {
      await _finish(null);
    }
    return done.future;
  }

  /// Konuşma olmadan dinlemeyi bırakır (okuma kendiliğinden bitti vb.).
  Future<void> stop() => _finish(null);

  /// Kullanıcı "dinlemeyi bitir"e bastı: o ana kadar söylenen işlenir.
  Future<void> finishNow() {
    final sp = _speech;
    return _finish(sp == null || sp.isEmpty ? null : sp.takeBytes());
  }

  BytesBuilder? _speech;

  Future<void> _finish(Uint8List? pcm) async {
    final done = _done;
    if (done == null || done.isCompleted) return;
    _done = null;
    _speech = null;
    await _sub?.cancel();
    _sub = null;
    try {
      await _rec.stop();
    } catch (_) {}
    if (pcm == null || pcm.length < _rate) {
      done.complete(null); // 0,5 sn'den kısa: gürültü
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/araya_${DateTime.now().millisecondsSinceEpoch}.wav';
      await File(path).writeAsBytes(_wav(pcm), flush: true);
      done.complete(path);
    } catch (_) {
      done.complete(null);
    }
  }

  Future<void> dispose() async {
    await stop();
    try {
      await _rec.dispose();
    } catch (_) {}
  }

  static double _db(Uint8List f) {
    final bd = ByteData.sublistView(f);
    var sum = 0.0;
    final n = f.length ~/ 2;
    for (var i = 0; i < n; i++) {
      final v = bd.getInt16(i * 2, Endian.little);
      sum += v * v;
    }
    final rms = math.sqrt(sum / math.max(1, n));
    return rms <= 1 ? -90 : 20 * math.log(rms / 32768) / math.ln10;
  }

  static Uint8List _wav(Uint8List pcm) {
    final h = ByteData(44);
    void str(int o, String s) {
      for (var i = 0; i < s.length; i++) {
        h.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    h.setUint32(4, 36 + pcm.length, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    h.setUint32(16, 16, Endian.little);
    h.setUint16(20, 1, Endian.little);
    h.setUint16(22, 1, Endian.little);
    h.setUint32(24, _rate, Endian.little);
    h.setUint32(28, _rate * 2, Endian.little);
    h.setUint16(32, 2, Endian.little);
    h.setUint16(34, 16, Endian.little);
    str(36, 'data');
    h.setUint32(40, pcm.length, Endian.little);
    return (BytesBuilder(copy: false)
          ..add(h.buffer.asUint8List())
          ..add(pcm))
        .takeBytes();
  }
}
