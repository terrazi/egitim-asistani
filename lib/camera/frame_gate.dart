import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as im;

/// Kameradan en net kareyi seçer ve OCR için hazırlar.
///
/// Canlı video modele gönderilmez. Kısa aralıklarla birkaç kare alınır;
/// görüntü sabitlenince (ardışık kareler benzer) ve yeterince netken
/// (Laplace varyansı yüksek) en iyi kare seçilir. Tüm piksel işleri ayrı
/// isolate'te yapılır, arayüz donmaz.
class FrameGate {
  FrameGate({this.attempts = 6, this.interval = const Duration(milliseconds: 250), this.maxSide = 1280});

  final int attempts;
  final Duration interval;
  final int maxSide;

  Future<Uint8List?> pickBest(Future<Uint8List?> Function() grab) async {
    Uint8List? best;
    double bestScore = -1;
    _FrameStats? prev;

    for (var i = 0; i < attempts; i++) {
      final jpeg = await grab();
      if (jpeg != null) {
        final stats = await _measureInIsolate(jpeg);
        if (stats != null) {
          final stable = prev == null || stats.diffTo(prev) < 12; // ortalama gri fark
          final score = stats.sharpness * (stable ? 1.0 : 0.5);
          if (score > bestScore) {
            bestScore = score;
            best = jpeg;
          }
          prev = stats;
          // Yeterince net ve sabitse beklemeden çık.
          if (stable && stats.sharpness > 150 && i >= 1) break;
        }
      }
      await Future<void>.delayed(interval);
    }
    if (best == null) return null;
    return _prepareInIsolate(best, maxSide);
  }

  // Ayrı statik fonksiyonlar: isolate'e giden kapanış yalnızca baytları taşır.
  static Future<_FrameStats?> _measureInIsolate(Uint8List jpeg) =>
      Isolate.run(() => _FrameStats.measure(jpeg));

  static Future<Uint8List?> _prepareInIsolate(Uint8List jpeg, int maxSide) =>
      Isolate.run(() => _prepare(jpeg, maxSide));

  /// Uzun kenarı [maxSide] pikselle sınırla, JPEG %85. OCR için yeterli,
  /// bellek ve süre olarak ucuz.
  static Uint8List? _prepare(Uint8List jpeg, int maxSide) {
    final img = im.decodeImage(jpeg);
    if (img == null) return null;
    final resized = img.width >= img.height
        ? (img.width > maxSide ? im.copyResize(img, width: maxSide) : img)
        : (img.height > maxSide ? im.copyResize(img, height: maxSide) : img);
    return im.encodeJpg(resized, quality: 85);
  }
}

class _FrameStats {
  _FrameStats(this.thumb, this.sharpness);

  final Uint8List thumb; // 64x64 gri küçük resim (kararlılık için)
  final double sharpness; // Laplace varyansı (netlik)

  double diffTo(_FrameStats other) {
    var sum = 0;
    for (var i = 0; i < thumb.length; i++) {
      sum += (thumb[i] - other.thumb[i]).abs();
    }
    return sum / thumb.length;
  }

  static _FrameStats? measure(Uint8List jpeg) {
    final decoded = im.decodeImage(jpeg);
    if (decoded == null) return null;
    final small = im.copyResize(decoded, width: 320);
    final w = small.width, h = small.height;
    final gray = Float64List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = small.getPixel(x, y);
        gray[y * w + x] = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
      }
    }
    // Laplace çekirdeği [0 1 0; 1 -4 1; 0 1 0] ve varyansı
    var sum = 0.0, sumSq = 0.0;
    var n = 0;
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        final lap = gray[i - w] + gray[i + w] + gray[i - 1] + gray[i + 1] - 4 * gray[i];
        sum += lap;
        sumSq += lap * lap;
        n++;
      }
    }
    final mean = n == 0 ? 0.0 : sum / n;
    final variance = n == 0 ? 0.0 : sumSq / n - mean * mean;

    final thumbImg = im.copyResize(small, width: 64, height: 64);
    final thumb = Uint8List(64 * 64);
    for (var y = 0; y < 64; y++) {
      for (var x = 0; x < 64; x++) {
        final p = thumbImg.getPixel(x, y);
        thumb[y * 64 + x] = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round();
      }
    }
    return _FrameStats(thumb, variance);
  }
}
