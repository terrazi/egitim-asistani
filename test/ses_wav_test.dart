import 'dart:typed_data';

import 'package:egitim_asistani/audio/tts_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Telefonun sesinin yazdığı WAV dosyası (16 bit PCM).
Uint8List _wav(List<int> samples, {int rate = 24000, int channels = 1, bool zeroSize = false}) {
  final data = ByteData(samples.length * 2);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(i * 2, samples[i], Endian.little);
  }
  final b = ByteData(44 + data.lengthInBytes);
  void tag(int at, String s) => s.codeUnits.asMap().forEach((i, c) => b.setUint8(at + i, c));
  tag(0, 'RIFF');
  b.setUint32(4, 36 + data.lengthInBytes, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, channels, Endian.little);
  b.setUint32(24, rate, Endian.little);
  b.setUint32(28, rate * channels * 2, Endian.little);
  b.setUint16(32, channels * 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  b.setUint32(40, zeroSize ? 0 : data.lengthInBytes, Endian.little);
  final out = b.buffer.asUint8List();
  out.setRange(44, out.length, data.buffer.asUint8List());
  return out;
}

void main() {
  test('telefonun sesinin WAV dosyası PCM\'e çevrilir (mono, stereo, boyutu yazılmamış)', () {
    final mono = TtsService.wavPcm(_wav([1, -2, 300]))!;
    expect(mono.sampleRate, 24000);
    expect(mono.bytes.length, 6);
    final stereo = TtsService.wavPcm(_wav([100, 200, -100, -300], rate: 16000, channels: 2))!;
    final s = ByteData.sublistView(stereo.bytes);
    expect([s.getInt16(0, Endian.little), s.getInt16(2, Endian.little)], [150, -200]);
    expect(TtsService.wavPcm(_wav([5, 6, 7], zeroSize: true))!.bytes.length, 6);
    expect(TtsService.wavPcm(Uint8List.fromList(List.filled(60, 0))), isNull);
  });
}
