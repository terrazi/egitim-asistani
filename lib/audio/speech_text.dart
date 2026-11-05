import 'dart:math' as math;
import 'dart:typed_data';

import '../core/turkish_text.dart';

/// Seslendirme için metni kısa parçalara böler: önce cümleler, çok uzun
/// cümleler virgüllerden. Kısa parçalar = ilk ses daha erken başlar.
List<String> speechChunks(String text, {int maxChars = 220}) {
  final out = <String>[];
  for (final sentence in splitSentences(forSpeech(text))) {
    if (sentence.length <= maxChars) {
      out.add(sentence);
      continue;
    }
    var buf = StringBuffer();
    for (final piece in sentence.split(', ')) {
      if (buf.isNotEmpty && buf.length + piece.length + 2 > maxChars) {
        out.add(buf.toString());
        buf = StringBuffer();
      }
      if (buf.isNotEmpty) buf.write(', ');
      buf.write(piece);
    }
    if (buf.isNotEmpty) out.add(buf.toString());
  }
  return out.where((s) => s.trim().isNotEmpty).toList();
}

/// Whisper'ın sessizlikte uydurduğu bilinen kalıpları ve köşeli parantez
/// içindeki ses etiketlerini ([Müzik] vb.) temizler.
String cleanTranscript(String text) {
  var t = text.replaceAll(RegExp(r'[\[\(][^\]\)]*[\]\)]'), ' ');
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  final folded = trFold(t);
  const hallucinations = [
    'altyazi',
    'abone ol',
    'izlediginiz icin',
    'begenmeyi unutmayin',
  ];
  if (folded.split(' ').length < 14 && hallucinations.any(folded.contains)) return '';
  return t;
}

/// Başa 0,25 sn, sona 1 sn sessizlik ekler. Whisper, konuşma kaydın tam
/// sonuna kadar sürdüğünde son kelimeleri atlayabiliyor; bu dolgu bunu önler.
Float32List padForWhisper(Float32List samples, int sampleRate) {
  final head = (sampleRate * 0.25).round();
  final tail = math.max(sampleRate, 1);
  final out = Float32List(head + samples.length + tail);
  out.setRange(head, head + samples.length, samples);
  return out;
}

/// [-1, 1] aralığındaki örnekleri 16 bit PCM baytlarına (little-endian) çevirir.
Uint8List floatToPcm16(Float32List samples) {
  final out = Int16List(samples.length);
  for (var i = 0; i < samples.length; i++) {
    var v = samples[i];
    if (v > 1) {
      v = 1;
    } else if (v < -1) {
      v = -1;
    }
    out[i] = (v * 32767).round();
  }
  return out.buffer.asUint8List();
}
