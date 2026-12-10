/// Sesle konumlandırma: eski iPhone Sesli Kontrol'ün piksel çözümlemesi (Guidance.swift, DocumentGate, PageEdges, ShotIssue, MotionTracker,
/// CaptureDiagnosis). Windows programındaki sk/guidance.py ile AYNI hesap; özdeşlik test/kamera_zeka_test.dart ile denetlenir.
/// Ölçüm düzlemi: 2x2 küçültülmüş parlaklık (1080p için 960x540), 8 piksellik hücreler; üstteki %7,5 (kameranın saat yazısı) ölçüme girmez.
library;

import 'dart:math' as math;
import 'dart:typed_data';

const int cell = 8;
const double skipTop = 0.075;
const int gutterMin = 2;
const int columnMinWidth = 8;
const int columnMinCells = 30;

const List<String> orientations = ['normal', 'right90', 'left90', 'rotate180'];
const Map<String, String> orientationTitles = {'normal': 'Normal', 'right90': '90° sağa', 'left90': '90° sola', 'rotate180': '180°'};
const Map<String, int> quarterTurns = {'normal': 0, 'right90': 1, 'rotate180': 2, 'left90': 3};
const Map<String, String> oppositeOrientation = {'normal': 'rotate180', 'rotate180': 'normal', 'right90': 'left90', 'left90': 'right90'};

int turnBetween(String base, String detected) => ((quarterTurns[base]! - quarterTurns[detected]!) % 4 + 4) % 4;

/// Parlaklık düzlemi (satır satır).
class Luma {
  Luma(this.px, this.w, this.h);
  final Float64List px;
  final int w;
  final int h;
  double at(int x, int y) => px[y * w + x];
}

// =============================================================================== temel işlemler
/// 2x2 ortalama (değerler 0,25'in katı: kayan noktada tam).
Luma? binnedLuma(Uint8List gray, int width, int height) {
  final w2 = width ~/ 2, h2 = height ~/ 2;
  if (w2 < 8 || h2 < 8) return null;
  final out = Float64List(w2 * h2);
  for (var y = 0; y < h2; y++) {
    final r0 = 2 * y * width, r1 = r0 + width;
    for (var x = 0; x < w2; x++) {
      out[y * w2 + x] = (gray[r0 + 2 * x] + gray[r0 + 2 * x + 1] + gray[r1 + 2 * x] + gray[r1 + 2 * x + 1]) * 0.25;
    }
  }
  return Luma(out, w2, h2);
}

/// Görüntüyü yazının okunacağı yöne çevirir; saat bandı atılır.
Luma reorient(Luma l, String orientation) {
  if (orientation == 'normal') return l;
  final top = math.min((l.h * skipTop).toInt(), l.h - 1);
  final h = l.h - top, w = l.w;
  final src = l.px;
  if (orientation == 'right90') {
    final out = Float64List(w * h); // yeni genişlik h, yükseklik w
    for (var y = 0; y < h; y++) {
      final row = (y + top) * w;
      final xd = h - 1 - y;
      for (var x = 0; x < w; x++) {
        out[x * h + xd] = src[row + x];
      }
    }
    return Luma(out, h, w);
  }
  if (orientation == 'left90') {
    final out = Float64List(w * h);
    for (var y = 0; y < h; y++) {
      final row = (y + top) * w;
      for (var x = 0; x < w; x++) {
        out[(w - 1 - x) * h + y] = src[row + x];
      }
    }
    return Luma(out, h, w);
  }
  final out = Float64List(w * h);
  for (var y = 0; y < h; y++) {
    final row = (y + top) * w;
    final rowD = (h - 1 - y) * w;
    for (var x = 0; x < w; x++) {
      out[rowD + (w - 1 - x)] = src[row + x];
    }
  }
  return Luma(out, w, h);
}

/// Kutu bulanıklığı (kenar yinelenir). Toplam bir kez bölünür: Windows sürümüyle bit bit aynı sonuç.
Float64List boxBlur(Float64List src, int w, int h, int r) {
  if (w < 2 || h < 2 || r < 1) return src;
  final tmp = Float64List(w * h);
  for (var y = 0; y < h; y++) {
    final row = y * w;
    var sum = 0.0;
    for (var k = -r; k <= r; k++) {
      sum += src[row + _ci(k, 0, w - 1)];
    }
    tmp[row] = sum;
    for (var x = 1; x < w; x++) {
      sum += src[row + math.min(x + r, w - 1)] - src[row + math.max(x - 1 - r, 0)];
      tmp[row + x] = sum;
    }
  }
  final out = Float64List(w * h);
  final col = Float64List(w);
  for (var k = -r; k <= r; k++) {
    final yy = _ci(k, 0, h - 1) * w;
    for (var x = 0; x < w; x++) {
      col[x] += tmp[yy + x];
    }
  }
  final div = ((2 * r + 1) * (2 * r + 1)).toDouble();
  for (var x = 0; x < w; x++) {
    out[x] = col[x] / div;
  }
  for (var y = 1; y < h; y++) {
    final add = math.min(y + r, h - 1) * w;
    final sub = math.max(y - 1 - r, 0) * w;
    final base = y * w;
    for (var x = 0; x < w; x++) {
      col[x] += tmp[add + x] - tmp[sub + x];
      out[base + x] = col[x] / div;
    }
  }
  return out;
}

/// İkili kapama (önce genişletme, sonra aşındırma; dışarı taşan komşu sayılmaz).
List<bool> closeMask(List<bool> src, int gw, int gh, int r) {
  List<bool> pass(List<bool> a, bool horizontal, bool erode) {
    final out = List<bool>.filled(a.length, false);
    for (var y = 0; y < gh; y++) {
      for (var x = 0; x < gw; x++) {
        var result = erode;
        for (var k = -r; k <= r; k++) {
          final xx = horizontal ? x + k : x;
          final yy = horizontal ? y : y + k;
          if (xx < 0 || xx >= gw || yy < 0 || yy >= gh) continue;
          final v = a[yy * gw + xx];
          if (erode) {
            if (!v) {
              result = false;
              break;
            }
          } else if (v) {
            result = true;
            break;
          }
        }
        out[y * gw + x] = result;
      }
    }
    return out;
  }

  var d = pass(src, true, false);
  d = pass(d, false, false);
  var e = pass(d, true, true);
  e = pass(e, false, true);
  return e;
}

/// Bağlantılı bölgeler: etiket (0 = boş, bölgeler 1'den), boyut ve kutu (x0, y0, x1, y1).
class Labels {
  Labels(this.label, this.sizes, this.boxes);
  final Int32List label;
  final List<int> sizes; // [0] kullanılmaz
  final List<List<int>> boxes; // [0] kullanılmaz
}

Labels labelMask(List<bool> mask, int w, int h, int connectivity) {
  final label = Int32List(w * h);
  final sizes = <int>[0];
  final boxes = <List<int>>[<int>[]];
  final stack = Int32List(w * h);
  var next = 0;
  for (var start = 0; start < w * h; start++) {
    if (!mask[start] || label[start] != 0) continue;
    next++;
    label[start] = next;
    var top = 0;
    stack[top++] = start;
    var size = 0;
    var x0 = start % w, x1 = x0, y0 = start ~/ w, y1 = y0;
    while (top > 0) {
      final i = stack[--top];
      size++;
      final x = i % w, y = i ~/ w;
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      if (y > y1) y1 = y;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          if (dx == 0 && dy == 0) continue;
          if (connectivity == 4 && dx != 0 && dy != 0) continue;
          final nx = x + dx, ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
          final j = ny * w + nx;
          if (mask[j] && label[j] == 0) {
            label[j] = next;
            stack[top++] = j;
          }
        }
      }
    }
    sizes.add(size);
    boxes.add([x0, y0, x1, y1]);
  }
  return Labels(label, sizes, boxes);
}

/// Yazı netliği: ince ayrıntının (r=1) kaba ayrıntıya (r=1→3) oranı.
double regionSharpness(Luma l, int px0, int px1, int py0, int py1) {
  final rw = px1 - px0, rh = py1 - py0;
  if (rw < 16 || rh < 16) return 0;
  final region = Float64List(rw * rh);
  for (var y = 0; y < rh; y++) {
    final src = (py0 + y) * l.w + px0;
    for (var x = 0; x < rw; x++) {
      region[y * rw + x] = l.px[src + x];
    }
  }
  final b1 = boxBlur(region, rw, rh, 1);
  final b2 = boxBlur(region, rw, rh, 3);
  var e1 = 0.0, e2 = 0.0;
  for (var i = 0; i < rw * rh; i++) {
    e1 += (region[i] - b1[i]).abs();
    e2 += (b1[i] - b2[i]).abs();
  }
  return e1 / (e2 + 1e-6 * rw * rh);
}

// =============================================================================== sayfa ölçüsü
class ColumnBox {
  ColumnBox(this.x0, this.x1, this.y0, this.y1, this.cells, this.sharp);
  final double x0, x1, y0, y1;
  final int cells;
  double sharp;
  double get center => (x0 + x1) / 2;
}

class PageMetrics {
  bool hasPage = false;
  bool hasText = false;
  double x0 = 0, x1 = 0, y0 = 0, y1 = 0;
  int cells = 0;
  double sharp = 0;
  double paper = 0;
  List<ColumnBox> columns = [];
  double glare = 0;
  int glyphs = -1;
  double glyphShare = 1.0;
  PageEdges? edges;
  bool damaged = false;

  String get summary {
    if (!hasText) return hasPage ? 'sayfa var, yazı seçilemiyor' : 'yazı bulunamadı';
    String pct(double v) => '${(v * 100).round()}';
    var s = 'yazı x %${pct(x0)}–${pct(x1)} · y %${pct(y0)}–${pct(y1)} · netlik ${sharp.toStringAsFixed(2)} · bölüm ${columns.length}';
    if (edges != null) s += ' · sayfa ${edges!.summary}';
    return s;
  }
}

double _percentile(List<int> hist, int total, double q) {
  var cum = 0;
  for (var t = 0; t < 256; t++) {
    cum += hist[t];
    if (cum / total >= q) return t.toDouble();
  }
  return 255;
}

int _clampByte(double v) {
  final i = v.toInt();
  return i < 0 ? 0 : (i > 255 ? 255 : i);
}

class _PageState {
  _PageState(this.gw, this.gh, this.r0, this.top, this.p90, this.range, this.mean, this.threshold, this.keep);
  final int gw, gh, r0, top;
  final double p90, range, threshold;
  final Float64List mean;
  final List<bool> keep;
}

(PageMetrics, _PageState?) _page(Luma l, double band) {
  final m = PageMetrics();
  final w = l.w, h = l.h, px = l.px;
  final top = (h * band).toInt();
  final hist = List<int>.filled(256, 0);
  for (var i = top * w; i < w * h; i++) {
    hist[_clampByte(px[i])]++;
  }
  final total = (h - top) * w;
  final p90 = _percentile(hist, total, 0.90);
  final p5 = _percentile(hist, total, 0.05);
  final range = p90 - p5;
  m.paper = p90;
  if (p90 < 90 || range < 40) return (m, null);
  final gw = w ~/ cell, gh = h ~/ cell;
  final r0 = (top / cell).ceil();
  final mean = Float64List(gw * gh);
  for (var cy = 0; cy < gh; cy++) {
    for (var cx = 0; cx < gw; cx++) {
      var sum = 0.0;
      for (var y = 0; y < cell; y++) {
        final o = (cy * cell + y) * w + cx * cell;
        for (var x = 0; x < cell; x++) {
          sum += px[o + x];
        }
      }
      mean[cy * gw + cx] = sum / (cell * cell);
    }
  }
  final h2 = List<double>.filled(256, 0);
  var tot = 0.0, sumAll = 0.0;
  for (var i = r0 * gw; i < gh * gw; i++) {
    final c = _clampByte(mean[i]);
    h2[c] += 1;
    tot += 1;
    sumAll += c;
  }
  if (tot < 10) return (m, null);
  var wb = 0.0, sb = 0.0, best = -1.0;
  var thr = 0;
  for (var t = 0; t < 256; t++) {
    wb += h2[t];
    sb += h2[t] * t;
    if (wb == 0 || wb == tot) continue;
    final wf = tot - wb;
    final mb = sb / wb;
    final mf = (sumAll - sb) / wf;
    final v = wb * wf * (mb - mf) * (mb - mf);
    if (v > best) {
      best = v;
      thr = t;
    }
  }
  final threshold = math.max(thr.toDouble(), 0.45 * p90);
  var page = List<bool>.filled(gw * gh, false);
  for (var cy = r0; cy < gh; cy++) {
    for (var cx = 0; cx < gw; cx++) {
      if (mean[cy * gw + cx] > threshold) page[cy * gw + cx] = true;
    }
  }
  page = closeMask(page, gw, gh, 2);
  for (var i = 0; i < math.min(r0 * gw, page.length); i++) {
    page[i] = false;
  }
  final lab = labelMask(page, gw, gh, 4);
  var bestSize = 0;
  for (var i = 1; i < lab.sizes.length; i++) {
    if (lab.sizes[i] > bestSize) bestSize = lab.sizes[i];
  }
  if (bestSize == 0) return (m, null);
  final keepLabel = List<bool>.filled(lab.sizes.length, false);
  var keptSize = 0;
  for (var i = 1; i < lab.sizes.length; i++) {
    if (lab.sizes[i] >= 0.3 * bestSize) {
      keepLabel[i] = true;
      keptSize += lab.sizes[i];
    }
  }
  m.hasPage = keptSize / (gw * gh) > 0.12;
  final keep = List<bool>.generate(gw * gh, (i) => keepLabel[lab.label[i]]);
  return (m, _PageState(gw, gh, r0, top, p90, range, mean, threshold, keep));
}

/// Ölçüm düzleminde sayfa ve yazı ölçüsü (eski GuidanceAnalyzer.analyze).
PageMetrics analyzeLuma(Luma l, {double band = skipTop}) {
  if (l.w < 64 || l.h < 64) return PageMetrics();
  final (m, st) = _page(l, band);
  if (st == null) return m;
  final w = l.w, h = l.h, px = l.px;
  final gw = st.gw, gh = st.gh, r0 = st.r0;
  final eroded = List<bool>.filled(gw * gh, false);
  for (var cy = r0; cy < gh; cy++) {
    for (var cx = 0; cx < gw; cx++) {
      var all = true;
      for (var dy = -2; dy <= 2 && all; dy++) {
        final yy = _ci(cy + dy, 0, gh - 1);
        for (var dx = -2; dx <= 2; dx++) {
          final xx = _ci(cx + dx, 0, gw - 1);
          if (!st.keep[yy * gw + xx]) {
            all = false;
            break;
          }
        }
      }
      eroded[cy * gw + cx] = all;
    }
  }
  final loc = boxBlur(px, w, h, 7);
  final edgeCell = List<bool>.filled(gw * gh, false);
  final inkCount = Int32List(gw * gh);
  final ink = Uint8List(w * h);
  final edgeLimit = 0.55 * st.range;
  final inkAbs = 0.62 * st.p90;
  for (var y = 0; y < gh * cell; y++) {
    final cy = y ~/ cell;
    final row = y * w;
    for (var x = 0; x < gw * cell; x++) {
      final ci = cy * gw + x ~/ cell;
      final i = row + x;
      final v = px[i];
      if (v < loc[i] - 35 && v < inkAbs) {
        inkCount[ci]++;
        ink[i] = 1;
      }
      if (!edgeCell[ci]) {
        var strong = false;
        if (x >= 8 && x < w - 8 && (loc[i + 8] - loc[i - 8]).abs() > edgeLimit) strong = true;
        if (!strong && y >= 8 && y < h - 8 && (loc[i + 8 * w] - loc[i - 8 * w]).abs() > edgeLimit) strong = true;
        if (strong) edgeCell[ci] = true;
      }
    }
  }
  bool textlike(int i) {
    final d = inkCount[i] / (cell * cell);
    return d > 0.04 && d < 0.85;
  }

  final textCell = List<bool>.generate(gw * gh, (i) => eroded[i] && !edgeCell[i] && textlike(i));
  final kept = List<bool>.filled(gw * gh, false);
  var cells = 0;
  for (var cy = r0; cy < gh; cy++) {
    for (var cx = 0; cx < gw; cx++) {
      if (!textCell[cy * gw + cx]) continue;
      var n = 0;
      for (var dx = -3; dx <= 3; dx++) {
        if (dx == 0) continue;
        final xx = cx + dx;
        if (xx >= 0 && xx < gw && textCell[cy * gw + xx]) n++;
      }
      if (n >= 2) {
        kept[cy * gw + cx] = true;
        cells++;
      }
    }
  }
  for (var cy = r0; cy < gh; cy++) {
    var first = -1, last = -1, n = 0;
    for (var cx = 0; cx < gw; cx++) {
      if (!kept[cy * gw + cx]) continue;
      if (first < 0) first = cx;
      last = cx;
      n++;
    }
    if (n < 3) continue;
    for (final (step, start) in [(-1, first), (1, last)]) {
      var x = start, gap = 0;
      while (true) {
        final nx = x + step;
        if (nx < 0 || nx >= gw) break;
        final i = cy * gw + nx;
        if (textlike(i) && !edgeCell[i]) {
          if (!kept[i]) {
            kept[i] = true;
            cells++;
          }
          gap = 0;
        } else {
          gap++;
          if (gap > 1) break;
        }
        x = nx;
      }
    }
  }
  m.cells = cells;
  if (cells < 12) return m;
  var firstRow = -1, lastRow = -1, firstCol = 1 << 30, lastCol = -1;
  for (var cy = 0; cy < gh; cy++) {
    var count = 0;
    for (var cx = 0; cx < gw; cx++) {
      if (!kept[cy * gw + cx]) continue;
      count++;
      if (cx < firstCol) firstCol = cx;
      if (cx > lastCol) lastCol = cx;
    }
    if (count >= 2) {
      if (firstRow < 0) firstRow = cy;
      lastRow = cy;
    }
  }
  if (firstRow < 0 || lastCol < 0) return m;
  final px0 = firstCol * cell, px1 = (lastCol + 1) * cell, py0 = firstRow * cell, py1 = (lastRow + 1) * cell;
  m.hasText = true;
  final (glyphs, share) = glyphStats(ink, kept, gw, gh, w);
  m.glyphs = glyphs;
  m.glyphShare = share;
  m.glare = glareFraction(st.mean, kept, eroded, gw, gh, firstRow, lastRow + 1, firstCol, lastCol + 1);
  m.x0 = px0 / w;
  m.x1 = px1 / w;
  m.y0 = py0 / h;
  m.y1 = py1 / h;
  m.columns = findColumns(kept, gw, gh, r0, l);
  m.sharp = m.columns.length == 1 ? m.columns[0].sharp : regionSharpness(l, px0, px1, py0, py1);
  return m;
}

(int, double) glyphStats(Uint8List ink, List<bool> kept, int gw, int gh, int width) {
  final lw = gw * cell, lh = gh * cell;
  final mask = List<bool>.filled(lw * lh, false);
  for (var y = 0; y < lh; y++) {
    for (var x = 0; x < lw; x++) {
      mask[y * lw + x] = ink[y * width + x] == 1 && kept[(y ~/ cell) * gw + x ~/ cell];
    }
  }
  final lab = labelMask(mask, lw, lh, 8);
  var total = 0, compact = 0, count = 0;
  for (var i = 1; i < lab.sizes.length; i++) {
    final area = lab.sizes[i];
    final b = lab.boxes[i];
    total += area;
    if (area >= 3 && b[2] - b[0] + 1 <= 60 && b[3] - b[1] + 1 <= 60 && area <= 1800) {
      compact += area;
      count++;
    }
  }
  return (count, total > 0 ? compact / total : 0.0);
}

double glareFraction(Float64List mean, List<bool> kept, List<bool> eroded, int gw, int gh, int rLo, int rHi, int cLo, int cHi) {
  if (rHi - rLo < 4 || cHi - cLo < 4) return 0;
  final er0 = math.max(0, rLo - 8), er1 = math.min(gh, rHi + 8);
  final ec0 = math.max(0, cLo - 8), ec1 = math.min(gw, cHi + 8);
  final bw = ec1 - ec0, bh = er1 - er0;
  if (bw <= 0 || bh <= 0) return 0;
  final boxCells = (rHi - rLo) * (cHi - cLo);
  final blown = List<bool>.filled(bw * bh, false);
  for (var y = 0; y < bh; y++) {
    for (var x = 0; x < bw; x++) {
      final i = (er0 + y) * gw + ec0 + x;
      blown[y * bw + x] = mean[i] >= 250 && !kept[i] && eroded[i];
    }
  }
  final lab = labelMask(blown, bw, bh, 4);
  if (lab.sizes.length <= 1) return 0;
  final inside = List<int>.filled(lab.sizes.length, 0);
  for (var y = rLo - er0; y < rHi - er0; y++) {
    for (var x = cLo - ec0; x < cHi - ec0; x++) {
      inside[lab.label[y * bw + x]]++;
    }
  }
  var best = 0;
  for (var i = 1; i < lab.sizes.length; i++) {
    final area = lab.sizes[i];
    final b = lab.boxes[i];
    final w = b[2] - b[0] + 1, h = b[3] - b[1] + 1;
    if (area >= 12 && w >= 3 && h >= 3 && area >= 0.04 * boxCells && area >= 0.45 * (w * h) && inside[i] >= 0.25 * area) {
      best = math.max(best, area);
    }
  }
  return best / boxCells;
}

List<ColumnBox> findColumns(List<bool> kept, int gw, int gh, int r0, Luma l) {
  final cnt = List<int>.filled(gw, 0);
  for (var cy = r0; cy < gh; cy++) {
    for (var cx = 0; cx < gw; cx++) {
      if (kept[cy * gw + cx]) cnt[cx]++;
    }
  }
  final positives = [for (final c in cnt) if (c > 0) c]..sort();
  if (positives.isEmpty) return [];
  final valley = 0.25 * positives[positives.length ~/ 2];
  final runs = <List<int>>[];
  var cx = 0;
  while (cx < gw) {
    if (cnt[cx] > valley) {
      final start = cx;
      while (cx < gw && cnt[cx] > valley) {
        cx++;
      }
      runs.add([start, cx - 1]);
    } else {
      cx++;
    }
  }
  final merged = <List<int>>[];
  for (final r in runs) {
    if (merged.isNotEmpty && r[0] - merged.last[1] - 1 < gutterMin) {
      merged.last[1] = r[1];
    } else {
      merged.add([r[0], r[1]]);
    }
  }
  final out = <ColumnBox>[];
  for (final r in merged) {
    final s = r[0], e = r[1];
    if (e - s + 1 < columnMinWidth) continue;
    var n = 0, xs0 = 1 << 30, xs1 = -1;
    for (var x = s; x <= e; x++) {
      n += cnt[x];
      if (cnt[x] >= 2) {
        xs0 = math.min(xs0, x);
        xs1 = math.max(xs1, x);
      }
    }
    if (n < columnMinCells || xs1 < 0) continue;
    var ry0 = -1, ry1 = -1;
    for (var cy = r0; cy < gh; cy++) {
      var c = 0;
      for (var x = s; x <= e; x++) {
        if (kept[cy * gw + x]) c++;
      }
      if (c >= 2) {
        if (ry0 < 0) ry0 = cy;
        ry1 = cy;
      }
    }
    if (ry0 < 0) continue;
    final b = ColumnBox(xs0 * cell / l.w, (xs1 + 1) * cell / l.w, ry0 * cell / l.h, (ry1 + 1) * cell / l.h, n, 0);
    b.sharp = regionSharpness(l, xs0 * cell, (xs1 + 1) * cell, ry0 * cell, (ry1 + 1) * cell);
    out.add(b);
  }
  return out;
}

/// Tam boy gri kareden ölçü.
PageMetrics? analyzeGray(Uint8List gray, int width, int height, {String orientation = 'normal'}) {
  final l = binnedLuma(gray, width, height);
  if (l == null) return null;
  if (orientation == 'normal') return analyzeLuma(l);
  return analyzeLuma(reorient(l, orientation), band: 0);
}

// =============================================================================== belge kapısı
const int docMinCells = 30, docMinGlyphs = 10;
const double docMinGlyphShare = 0.25;

String documentVerdict(PageMetrics m) {
  if (!m.hasText) return m.hasPage ? 'no_text' : 'no_page';
  if (m.cells < docMinCells) return 'no_text';
  if (m.glyphs >= 0 && (m.glyphs < docMinGlyphs || m.glyphShare < docMinGlyphShare)) return 'not_text_like';
  return 'document';
}

// =============================================================================== kâğıt kenarları
const double cutGap = 0.012, clearGap = 0.035, edgeMinConfidence = 0.7, edgeMinArea = 0.15;
const List<String> sides = ['left', 'right', 'top', 'bottom'];
const Map<String, String> sideWords = {'left': 'sol', 'right': 'sağ', 'top': 'üst', 'bottom': 'alt'};

Map<String, double> bandInsets(String orientation, {double fraction = skipTop}) {
  final ins = {'left': 0.0, 'right': 0.0, 'top': 0.0, 'bottom': 0.0};
  ins[{'normal': 'top', 'right90': 'right', 'left90': 'left', 'rotate180': 'bottom'}[orientation]!] = fraction;
  return ins;
}

class PageEdges {
  PageEdges(this.points, this.confidence, [Map<String, double>? insets])
      : insets = insets ?? {'left': 0.0, 'right': 0.0, 'top': 0.0, 'bottom': 0.0};
  final List<(double, double)> points;
  final double confidence;
  final Map<String, double> insets;

  double gap(String side) {
    final xs = [for (final p in points) p.$1], ys = [for (final p in points) p.$2];
    switch (side) {
      case 'left':
        return (xs.isEmpty ? 0.0 : xs.reduce(math.min)) - insets['left']!;
      case 'right':
        return 1 - (xs.isEmpty ? 1.0 : xs.reduce(math.max)) - insets['right']!;
      case 'top':
        return (ys.isEmpty ? 0.0 : ys.reduce(math.min)) - insets['top']!;
      default:
        return 1 - (ys.isEmpty ? 1.0 : ys.reduce(math.max)) - insets['bottom']!;
    }
  }

  String state(String side) {
    final g = gap(side);
    if (g < cutGap) return 'cut';
    return g >= clearGap ? 'clear' : 'unclear';
  }

  List<String> get cutSides => [for (final s in sides) if (state(s) == 'cut') s];
  bool get allClear => sides.every((s) => state(s) == 'clear');

  double get area {
    if (points.length != 4) return 0;
    var total = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = points[i], b = points[(i + 1) % 4];
      total += a.$1 * b.$2 - b.$1 * a.$2;
    }
    return total.abs() / 2;
  }

  bool get isReliable => points.length == 4 && confidence >= edgeMinConfidence && area >= edgeMinArea;

  (double, double, double, double) inFrame(double x0, double x1, double y0, double y1) {
    final width = 1 - insets['left']! - insets['right']!;
    final height = 1 - insets['bottom']!;
    return (insets['left']! + x0 * width, insets['left']! + x1 * width, y0 * height, y1 * height);
  }

  bool surrounds(double x0, double x1, double y0, double y1, double margin) {
    if (points.isEmpty) return false;
    final xs = [for (final p in points) p.$1], ys = [for (final p in points) p.$2];
    return xs.reduce(math.min) <= x0 - margin &&
        xs.reduce(math.max) >= x1 + margin &&
        ys.reduce(math.min) <= y0 - margin &&
        ys.reduce(math.max) >= y1 + margin;
  }

  String get summary {
    if (allClear) return 'dört kenarı görünüyor';
    final cut = cutSides;
    if (cut.isEmpty) return 'kenarı belirsiz';
    return 'kesik kenar: ${cut.map((s) => sideWords[s]).join(', ')}';
  }
}

/// Kâğıdın dörtgeni (ölçüm düzlemi oranı) ve güveni; bulunamazsa null (Windows: guidance.page_quad ile aynı hesap).
(List<(double, double)>, double)? pageQuad(Luma l, {double band = skipTop}) {
  if (l.w < 64 || l.h < 64) return null;
  final (_, st) = _page(l, band);
  if (st == null) return null;
  final gw = st.gw, gh = st.gh, keep = st.keep;
  if (!keep.contains(true)) return null;
  final grow = List<bool>.from(keep);
  for (var y = 0; y < gh; y++) {
    for (var x = 0; x < gw; x++) {
      if (!keep[y * gw + x]) continue;
      if (x > 0) grow[y * gw + x - 1] = true;
      if (x < gw - 1) grow[y * gw + x + 1] = true;
    }
  }
  final g2 = List<bool>.from(grow);
  for (var y = 0; y < gh; y++) {
    for (var x = 0; x < gw; x++) {
      if (!grow[y * gw + x]) continue;
      if (y > 0) g2[(y - 1) * gw + x] = true;
      if (y < gh - 1) g2[(y + 1) * gw + x] = true;
    }
  }
  final w2 = (gw * cell) ~/ 2, h2 = (gh * cell) ~/ 2;
  final topRows = (st.top / 2.0).ceil();
  const half = cell ~/ 2;
  var count = 0;
  int? iS, iD, aS, aD; // argmin(u+v), argmax(u-v), argmax(u+v), argmin(u-v): piksel sırası
  double bS = 0, bD = 0, cS = 0, cD = 0;
  final xs = <int>[], ys = <int>[];
  for (var y = topRows; y < h2; y++) {
    for (var x = 0; x < w2; x++) {
      if (!g2[(y ~/ half) * gw + x ~/ half]) continue;
      final o = 2 * y * l.w + 2 * x;
      final v = (l.px[o] + l.px[o + 1] + l.px[o + l.w] + l.px[o + l.w + 1]) * 0.25;
      if (!(v > st.threshold)) continue;
      final u = (2.0 * x + 1.0) / l.w, vv = (2.0 * y + 1.0) / l.h;
      final s = u + vv, d = u - vv;
      final k = xs.length;
      xs.add(x);
      ys.add(y);
      if (iS == null || s < bS) {
        iS = k;
        bS = s;
      }
      if (iD == null || d > bD) {
        iD = k;
        bD = d;
      }
      if (aS == null || s > cS) {
        aS = k;
        cS = s;
      }
      if (aD == null || d < cD) {
        aD = k;
        cD = d;
      }
      count++;
    }
  }
  if (count < 16) return null;
  final pts = <(double, double)>[];
  for (final i in [iS!, iD!, aS!, aD!]) {
    final x = xs[i] == 0 ? 0.0 : (xs[i] == w2 - 1 ? 1.0 : (2.0 * xs[i] + 1.0) / l.w);
    final y = ys[i] == 0 ? 0.0 : (ys[i] == h2 - 1 ? 1.0 : (2.0 * ys[i] + 1.0) / l.h);
    pts.add((x, y));
  }
  final quad = PageEdges(pts, 1).area;
  if (quad <= 1e-9) return null;
  final paper = keep.where((v) => v).length / (gw * gh);
  return (pts, math.min(1.0, paper / quad));
}

PageEdges? detectEdges(Uint8List gray, int width, int height, {String orientation = 'normal'}) {
  final l = binnedLuma(gray, width, height);
  if (l == null) return null;
  final found = orientation == 'normal' ? pageQuad(l) : pageQuad(reorient(l, orientation), band: 0);
  if (found == null) return null;
  var (pts, conf) = found;
  final ins = bandInsets(orientation);
  if (orientation != 'normal') {
    final width0 = 1 - ins['left']! - ins['right']!, height0 = 1 - ins['bottom']!;
    pts = [for (final p in pts) (ins['left']! + p.$1 * width0, p.$2 * height0)];
  }
  return PageEdges(pts, conf, ins);
}

class PageEdgeTracker {
  static const double fastGap = 0.6, slowGap = 3.0;
  PageEdges? current;
  double _last = -1000;
  int _calm = 0;
  bool _ran = false;

  void reset() {
    current = null;
    _last = -1000;
    _calm = 0;
    _ran = false;
  }

  bool due(double t) => t - _last >= (_calm >= 2 ? slowGap : fastGap);

  void ingest(PageEdges? edges, double t) {
    if (_ran && _same(edges, current)) {
      _calm++;
    } else {
      _calm = 0;
    }
    current = edges;
    _last = t;
    _ran = true;
  }

  static bool _same(PageEdges? a, PageEdges? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return sides.every((s) => a.state(s) == b.state(s));
  }
}

// =============================================================================== öneri
class GuidanceConfig {
  double edgeMargin = 0.02;
  double oppositeMargin = 0.05;
  double minFill = 0.55;
  int minCellsForCloser = 100;
  int stableEvaluations = 3;
  double speakGap = 2.5;
  double repeatGap = 6;
  int maxRepeats = 4;
  double stillNeeded = 0.45;
  double glareLimit = 0.04;
  int glareWarnings = 2;
  double closerTarget = 0.70;
  double closerMaxScale = 1.6;
  double closerBigScale = 1.35;
  double predictMargin = 0.01;
  double topBand = skipTop;
  double slightShift = 0.05;
  double bigShift = 0.14;
  double trendStep = 0.03;
  double trendScaleStep = 0.08;
  double trendWindow = 15;
  double trendRebase = 4;
}

const List<double> sharpFloors = [0.30, 0.45, 0.60];

/// Ayarlardan ölçü eşikleri: (config, netlik tabanı).
(GuidanceConfig, double) configFor({required bool glare, required int sharpness, String orientation = 'normal'}) {
  final c = GuidanceConfig()
    ..topBand = orientation == 'normal' ? skipTop : 0.0
    ..glareLimit = glare ? 0.04 : 2.0;
  return (c, sharpFloors[_ci(sharpness, 0, 2)]);
}

const List<String> moves = ['move_left', 'move_right', 'move_up', 'move_down'];
const Map<String, String> directionWords = {'move_left': 'sola', 'move_right': 'sağa', 'move_up': 'yukarı', 'move_down': 'aşağı'};
const Map<String, String> oppositeAdvice = {
  'move_left': 'move_right',
  'move_right': 'move_left',
  'move_up': 'move_down',
  'move_down': 'move_up',
  'closer': 'farther',
  'farther': 'closer',
};

bool isMove(String a) => moves.contains(a);
bool isCorrection(String a) => isMove(a) || a == 'closer' || a == 'farther';
bool isHorizontal(String a) => a == 'move_left' || a == 'move_right';

class GuidanceDecision {
  GuidanceDecision(this.advice, {this.fill = 0, this.scale = 1, this.shift = 0});
  String advice;
  final double fill, scale, shift;
  @override
  String toString() => 'GuidanceDecision($advice, fill=${fill.toStringAsFixed(3)}, scale=${scale.toStringAsFixed(3)}, shift=${shift.toStringAsFixed(3)})';
}

String amountWord(double shift, [GuidanceConfig? c]) {
  final cc = c ?? GuidanceConfig();
  if (shift < cc.slightShift) return 'azıcık';
  if (shift < cc.bigShift) return 'biraz';
  return 'epey';
}

(String, double)? recentre(double x0, double x1, double y0, double y1, double s, GuidanceConfig c) {
  final need = c.edgeMargin + c.predictMargin;
  double grow(double v) => 0.5 + s * (v - 0.5);
  final after = [('move_left', grow(x0)), ('move_right', 1 - grow(x1)), ('move_up', grow(y0) - c.topBand), ('move_down', 1 - grow(y1))];
  (String, double)? worst;
  for (final a in after) {
    if (a.$2 < need && (worst == null || a.$2 < worst.$2)) worst = a;
  }
  if (worst == null) return null;
  return (worst.$1, math.max(0.0, (need - worst.$2) / math.max(s, 1)));
}

GuidanceDecision evaluate(double x0, double x1, double y0, double y1, int cells, double sharp, double frac, double glare, GuidanceConfig c,
    double sharpFloor) {
  final fill = math.max((x1 - x0) / math.max(frac, 0.01), y1 - y0);
  final margins = [
    ('move_left', x0, 1 - x1),
    ('move_right', 1 - x1, x0),
    ('move_up', y0 - c.topBand, 1 - y1),
    ('move_down', 1 - y1, y0 - c.topBand),
  ];
  final cut = [for (final m in margins) if (m.$2 < c.edgeMargin && isHorizontal(m.$1)) m];
  if (cut.any((m) => m.$1 == 'move_left') && cut.any((m) => m.$1 == 'move_right')) return GuidanceDecision('farther', fill: fill);
  if (cut.isNotEmpty) {
    var worst = cut.first;
    for (final m in cut) {
      if (m.$2 < worst.$2) worst = m;
    }
    if (worst.$3 < c.oppositeMargin) return GuidanceDecision('farther', fill: fill);
    return GuidanceDecision(worst.$1, fill: fill, shift: math.max(0.0, (worst.$3 - worst.$2) / 2));
  }
  if (x1 - x0 < c.minFill * frac && y1 - y0 < c.minFill && cells >= c.minCellsForCloser * frac) {
    final scale = math.min(c.closerMaxScale, c.closerTarget / math.max(fill, 0.01));
    final side = recentre(x0, x1, y0, y1, scale, c);
    if (side != null && isHorizontal(side.$1)) return GuidanceDecision(side.$1, fill: fill, scale: scale, shift: side.$2);
    return GuidanceDecision('closer', fill: fill, scale: scale);
  }
  if (sharp < sharpFloor) return GuidanceDecision('blurry', fill: fill);
  if (glare >= c.glareLimit) return GuidanceDecision('glare', fill: fill);
  return GuidanceDecision('ok', fill: fill);
}

GuidanceDecision decide(PageMetrics m, [GuidanceConfig? config, double sharpFloor = 0.45]) {
  final c = config ?? GuidanceConfig();
  if (!m.hasText) return GuidanceDecision(m.hasPage ? 'blurry' : 'no_text');
  if (documentVerdict(m) != 'document') return GuidanceDecision('no_text');
  if (m.columns.length >= 2) {
    var t = m.columns.first;
    for (final b in m.columns) {
      if ((b.center - 0.5).abs() < (t.center - 0.5).abs()) t = b;
    }
    return evaluate(t.x0, t.x1, t.y0, t.y1, t.cells, t.sharp, 1.0 / m.columns.length, m.glare, c, sharpFloor);
  }
  return evaluate(m.x0, m.x1, m.y0, m.y1, m.cells, m.sharp, 1.0, m.glare, c, sharpFloor);
}

class TrendTracker {
  String? _ref;
  double _need = 0;
  double _time = -1000;
  String _pending = 'steady';
  double _pendingTime = -1000;

  void reset() {
    _ref = null;
    _need = 0;
    _time = -1000;
    _pending = 'steady';
    _pendingTime = -1000;
  }

  void _rebase(String a, double? need, double t) {
    _ref = a;
    _need = need ?? 0;
    _time = t;
  }

  void observe(String a, double? need, double t, GuidanceConfig c) {
    if (!isCorrection(a)) {
      if (a == 'ok' || a == 'no_text') reset();
      return;
    }
    if (_ref == null || t - _time > c.trendWindow) {
      _rebase(a, need, t);
      return;
    }
    if (_ref == a) {
      if (need != null) {
        final step = a == 'closer' ? c.trendScaleStep : c.trendStep;
        final delta = need - _need;
        if (delta <= -step) {
          _pending = 'better';
          _pendingTime = t;
          _rebase(a, need, t);
          return;
        }
        if (delta >= step) {
          _pending = 'worse';
          _pendingTime = t;
          _rebase(a, need, t);
          return;
        }
      }
      if (t - _time >= c.trendRebase) _rebase(a, need, t);
    } else if (oppositeAdvice[_ref] == a) {
      _pending = 'overshoot';
      _pendingTime = t;
      _rebase(a, need, t);
    } else {
      _rebase(a, need, t);
    }
  }

  String peek(double t, GuidanceConfig c) => t - _pendingTime <= c.trendWindow ? _pending : 'steady';

  String take(double t, GuidanceConfig c) {
    final v = peek(t, c);
    _pending = 'steady';
    return v;
  }
}

// =============================================================================== kadrajın tarifi
const List<String> countWords = ['sıfır', 'bir', 'iki', 'üç', 'dört', 'beş', 'altı', 'yedi', 'sekiz', 'dokuz'];

String capital(String s) {
  if (s.isEmpty) return s;
  final c = s[0];
  final up = c == 'i' ? 'İ' : (c == 'ı' ? 'I' : c.toUpperCase());
  return up + s.substring(1);
}

class Part {
  Part({this.left = false, this.right = false, this.top = false, this.bottom = false});
  final bool left, right, top, bottom;
  bool get cut => left || right || top || bottom;
}

List<Part> sceneParts(PageMetrics m, GuidanceConfig c) {
  if (!m.hasText) return [];
  final boxes = m.columns.isEmpty ? [(m.x0, m.x1, m.y0, m.y1)] : [for (final b in m.columns) (b.x0, b.x1, b.y0, b.y1)];
  return [
    for (final b in boxes)
      Part(left: b.$1 < c.edgeMargin, right: 1 - b.$2 < c.edgeMargin, top: b.$3 - c.topBand < c.edgeMargin, bottom: 1 - b.$4 < c.edgeMargin)
  ];
}

String _edgeList(Part p) {
  final pieces = <String>[];
  if (p.left && p.right) {
    pieces.add('iki yanı');
  } else if (p.left) {
    pieces.add('sol tarafı');
  } else if (p.right) {
    pieces.add('sağ tarafı');
  }
  if (p.top && p.bottom) {
    pieces.add('alt ve üst kısmı');
  } else if (p.top) {
    pieces.add('üst kısmı');
  } else if (p.bottom) {
    pieces.add('alt kısmı');
  }
  return pieces.join(' ve ');
}

String _partial(Part p) => (p.left || p.right) ? 'bir bölümü görünüyor' : '${_edgeList(p)} kesik';

String _two(Part a, Part b) {
  const head = 'İki sayfa görünüyor';
  if (!a.cut && !b.cut) return '$head, ikisi de tam sığıyor.';
  if (!a.cut) return '$head. Soldaki tam sığıyor, sağdakinin ${_partial(b)}.';
  if (!b.cut) return '$head. Sağdaki tam sığıyor, soldakinin ${_partial(a)}.';
  if (_partial(a) == _partial(b)) return '$head, ikisinin de ${_partial(a)}.';
  return '$head. Soldakinin ${_partial(a)}, sağdakinin ${_partial(b)}.';
}

String _many(List<Part> parts) {
  final n = parts.length;
  final head = '${capital(n < countWords.length ? countWords[n] : '$n')} bölüm görünüyor';
  final cutCount = parts.where((p) => p.cut).length;
  if (cutCount == 0) return '$head, hepsi tam sığıyor.';
  if (cutCount == n) return '$head, hepsi kesik.';
  if (n != 3) return '$head, bazıları kesik.';
  const names = ['soldaki', 'ortadaki', 'sağdaki'];
  const genitives = ['soldakinin', 'ortadakinin', 'sağdakinin'];
  final fit = <String>[], partials = <String>[];
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].cut) {
      partials.add('${genitives[i]} ${_partial(parts[i])}');
    } else {
      fit.add(names[i]);
    }
  }
  var text = '$head. ';
  if (fit.isNotEmpty) text += '${capital(fit.join(' ve '))} tam sığıyor, ';
  return '$text${partials.join(', ')}.';
}

PageEdges? usableEdges(PageMetrics m) {
  final e = m.edges;
  if (!m.hasText || e == null || !e.isReliable) return null;
  final t = e.inFrame(m.x0, m.x1, m.y0, m.y1);
  return e.surrounds(t.$1, t.$2, t.$3, t.$4, 0.01) ? e : null;
}

String? _overflow(PageEdges e) {
  final cut = e.cutSides;
  if (cut.isEmpty) return null;
  if (cut.length == 1) return 'Sayfanın ${sideWords[cut[0]]} kenarı kadrajın dışında kalıyor.';
  if (cut.length == 2) return 'Sayfanın ${sideWords[cut[0]]} ve ${sideWords[cut[1]]} kenarları kadrajın dışında kalıyor.';
  return 'Sayfa kadraja sığmıyor, yalnız bir kısmı görünüyor.';
}

String? describeScene(List<Part> parts, [PageEdges? edges]) {
  if (parts.isEmpty) return null;
  if (parts.length == 1) {
    final p = parts[0];
    if (p.cut) return 'Tek sayfa görünüyor, ${_edgeList(p)} kesik.';
    if (edges != null) {
      if (edges.allClear) return 'Tek sayfa görünüyor, kenarlarıyla birlikte tam sığıyor.';
      final o = _overflow(edges);
      if (o != null) return 'Tek sayfa görünüyor, yazı tam sığıyor. $o';
    }
    return 'Tek sayfa görünüyor, tam sığıyor.';
  }
  if (parts.length == 2) return _two(parts[0], parts[1]);
  return _many(parts);
}

// =============================================================================== konuşan yönlendirme
class GuidanceStep {
  GuidanceStep(this.advice, this.speak, this.capture, this.status);
  final String? advice;
  String? speak;
  bool capture;
  final String status;
}

class GuidanceEngine {
  GuidanceEngine({GuidanceConfig? config, this.sharpFloor = 0.45, this.describe = false}) : config = config ?? GuidanceConfig() {
    reset();
  }
  final GuidanceConfig config;
  final double sharpFloor;
  final bool describe;
  final TrendTracker _trend = TrendTracker();
  bool armed = true;
  String? _last;
  int _consecutive = 0;
  String? _lastSpoken;
  double _lastSpokenTime = -1000;
  int _repeats = 0;
  String? _muted;
  int _blurSpeaks = 0;
  int _glareSpoken = 0;
  double _lastFill = 0, _lastScale = 1, _lastShift = 0;
  String? _lastScene;
  String? _toldScene;

  void reset() {
    armed = true;
    _last = null;
    _consecutive = 0;
    _lastSpoken = null;
    _lastSpokenTime = -1000;
    _repeats = 0;
    _muted = null;
    _blurSpeaks = 0;
    _glareSpoken = 0;
    _trend.reset();
    _toldScene = null;
  }

  /// Eski GuidanceEngine'in son ölçüsünü taklit eder (sınama için).
  set lastScale(double v) => _lastScale = v;

  String phrase(String a, {bool again = false, String trend = 'steady', bool stuck = false}) {
    final c = config;
    if (isMove(a)) {
      final d = directionWords[a]!;
      final w = amountWord(_lastShift, c);
      if (trend == 'better') return 'Doğru. ${capital(w)} daha $d.';
      if (trend == 'worse') return 'Ters yön. ${capital(w)} $d.';
      if (trend == 'overshoot') return 'Fazla oldu. ${capital(w)} $d.';
      if (stuck) return 'Daha fazla $d.';
      return again ? 'Biraz daha $d.' : '${capital(w)} $d.';
    }
    if (a == 'farther') {
      if (trend == 'overshoot') return 'Fazla oldu. Uzaklaşın.';
      if (stuck) return 'Daha fazla uzaklaşın.';
      return again ? 'Biraz daha uzaklaşın.' : 'Uzaklaşın.';
    }
    if (a == 'closer') {
      if (trend == 'better') return 'Doğru. Biraz daha yaklaşın.';
      if (trend == 'worse') return 'Ters yön. Yaklaşın.';
      if (trend == 'overshoot') return 'Fazla oldu. Yaklaşın.';
      if (stuck) return 'Daha fazla yaklaşın.';
      if (again) return 'Biraz daha yaklaşın.';
      return _lastScale >= c.closerBigScale ? 'Yaklaşın.' : 'Biraz yaklaşın.';
    }
    if (a == 'no_text') return 'Yazı yok.';
    if (a == 'blurry') {
      final options = _lastFill >= 0.7
          ? ['Bulanık, uzaklaşın.', 'Hâlâ bulanık, sabit tutun.', 'Bulanık, yaklaşın.']
          : ['Bulanık, sabit tutun.', 'Hâlâ bulanık, yaklaşın.', 'Bulanık, uzaklaşın.'];
      return options[_blurSpeaks % options.length];
    }
    if (a == 'glare') return 'Parlama. Kamerayı eğin.';
    return 'Çekiyorum.';
  }

  String statusText(String a) {
    if (a == 'ok') return 'Konum uygun — sabit tutun';
    if (a == 'blurry') return 'Görüntü net değil';
    if (a == 'glare') return 'Parlama var — açıyı ya da ışığı değiştirin';
    final p = phrase(a);
    return p.substring(0, p.length - 1);
  }

  static double? _need(GuidanceDecision d, String a) {
    if (isMove(a)) return d.shift;
    if (a == 'closer') return d.scale - 1;
    return null;
  }

  GuidanceStep step(PageMetrics metrics, double t, double stillFor) {
    final c = config;
    if (!armed) return GuidanceStep(null, null, false, 'Çekiliyor…');
    if (stillFor < c.stillNeeded) {
      _consecutive = 0;
      _last = null;
      return GuidanceStep(null, null, false, 'Kamera hareket ediyor…');
    }
    final d = decide(metrics, c, sharpFloor);
    _lastFill = d.fill;
    _lastScale = d.scale;
    _lastShift = d.shift;
    _lastScene = describe && d.advice != 'no_text' ? describeScene(sceneParts(metrics, c), usableEdges(metrics)) : null;
    var a = d.advice;
    if (a == 'glare' && _glareSpoken >= c.glareWarnings) a = 'ok';
    _trend.observe(a, _need(d, a), t, c);
    if (a == _last) {
      _consecutive++;
    } else {
      _last = a;
      _consecutive = 1;
      if (a != _muted) _muted = null;
    }
    final out = GuidanceStep(a, null, false, statusText(a));
    if (a == 'ok') {
      if (d.advice == 'ok' && _consecutive == 1) {
        if (_lastSpoken != null) {
          out.speak = (_lastScene != null && describe) ? 'Tamam. $_lastScene' : 'Tamam, sabit tutun.';
        } else if (describe && _lastScene != null && _lastScene != _toldScene) {
          out.speak = _lastScene;
        }
        if (out.speak != null) {
          _toldScene = _lastScene;
          _lastSpoken = null;
          _repeats = 0;
          _muted = null;
          _lastSpokenTime = t;
        }
      }
      if (_consecutive >= c.stableEvaluations) {
        out.capture = true;
        armed = false;
        _consecutive = 0;
        _last = null;
      }
      return out;
    }
    if (_consecutive < 2 || t - _lastSpokenTime < c.speakGap || a == _muted) return out;
    final moved = isCorrection(a) && _trend.peek(t, c) != 'steady';
    if (a != _lastSpoken || t - _lastSpokenTime >= c.repeatGap || moved) {
      final trend = isCorrection(a) ? _trend.take(t, c) : 'steady';
      if (trend != 'steady' || a != _lastSpoken) {
        _repeats = 0;
      } else {
        _repeats++;
      }
      if (_repeats >= c.maxRepeats) {
        out.speak = 'Olmadı, birazdan çekeceğim.';
        _muted = a;
      } else {
        var text = phrase(a, again: _repeats > 0, trend: trend, stuck: _repeats >= 2);
        if (_lastScene != null && _lastScene != _toldScene) {
          text = '$_lastScene $text';
          _toldScene = _lastScene;
        }
        out.speak = text;
        if (a == 'blurry') _blurSpeaks++;
        if (a == 'glare') _glareSpoken++;
      }
      _lastSpoken = a;
      _lastSpokenTime = t;
    }
    return out;
  }
}

// =============================================================================== karenin sorunu (ShotIssue)
const List<String> issues = [
  'damaged', 'motion', 'focus', 'too_close', 'glare', 'no_text', 'small', 'cut_left', 'cut_right', 'overflow', 'tilt_rising', 'tilt_falling'
];
const Set<String> faults = {'damaged', 'motion', 'focus', 'too_close', 'glare', 'no_text', 'small'};
const Map<String, String> issueName = {
  'damaged': 'blok bozulması',
  'motion': 'hareket bulanıklığı',
  'focus': 'netlik sorunu',
  'too_close': 'kamera çok yakın',
  'glare': 'ışık parlaması',
  'no_text': 'kadrajda yazı yok',
  'small': 'yazı çok küçük',
  'cut_left': 'yazı solda kesik',
  'cut_right': 'yazı sağda kesik',
  'overflow': 'yazı kadraja sığmıyor',
  'tilt_rising': 'sayfa eğik',
  'tilt_falling': 'sayfa eğik',
};
const Map<String, String> issueWhat = {
  'damaged': 'Görüntüde blok bozulmaları var.',
  'motion': 'Kamera hareket ederken görüntü bulanık çıkıyor.',
  'focus': 'Kamera dururken de yazı net değil.',
  'too_close': 'Yazı net değil; kamera sayfaya çok yakın.',
  'glare': 'Sayfada ışık parlaması var.',
  'no_text': 'Kadrajda yazı görünmüyor.',
  'small': 'Yazı çok küçük görünüyor; kamera sayfadan uzak.',
  'cut_left': 'Yazı sol kenarda kesiliyor.',
  'cut_right': 'Yazı sağ kenarda kesiliyor.',
  'overflow': 'Yazı kadraja sığmıyor, iki yandan taşıyor.',
  'tilt_rising': 'Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor.',
  'tilt_falling': 'Sayfa eğik görünüyor: satırlar sağa doğru alçalıyor.',
};
const Map<String, String> _issueAdvice = {
  'motion': 'Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun.',
  'focus': 'Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun.',
  'too_close': 'Kamerayı sayfadan biraz uzaklaştırın.',
  'glare': 'Kameranın ya da sayfanın açısını biraz değiştirin.',
  'no_text': 'Kamerayı sayfaya doğrultun.',
  'small': 'Kamerayı sayfaya biraz yaklaştırın.',
  'cut_left': 'Kamerayı biraz sola kaydırın.',
  'cut_right': 'Kamerayı biraz sağa kaydırın.',
  'overflow': 'Kamerayı sayfadan biraz uzaklaştırın.',
  'tilt_rising': 'Kamerayı saat yönünün tersine biraz çevirin.',
  'tilt_falling': 'Kamerayı saat yönünde biraz çevirin.',
};
const Map<String, String> issueAlso = {
  'damaged': 'blok bozulması var',
  'motion': 'hareket bulanıklığı var',
  'focus': 'yazı net değil',
  'too_close': 'kamera çok yakın',
  'glare': 'ışık parlaması var',
  'no_text': 'yazı görünmüyor',
  'small': 'yazı çok küçük',
  'cut_left': 'yazı solda kesiliyor',
  'cut_right': 'yazı sağda kesiliyor',
  'overflow': 'yazı kadraja sığmıyor',
  'tilt_rising': 'sayfa eğik',
  'tilt_falling': 'sayfa eğik',
};
const double tiltLimit = 15.0, closeFill = 0.7, secondShare = 0.6, hintShare = 0.5;
const int hintMinFrames = 4;

String issueAdvice(String issue, {bool fast = false}) {
  if (issue == 'damaged') return fast ? 'Kamerayı daha yavaş kaydırın.' : 'Kamerayı her yerde bir iki saniye sabit tutun.';
  return _issueAdvice[issue]!;
}

String issueSentence(String issue, {bool fast = false}) => '${issueWhat[issue]} ${issueAdvice(issue, fast: fast)}';

String faultText(String first, {String? second, bool fast = false}) {
  var text = issueWhat[first]!;
  if (second != null) text += ' Ayrıca bazı karelerde ${issueAlso[second]}.';
  return '$text ${issueAdvice(first, fast: fast)}';
}

String? judgeShot({required bool damaged, required bool unreadable, required bool still, GuidanceDecision? advice, double? tilt}) {
  if (damaged) return 'damaged';
  if (unreadable) {
    if (advice != null && advice.advice == 'no_text') return 'no_text';
    if (!still) return 'motion';
    if (advice == null) return 'focus';
    switch (advice.advice) {
      case 'glare':
        return 'glare';
      case 'closer':
        return 'small';
      case 'farther':
        return 'too_close';
      case 'blurry':
        return advice.fill >= closeFill ? 'too_close' : 'focus';
      case 'move_left':
        return 'cut_left';
      case 'move_right':
        return 'cut_right';
      case 'no_text':
        return 'no_text';
      default:
        return 'focus';
    }
  }
  if (advice != null) {
    if (advice.advice == 'farther') return 'overflow';
    if (advice.advice == 'move_left') return 'cut_left';
    if (advice.advice == 'move_right') return 'cut_right';
  }
  if (tilt != null && tilt.abs() >= tiltLimit) return tilt > 0 ? 'tilt_rising' : 'tilt_falling';
  return null;
}

(String, String?)? mainFaults(Map<String, int> counts) {
  final ranked = <(String, int, int)>[];
  for (var order = 0; order < issues.length; order++) {
    final issue = issues[order];
    final n = counts[issue] ?? 0;
    if (faults.contains(issue) && n > 0) ranked.add((issue, n, order));
  }
  ranked.sort((a, b) => a.$2 != b.$2 ? b.$2.compareTo(a.$2) : a.$3.compareTo(b.$3));
  if (ranked.isEmpty) return null;
  final need = ranked.first.$2 * secondShare;
  String? second;
  for (final r in ranked.skip(1)) {
    if (r.$2 >= need) {
      second = r.$1;
      break;
    }
  }
  return (ranked.first.$1, second);
}

String? mainHint(Map<String, int> counts, int valid) {
  if (valid < hintMinFrames) return null;
  final need = math.max(hintMinFrames, (valid * hintShare).ceil());
  String? best;
  var bestCount = 0;
  for (final issue in issues) {
    if (faults.contains(issue)) continue;
    final n = counts[issue] ?? 0;
    if (n >= need && n > bestCount) {
      best = issue;
      bestCount = n;
    }
  }
  return best;
}

String issuesLog(Map<String, int> counts) {
  final parts = <String>[];
  for (final issue in issues) {
    final n = counts[issue] ?? 0;
    if (n == 0) continue;
    var name = issueName[issue]!;
    if (issue == 'tilt_rising') name += ' (sağa yükselen)';
    if (issue == 'tilt_falling') name += ' (sağa alçalan)';
    parts.add('$name $n');
  }
  return parts.isEmpty ? 'yok' : parts.join(', ');
}

const double tiltMinWidth = 0.15;
const int tiltMinLines = 4;

double? tiltMedian(List<(double, double)> lines) {
  final angles = [for (final l in lines) if (l.$2 >= tiltMinWidth) l.$1]..sort();
  if (angles.length < tiltMinLines) return null;
  final mid = angles.length ~/ 2;
  return angles.length.isOdd ? angles[mid] : (angles[mid - 1] + angles[mid]) / 2;
}

// =============================================================================== hareket takibi
const double fastSpeed = 0.5, fastShareLimit = 0.4, aliveShare = 0.2, movingShift = 0.002, smallExtent = 0.5, maxMotionGap = 0.6;
const int motionMinSamples = 20, minCoverageSamples = 50;

class MotionSummary {
  int samples = 0, failures = 0;
  double medianSpeed = 0, fastShare = 0, movingShare = 0, extentX = 0, extentY = 0;
  bool get isFast => samples >= motionMinSamples && fastShare >= fastShareLimit;
  bool get barelyMoved => samples >= minCoverageSamples && movingShare >= aliveShare && math.max(extentX, extentY) < smallExtent;
  String get logText => '$samples ölçüm, $failures başarısız, ortanca hız ${medianSpeed.toStringAsFixed(2)} kare/sn, hızlı pay %${(fastShare * 100).round()}, '
      'kıpırdayan pay %${(movingShare * 100).round()}, gezilen alan yatay ${extentX.toStringAsFixed(2)} dikey ${extentY.toStringAsFixed(2)} kare';
}

/// samples: (zaman, dx, dy, dt).
MotionSummary summarizeMotion(List<(double, double, double, double)> samples, int failures) {
  final r = MotionSummary()
    ..samples = samples.length
    ..failures = failures;
  if (samples.isEmpty) return r;
  final speeds = [for (final s in samples) s.$4 > 0 ? math.sqrt(s.$2 * s.$2 + s.$3 * s.$3) / s.$4 : 0.0]..sort();
  r.medianSpeed = speeds[speeds.length ~/ 2];
  r.fastShare = speeds.where((s) => s > fastSpeed).length / speeds.length;
  r.movingShare = samples.where((s) => math.sqrt(s.$2 * s.$2 + s.$3 * s.$3) > movingShift).length / samples.length;
  var x = 0.0, y = 0.0, minX = 0.0, maxX = 0.0, minY = 0.0, maxY = 0.0;
  for (final s in samples) {
    x += s.$2;
    y += s.$3;
    minX = math.min(minX, x);
    maxX = math.max(maxX, x);
    minY = math.min(minY, y);
    maxY = math.max(maxY, y);
  }
  r.extentX = maxX - minX;
  r.extentY = maxY - minY;
  return r;
}

class MotionTracker {
  MotionTracker(this.align);
  final (double, double)? Function(Object a, Object b) align;
  Object? _prev;
  double _prevTime = 0;
  final List<(double, double, double, double)> samples = [];
  final List<double> failureTimes = [];

  void offer(Object? thumb, double t) {
    final prev = _prev;
    if (prev != null && thumb != null && t > _prevTime && t - _prevTime <= maxMotionGap) {
      final shift = align(prev, thumb);
      if (shift == null) {
        failureTimes.add(t);
      } else {
        samples.add((t, shift.$1, shift.$2, t - _prevTime));
      }
    }
    _prev = thumb;
    _prevTime = t;
  }

  MotionSummary summary(double start, double end) => summarizeMotion(
        [for (final s in samples) if (s.$1 >= start && s.$1 < end) s],
        failureTimes.where((f) => f >= start && f < end).length,
      );
}

// =============================================================================== deneme teşhisi (CaptureDiagnosis)
const double faultyShare = 0.5, blurrySharpness = 60.0, lowReadableRatio = 0.25, unsendableReadableRatio = 0.10;
const int unsendableMinWindows = 20, maxGapRun = 2, maxIncompleteSpoken = 3;
const String diagBlurry = 'Görüntüler bulanık; kamera sayfaya çok yakın ya da odak dışı olabilir. Bir sonraki çekimde biraz uzaklaşıp sabit tutun.';
const String diagNoText = 'Hiçbir karede yazı okunamadı; sayfa kadrajda olmayabilir ya da yazı çok küçük. Kamerayı sayfaya doğrultup sabit tutun.';
const String diagMostly = 'Karelerin çoğunda yazı okunamadı; kamerayı daha sabit tutun ve sayfaya çok yaklaşmayın.';

List<int> gaps(Iterable<int> numbers) {
  final s = numbers.toSet().toList()..sort();
  final out = <int>[];
  for (var i = 0; i + 1 < s.length; i++) {
    final run = s[i + 1] - s[i] - 1;
    if (run >= 1 && run <= maxGapRun) {
      for (var n = s[i] + 1; n < s[i + 1]; n++) {
        out.add(n);
      }
    }
  }
  return out;
}

List<int> incompleteAnswers(Iterable<int> incomplete, Iterable<int> answered) {
  final a = answered.toSet();
  final found = incomplete.toSet().where(a.contains).toList()..sort();
  return found.length <= maxIncompleteSpoken ? found : [];
}

String numberList(List<int> numbers) {
  final t = [for (final n in numbers) '$n'];
  if (t.isEmpty) return '';
  if (t.length == 1) return t.first;
  return '${t.sublist(0, t.length - 1).join(', ')} ve ${t.last}';
}

/// Ortanca (çift sayıda değerde ortadaki ikisinin ortalaması; Windows: guidance.median).
double median(List<double> values) {
  if (values.isEmpty) return 0.0;
  final s = [...values]..sort();
  final mid = s.length ~/ 2;
  return s.length.isOdd ? s[mid] : (s[mid - 1] + s[mid]) / 2;
}

class CaptureDiagnosis {
  CaptureDiagnosis({this.windows = 0, this.readableWindows = 0, this.medianSharpness = 0, Iterable<int> numbers = const [], this.damagedWindows = 0,
      Map<String, int>? issues, this.judgedFrames = 0, this.validFrames = 0})
      : questionNumbers = (numbers.toSet().toList()..sort()),
        issues = issues ?? {};
  final int windows, readableWindows, damagedWindows, judgedFrames, validFrames;
  final double medianSharpness;
  final List<int> questionNumbers;
  final Map<String, int> issues;

  double get readableRatio => windows == 0 ? 0 : readableWindows / windows;
  bool get unsendable => windows >= unsendableMinWindows && questionNumbers.isEmpty && readableRatio < unsendableReadableRatio;
  String get hint {
    if (windows <= 0) return 'good';
    if (readableWindows == 0) return medianSharpness < blurrySharpness ? 'blurry' : 'no_text';
    if (readableRatio < lowReadableRatio) return 'mostly_unreadable';
    return 'good';
  }

  List<int> get missingNumbers => gaps(questionNumbers);

  (String, String?)? get mainFault {
    final main = mainFaults(issues);
    if (main == null) return null;
    if (hint != 'good') return main;
    var faulty = 0;
    issues.forEach((k, n) {
      if (faults.contains(k)) faulty += n;
    });
    return judgedFrames > 0 && faulty >= judgedFrames * faultyShare ? main : null;
  }

  String get spoken {
    final parts = <String>[];
    final main = mainFault;
    if (main != null) {
      parts.add(faultText(main.$1, second: main.$2));
    } else {
      final h = hint;
      if (h == 'blurry') parts.add(diagBlurry);
      if (h == 'no_text') parts.add(diagNoText);
      if (h == 'mostly_unreadable') parts.add(diagMostly);
    }
    if (parts.isEmpty) {
      final framing = mainHint(issues, validFrames);
      if (framing != null) parts.add(issueSentence(framing));
    }
    return parts.join(' ');
  }

  String report(int seconds, int measured, int selected, int readable) {
    final per = measured ~/ math.max(seconds, 1);
    final lines = ['Deneme çekimi raporu', ''];
    lines.add('Süre: $seconds sn; ölçülen kare: $measured (yaklaşık saniyede $per)');
    lines.add('Yazı tanımadan geçen pencere: $windows; yazısı okunan: $readableWindows (%${(readableRatio * 100).round()})');
    lines.add('Netlik (ortanca): ${medianSharpness.round()}; bulanık eşiği: ${blurrySharpness.toInt()}');
    lines.add('Bozuk (bloklaşmış) pencere: $damagedWindows; bu pencereler PDF\'e yalnız sağlam kare yetmezse girer');
    if (judgedFrames > 0) lines.add('Karelerin sorunları ($judgedFrames karenin $validFrames tanesi geçerli): ${issuesLog(issues)}');
    lines.add('PDF\'e giren kare: $selected (yazısı okunan: $readable)');
    lines.add('Görülen soru numaraları: ${questionNumbers.isEmpty ? 'yok' : questionNumbers.join(', ')}');
    final missing = missingNumbers;
    lines.add('Arada görünmeyen numaralar: ${missing.isEmpty ? 'yok' : missing.join(', ')}');
    lines.add('');
    lines.add('Sonuç: ${spoken.isEmpty ? 'Yazı yeterince okundu; bu kadrajla çekim yapılabilir.' : spoken}');
    return lines.join('\n');
  }
}

/// Tamsayıyı aralığa çeker.
int _ci(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);
