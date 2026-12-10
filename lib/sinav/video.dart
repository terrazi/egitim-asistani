/// Soru videosu ve deneme çekimi videosu (Windows: sk/video.py; eski iPhone Sesli Kontrol: VideoRecorder).
///
/// Tek soru çekiminde her yarım saniyenin en net karesinden saniyede iki karelik kısa MP4 yapılır ve fotoğraflarla birlikte Gemini'ye
/// gider ("Video Gemini'ye de gönderilir"). Deneme çekiminde saniyede sekiz kare yazılır (el hareketi ve mesafe izlensin). Bit hızı
/// eskisiyle aynı formülle: genişlik x yükseklik x kare hızı x 0,28; 250 kbit/sn ile 1,5 Mbit/sn (denemede 2,5 Mbit/sn) arasında.
///
/// Kodlama telefonun kendi H.264 kodlayıcısıyla yerel kodda yapılır (Android: MediaCodec + MediaMuxer, android_ekleri/VideoYazici.kt;
/// iPhone: AVAssetWriter, native/ios/AppDelegate.swift). Yazılamazsa çekim yalnız fotoğrafla gider (eski program da öyle yapardı).
library;

import 'dart:typed_data';

const double videoFps = 2.0;
const double trialFps = 8.0;
const double bitsPerPixel = 0.28;
const int minBitrate = 250000;
const int maxBitrate = 1500000;
const int trialMaxBitrate = 2500000;

/// Videonun uzun kenarı en çok (soru videosu; deneme videosu daha küçük yazılır).
const int videoMaxSide = 1920;
const int trialMaxSide = 1280;

/// Video + fotoğraflar isteğin içinde en çok bu kadar bayt (eski CapturedQuestion.maxInlineVideoBytes).
const int maxInline = 14000000;

/// Kodlayıcıya verilen bit hızı (yerel kod da aynı formülü kullanır).
int videoBitrate(int width, int height, {double fps = videoFps, int cap = maxBitrate}) {
  final raw = width * height * fps * bitsPerPixel;
  final clamped = raw < minBitrate ? minBitrate.toDouble() : raw;
  return (clamped > cap ? cap.toDouble() : clamped).toInt();
}

/// Video isteğin içine sığıyor mu (video + görüntüler ≤ [maxInline]).
bool fitsInline(Uint8List? video, Iterable<Uint8List?> visuals) =>
    video != null && video.length + visuals.fold<int>(0, (a, v) => a + (v?.length ?? 0)) <= maxInline;

/// JPEG karelerinden (bellekte ya da dosyada) MP4 yazar. Dönüş: yazılan bayt sayısı (0: yazılamadı).
typedef Mp4Encoder = Future<int> Function({
  List<Uint8List>? frames,
  List<String>? paths,
  required double fps,
  required int maxBitrate,
  required int maxSide,
  required String out,
});
