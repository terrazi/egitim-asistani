/// Sınav taraması: kare ölçümü ve seçimi. Windows programındaki sk/frames.py ile
/// (o da iPhone Sesli Kontrol'deki ölçümlerle) AYNI kurallar ve AYNI eşikler:
/// netlik (Laplace varyansı), bloklaşma (bozuk kare), tekrar eden görüntü, hızlı
/// kayma, "gönderilmeyecek kadar kötü tarama". Yazı okuma (OCR) yoktur.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as im;

import 'guidance.dart' as gd;

const double cleanBlockiness = 1.05; // buraya kadar bloklaşma cezası yok
const double blockPenalty = 10.0; // üstündeki her birim netlik puanını bu katsayıyla böler
const double damagedBlockiness = 1.22; // bundan bozuk kare "geçersiz" sayılır
const double dirtyBlockiness = 1.15; // bundan bozuk ama geçerli kare "yarı bozuk" sayılır ("görüntü bozuk geliyor" uyarısı)
const double stillDifference = 2.0; // ardışık iki karenin imza farkı bunun altındaysa kamera o anda durgundur
const double blurShare = 0.25; // ortanca netliğin bu oranının altındaki kare "çok bulanık"tır
const double neighborSeconds = 2.0; // çok bulanık kare, bu kadar yakınında daha neti varsa atılır
const double repeatDifference = 1.2; // ardışık iki karenin imza farkı bundan küçükse "aynı görüntü"
const int repeatKeep = 2; // aynı görüntünün en iyi bu kadar karesi kalır
const int signatureCols = 24, signatureRows = 16;
const int motionCols = 64, motionRows = 36;
const int motionTop = 2; // üstteki bu kadar satır (kameranın tarih / saat yazısı) ölçüme girmez
const int motionStep = 4;
const int motionBox = 2;
const double motionMinShare = 0.3;
const double movedShare = 0.70; // iki karenin ortak alanı bundan azsa kamera hızlı kaymıştır
const double emptySharpness = 60.0; // bundan düşük netlikte karede okunacak yazı yoktur
const double unsendableShare = 0.90; // karelerin en az bu kadarı boş ya da bozuksa tarama gönderilmez
const int unsendableMin = 10; // bundan az kareli taramada hüküm verilmez

/// Gri (parlaklık) görüntü: satır satır, her piksel 0–255.
class GrayImage {
  GrayImage(this.data, this.width, this.height);
  final Uint8List data;
  final int width;
  final int height;

  /// JPEG'i çözer ve griye çevirir (uzun kenar [maxSide] pikselle sınırlanır). Çözülemezse null.
  static GrayImage? fromJpeg(Uint8List jpeg, {int maxSide = 1280}) {
    final decoded = im.decodeImage(jpeg);
    if (decoded == null) return null;
    final img = decoded.width >= decoded.height
        ? (decoded.width > maxSide ? im.copyResize(decoded, width: maxSide) : decoded)
        : (decoded.height > maxSide ? im.copyResize(decoded, height: maxSide) : decoded);
    final w = img.width, h = img.height;
    final out = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = img.getPixel(x, y);
        out[y * w + x] = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round().clamp(0, 255).toInt();
      }
    }
    return GrayImage(out, w, h);
  }
}

/// 16 piksellik blok sınırlarındaki kenar şiddetinin blok içindekine oranı. Sağlam
/// görüntüde yaklaşık 1; bozulup bloklaşmış görüntüde belirgin biçimde büyük.
double blockiness(GrayImage g, {int skipTop = 0}) {
  final w = g.width, h = g.height, d = g.data;
  if (w < 64 || h < 64) return 1.0;
  final top = math.max(0, math.min(skipTop, h ~/ 2));
  var edgeV = 0.0, refV = 0.0;
  var nV = 0;
  for (var y = (top + 1) & ~1; y < h; y += 2) {
    final row = y * w;
    for (var x = 16; x < w - 8; x += 16) {
      edgeV += (d[row + x] - d[row + x - 1]).abs();
      refV += (d[row + x + 8] - d[row + x + 7]).abs();
      nV++;
    }
  }
  if (nV == 0) return 1.0;
  var edgeH = 0.0, refH = 0.0;
  var nH = 0;
  for (var y = ((top + 15) ~/ 16 + 1) * 16; y < h - 8; y += 16) {
    for (var x = 0; x < w; x += 2) {
      edgeH += (d[y * w + x] - d[(y - 1) * w + x]).abs();
      refH += (d[(y + 8) * w + x] - d[(y + 7) * w + x]).abs();
      nH++;
    }
  }
  if (nH == 0) return 1.0;
  final v = (edgeV / nV + 1.0) / (refV / nV + 1.0);
  final hh = (edgeH / nH + 1.0) / (refH / nH + 1.0);
  return math.sqrt(v * hh);
}

/// Netlik: 2x küçültülmüş parlaklıkta Laplace'ın varyansı (yazı netleştikçe büyür).
double sharpness(GrayImage g, {int skipTop = 0}) {
  final w = g.width, d = g.data;
  final rows = <int>[for (var y = skipTop; y < g.height; y += 2) y];
  final cols = (w + 1) ~/ 2;
  if (rows.length < 8 || cols < 8) return 0.0;
  double at(int r, int c) => d[rows[r] * w + c * 2].toDouble();
  var sum = 0.0, sumSq = 0.0;
  var n = 0;
  for (var r = 1; r < rows.length - 1; r++) {
    for (var c = 1; c < cols - 1; c++) {
      final lap = 4.0 * at(r, c) - at(r - 1, c) - at(r + 1, c) - at(r, c - 1) - at(r, c + 1);
      sum += lap;
      sumSq += lap * lap;
      n++;
    }
  }
  if (n == 0) return 0.0;
  final mean = sum / n;
  return sumSq / n - mean * mean;
}

/// Görüntünün küçük parlaklık özeti (16 satır x 24 sütun): iki kare aynı yeri mi gösteriyor.
Float32List signature(GrayImage g, {int skipTop = 0}) {
  final out = Float32List(signatureRows * signatureCols);
  final h = g.height - skipTop, w = g.width;
  if (h < signatureRows || w < signatureCols) return out;
  final ch = h ~/ signatureRows, cw = w ~/ signatureCols;
  for (var r = 0; r < signatureRows; r++) {
    for (var c = 0; c < signatureCols; c++) {
      var sum = 0;
      for (var y = 0; y < ch; y++) {
        final row = (skipTop + r * ch + y) * w + c * cw;
        for (var x = 0; x < cw; x++) {
          sum += g.data[row + x];
        }
      }
      out[r * signatureCols + c] = sum / (ch * cw);
    }
  }
  return out;
}

double signatureDifference(Float32List a, Float32List b) {
  var sum = 0.0;
  for (var i = 0; i < a.length; i++) {
    sum += (a[i] - b[i]).abs();
  }
  return sum / a.length;
}

/// Kayma ölçümü için küçük parlaklık görüntüsü (36 satır x 64 sütun). Küçük görüntüde null.
Uint8List? motionThumb(GrayImage g) {
  final ch = g.height ~/ motionRows, cw = g.width ~/ motionCols;
  if (ch < 1 || cw < 1) return null;
  final out = Uint8List(motionRows * motionCols);
  for (var r = 0; r < motionRows; r++) {
    for (var c = 0; c < motionCols; c++) {
      var sum = 0, n = 0;
      for (var y = 0; y < ch; y += motionStep) {
        final row = (r * ch + y) * g.width + c * cw;
        for (var x = 0; x < cw; x += motionStep) {
          sum += g.data[row + x];
          n++;
        }
      }
      out[r * motionCols + c] = sum ~/ n;
    }
  }
  return out;
}

/// Küçük görüntünün ayrıntısı: üst satırlar atılır, her hücreden çevresindeki pencerenin
/// ortalaması çıkarılır (ışık farkı değil, yazının / şekillerin yeri karşılaştırılır).
Float64List _motionDetail(Uint8List thumb) {
  const h = motionRows - motionTop, w = motionCols;
  final out = Float64List(h * w);
  for (var y = 0; y < h; y++) {
    final y0 = math.max(0, y - motionBox), y1 = math.min(h, y + motionBox + 1);
    for (var x = 0; x < w; x++) {
      final x0 = math.max(0, x - motionBox), x1 = math.min(w, x + motionBox + 1);
      var sum = 0;
      for (var yy = y0; yy < y1; yy++) {
        for (var xx = x0; xx < x1; xx++) {
          sum += thumb[(yy + motionTop) * w + xx];
        }
      }
      out[y * w + x] = thumb[(y + motionTop) * w + x] - sum / ((y1 - y0) * (x1 - x0));
    }
  }
  return out;
}

/// İki karenin gösterdiği ORTAK alanın oranı (0–1): b, a'nın kaymış hâli sayılır ve ortak
/// alandaki ortalama çarpımı (ilinti) en büyük yapan kayma aranır. Ölçülemezse null.
double? sharedArea(Uint8List? a, Uint8List? b) {
  if (a == null || b == null || a.length != b.length) return null;
  const h = motionRows - motionTop, w = motionCols;
  final da = _motionDetail(a), db = _motionDetail(b);
  var best = double.negativeInfinity;
  var bestCells = 0;
  for (var dy = -(h - 1); dy < h; dy++) {
    final oh = h - dy.abs();
    for (var dx = -(w - 1); dx < w; dx++) {
      final cells = oh * (w - dx.abs());
      if (cells < motionMinShare * h * w) continue;
      final ya = dy >= 0 ? 0 : -dy, xa = dx >= 0 ? 0 : -dx;
      var sum = 0.0;
      for (var y = ya; y < ya + oh; y++) {
        final ra = y * w, rb = (y + dy) * w;
        for (var x = xa; x < xa + (w - dx.abs()); x++) {
          sum += db[rb + x + dx] * da[ra + x];
        }
      }
      final score = sum / cells;
      if (score > best) {
        best = score;
        bestCells = cells;
      }
    }
  }
  if (!best.isFinite || best <= 1e-9) return null;
  return bestCells / (h * w);
}

/// Hareket takibi için öteleme (kare oranı): (dx, dy) ya da null (Windows: frames.shift_between ile aynı arama).
(double, double)? shiftBetween(Uint8List? a, Uint8List? b) {
  if (a == null || b == null || a.length != b.length) return null;
  const h = motionRows - motionTop, w = motionCols;
  final da = _motionDetail(a), db = _motionDetail(b);
  var best = double.negativeInfinity;
  var bestDy = 0, bestDx = 0;
  for (var dy = -(h - 1); dy < h; dy++) {
    final oh = h - dy.abs();
    for (var dx = -(w - 1); dx < w; dx++) {
      final cells = oh * (w - dx.abs());
      if (cells < motionMinShare * h * w) continue;
      final ya = dy >= 0 ? 0 : -dy, xa = dx >= 0 ? 0 : -dx;
      var sum = 0.0;
      for (var y = ya; y < ya + oh; y++) {
        final ra = y * w, rb = (y + dy) * w;
        for (var x = xa; x < xa + (w - dx.abs()); x++) {
          sum += db[rb + x + dx] * da[ra + x];
        }
      }
      final score = sum / cells;
      if (score > best) {
        best = score;
        bestDy = dy;
        bestDx = dx;
      }
    }
  }
  if (!best.isFinite || best <= 1e-9) return null;
  return (bestDx / w, bestDy / h);
}

double cleanScore(double sharp, double block) => sharp / (1.0 + blockPenalty * math.max(0.0, block - cleanBlockiness));

/// Bir karenin ölçümleri (ayrı isolate'te hesaplanabilir).
class FrameMeasure {
  FrameMeasure(this.sharp, this.block, this.sig, this.thumb);
  final double sharp;
  final double block;
  final Float32List sig;
  final Uint8List? thumb;

  /// JPEG kareyi ölçer; çözülemezse null. Üstteki %5 (kameranın tarih / saat yazısı) ölçüme girmez.
  static FrameMeasure? ofJpeg(Uint8List jpeg, {double skipShare = 0.05}) {
    final g = GrayImage.fromJpeg(jpeg);
    if (g == null) return null;
    final skip = (g.height * skipShare).round();
    return FrameMeasure(sharpness(g, skipTop: skip), blockiness(g, skipTop: skip), signature(g, skipTop: skip), motionThumb(g));
  }
}

/// Seçilmiş bir kare.
class Shot {
  Shot(this.jpeg, this.time, this.sharp, this.block, this.clean, this.sig, this.thumb, {this.still = true});

  /// PDF'e girecek görüntü (iyileştirme bitince iyileştirilmiş hâli yazılır).
  Uint8List jpeg;

  /// Taramanın başından beri geçen süre (sn).
  final double time;
  final double sharp;
  final double block;
  final bool clean;
  final Float32List sig;
  final Uint8List? thumb;

  /// Kamera o anda durgundu (önceki kareyle imza farkı küçük).
  final bool still;

  /// Kadraj ölçüsü (karenin sorunu adıyla söylenebilsin diye; arka planda doldurulur).
  gd.GuidanceDecision? advice;

  /// Arka planda süren iyileştirme (bitince [jpeg] yerine geçer).
  Future<Uint8List>? rendered;

  bool get valid => clean && block < damagedBlockiness;
  bool get dirty => valid && block >= dirtyBlockiness;
  double get score => (valid ? 1e12 : 0.0) + cleanScore(sharp, block);
}

/// [start, end) saniyeleri arasında seçilen karelerin durumu: (geçerli, bozuk, bulanık). Bozuk: bloklaşmış / kayıplı kare; bulanık: okunacak
/// yazı göstermeyen ya da sayfanın ortanca netliğinin çok altında kalan kare (Windows: frames.page_quality ile aynı).
(int, int, int) pageQuality(List<Shot> shots, double start, double end) {
  final page = [for (final s in shots) if (s.time >= start && s.time < end) s];
  final sharp = [for (final s in page) if (s.valid) s.sharp]..sort();
  final median = sharp.isEmpty ? 0.0 : sharp[sharp.length ~/ 2];
  final floor = emptySharpness > median * blurShare ? emptySharpness : median * blurShare;
  final damaged = page.where((s) => !s.valid).length;
  final blurry = page.where((s) => s.valid && s.sharp < floor).length;
  return (page.length - damaged - blurry, damaged, blurry);
}

/// Bir taramanın karelerini toplar: her 1/rate saniyelik dilimde en yüksek puanlı kare tutulur.
class ScanCollector {
  ScanCollector(this.seconds, {int rate = 2}) : rate = rate < 1 ? 1 : rate;

  /// Taramanın süresi (sayfa denetiminde kötü sayfa için uzatılabilir).
  double seconds;
  final int rate;
  double? start;
  final List<Shot> shots = [];
  int seen = 0; // ölçülen kare sayısı
  int damaged = 0; // geçersiz (bozuk) kare sayısı
  int _slot = -1;
  Shot? _best;
  Float32List? _prevSig;

  /// Dilimin kazanan karesi belli olunca çağrılır (iyileştirme ve kadraj ölçüsü arka planda başlar).
  void Function(Shot shot)? onClose;

  /// Bir kare ekler ([t]: saniye cinsinden saat). Tarama süresi dolduysa false döner.
  bool add(Uint8List jpeg, FrameMeasure m, double t, {bool clean = true}) {
    final begin = start ??= t;
    final rel = t - begin;
    if (rel >= seconds) return false;
    final prev = _prevSig;
    final still = prev == null || prev.length != m.sig.length || signatureDifference(prev, m.sig) <= stillDifference;
    _prevSig = m.sig;
    final shot = Shot(jpeg, rel, m.sharp, m.block, clean, m.sig, m.thumb, still: still);
    seen++;
    if (!shot.valid) damaged++;
    final slot = (rel * rate).floor();
    if (slot != _slot) {
      _close();
      _slot = slot;
    }
    final best = _best;
    if (best == null || shot.score > best.score) _best = shot;
    return true;
  }

  void _close() {
    final best = _best;
    if (best != null) {
      shots.add(best);
      onClose?.call(best);
    }
    _best = null;
  }

  /// Arka planda süren iyileştirmeler biter, iyileştirilmiş görüntüler yerine geçer.
  Future<void> settle() async {
    for (final shot in shots) {
      final r = shot.rendered;
      if (r == null) continue;
      try {
        shot.jpeg = await r;
      } catch (_) {}
      shot.rendered = null;
    }
  }

  double elapsed(double now) => start == null ? 0.0 : now - start!;

  List<Shot> finish() {
    _close();
    return shots;
  }
}

/// Fotoğraf iyileştirmeleri sırası: aynı anda en çok [limit] iş sürer (her iş ayrı isolate'te bir fotoğrafı çözüp işler ve onlarca MB
/// bellek tutar). Sınırsız olunca yavaş telefonda (iPhone 12 mini) iş, kameranın kare hızından yavaş biter; taramanın sonuna doğru
/// yüzlerce iş birikir, bellek dolar, program donar ve iOS kapatır. Biten iş fotoğrafın yerine geçer ([Shot.jpeg]).
/// Tarama bitince [settle] yalnız kullanılacak karelerin iyileştirmesini bekler (başlamamışsa başlatır); ötekiler hiç yapılmaz.
class RenderQueue {
  RenderQueue(this.limit, this._work);

  final int limit;
  final Future<Uint8List> Function(Uint8List jpeg) _work;
  final List<Shot> _queue = [];
  final Map<Shot, Completer<void>> _done = {};
  int _running = 0;

  /// Tarama bittiyse yalnız bu kümedekiler başlar (null: hepsi).
  Set<Shot>? _only;

  /// Başlamayı bekleyen iş sayısı.
  int get waiting => _queue.length;

  /// Süren iş sayısı.
  int get running => _running;

  void add(Shot shot) {
    if (_done.containsKey(shot)) return;
    _done[shot] = Completer<void>();
    _queue.add(shot);
    _pump();
  }

  void _pump() {
    while (_running < limit) {
      final only = _only;
      final i = only == null ? (_queue.isEmpty ? -1 : 0) : _queue.indexWhere(only.contains);
      if (i < 0) return;
      _start(_queue.removeAt(i));
    }
  }

  void _start(Shot shot) {
    _running++;
    final f = _work(shot.jpeg);
    shot.rendered = f;
    f.then<void>((jpeg) {
      shot.jpeg = jpeg;
    }, onError: (Object _) {}).whenComplete(() {
      shot.rendered = null;
      _running--;
      _done[shot]?.complete();
      _pump();
    });
  }

  /// [shots] iyileştirilmiş hâlleriyle hazır olur. Bundan sonra başka kare iyileştirilmez (sıradakiler atılır, yalnız istenenler yapılır).
  Future<void> settle(Iterable<Shot> shots) async {
    final need = {...shots};
    _only = {...?_only, ...need};
    _pump();
    for (final s in need) {
      await _done[s]?.future;
    }
  }

  /// Tarama bitti: sıradaki işler kendiliğinden başlamaz (yalnız [settle] ile istenenler yapılır).
  void hold() => _only ??= <Shot>{};

  /// Tarama durduruldu: başlamamış işler atılır.
  void drop() {
    for (final s in _queue) {
      _done.remove(s)?.complete();
    }
    _queue.clear();
  }
}

double _median(List<double> values) {
  if (values.isEmpty) return 0.0;
  final v = [...values]..sort();
  final mid = v.length ~/ 2;
  return v.length.isOdd ? v[mid] : (v[mid - 1] + v[mid]) / 2.0;
}

class ThinReport {
  int blurry = 0;
  int repeats = 0;
  int damaged = 0;
  int perSecond = 0;
  int moved = 0;
  int pages = 0;
}

/// Sınırlı azaltma: bozuk kare yakınında sağlamı varsa, çok bulanık kare iki yanında daha
/// neti varsa atılır; aynı görüntünün art arda kareleri en iyi [repeatKeep] tanesine iner.
List<Shot> thin(List<Shot> shots, ThinReport report) {
  if (shots.length <= 2) return [...shots];
  final kept = <Shot>[];
  for (final s in shots) {
    final near = shots.any((o) => !identical(o, s) && (o.time - s.time).abs() <= neighborSeconds && o.valid);
    if (!s.valid && near) {
      report.damaged++;
    } else {
      kept.add(s);
    }
  }
  final floor = _median([for (final s in kept) s.sharp]) * blurShare;
  final out = <Shot>[];
  for (final s in kept) {
    final before = kept.any((o) => o.time < s.time && s.time - o.time <= neighborSeconds && o.sharp >= floor);
    final after = kept.any((o) => o.time > s.time && o.time - s.time <= neighborSeconds && o.sharp >= floor);
    if (s.sharp < floor && before && after) {
      report.blurry++;
    } else {
      out.add(s);
    }
  }
  final result = <Shot>[];
  var run = <Shot>[];
  void flush() {
    if (run.length > repeatKeep) {
      final best = ([...run]..sort((a, b) => b.score.compareTo(a.score))).take(repeatKeep).toList()
        ..sort((a, b) => a.time.compareTo(b.time));
      report.repeats += run.length - best.length;
      result.addAll(best);
    } else {
      result.addAll(run);
    }
  }

  for (final s in out) {
    if (run.isNotEmpty && signatureDifference(run.last.sig, s.sig) >= repeatDifference) {
      flush();
      run = <Shot>[];
    }
    run.add(s);
  }
  flush();
  return result;
}

/// Tarama gönderilmeyecek kadar kötü mü: karelerin neredeyse hepsi bozuk ya da okunacak
/// yazı olmayacak kadar bulanık / boş. Dönüş: (kötü mü, boş ya da bozuk kare sayısı).
({bool bad, int empty}) unsendable(List<Shot> shots) {
  final empty = shots.where((s) => !s.valid || s.sharp < emptySharpness).length;
  return (bad: shots.length >= unsendableMin && empty >= unsendableShare * shots.length, empty: empty);
}

/// Yapay zekaya saniyede en çok [sent] kare gider: her dilimin en iyisi. Aynı dilimin öteki
/// karesi yalnız kamera hızlı kaydıysa (ortak alan [movedShare]'den az) ve sağlamsa o da gider.
List<Shot> perSecond(List<Shot> shots, int sent, ThinReport report) {
  final groups = <int, List<Shot>>{};
  for (final s in shots) {
    groups.putIfAbsent((s.time * sent + 1e-9).floor(), () => []).add(s);
  }
  final kept = <Shot>[];
  for (final key in groups.keys.toList()..sort()) {
    final group = groups[key]!;
    var best = group.first;
    for (final s in group) {
      if (s.score > best.score) best = s;
    }
    for (final s in group) {
      if (identical(s, best)) {
        kept.add(s);
        continue;
      }
      final share = s.valid ? sharedArea(s.thumb, best.thumb) : null;
      if (share != null && share < movedShare) {
        kept.add(s);
        report.moved++;
      }
    }
  }
  kept.sort((a, b) => a.time.compareTo(b.time));
  report.perSecond = shots.length - kept.length;
  return kept;
}

/// Sayfa etiketi: karenin çekildiği zaman aralığı ve zayıfsa nedeni (yapay zekaya ipucu).
String shotLabel(Shot shot, int rate, double floor) {
  final step = 1.0 / rate;
  final a = (shot.time * rate).floor() * step;
  var text = '${a.toStringAsFixed(1)}–${(a + step).toStringAsFixed(1)} sn'.replaceAll('.', ',');
  if (!shot.valid) {
    text += ' (bozuk kare)';
  } else if (shot.sharp < floor) {
    text += ' (bulanık kare)';
  }
  return text;
}

/// Gönderilecek kareler ve etiketleri. [sent]: saniyede en çok kaç kare gider (0: sınır yok);
/// azaltmadan ÖNCE uygulanır.
/// En iyi [count] karenin JPEG'leri, çekim sırasıyla (ortak paragraf çekimi için): önce bozuk olmayanlar, içlerinden en netler.
/// Ana ekrandaki "Son fotoğraf" için küçük resim (uzun kenar [side] piksel). Çözülemezse null.
Uint8List? thumbnailJpeg(Uint8List jpeg, {int side = 480, int quality = 80}) {
  final decoded = im.decodeImage(jpeg);
  if (decoded == null) return null;
  final img = decoded.width >= decoded.height
      ? (decoded.width > side ? im.copyResize(decoded, width: side) : decoded)
      : (decoded.height > side ? im.copyResize(decoded, height: side) : decoded);
  return Uint8List.fromList(im.encodeJpg(img, quality: quality));
}

/// En yüksek puanlı [count] kare (zaman sırasıyla).
List<Shot> bestShots(List<Shot> shots, int count) {
  final ranked = [...shots]..sort((a, b) => b.score.compareTo(a.score));
  return ranked.take(count < 1 ? 1 : count).toList()..sort((a, b) => a.time.compareTo(b.time));
}

List<Uint8List> bestJpegs(List<Shot> shots, int count) => [for (final x in bestShots(shots, count)) x.jpeg];

/// Taramanın zamanca eşit [count] diliminin her birinden en iyi kare, çekim sırasıyla (yerel model için): kamera sayfada kaydıysa
/// (önce üst, sonra alt yarı ya da önce bir sütun, sonra öbürü) her bölümün yazısı okunur; en net kareler hep aynı yerden olabilir.
/// Yarım çekilmiş ardışık kareler ocrJoin'de birleşir (Windows: spread_jpegs).
List<Uint8List> spreadJpegs(List<Shot> shots, int count) {
  final idx = [for (var i = 0; i < shots.length; i++) i]..sort((a, b) {
      final c = shots[a].time.compareTo(shots[b].time);
      return c != 0 ? c : a.compareTo(b);
    });
  final order = [for (final i in idx) shots[i]];
  final n = order.isEmpty ? 1 : (count < 1 ? 1 : (count > order.length ? order.length : count));
  final out = <Uint8List>[];
  for (var k = 0; k < n; k++) {
    final part = order.sublist(k * order.length ~/ n, (k + 1) * order.length ~/ n);
    if (part.isEmpty) continue;
    var best = part[0];
    for (final s in part.skip(1)) {
      if (s.score > best.score) best = s;
    }
    out.add(best.jpeg);
  }
  return out;
}

({List<Shot> shots, List<String> labels, ThinReport report}) selectShots(
  List<Shot> shots,
  int rate, {
  bool thinFrames = true,
  int sent = 0,
}) {
  final report = ThinReport();
  var list = shots;
  if (sent > 0 && rate > sent) list = perSecond(list, sent, report);
  final kept = thinFrames ? thin(list, report) : [...list];
  final floor = _median([for (final s in kept) s.sharp]) * blurShare;
  report.pages = kept.length;
  return (shots: kept, labels: [for (final s in kept) shotLabel(s, rate, floor)], report: report);
}


/// Sayfa denetimi (eski SeriesCollector.quality; Windows: frames.page_report): [start, end) saniyelerindeki karelerin durumu ve her karenin
/// sorunu ADIYLA. [looks]: yazı tanıma bakışları (zaman, eğim); karenin eğimi en yakın bakıştan alınır.
class PageReport {
  int valid = 0, damaged = 0, blurry = 0, dirty = 0, judged = 0;
  final Map<String, int> issues = {};
}

PageReport pageReport(List<Shot> shots, double start, double end, {List<(double, double?)> looks = const [], double tiltWindow = 0.6}) {
  final page = [for (final s in shots) if (s.time >= start && s.time < end) s];
  final sharp = [for (final s in page) if (s.valid) s.sharp]..sort();
  final median = sharp.isEmpty ? 0.0 : sharp[sharp.length ~/ 2];
  final floor = emptySharpness > median * blurShare ? emptySharpness : median * blurShare;
  final out = PageReport()..judged = page.length;
  for (final s in page) {
    bool unreadable;
    if (!s.valid) {
      out.damaged++;
      unreadable = false;
    } else if (s.sharp < floor) {
      out.blurry++;
      unreadable = true;
    } else {
      out.valid++;
      unreadable = false;
      if (s.dirty) out.dirty++;
    }
    double? tilt;
    var bestGap = double.infinity;
    for (final l in looks) {
      final gap = (l.$1 - s.time).abs();
      if (gap <= tiltWindow && gap < bestGap) {
        bestGap = gap;
        tilt = l.$2;
      }
    }
    final issue = gd.judgeShot(damaged: !s.valid, unreadable: unreadable, still: s.still, advice: s.valid ? s.advice : null, tilt: tilt);
    if (issue != null) out.issues[issue] = (out.issues[issue] ?? 0) + 1;
  }
  return out;
}

/// Bir karenin piksel ölçüsü (tam çözünürlükte; ayrı isolate'te hesaplanır): sayfa / yazı ölçüsü, bozukluk ve istenirse kâğıt kenarları.
class FrameView {
  FrameView(this.metrics, this.block, this.edges, this.width, this.height);
  final gd.PageMetrics? metrics;
  final double block;
  final gd.PageEdges? edges;
  final int width, height;

  static FrameView? ofJpeg(Uint8List jpeg, {String orientation = 'normal', bool edges = false}) {
    final g = GrayImage.fromJpeg(jpeg, maxSide: 4096);
    if (g == null) return null;
    final block = blockiness(g, skipTop: (g.height * 0.05).round());
    final metrics = gd.analyzeGray(g.data, g.width, g.height, orientation: orientation);
    final e = edges && metrics != null && metrics.hasText ? gd.detectEdges(g.data, g.width, g.height, orientation: orientation) : null;
    return FrameView(metrics, block, e, g.width, g.height);
  }
}
