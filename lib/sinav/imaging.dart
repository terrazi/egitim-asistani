/// Fotoğraf iyileştirme ve yazı yönü (eski iPhone Sesli Kontrol: Enhancer.swift, OrientationFinder, OrientationProbe). Windows programındaki
/// sk/imaging.py ile aynı adımlar ve aynı varsayılanlar: saat yazısı gizlenir (bulanık / kesilir / bırakılır) → istenirse sayfa düzeltilir →
/// gürültü azaltılır → istenirse büyütülür → keskinleştirilir → görüntü yönüne çevrilir. Yazı yönü bulma kuralları birebir aynıdır
/// (özdeşlik test/kamera_zeka_test.dart ile denetlenir).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as im;

import 'guidance.dart' as g;

const double timestampBand = 0.075;
const List<double> timestampBox = [0.800, 0.022, 1.000, 0.074]; // x0, y0, x1, y1 (sol-üst orijin)
const List<String> timestampModes = ['blur', 'crop', 'keep'];
const double deskewMinConfidence = 0.6, deskewMinArea = 0.25;

class EnhanceOptions {
  EnhanceOptions({this.level = 1, this.deskew = false, this.upscale = 1.0, this.timestamp = 'blur', this.quality = 0.92, this.orientation = 'normal'});
  final int level;
  final bool deskew;
  final double upscale;
  final String timestamp;
  final double quality;
  final String orientation;

  bool get isIdentity => level == 0 && !deskew && upscale <= 1.01 && timestamp == 'keep' && orientation == 'normal';
}

/// RGB tampon (satır satır, piksel başına 3 bayt).
class Rgb {
  Rgb(this.data, this.w, this.h);
  final Uint8List data;
  final int w, h;

  static Rgb fromImage(im.Image img) {
    final out = Uint8List(img.width * img.height * 3);
    var k = 0;
    for (var y = 0; y < img.height; y++) {
      for (var x = 0; x < img.width; x++) {
        final p = img.getPixel(x, y);
        out[k++] = p.r.toInt();
        out[k++] = p.g.toInt();
        out[k++] = p.b.toInt();
      }
    }
    return Rgb(out, img.width, img.height);
  }

  im.Image toImage() {
    final img = im.Image(width: w, height: h);
    var k = 0;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        img.setPixelRgb(x, y, data[k], data[k + 1], data[k + 2]);
        k += 3;
      }
    }
    return img;
  }

  Uint8List gray() {
    final out = Uint8List(w * h);
    for (var i = 0, k = 0; i < w * h; i++, k += 3) {
      out[i] = (0.299 * data[k] + 0.587 * data[k + 1] + 0.114 * data[k + 2] + 0.5).floor().clamp(0, 255).toInt();
    }
    return out;
  }
}

// =============================================================================== süzgeçler
Float64List _gaussKernel(double sigma) {
  final radius = math.max(1, (3 * sigma).ceil());
  final k = Float64List(2 * radius + 1);
  var sum = 0.0;
  for (var i = -radius; i <= radius; i++) {
    final v = math.exp(-(i * i) / (2 * sigma * sigma));
    k[i + radius] = v;
    sum += v;
  }
  for (var i = 0; i < k.length; i++) {
    k[i] /= sum;
  }
  return k;
}

/// Ayrık Gauss bulanıklığı (kenar yinelenir); [channels] kanallı düzlem.
Float64List gaussPlane(Float64List src, int w, int h, int channels, double sigma) {
  if (sigma <= 0) return src;
  final k = _gaussKernel(sigma);
  final r = k.length ~/ 2;
  final tmp = Float64List(src.length), out = Float64List(src.length);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      for (var c = 0; c < channels; c++) {
        var acc = 0.0;
        for (var i = -r; i <= r; i++) {
          acc += k[i + r] * src[(y * w + _ci(x + i, 0, w - 1)) * channels + c];
        }
        tmp[(y * w + x) * channels + c] = acc;
      }
    }
  }
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      for (var c = 0; c < channels; c++) {
        var acc = 0.0;
        for (var i = -r; i <= r; i++) {
          acc += k[i + r] * tmp[(_ci(y + i, 0, h - 1) * w + x) * channels + c];
        }
        out[(y * w + x) * channels + c] = acc;
      }
    }
  }
  return out;
}

int _byte(double v) => (v + 0.5).floor().clamp(0, 255).toInt();

Rgb hideTimestamp(Rgb rgb, String mode) {
  final w = rgb.w, h = rgb.h;
  if (mode == 'crop') {
    final band = (h * timestampBand).round();
    if (band < 4 || h - band < 64) return rgb;
    return Rgb(Uint8List.fromList(rgb.data.sublist(band * w * 3)), w, h - band);
  }
  if (mode != 'blur') return rgb;
  final x = (w * timestampBox[0]).round();
  final top = (h * timestampBox[1]).round(), bottom = (h * timestampBox[3]).round();
  final bw = w - x, bh = bottom - top;
  if (bw < 16 || bh < 8 || h < 64) return rgb;
  final fade = math.max(2, math.min(10, bh ~/ 5));
  final inset = fade / 2.0;
  const pad = 24;
  final y0 = math.max(0, top - pad), y1 = math.min(h, bottom + pad), x0 = math.max(0, x - pad);
  final ph = y1 - y0, pw = w - x0;
  final part = Float64List(ph * pw * 3);
  for (var yy = 0; yy < ph; yy++) {
    for (var xx = 0; xx < pw; xx++) {
      for (var c = 0; c < 3; c++) {
        part[(yy * pw + xx) * 3 + c] = rgb.data[((y0 + yy) * w + x0 + xx) * 3 + c].toDouble();
      }
    }
  }
  // 12 piksellik mozaik (görüntü başlangıcına hizalı), sonra 6 piksellik bulanıklık
  const cellSize = 12;
  final mosaic = Float64List(part.length);
  final cells = <int, List<double>>{};
  for (var yy = 0; yy < ph; yy++) {
    for (var xx = 0; xx < pw; xx++) {
      final key = ((y0 + yy) ~/ cellSize) * 100000 + (x0 + xx) ~/ cellSize;
      final acc = cells.putIfAbsent(key, () => [0, 0, 0, 0]);
      for (var c = 0; c < 3; c++) {
        acc[c] += part[(yy * pw + xx) * 3 + c];
      }
      acc[3] += 1;
    }
  }
  for (var yy = 0; yy < ph; yy++) {
    for (var xx = 0; xx < pw; xx++) {
      final acc = cells[((y0 + yy) ~/ cellSize) * 100000 + (x0 + xx) ~/ cellSize]!;
      for (var c = 0; c < 3; c++) {
        mosaic[(yy * pw + xx) * 3 + c] = acc[c] / acc[3];
      }
    }
  }
  final blurred = gaussPlane(mosaic, pw, ph, 3, 6.0);
  var mask = Float64List(ph * pw);
  final my0 = (top + inset).round() - y0, my1 = (bottom - inset).round() - y0, mx0 = (x + inset).round() - x0;
  if (my1 > my0) {
    for (var yy = math.max(0, my0); yy < math.max(0, my1); yy++) {
      for (var xx = math.max(0, mx0); xx < pw; xx++) {
        mask[yy * pw + xx] = 1;
      }
    }
  }
  mask = gaussPlane(mask, pw, ph, 1, inset);
  final out = Uint8List.fromList(rgb.data);
  for (var yy = 0; yy < ph; yy++) {
    for (var xx = 0; xx < pw; xx++) {
      final m = mask[yy * pw + xx];
      for (var c = 0; c < 3; c++) {
        final i = (yy * pw + xx) * 3 + c;
        out[((y0 + yy) * w + x0 + xx) * 3 + c] = _byte(part[i] * (1 - m) + blurred[i] * m);
      }
    }
  }
  return Rgb(out, w, h);
}

/// Eğik çekilen sayfa dikdörtgene çevrilir; kâğıt güvenle bulunamazsa null.
Rgb? deskew(Rgb rgb, {double band = g.skipTop}) {
  final l = g.binnedLuma(rgb.gray(), rgb.w, rgb.h);
  if (l == null) return null;
  final found = g.pageQuad(l, band: band);
  if (found == null) return null;
  final (pts, conf) = found;
  if (conf <= deskewMinConfidence) return null;
  final xs = [for (final p in pts) p.$1], ys = [for (final p in pts) p.$2];
  if ((xs.reduce(math.max) - xs.reduce(math.min)) * (ys.reduce(math.max) - ys.reduce(math.min)) < deskewMinArea) return null;
  final src = [for (final p in pts) (p.$1 * rgb.w, p.$2 * rgb.h)];
  double dist((double, double) a, (double, double) b) => math.sqrt(math.pow(a.$1 - b.$1, 2) + math.pow(a.$2 - b.$2, 2));
  final ow = math.max(dist(src[0], src[1]), dist(src[3], src[2])).round();
  final oh = math.max(dist(src[0], src[3]), dist(src[1], src[2])).round();
  if (ow < 32 || oh < 32) return null;
  return warpQuad(rgb, src, ow, oh);
}

/// Dörtgeni [ow]x[oh] dikdörtgene çevirir (perspektif dönüşümü, çift doğrusal örnekleme; kenar yinelenir).
Rgb warpQuad(Rgb rgb, List<(double, double)> quad, int ow, int oh) {
  final h = _homography(
      [(0.0, 0.0), ((ow - 1).toDouble(), 0.0), ((ow - 1).toDouble(), (oh - 1).toDouble()), (0.0, (oh - 1).toDouble())], quad);
  final out = Uint8List(ow * oh * 3);
  final w = rgb.w, hh = rgb.h, d = rgb.data;
  for (var y = 0; y < oh; y++) {
    for (var x = 0; x < ow; x++) {
      final den = h[6] * x + h[7] * y + 1.0;
      var sx = (h[0] * x + h[1] * y + h[2]) / den;
      var sy = (h[3] * x + h[4] * y + h[5]) / den;
      sx = sx < 0 ? 0 : (sx > w - 1 ? (w - 1).toDouble() : sx);
      sy = sy < 0 ? 0 : (sy > hh - 1 ? (hh - 1).toDouble() : sy);
      final x0 = sx.floor(), y0 = sy.floor();
      final x1 = x0 + 1 < w ? x0 + 1 : x0, y1 = y0 + 1 < hh ? y0 + 1 : y0;
      final fx = sx - x0, fy = sy - y0;
      for (var c = 0; c < 3; c++) {
        final a = d[(y0 * w + x0) * 3 + c], b = d[(y0 * w + x1) * 3 + c];
        final e = d[(y1 * w + x0) * 3 + c], f = d[(y1 * w + x1) * 3 + c];
        final top = a + (b - a) * fx, bottom = e + (f - e) * fx;
        out[(y * ow + x) * 3 + c] = _byte(top + (bottom - top) * fy);
      }
    }
  }
  return Rgb(out, ow, oh);
}

/// Dört nokta eşleşmesinden perspektif dönüşüm katsayıları (h8 = 1): [from] -> [to].
List<double> _homography(List<(double, double)> from, List<(double, double)> to) {
  final a = List.generate(8, (_) => List<double>.filled(9, 0));
  for (var i = 0; i < 4; i++) {
    final (x, y) = from[i];
    final (u, v) = to[i];
    a[2 * i] = [x, y, 1, 0, 0, 0, -u * x, -u * y, u];
    a[2 * i + 1] = [0, 0, 0, x, y, 1, -v * x, -v * y, v];
  }
  for (var col = 0; col < 8; col++) {
    var pivot = col;
    for (var r = col + 1; r < 8; r++) {
      if (a[r][col].abs() > a[pivot][col].abs()) pivot = r;
    }
    final tmp = a[col];
    a[col] = a[pivot];
    a[pivot] = tmp;
    final p = a[col][col];
    if (p.abs() < 1e-12) continue;
    for (var k = col; k < 9; k++) {
      a[col][k] /= p;
    }
    for (var r = 0; r < 8; r++) {
      if (r == col) continue;
      final f = a[r][col];
      if (f == 0) continue;
      for (var k = col; k < 9; k++) {
        a[r][k] -= f * a[col][k];
      }
    }
  }
  return [for (var i = 0; i < 8; i++) a[i][8]];
}

/// Gürültü azaltma: 3x3 yumuşatmayla küçük farklar silinir, kenarlar korunur.
Rgb reduceNoise(Rgb rgb, int level) {
  final limit = 255.0 * (level >= 2 ? 0.02 : 0.01) * 2;
  final w = rgb.w, h = rgb.h, d = rgb.data;
  final out = Uint8List(d.length);
  const k = [1, 2, 1];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      for (var c = 0; c < 3; c++) {
        var acc = 0.0;
        for (var dy = -1; dy <= 1; dy++) {
          final yy = _ci(y + dy, 0, h - 1);
          for (var dx = -1; dx <= 1; dx++) {
            final xx = _ci(x + dx, 0, w - 1);
            acc += k[dy + 1] * k[dx + 1] * d[(yy * w + xx) * 3 + c];
          }
        }
        final soft = acc / 16.0;
        final v = d[(y * w + x) * 3 + c];
        out[(y * w + x) * 3 + c] = (v - soft).abs() < limit ? _byte(soft) : v;
      }
    }
  }
  return Rgb(out, w, h);
}

Rgb upscale(Rgb rgb, double scale) {
  if (scale <= 1.01) return rgb;
  final img = im.copyResize(rgb.toImage(),
      width: (rgb.w * scale).round(), height: (rgb.h * scale).round(), interpolation: im.Interpolation.cubic);
  return Rgb.fromImage(img);
}

Rgb sharpen(Rgb rgb, int level, {double scale = 1.0}) {
  final s = math.max(1.0, scale);
  final w = rgb.w, h = rgb.h, d = rgb.data;
  final out = Uint8List(d.length);
  if (level == 1) {
    final y = Float64List(w * h);
    for (var i = 0; i < w * h; i++) {
      y[i] = 0.299 * d[i * 3] + 0.587 * d[i * 3 + 1] + 0.114 * d[i * 3 + 2];
    }
    final b = gaussPlane(y, w, h, 1, 0.9 * s);
    for (var i = 0; i < w * h; i++) {
      final delta = 0.25 * (y[i] - b[i]);
      for (var c = 0; c < 3; c++) {
        out[i * 3 + c] = _byte(d[i * 3 + c] + delta);
      }
    }
    return Rgb(out, w, h);
  }
  if (level >= 2) {
    final f = Float64List(d.length);
    for (var i = 0; i < d.length; i++) {
      f[i] = d[i].toDouble();
    }
    final b = gaussPlane(f, w, h, 3, 1.0 * s);
    for (var i = 0; i < d.length; i++) {
      final v = f[i] + 0.5 * (f[i] - b[i]);
      out[i] = _byte((v - 127.5) * 1.04 + 127.5);
    }
    return Rgb(out, w, h);
  }
  return rgb;
}

Rgb rotate(Rgb rgb, String orientation) {
  final w = rgb.w, h = rgb.h, d = rgb.data;
  if (orientation == 'normal') return rgb;
  final out = Uint8List(d.length);
  if (orientation == 'rotate180') {
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final s = (y * w + x) * 3, t = ((h - 1 - y) * w + (w - 1 - x)) * 3;
        out[t] = d[s];
        out[t + 1] = d[s + 1];
        out[t + 2] = d[s + 2];
      }
    }
    return Rgb(out, w, h);
  }
  // Çeyrek dönüş: yeni genişlik h, yükseklik w
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final s = (y * w + x) * 3;
      final int t;
      if (orientation == 'right90') {
        t = (x * h + (h - 1 - y)) * 3; // saat yönünde
      } else {
        t = ((w - 1 - x) * h + y) * 3; // saat yönünün tersine
      }
      out[t] = d[s];
      out[t + 1] = d[s + 1];
      out[t + 2] = d[s + 2];
    }
  }
  return Rgb(out, h, w);
}

/// Fotoğrafın PDF'e girecek hali (eski Enhancer.render; tek kare).
Rgb render(Rgb rgb, EnhanceOptions o) {
  if (o.isIdentity) return rgb;
  var img = hideTimestamp(rgb, o.timestamp);
  if (o.deskew) {
    final fixed = deskew(img, band: o.timestamp == 'crop' ? 0.0 : g.skipTop);
    if (fixed != null) img = fixed;
  }
  if (o.level >= 1) img = reduceNoise(img, o.level);
  if (o.upscale > 1.01) img = upscale(img, o.upscale);
  img = sharpen(img, o.level, scale: o.upscale);
  return rotate(img, o.orientation);
}

/// JPEG → iyileştirilmiş JPEG (ayrı isolate'te çağrılır). Çözülemezse ya da iyileştirme kimlikse aynı bayt döner.
Uint8List renderJpeg(Uint8List jpeg, EnhanceOptions o) {
  if (o.isIdentity) return jpeg;
  try {
    final decoded = im.decodeImage(jpeg);
    if (decoded == null) return jpeg;
    final out = render(Rgb.fromImage(decoded), o);
    return Uint8List.fromList(im.encodeJpg(out.toImage(), quality: (o.quality.clamp(0.5, 1.0) * 100).round()));
  } catch (_) {
    return jpeg;
  }
}

/// JPEG'i yalnız çevirir (yazı tanıma çevrilmiş görüntüyü okusun diye).
Uint8List rotateJpeg(Uint8List jpeg, String orientation) {
  if (orientation == 'normal') return jpeg;
  final decoded = im.decodeImage(jpeg);
  if (decoded == null) return jpeg;
  final angle = orientation == 'right90' ? 90 : (orientation == 'left90' ? 270 : 180);
  return Uint8List.fromList(im.encodeJpg(im.copyRotate(decoded, angle: angle), quality: 90));
}

// =============================================================================== yazı yönü
const int enoughChars = 80, minChars = 60, ratio = 3, minSense = 3;

/// Okunan harf sayısı işlev sözcüğü sayısının bundan katıysa yazı zayıf anlamlıdır (yan ya da ters okunmuş olabilir).
const int weakRatio = 80;
const Set<String> commonWords = {
  'the', 'of', 'and', 'to', 'in', 'is', 'that', 'for', 'it', 'as', 'with', 'was', 'on', 'are', 'be', 'by', 'this', 'which', 'from', 'or', 'an',
  'not', 'have', 'has', 'but', 'they', 'their', 'at', 'were', 'can', 'been', 'these', 'such', 'than', 'more', 'also', 'may', 'will', 'would',
  'its', 'if', 'who',
  'bir', 've', 'bu', 'için', 'ile', 'de', 'da', 'çok', 'gibi', 'daha', 'olarak', 'ne', 'ya', 'ki', 'mi', 'olan', 'kadar', 'her', 'ama',
  'veya', 'ise',
};
final RegExp _letter = RegExp(r'\p{L}', unicode: true);

String _lower(String s) => s.replaceAll('I', 'i').replaceAll('İ', 'i̇').toLowerCase();

int textSense(String text) {
  var total = 0, words = 0;
  final word = StringBuffer();
  void flush() {
    final w = word.toString();
    if (w.length >= 2) words++;
    if (w.length >= 2 && w.length <= 5 && commonWords.contains(w)) total++;
    word.clear();
  }

  for (final ch in _lower(text).split('')) {
    if (_letter.hasMatch(ch)) {
      word.write(ch);
    } else {
      flush();
    }
  }
  flush();
  // Uzun yazıda işlev sözcükleri iki harfli ve daha uzun sözcüklerin %5'inden azsa (ters okunmuş tam sayfanın yüzlerce anlamsız
  // sözcüğüne de birkaç "de", "an", "in" denk gelir) yazı anlamsız sayılır.
  if (total * 20 < words) return total < minSense - 1 ? total : minSense - 1;
  return total;
}

/// Yazının okunduğu yön (eski OrientationFinder.find). [read]: yön → (değer, harf sayısı). Dönüş: (yön, değer, ipucu tuttu mu / null).
(String, T?, bool?) findOrientation<T>(String preferred, (T?, int) Function(String o) read,
    {List<String>? Function()? hint, int Function(T? v)? sense}) {
  final cache = <String, (T?, int)>{};
  (T?, int) reading(String o) => cache.putIfAbsent(o, () => read(o));
  int senseOf(String o) => sense == null ? minSense : sense(reading(o).$1);
  bool meaningful(String o) => senseOf(o) >= minSense;
  bool clearlyBetter(String cand, String cur) => senseOf(cand) >= minSense && senseOf(cand) >= 2 * senseOf(cur);
  String verified(String chosen, bool deep, [int chars = 0]) {
    // çok harf okunup az işlev sözcüğü çıktıysa (yan ya da ters çekimin anlamsız harfleri) öteki yönlere de bakılır
    if (meaningful(chosen) && !(sense != null && senseOf(chosen) * weakRatio < chars)) return chosen;
    final opp = g.oppositeOrientation[chosen]!;
    final alts = [opp, if (deep) ...g.orientations.where((o) => o != chosen && o != opp)];
    var best = chosen;
    for (final o in alts) {
      if (clearlyBetter(o, best)) best = o;
      if (best != chosen && meaningful(best) && o == opp) break;
    }
    return best;
  }

  final first = reading(preferred);
  if (first.$2 >= enoughChars) {
    // Çok harf okundu ama anlamsızsa (yan ya da ters çekim) dört yön de denenir.
    final r = verified(preferred, true, first.$2);
    return (r, reading(r).$1, null);
  }
  final needed = math.max(minChars, ratio * math.max(first.$2, 1));
  final others = [for (final o in g.orientations) if (o != preferred) o];
  var hinted = <String>[];
  final hl = hint?.call();
  if (hl != null) hinted = [for (final o in hl) if (others.contains(o)) o];
  final phases = hinted.isEmpty ? [others] : [hinted, [for (final o in others) if (!hinted.contains(o)) o]];
  bool better((String, int) a, (String, int) b) {
    final am = meaningful(a.$1), bm = meaningful(b.$1);
    if (am != bm) return am;
    return a.$2 > b.$2;
  }

  (String, int)? best;
  for (var index = 0; index < phases.length; index++) {
    for (final o in phases[index]) {
      final res = reading(o);
      if (res.$2 >= math.max(enoughChars, needed) && meaningful(o)) return (o, res.$1, hinted.isEmpty ? null : index == 0);
      final cand = (o, res.$2);
      if (best == null || better(cand, best)) best = cand;
    }
    if (index == 0 && hinted.isNotEmpty && best != null && best.$2 >= needed && meaningful(best.$1)) {
      return (best.$1, reading(best.$1).$1, true);
    }
  }
  if (best != null && best.$2 >= needed) {
    final r = verified(best.$1, true);
    return (r, reading(r).$1, hinted.isEmpty ? null : hinted.contains(r));
  }
  return (preferred, first.$1, null);
}

const int probeMinBoxes = 6, probeMissLimit = 3;
const double probeLineRatio = 1.5, probeDominance = 0.8;

List<String>? probeHint(List<List<double>> boxes, double aspect, String preferred) {
  var horizontal = 0.0, vertical = 0.0;
  var counted = 0;
  for (final b in boxes) {
    final w = (b[2] - b[0]) * aspect, h = b[3] - b[1];
    if (w <= 0 || h <= 0) continue;
    final r = w / h;
    if (r >= probeLineRatio) {
      horizontal += w * h;
      counted++;
    } else if (r <= 1 / probeLineRatio) {
      vertical += w * h;
      counted++;
    }
  }
  final total = horizontal + vertical;
  if (counted < probeMinBoxes || total <= 0 || math.max(horizontal, vertical) / total < probeDominance) return null;
  final axis = horizontal >= vertical ? ['normal', 'rotate180'] : ['right90', 'left90'];
  if (axis.contains(preferred) && axis.indexOf(preferred) > 0) return axis.reversed.toList();
  return axis;
}

/// Yazı kutuları (ölçüm düzlemi oranı; yönden bağımsız). Windows: imaging.text_boxes ile aynı hesap.
List<List<double>> textBoxes(g.Luma l) {
  if (l.h < 64 || l.w < 64) return [];
  final h2 = l.h ~/ 2, w2 = l.w ~/ 2;
  final s = Float64List(w2 * h2);
  for (var y = 0; y < h2; y++) {
    for (var x = 0; x < w2; x++) {
      final o = 2 * y * l.w + 2 * x;
      s[y * w2 + x] = (l.px[o] + l.px[o + 1] + l.px[o + l.w] + l.px[o + l.w + 1]) * 0.25;
    }
  }
  final hist = List<int>.filled(256, 0);
  for (final v in s) {
    final i = v.toInt();
    hist[i < 0 ? 0 : (i > 255 ? 255 : i)]++;
  }
  var cum = 0;
  var p90 = 255.0;
  for (var t = 0; t < 256; t++) {
    cum += hist[t];
    if (cum / s.length >= 0.90) {
      p90 = t.toDouble();
      break;
    }
  }
  final loc = g.boxBlur(s, w2, h2, 4);
  final ink = List<bool>.generate(w2 * h2, (i) => s[i] < loc[i] - 30 && s[i] < 0.62 * p90);
  final grown = List<bool>.from(ink);
  for (var y = 0; y < h2; y++) {
    for (var x = 0; x < w2; x++) {
      if (!ink[y * w2 + x]) continue;
      if (x > 0) grown[y * w2 + x - 1] = true;
      if (x < w2 - 1) grown[y * w2 + x + 1] = true;
    }
  }
  final g2 = List<bool>.from(grown);
  for (var y = 0; y < h2; y++) {
    for (var x = 0; x < w2; x++) {
      if (!grown[y * w2 + x]) continue;
      if (y > 0) g2[(y - 1) * w2 + x] = true;
      if (y < h2 - 1) g2[(y + 1) * w2 + x] = true;
    }
  }
  final lab = g.labelMask(g2, w2, h2, 8);
  final out = <List<double>>[];
  for (var i = 1; i < lab.sizes.length; i++) {
    if (lab.sizes[i] < 6) continue;
    final b = lab.boxes[i];
    out.add([b[0] / w2, b[1] / h2, (b[2] + 1) / w2, (b[3] + 1) / h2]);
  }
  return out;
}

/// Oturum boyunca yazı yönü: son bulunan yönden başlanır; ipucu çok yanılırsa kullanılmaz (eski ProbeTrust).
class OrientationFinder {
  OrientationFinder([String base = 'normal']) {
    reset(base);
  }
  late String base;
  late String current;
  int hits = 0, misses = 0;

  void reset([String b = 'normal']) {
    base = b;
    current = b;
    hits = 0;
    misses = 0;
  }

  bool get trusted => !(misses >= probeMissLimit && misses > hits);

  (String, T?) locate<T>((T?, int) Function(String o) read,
      {List<List<double>>? Function()? boxes, double aspect = 16 / 9, int Function(T? v)? sense}) {
    List<String>? hint() {
      if (!trusted || boxes == null) return null;
      final found = boxes();
      return found == null || found.isEmpty ? null : probeHint(found, aspect, current);
    }

    final (o, value, hinted) = findOrientation<T>(current, read, hint: hint, sense: sense);
    if (hinted != null) {
      if (hinted) {
        hits++;
      } else {
        misses++;
      }
    }
    current = o;
    return (o, value);
  }
}

/// Tamsayıyı aralığa çeker.
int _ci(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);
