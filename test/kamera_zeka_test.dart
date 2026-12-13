// ÜRETİLMİŞ DOSYA: python3 tools/kamera_zeka_uret.py <Windows klasörü> > test/kamera_zeka_test.dart
// Windows programındaki kamera zekâsı (sk/guidance.py, sk/imaging.py, sk/framing.py, sk/say.py) ile telefonun özdeşliği.
// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, unnecessary_cast
import 'dart:typed_data';

import 'package:egitim_asistani/sinav/exam_say.dart';
import 'package:egitim_asistani/sinav/framing.dart' as fr;
import 'package:egitim_asistani/sinav/guidance.dart' as gd;
import 'package:egitim_asistani/sinav/imaging.dart' as imaging;
import 'package:egitim_asistani/sinav/question_spotter.dart';
import 'package:flutter_test/flutter_test.dart';

/// İki öğeli kaydı listeye çevirir (karşılaştırma için).
List<Object?>? two((Object?, Object?)? r) => r == null ? null : [r.$1, r.$2];
/// Windows üretecindeki synth ile aynı sentetik sayfa (koyu zemin, açık kâğıt, harf benzeri şekiller).
int h32(int x, int y, int seed) => ((x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)) & 0x7FFFFFFF;

Uint8List synth(int w, int h, List<double> page, List<double> text, int gap, int glyph, int seed, {List<List<double>>? cols, List<double>? glare}) {
  final img = Uint8List(w * h)..fillRange(0, w * h, 45);
  void fill(int x0, int x1, int y0, int y1, int v) {
    for (var y = y0; y < y1 && y < h; y++) {
      for (var x = x0; x < x1 && x < w; x++) {
        img[y * w + x] = v;
      }
    }
  }

  fill((page[0] * w).toInt(), (page[1] * w).toInt(), (page[2] * h).toInt(), (page[3] * h).toInt(), 225);
  for (final c in cols ?? [[text[0], text[1]]]) {
    var y = (text[2] * h).toInt();
    while (y + glyph < (text[3] * h).toInt()) {
      var x = (c[0] * w).toInt();
      while (x + glyph < (c[1] * w).toInt()) {
        final r = h32(x, y, seed);
        final gw = 4 + r % 5;
        if (r % 100 < 85) {
          fill(x, x + 2, y, y + glyph, 30);
          fill(x, x + gw, y, y + 2, 30);
          fill(x, x + gw, y + glyph - 2, y + glyph, 30);
        }
        x += gw + 3;
      }
      y += gap;
    }
  }
  if (glare != null) fill((glare[0] * w).toInt(), (glare[1] * w).toInt(), (glare[2] * h).toInt(), (glare[3] * h).toInt(), 255);
  return img;
}

Uint8List blurred(Uint8List g, int w, int h, int r) {
  final f = Float64List(w * h);
  for (var i = 0; i < w * h; i++) {
    f[i] = g[i].toDouble();
  }
  final b = gd.boxBlur(f, w, h, r);
  return Uint8List.fromList([for (final v in b) v.toInt()]);
}

void main() {
  final images = <String, Uint8List>{
    'orta': synth(640, 360, [0.2, 0.8, 0.12, 0.96], [0.25, 0.75, 0.2, 0.9], 9, 5, 7, cols: null, glare: null),
    'sol_kesik': synth(640, 360, [0.0, 0.6, 0.12, 0.96], [0.0, 0.5, 0.2, 0.9], 9, 5, 7, cols: null, glare: null),
    'genis': synth(640, 360, [0.0, 1.0, 0.12, 1.0], [0.0, 1.0, 0.15, 0.95], 9, 5, 7, cols: null, glare: null),
    'kucuk': synth(640, 360, [0.25, 0.75, 0.2, 0.9], [0.4, 0.62, 0.42, 0.64], 9, 5, 7, cols: null, glare: null),
    'iki_sutun': synth(640, 360, [0.05, 0.95, 0.12, 0.96], [0, 0, 0.2, 0.9], 9, 5, 7, cols: [[0.08, 0.45], [0.55, 0.92]], glare: null),
    'parlama': synth(640, 360, [0.15, 0.85, 0.12, 0.96], [0.2, 0.8, 0.2, 0.9], 9, 5, 7, cols: null, glare: [0.35, 0.6, 0.4, 0.62]),
    'alt_bos': synth(640, 360, [0.2, 0.8, 0.12, 0.96], [0.25, 0.75, 0.15, 0.4], 9, 5, 7, cols: null, glare: null),
    'duz': Uint8List(640 * 360)..fillRange(0, 640 * 360, 128),
  };
  images['bulanik'] = blurred(images['orta']!, 640, 360, 2);
  test('piksel çözümlemesi, kâğıt kenarı ve yazı kutuları', () {
    {
      final g = images['orta']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'normal')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 300);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.25, 1e-09));
    expect(m.x1, closeTo(0.75, 1e-09));
    expect(m.y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.y1, closeTo(0.8888888888888888, 1e-09));
    expect(m.glyphs, 794);
    expect(m.glyphShare, closeTo(1.0, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.490213525578315, 1.490213525578315e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.25, 1e-09));
    expect(m.columns[0].x1, closeTo(0.75, 1e-09));
    expect(m.columns[0].y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.columns[0].y1, closeTo(0.8888888888888888, 1e-09));
    expect(m.columns[0].cells, 300);
    expect(m.columns[0].sharp, closeTo(1.490213525578315, 1.490213525578315e-07));
    expect(m.summary, "yazı x %25–75 · y %22–89 · netlik 1.49 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      final lr = gd.binnedLuma(g, 640, 360)!;
      final q = gd.pageQuad(lr, band: 0.075);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.203125, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.796875, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.796875, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.95, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.203125, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.95, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'normal');
    expect(e!.summary, "dört kenarı görünüyor");
    expect(e!.cutSides, []);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.48819444444444443, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 2);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'normal'), null);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'right90'), null);
    }
    {
      final g = images['orta']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'right90')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 338);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.0, 1e-09));
    expect(m.x1, closeTo(0.8622754491017964, 1e-09));
    expect(m.y0, closeTo(0.25, 1e-09));
    expect(m.y1, closeTo(0.75, 1e-09));
    expect(m.glyphs, 827);
    expect(m.glyphShare, closeTo(0.9227544149409224, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.4229488830968153, 1.4229488830968153e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.0, 1e-09));
    expect(m.columns[0].x1, closeTo(0.8622754491017964, 1e-09));
    expect(m.columns[0].y0, closeTo(0.25, 1e-09));
    expect(m.columns[0].y1, closeTo(0.75, 1e-09));
    expect(m.columns[0].cells, 338);
    expect(m.columns[0].sharp, closeTo(1.4229488830968153, 1.4229488830968153e-07));
    expect(m.summary, "yazı x %0–86 · y %25–75 · netlik 1.42 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      final lr = gd.reorient(gd.binnedLuma(g, 640, 360)!, 'right90');
      final q = gd.pageQuad(lr, band: 0.0);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.203125, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.203125, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.796875, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.796875, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'right90');
    expect(e!.summary, "dört kenarı görünüyor");
    expect(e!.cutSides, []);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.4867327844311376, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 2);
    expect(imaging.probeHint(tb, 0.521875, 'normal'), null);
    expect(imaging.probeHint(tb, 0.521875, 'right90'), null);
    }
    {
      final g = images['orta']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'left90')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 359);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.0, 1e-09));
    expect(m.x1, closeTo(0.9101796407185628, 1e-09));
    expect(m.y0, closeTo(0.25, 1e-09));
    expect(m.y1, closeTo(0.75, 1e-09));
    expect(m.glyphs, 827);
    expect(m.glyphShare, closeTo(0.9190180943945337, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.416898416126944, 1.416898416126944e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.0, 1e-09));
    expect(m.columns[0].x1, closeTo(0.9101796407185628, 1e-09));
    expect(m.columns[0].y0, closeTo(0.25, 1e-09));
    expect(m.columns[0].y1, closeTo(0.75, 1e-09));
    expect(m.columns[0].cells, 359);
    expect(m.columns[0].sharp, closeTo(1.416898416126944, 1.416898416126944e-07));
    expect(m.summary, "yazı x %0–91 · y %25–75 · netlik 1.42 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      final lr = gd.reorient(gd.binnedLuma(g, 640, 360)!, 'left90');
      final q = gd.pageQuad(lr, band: 0.0);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.203125, 1e-09));
    expect(q!.$1[1].$1, closeTo(1.0, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.203125, 1e-09));
    expect(q!.$1[2].$1, closeTo(1.0, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.796875, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.796875, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'left90');
    expect(e!.summary, "kesik kenar: sağ");
    expect(e!.cutSides, ["right"]);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.5196201347305389, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 2);
    expect(imaging.probeHint(tb, 0.521875, 'normal'), null);
    expect(imaging.probeHint(tb, 0.521875, 'right90'), null);
    }
    {
      final g = images['orta']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'rotate180')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 345);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.175, 1e-09));
    expect(m.x1, closeTo(0.825, 1e-09));
    expect(m.y0, closeTo(0.0, 1e-09));
    expect(m.y1, closeTo(0.8622754491017964, 1e-09));
    expect(m.glyphs, 827);
    expect(m.glyphShare, closeTo(0.905272342016702, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.4229488830968147, 1.4229488830968145e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.25, 1e-09));
    expect(m.columns[0].x1, closeTo(0.75, 1e-09));
    expect(m.columns[0].y0, closeTo(0.0, 1e-09));
    expect(m.columns[0].y1, closeTo(0.8622754491017964, 1e-09));
    expect(m.columns[0].cells, 339);
    expect(m.columns[0].sharp, closeTo(1.4229488830968147, 1.4229488830968145e-07));
    expect(m.summary, "yazı x %18–83 · y %0–86 · netlik 1.42 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      final lr = gd.reorient(gd.binnedLuma(g, 640, 360)!, 'rotate180');
      final q = gd.pageQuad(lr, band: 0.0);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.203125, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.796875, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.796875, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.203125, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'rotate180');
    expect(e!.summary, "dört kenarı görünüyor");
    expect(e!.cutSides, []);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.4867327844311377, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 2);
    expect(imaging.probeHint(tb, 1.9161676646706587, 'normal'), null);
    expect(imaging.probeHint(tb, 1.9161676646706587, 'right90'), null);
    }
    {
      final g = images['sol_kesik']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'normal')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 300);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.0, 1e-09));
    expect(m.x1, closeTo(0.5, 1e-09));
    expect(m.y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.y1, closeTo(0.8888888888888888, 1e-09));
    expect(m.glyphs, 804);
    expect(m.glyphShare, closeTo(0.9994173343044428, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.4974076726567953, 1.4974076726567953e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.0, 1e-09));
    expect(m.columns[0].x1, closeTo(0.5, 1e-09));
    expect(m.columns[0].y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.columns[0].y1, closeTo(0.8888888888888888, 1e-09));
    expect(m.columns[0].cells, 300);
    expect(m.columns[0].sharp, closeTo(1.4974076726567953, 1.4974076726567953e-07));
    expect(m.summary, "yazı x %0–50 · y %22–89 · netlik 1.50 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.25, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.25, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.25, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.25, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.25, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.25, 1e-09));
      }
      final lr = gd.binnedLuma(g, 640, 360)!;
      final q = gd.pageQuad(lr, band: 0.075);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.0, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.596875, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.596875, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.95, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.0, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.95, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'normal');
    expect(e!.summary, "kesik kenar: sol");
    expect(e!.cutSides, ["left"]);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.4907638888888889, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 3);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'normal'), null);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'right90'), null);
    }
    {
      final g = images['sol_kesik']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'right90')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 340);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.0, 1e-09));
    expect(m.x1, closeTo(0.8622754491017964, 1e-09));
    expect(m.y0, closeTo(0.0, 1e-09));
    expect(m.y1, closeTo(0.5, 1e-09));
    expect(m.glyphs, 835);
    expect(m.glyphShare, closeTo(0.9173086800205444, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.4264755279751467, 1.4264755279751467e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.0, 1e-09));
    expect(m.columns[0].x1, closeTo(0.8622754491017964, 1e-09));
    expect(m.columns[0].y0, closeTo(0.0, 1e-09));
    expect(m.columns[0].y1, closeTo(0.5, 1e-09));
    expect(m.columns[0].cells, 340);
    expect(m.columns[0].sharp, closeTo(1.4264755279751467, 1.4264755279751467e-07));
    expect(m.summary, "yazı x %0–86 · y %0–50 · netlik 1.43 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      final lr = gd.reorient(gd.binnedLuma(g, 640, 360)!, 'right90');
      final q = gd.pageQuad(lr, band: 0.0);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.0, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.0, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.596875, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.596875, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'right90');
    expect(e!.summary, "kesik kenar: üst");
    expect(e!.cutSides, ["top"]);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.48929453592814376, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 3);
    expect(imaging.probeHint(tb, 0.521875, 'normal'), null);
    expect(imaging.probeHint(tb, 0.521875, 'right90'), null);
    }
    {
      final g = images['sol_kesik']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'left90')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 358);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.0, 1e-09));
    expect(m.x1, closeTo(0.9101796407185628, 1e-09));
    expect(m.y0, closeTo(0.5, 1e-09));
    expect(m.y1, closeTo(1.0, 1e-09));
    expect(m.glyphs, 836);
    expect(m.glyphShare, closeTo(0.9293359123146357, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.4212827698694872, 1.4212827698694872e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.0, 1e-09));
    expect(m.columns[0].x1, closeTo(0.9101796407185628, 1e-09));
    expect(m.columns[0].y0, closeTo(0.5, 1e-09));
    expect(m.columns[0].y1, closeTo(1.0, 1e-09));
    expect(m.columns[0].cells, 358);
    expect(m.columns[0].sharp, closeTo(1.4212827698694872, 1.4212827698694872e-07));
    expect(m.summary, "yazı x %0–91 · y %50–100 · netlik 1.42 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      final lr = gd.reorient(gd.binnedLuma(g, 640, 360)!, 'left90');
      final q = gd.pageQuad(lr, band: 0.0);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.403125, 1e-09));
    expect(q!.$1[1].$1, closeTo(1.0, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.403125, 1e-09));
    expect(q!.$1[2].$1, closeTo(1.0, 1e-09));
    expect(q!.$1[2].$2, closeTo(1.0, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[3].$2, closeTo(1.0, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'left90');
    expect(e!.summary, "kesik kenar: sağ, alt");
    expect(e!.cutSides, ["right", "bottom"]);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.5223549775449101, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 3);
    expect(imaging.probeHint(tb, 0.521875, 'normal'), null);
    expect(imaging.probeHint(tb, 0.521875, 'right90'), null);
    }
    {
      final g = images['sol_kesik']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'rotate180')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 345);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.375, 1e-09));
    expect(m.x1, closeTo(1.0, 1e-09));
    expect(m.y0, closeTo(0.0, 1e-09));
    expect(m.y1, closeTo(0.8622754491017964, 1e-09));
    expect(m.glyphs, 835);
    expect(m.glyphShare, closeTo(0.9029322548028311, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.4264755279751467, 1.4264755279751467e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.5, 1e-09));
    expect(m.columns[0].x1, closeTo(1.0, 1e-09));
    expect(m.columns[0].y0, closeTo(0.0, 1e-09));
    expect(m.columns[0].y1, closeTo(0.8622754491017964, 1e-09));
    expect(m.columns[0].cells, 340);
    expect(m.columns[0].sharp, closeTo(1.4264755279751467, 1.4264755279751467e-07));
    expect(m.summary, "yazı x %38–100 · y %0–86 · netlik 1.43 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_right");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.1875, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_right");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.1875, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_right");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.1875, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_right");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.1875, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_right");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.1875, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_right");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.1875, 1e-09));
      }
      final lr = gd.reorient(gd.binnedLuma(g, 640, 360)!, 'rotate180');
      final q = gd.pageQuad(lr, band: 0.0);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.403125, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[1].$1, closeTo(1.0, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[2].$1, closeTo(1.0, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.403125, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'rotate180');
    expect(e!.summary, "kesik kenar: sağ");
    expect(e!.cutSides, ["right"]);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.48929453592814376, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 3);
    expect(imaging.probeHint(tb, 1.9161676646706587, 'normal'), null);
    expect(imaging.probeHint(tb, 1.9161676646706587, 'right90'), null);
    }
    {
      final g = images['genis']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'normal')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 674);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.0, 1e-09));
    expect(m.x1, closeTo(1.0, 1e-09));
    expect(m.y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.y1, closeTo(0.9777777777777777, 1e-09));
    expect(m.glyphs, 1749);
    expect(m.glyphShare, closeTo(0.9997317416672256, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.5108248415111447, 1.5108248415111447e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.0, 1e-09));
    expect(m.columns[0].x1, closeTo(1.0, 1e-09));
    expect(m.columns[0].y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.columns[0].y1, closeTo(0.9777777777777777, 1e-09));
    expect(m.columns[0].cells, 674);
    expect(m.columns[0].sharp, closeTo(1.5108248415111447, 1.5108248415111447e-07));
    expect(m.summary, "yazı x %0–100 · y %22–98 · netlik 1.51 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "farther");
    expect(dd.fill, closeTo(1.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "farther");
    expect(dd.fill, closeTo(1.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "farther");
    expect(dd.fill, closeTo(1.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "farther");
    expect(dd.fill, closeTo(1.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "farther");
    expect(dd.fill, closeTo(1.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "farther");
    expect(dd.fill, closeTo(1.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      final lr = gd.binnedLuma(g, 640, 360)!;
      final q = gd.pageQuad(lr, band: 0.075);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.0, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[1].$1, closeTo(1.0, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[2].$1, closeTo(1.0, 1e-09));
    expect(q!.$1[2].$2, closeTo(1.0, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.0, 1e-09));
    expect(q!.$1[3].$2, closeTo(1.0, 1e-09));
    expect(q!.$2, closeTo(0.9901563404748118, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'normal');
    expect(e!.summary, "kesik kenar: sol, sağ, alt");
    expect(e!.cutSides, ["left", "right", "bottom"]);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.8722222222222222, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 1);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'normal'), null);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'right90'), null);
    }
    {
      final g = images['kucuk']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'normal')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 53);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.4, 1e-09));
    expect(m.x1, closeTo(0.625, 1e-09));
    expect(m.y0, closeTo(0.4, 1e-09));
    expect(m.y1, closeTo(0.6666666666666666, 1e-09));
    expect(m.glyphs, 115);
    expect(m.glyphShare, closeTo(1.0, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.3943158560573734, 1.3943158560573733e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.4, 1e-09));
    expect(m.columns[0].x1, closeTo(0.625, 1e-09));
    expect(m.columns[0].y0, closeTo(0.4, 1e-09));
    expect(m.columns[0].y1, closeTo(0.6666666666666666, 1e-09));
    expect(m.columns[0].cells, 53);
    expect(m.columns[0].sharp, closeTo(1.3943158560573734, 1.3943158560573733e-07));
    expect(m.summary, "yazı x %40–63 · y %40–67 · netlik 1.39 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.2666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.2666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.2666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.2666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.2666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.2666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      final lr = gd.binnedLuma(g, 640, 360)!;
      final q = gd.pageQuad(lr, band: 0.075);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.253125, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.20555555555555555, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.746875, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.20555555555555555, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.746875, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.8944444444444445, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.253125, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.8944444444444445, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'normal');
    expect(e!.summary, "dört kenarı görünüyor");
    expect(e!.cutSides, []);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.3401388888888889, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 2);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'normal'), null);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'right90'), null);
    }
    {
      final g = images['iki_sutun']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'normal')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 451);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.075, 1e-09));
    expect(m.x1, closeTo(0.925, 1e-09));
    expect(m.y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.y1, closeTo(0.8888888888888888, 1e-09));
    expect(m.glyphs, 1200);
    expect(m.glyphShare, closeTo(1.0, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.4919323908704025, 1.4919323908704026e-07));
    expect(m.columns.length, 2);
    expect(m.columns[0].x0, closeTo(0.075, 1e-09));
    expect(m.columns[0].x1, closeTo(0.45, 1e-09));
    expect(m.columns[0].y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.columns[0].y1, closeTo(0.8888888888888888, 1e-09));
    expect(m.columns[0].cells, 225);
    expect(m.columns[0].sharp, closeTo(1.4960886337128545, 1.4960886337128544e-07));
    expect(m.columns[1].x0, closeTo(0.55, 1e-09));
    expect(m.columns[1].x1, closeTo(0.925, 1e-09));
    expect(m.columns[1].y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.columns[1].y1, closeTo(0.8888888888888888, 1e-09));
    expect(m.columns[1].cells, 225);
    expect(m.columns[1].sharp, closeTo(1.4974355569950821, 1.497435556995082e-07));
    expect(m.summary, "yazı x %8–93 · y %22–89 · netlik 1.49 · bölüm 2");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.75, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.75, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.75, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.75, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.75, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.75, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      final lr = gd.binnedLuma(g, 640, 360)!;
      final q = gd.pageQuad(lr, band: 0.075);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.053125, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.946875, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.946875, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.95, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.053125, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.95, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'normal');
    expect(e!.summary, "dört kenarı görünüyor");
    expect(e!.cutSides, []);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.7348611111111112, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 4);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'normal'), null);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'right90'), null);
    }
    {
      final g = images['iki_sutun']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'right90')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 510);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.0, 1e-09));
    expect(m.x1, closeTo(0.8622754491017964, 1e-09));
    expect(m.y0, closeTo(0.075, 1e-09));
    expect(m.y1, closeTo(0.925, 1e-09));
    expect(m.glyphs, 1247);
    expect(m.glyphShare, closeTo(0.9189120702762058, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.4143256757734626, 1.4143256757734624e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.0, 1e-09));
    expect(m.columns[0].x1, closeTo(0.8622754491017964, 1e-09));
    expect(m.columns[0].y0, closeTo(0.075, 1e-09));
    expect(m.columns[0].y1, closeTo(0.925, 1e-09));
    expect(m.columns[0].cells, 510);
    expect(m.columns[0].sharp, closeTo(1.4143256757734626, 1.4143256757734624e-07));
    expect(m.summary, "yazı x %0–86 · y %8–93 · netlik 1.41 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'right90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.06886227544910178, 1e-09));
      }
      final lr = gd.reorient(gd.binnedLuma(g, 640, 360)!, 'right90');
      final q = gd.pageQuad(lr, band: 0.0);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.053125, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.053125, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.946875, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.946875, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'right90');
    expect(e!.summary, "dört kenarı görünüyor");
    expect(e!.cutSides, []);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.7326609281437126, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 4);
    expect(imaging.probeHint(tb, 0.521875, 'normal'), null);
    expect(imaging.probeHint(tb, 0.521875, 'right90'), null);
    }
    {
      final g = images['iki_sutun']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'left90')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 538);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.0, 1e-09));
    expect(m.x1, closeTo(0.9101796407185628, 1e-09));
    expect(m.y0, closeTo(0.075, 1e-09));
    expect(m.y1, closeTo(0.925, 1e-09));
    expect(m.glyphs, 1249);
    expect(m.glyphShare, closeTo(0.9593392630241423, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.409550650884554, 1.409550650884554e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.0, 1e-09));
    expect(m.columns[0].x1, closeTo(0.9101796407185628, 1e-09));
    expect(m.columns[0].y0, closeTo(0.075, 1e-09));
    expect(m.columns[0].y1, closeTo(0.925, 1e-09));
    expect(m.columns[0].cells, 538);
    expect(m.columns[0].sharp, closeTo(1.409550650884554, 1.409550650884554e-07));
    expect(m.summary, "yazı x %0–91 · y %8–93 · netlik 1.41 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'left90');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "move_left");
    expect(dd.fill, closeTo(0.9101796407185628, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.044910179640718584, 1e-09));
      }
      final lr = gd.reorient(gd.binnedLuma(g, 640, 360)!, 'left90');
      final q = gd.pageQuad(lr, band: 0.0);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.053125, 1e-09));
    expect(q!.$1[1].$1, closeTo(1.0, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.053125, 1e-09));
    expect(q!.$1[2].$1, closeTo(1.0, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.946875, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.946875, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'left90');
    expect(e!.summary, "kesik kenar: sağ");
    expect(e!.cutSides, ["right"]);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.7821650449101798, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 4);
    expect(imaging.probeHint(tb, 0.521875, 'normal'), null);
    expect(imaging.probeHint(tb, 0.521875, 'right90'), null);
    }
    {
      final g = images['iki_sutun']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'rotate180')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 519);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.025, 1e-09));
    expect(m.x1, closeTo(0.975, 1e-09));
    expect(m.y0, closeTo(0.0, 1e-09));
    expect(m.y1, closeTo(0.8622754491017964, 1e-09));
    expect(m.glyphs, 1247);
    expect(m.glyphShare, closeTo(0.9048727756527524, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.3635613214270115, 1.3635613214270113e-07));
    expect(m.columns.length, 2);
    expect(m.columns[0].x0, closeTo(0.075, 1e-09));
    expect(m.columns[0].x1, closeTo(0.45, 1e-09));
    expect(m.columns[0].y0, closeTo(0.0, 1e-09));
    expect(m.columns[0].y1, closeTo(0.8622754491017964, 1e-09));
    expect(m.columns[0].cells, 255);
    expect(m.columns[0].sharp, closeTo(1.4243471371390968, 1.4243471371390966e-07));
    expect(m.columns[1].x0, closeTo(0.55, 1e-09));
    expect(m.columns[1].x1, closeTo(0.925, 1e-09));
    expect(m.columns[1].y0, closeTo(0.0, 1e-09));
    expect(m.columns[1].y1, closeTo(0.8622754491017964, 1e-09));
    expect(m.columns[1].cells, 255);
    expect(m.columns[1].sharp, closeTo(1.4251699815815817, 1.4251699815815817e-07));
    expect(m.summary, "yazı x %3–98 · y %0–86 · netlik 1.36 · bölüm 2");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'rotate180');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.8622754491017964, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      final lr = gd.reorient(gd.binnedLuma(g, 640, 360)!, 'rotate180');
      final q = gd.pageQuad(lr, band: 0.0);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.053125, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.946875, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.05389221556886228, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.946875, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.053125, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.9401197604790419, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'rotate180');
    expect(e!.summary, "dört kenarı görünüyor");
    expect(e!.cutSides, []);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.7326609281437126, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 4);
    expect(imaging.probeHint(tb, 1.9161676646706587, 'normal'), null);
    expect(imaging.probeHint(tb, 1.9161676646706587, 'right90'), null);
    }
    {
      final g = images['parlama']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'normal')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 311);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.2, 1e-09));
    expect(m.x1, closeTo(0.825, 1e-09));
    expect(m.y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.y1, closeTo(0.8888888888888888, 1e-09));
    expect(m.glyphs, 838);
    expect(m.glyphShare, closeTo(0.9991794310722101, 1e-09));
    expect(m.glare, closeTo(0.13333333333333333, 1e-09));
    expect(m.sharp, closeTo(1.4758385922391781, 1.4758385922391782e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.2, 1e-09));
    expect(m.columns[0].x1, closeTo(0.8, 1e-09));
    expect(m.columns[0].y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.columns[0].y1, closeTo(0.8888888888888888, 1e-09));
    expect(m.columns[0].cells, 310);
    expect(m.columns[0].sharp, closeTo(1.4758385922391781, 1.4758385922391782e-07));
    expect(m.summary, "yazı x %20–83 · y %22–89 · netlik 1.48 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "glare");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "glare");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "glare");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      final lr = gd.binnedLuma(g, 640, 360)!;
      final q = gd.pageQuad(lr, band: 0.075);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.153125, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.846875, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.846875, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.95, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.153125, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.95, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'normal');
    expect(e!.summary, "dört kenarı görünüyor");
    expect(e!.cutSides, []);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.5704166666666668, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 2);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'normal'), null);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'right90'), null);
    }
    {
      final g = images['alt_bos']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'normal')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 80);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.25, 1e-09));
    expect(m.x1, closeTo(0.75, 1e-09));
    expect(m.y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.y1, closeTo(0.4, 1e-09));
    expect(m.glyphs, 202);
    expect(m.glyphShare, closeTo(1.0, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(1.4414317814751922, 1.441431781475192e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.25, 1e-09));
    expect(m.columns[0].x1, closeTo(0.75, 1e-09));
    expect(m.columns[0].y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.columns[0].y1, closeTo(0.4, 1e-09));
    expect(m.columns[0].cells, 80);
    expect(m.columns[0].sharp, closeTo(1.4414317814751922, 1.441431781475192e-07));
    expect(m.summary, "yazı x %25–75 · y %22–40 · netlik 1.44 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.5, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.5, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.5, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.5, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.5, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.5, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      final lr = gd.binnedLuma(g, 640, 360)!;
      final q = gd.pageQuad(lr, band: 0.075);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.203125, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.796875, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.796875, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.95, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.203125, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.95, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'normal');
    expect(e!.summary, "dört kenarı görünüyor");
    expect(e!.cutSides, []);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.48819444444444443, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 1);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'normal'), null);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'right90'), null);
    }
    {
      final g = images['duz']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'normal')!;
    expect(m.hasPage, false);
    expect(m.hasText, false);
    expect(m.cells, 0);
    expect(m.paper, closeTo(128.0, 1.28e-07));
    expect(m.x0, closeTo(0.0, 1e-09));
    expect(m.x1, closeTo(0.0, 1e-09));
    expect(m.y0, closeTo(0.0, 1e-09));
    expect(m.y1, closeTo(0.0, 1e-09));
    expect(m.glyphs, -1);
    expect(m.glyphShare, closeTo(1.0, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(0.0, 1e-07));
    expect(m.columns.length, 0);
    expect(m.summary, "yazı bulunamadı");
    expect(gd.documentVerdict(m), "no_page");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "no_text");
    expect(dd.fill, closeTo(0.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "no_text");
    expect(dd.fill, closeTo(0.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "no_text");
    expect(dd.fill, closeTo(0.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "no_text");
    expect(dd.fill, closeTo(0.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "no_text");
    expect(dd.fill, closeTo(0.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "no_text");
    expect(dd.fill, closeTo(0.0, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      final lr = gd.binnedLuma(g, 640, 360)!;
      final q = gd.pageQuad(lr, band: 0.075);
    expect(q, null);
      final e = gd.detectEdges(g, 640, 360, orientation: 'normal');
    expect(e, null);
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 0);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'normal'), null);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'right90'), null);
    }
    {
      final g = images['bulanik']!;
      final m = gd.analyzeGray(g, 640, 360, orientation: 'normal')!;
    expect(m.hasPage, true);
    expect(m.hasText, true);
    expect(m.cells, 299);
    expect(m.paper, closeTo(225.0, 2.2500000000000002e-07));
    expect(m.x0, closeTo(0.25, 1e-09));
    expect(m.x1, closeTo(0.75, 1e-09));
    expect(m.y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.y1, closeTo(0.8888888888888888, 1e-09));
    expect(m.glyphs, 630);
    expect(m.glyphShare, closeTo(0.8959742351046699, 1e-09));
    expect(m.glare, closeTo(0.0, 1e-09));
    expect(m.sharp, closeTo(0.7284382425622861, 1e-07));
    expect(m.columns.length, 1);
    expect(m.columns[0].x0, closeTo(0.25, 1e-09));
    expect(m.columns[0].x1, closeTo(0.75, 1e-09));
    expect(m.columns[0].y0, closeTo(0.2222222222222222, 1e-09));
    expect(m.columns[0].y1, closeTo(0.8888888888888888, 1e-09));
    expect(m.columns[0].cells, 299);
    expect(m.columns[0].sharp, closeTo(0.7284382425622861, 1e-07));
    expect(m.summary, "yazı x %25–75 · y %22–89 · netlik 0.73 · bölüm 1");
    expect(gd.documentVerdict(m), "document");
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.3);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.45);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: true, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      {
        final (c, _) = gd.configFor(glare: false, sharpness: 1, orientation: 'normal');
        final dd = gd.decide(m, c, 0.6);
    expect(dd.advice, "ok");
    expect(dd.fill, closeTo(0.6666666666666666, 1e-09));
    expect(dd.scale, closeTo(1.0, 1e-09));
    expect(dd.shift, closeTo(0.0, 1e-09));
      }
      final lr = gd.binnedLuma(g, 640, 360)!;
      final q = gd.pageQuad(lr, band: 0.075);
      expect(q, isNotNull);
    expect(q!.$1[0].$1, closeTo(0.203125, 1e-09));
    expect(q!.$1[0].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[1].$1, closeTo(0.796875, 1e-09));
    expect(q!.$1[1].$2, closeTo(0.12777777777777777, 1e-09));
    expect(q!.$1[2].$1, closeTo(0.796875, 1e-09));
    expect(q!.$1[2].$2, closeTo(0.95, 1e-09));
    expect(q!.$1[3].$1, closeTo(0.203125, 1e-09));
    expect(q!.$1[3].$2, closeTo(0.95, 1e-09));
    expect(q!.$2, closeTo(1.0, 1e-09));
      final e = gd.detectEdges(g, 640, 360, orientation: 'normal');
    expect(e!.summary, "dört kenarı görünüyor");
    expect(e!.cutSides, []);
    expect(e!.isReliable, true);
    expect(e!.area, closeTo(0.48819444444444443, 1e-09));
      final tb = imaging.textBoxes(lr);
    expect(tb.length, 2);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'normal'), null);
    expect(imaging.probeHint(tb, 1.7777777777777777, 'right90'), null);
    }
  });
  test('öneri, konuşan yönlendirme, tarif ve kenarlar', () {
    {
      final e = gd.evaluate(0.4, 0.6, 0.075, 0.475, 120, 0.9, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "closer");
    expect(e.fill, closeTo(0.39999999999999997, 1e-09));
    expect(e.scale, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.53, 0.4, 0.6, 400, 0.4, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(1.0, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.51, 0.1, 0.3, 20, 0.5, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(1.0, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.24, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.2, 0.1, 0.5, 120, 0.4, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "closer");
    expect(e.fill, closeTo(0.4, 1e-09));
    expect(e.scale, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.31, 0.2, 0.8, 120, 0.9, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.6000000000000001, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.33999999999999997, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.53, 0.1, 0.2, 120, 0.9, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.5, 1e-09));
    expect(e.scale, closeTo(1.4, 1.4e-09));
    expect(e.shift, closeTo(0.13428571428571423, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.53, 0.1, 0.5, 20, 0.5, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(1.0, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.0, 0.2, 0.4, 1.0, 400, 0.5, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.4, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 0.7, 0.08, 0.68, 60, 0.9, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "glare");
    expect(e.fill, closeTo(0.6000000000000001, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.81, 0.075, 0.475, 120, 0.5, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.08999999999999997, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 1.0, 0.1, 0.3, 20, 0.2, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "farther");
    expect(e.fill, closeTo(0.97, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 1.0, 0.2, 1.0, 60, 0.4, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(1.4, 1.4e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.15, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.63, 0.1, 0.3, 20, 0.5, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(1.2, 1.2e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 0.7, 0.1, 0.5, 120, 0.2, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "closer");
    expect(e.fill, closeTo(0.49999999999999994, 1e-09));
    expect(e.scale, closeTo(1.4000000000000001, 1.4000000000000001e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 1.0, 0.1, 0.7, 20, 0.4, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(1.4, 1.4e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.15, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 0.7, 0.075, 0.275, 60, 0.2, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.49999999999999994, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.0, 0.1, 0.4, 0.8, 120, 0.2, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.4, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.45, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 1.0, 0.2, 1.0, 400, 0.4, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "farther");
    expect(e.fill, closeTo(0.97, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 1.0, 0.08, 0.48, 20, 0.4, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.1, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.2, 0.075, 0.275, 120, 0.9, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "closer");
    expect(e.fill, closeTo(0.2, 1e-09));
    expect(e.scale, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.9, 0.1, 0.3, 120, 0.4, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.8, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 1.0, 0.2, 0.8, 20, 0.5, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(0.7, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.15, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.11, 0.1, 1.0, 20, 0.4, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.9, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.44, 1e-09));
    }
    {
      final e = gd.evaluate(0.4, 0.9, 0.2, 0.4, 120, 0.5, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(0.5, 1e-09));
    expect(e.scale, closeTo(1.4, 1.4e-09));
    expect(e.shift, closeTo(0.06428571428571432, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.53, 0.4, 1.0, 120, 0.2, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(1.0, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 0.4, 0.075, 0.975, 60, 0.4, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.9, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 0.8, 0.075, 0.175, 20, 0.4, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(1.2000000000000002, 1.2000000000000002e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 1.0, 0.075, 0.175, 60, 0.9, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(0.8, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.1, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 1.0, 0.4, 1.0, 20, 0.9, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(0.9, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.05, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.51, 0.08, 0.48, 20, 0.4, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.5, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.24, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.3, 0.1, 0.7, 20, 0.9, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.33, 0.2, 0.6, 60, 0.4, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.6000000000000001, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.23, 0.4, 0.8, 400, 0.2, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.4, 1e-09));
    expect(e.scale, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.shift, closeTo(0.17625000000000002, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.805, 0.08, 0.18, 120, 0.9, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.09499999999999997, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 0.5, 0.08, 0.68, 120, 0.5, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(0.6000000000000001, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.63, 0.08, 0.28, 400, 0.2, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.605, 0.075, 0.475, 400, 0.4, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(1.2, 1.2e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.195, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.81, 0.075, 0.275, 20, 0.9, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.8, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.08999999999999997, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 0.8, 0.08, 0.68, 120, 0.5, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(0.6000000000000001, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 0.5, 0.08, 0.18, 400, 0.2, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "closer");
    expect(e.fill, closeTo(0.2, 1e-09));
    expect(e.scale, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 0.5, 0.08, 0.18, 60, 0.9, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(0.3, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.4, 0.7, 0.1, 0.5, 60, 0.5, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(0.5999999999999999, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.105, 0.075, 0.275, 400, 0.2, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.2, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.445, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 1.0, 0.4, 1.0, 60, 0.5, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(0.8, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.1, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.205, 0.08, 0.18, 20, 0.5, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.39999999999999997, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.395, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.4, 0.08, 0.68, 60, 0.2, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.6000000000000001, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.23, 0.075, 0.175, 60, 0.2, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.2, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.6, 0.2, 0.8, 60, 0.2, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(1.0, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 0.4, 0.08, 0.28, 400, 0.2, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "closer");
    expect(e.fill, closeTo(0.20000000000000007, 1e-09));
    expect(e.scale, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.7, 0.075, 0.175, 60, 0.4, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 1.0, 0.4, 0.8, 400, 0.5, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "farther");
    expect(e.fill, closeTo(1.98, 1.98e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 1.0, 0.1, 0.5, 400, 0.9, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(1.4, 1.4e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.15, 1e-09));
    }
    {
      final e = gd.evaluate(0.0, 0.3, 0.2, 0.8, 400, 0.2, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.6000000000000001, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.35, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 1.0, 0.4, 1.0, 120, 0.4, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(0.7, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.15, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.23, 0.4, 1.0, 20, 0.5, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 1.0, 0.075, 0.175, 60, 0.9, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(0.7, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.15, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.305, 0.1, 0.2, 20, 0.2, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.34500000000000003, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.3, 0.2, 0.6, 400, 0.4, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.39999999999999997, 1e-09));
    expect(e.scale, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.shift, closeTo(0.10625000000000007, 1e-09));
    }
    {
      final e = gd.evaluate(0.0, 0.3, 0.2, 0.6, 400, 0.2, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.35, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.21, 0.08, 0.28, 400, 0.5, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.39999999999999997, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.39, 1e-09));
    }
    {
      final e = gd.evaluate(0.4, 0.6, 0.075, 0.975, 60, 0.4, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.9, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.81, 0.2, 0.4, 60, 0.5, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.08999999999999997, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.33, 0.4, 1.0, 120, 0.5, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(0.6000000000000001, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.61, 0.08, 0.98, 400, 0.2, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.9, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.19, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 1.0, 0.08, 0.18, 400, 0.5, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "farther");
    expect(e.fill, closeTo(1.94, 1.94e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.4, 1.0, 0.075, 0.675, 20, 0.4, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(1.2, 1.2e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.2, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.2, 0.08, 0.48, 20, 0.9, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(0.39999999999999997, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.53, 0.4, 1.0, 400, 0.5, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "glare");
    expect(e.fill, closeTo(1.0, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.21, 0.08, 0.18, 120, 0.5, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.19999999999999998, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.39, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.33, 0.2, 1.0, 60, 0.5, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(0.8, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 0.3, 0.08, 0.68, 120, 0.2, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.6000000000000001, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.7, 0.08, 0.48, 20, 0.2, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(1.2, 1.2e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 1.0, 0.2, 0.8, 120, 0.2, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.1, 1e-09));
    }
    {
      final e = gd.evaluate(0.4, 0.7, 0.2, 0.4, 120, 0.2, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.5999999999999999, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.0, 0.5, 0.4, 0.6, 120, 0.2, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.5, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.25, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 1.0, 0.075, 0.975, 20, 0.4, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "farther");
    expect(e.fill, closeTo(0.995, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 1.0, 0.2, 0.8, 400, 0.2, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(0.8, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.1, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 1.0, 0.1, 0.3, 60, 0.5, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.1, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 1.0, 0.4, 1.0, 60, 0.5, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(0.8, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.1, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.7, 0.1, 0.5, 120, 0.4, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.31, 0.08, 0.28, 120, 0.4, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.3, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.33999999999999997, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.605, 0.08, 0.18, 60, 0.9, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(1.2, 1.2e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.195, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.505, 0.2, 0.4, 20, 0.9, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.5, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.245, 1e-09));
    }
    {
      final e = gd.evaluate(0.4, 1.0, 0.08, 0.48, 120, 0.4, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_right");
    expect(e.fill, closeTo(1.2, 1.2e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.2, 1e-09));
    }
    {
      final e = gd.evaluate(0.4, 0.5, 0.075, 0.475, 120, 0.2, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "closer");
    expect(e.fill, closeTo(0.39999999999999997, 1e-09));
    expect(e.scale, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.63, 0.1, 0.2, 120, 0.2, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.1, 0.6, 0.4, 0.8, 400, 0.5, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(1.0, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 1.0, 0.075, 0.175, 60, 0.5, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "farther");
    expect(e.fill, closeTo(0.97, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.21, 0.4, 0.8, 400, 0.5, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.4, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.39, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 0.7, 0.4, 0.6, 60, 0.4, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.49999999999999994, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.0, 0.1, 0.4, 1.0, 20, 0.5, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.45, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 0.8, 0.2, 1.0, 20, 0.9, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "glare");
    expect(e.fill, closeTo(0.8, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.13, 0.075, 0.175, 20, 0.4, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.1, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.505, 0.08, 0.48, 120, 0.9, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.5, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.245, 1e-09));
    }
    {
      final e = gd.evaluate(0.4, 0.6, 0.1, 1.0, 60, 0.4, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.9, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.31, 0.08, 0.28, 20, 0.2, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.33999999999999997, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.81, 0.4, 1.0, 400, 0.4, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.8, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.08999999999999997, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.305, 0.2, 1.0, 20, 0.2, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.8, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.34500000000000003, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.83, 0.08, 0.98, 120, 0.4, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(1.5999999999999999, 1.6e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 0.9, 0.08, 0.68, 120, 0.4, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(0.6000000000000001, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.0, 0.3, 0.2, 0.4, 20, 0.5, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.35, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 1.0, 0.08, 0.68, 60, 0.5, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "farther");
    expect(e.fill, closeTo(1.99, 1.99e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.0, 0.2, 0.075, 0.275, 60, 0.2, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.2, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.4, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.105, 0.4, 0.5, 400, 0.5, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.09999999999999999, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.445, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.305, 0.08, 0.98, 120, 0.5, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.9, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.34500000000000003, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.61, 0.1, 1.0, 400, 0.2, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.9, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.19, 1e-09));
    }
    {
      final e = gd.evaluate(0.4, 0.5, 0.08, 0.48, 400, 0.2, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "closer");
    expect(e.fill, closeTo(0.39999999999999997, 1e-09));
    expect(e.scale, closeTo(1.6, 1.6000000000000003e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.0, 0.5, 0.1, 0.5, 400, 0.9, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(1.0, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.25, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.21, 0.08, 0.18, 20, 0.5, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.19999999999999998, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.39, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.61, 0.4, 0.5, 400, 0.5, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.6, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.19, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.33, 0.1, 0.2, 20, 0.9, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "ok");
    expect(e.fill, closeTo(0.30000000000000004, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.3, 0.8, 0.1, 0.5, 60, 0.2, 0.5, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(1.0, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.2, 0.8, 0.4, 0.5, 400, 0.5, 0.5, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "glare");
    expect(e.fill, closeTo(1.2000000000000002, 1.2000000000000002e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.01, 0.51, 0.4, 0.6, 60, 0.4, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.5, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.24, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.105, 0.4, 0.8, 400, 0.9, 1.0, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.4, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.445, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.205, 0.1, 0.3, 60, 0.9, 1.0, 0.03, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.19999999999999998, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.395, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.605, 0.4, 0.8, 60, 0.2, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(1.2, 1.2e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.195, 1e-09));
    }
    {
      final e = gd.evaluate(0.4, 0.9, 0.08, 0.98, 120, 0.4, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "blurry");
    expect(e.fill, closeTo(1.0, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.03, 0.83, 0.075, 0.275, 120, 0.5, 1.0, 0.05, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "glare");
    expect(e.fill, closeTo(0.7999999999999999, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.0, 1e-09));
    }
    {
      final e = gd.evaluate(0.005, 0.205, 0.08, 0.28, 120, 0.4, 0.5, 0.0, gd.GuidanceConfig(), 0.45);
    expect(e.advice, "move_left");
    expect(e.fill, closeTo(0.39999999999999997, 1e-09));
    expect(e.scale, closeTo(1.0, 1e-09));
    expect(e.shift, closeTo(0.395, 1e-09));
    }
    expect(gd.amountWord(0.0), "azıcık");
    expect(gd.amountWord(0.03), "azıcık");
    expect(gd.amountWord(0.05), "biraz");
    expect(gd.amountWord(0.1), "biraz");
    expect(gd.amountWord(0.14), "epey");
    expect(gd.amountWord(0.3), "epey");
    {
      final eng = gd.GuidanceEngine(describe: false);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["ok|null|False|Konum uygun — sabit tutun", "ok|null|False|Konum uygun — sabit tutun", "ok|null|True|Konum uygun — sabit tutun", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: true);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["ok|Tek sayfa görünüyor, tam sığıyor.|False|Konum uygun — sabit tutun", "ok|null|False|Konum uygun — sabit tutun", "ok|null|True|Konum uygun — sabit tutun", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: false);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["move_left|null|False|Epey sola", "move_left|Epey sola.|False|Epey sola", "move_left|null|False|Epey sola", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|Biraz daha sola.|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "ok|Tamam, sabit tutun.|False|Konum uygun — sabit tutun", "ok|null|False|Konum uygun — sabit tutun", "ok|null|True|Konum uygun — sabit tutun", "null|null|False|Çekiliyor…"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: true);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["move_left|null|False|Epey sola", "move_left|Tek sayfa görünüyor, sol tarafı kesik. Epey sola.|False|Epey sola", "move_left|null|False|Epey sola", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|Biraz daha sola.|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "ok|Tamam. Tek sayfa görünüyor, tam sığıyor.|False|Konum uygun — sabit tutun", "ok|null|False|Konum uygun — sabit tutun", "ok|null|True|Konum uygun — sabit tutun", "null|null|False|Çekiliyor…"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: false);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 13.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 13.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 13.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 13.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 14.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 14.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 14.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 14.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["farther|null|False|Uzaklaşın", "farther|Uzaklaşın.|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|Biraz daha uzaklaşın.|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|Daha fazla uzaklaşın.|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: true);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 13.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 13.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 13.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 13.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 14.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 14.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 14.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 14.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["farther|null|False|Uzaklaşın", "farther|Tek sayfa görünüyor, iki yanı kesik. Uzaklaşın.|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|Biraz daha uzaklaşın.|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|Daha fazla uzaklaşın.|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın", "farther|null|False|Uzaklaşın"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: false);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["closer|null|False|Yaklaşın", "closer|Yaklaşın.|False|Yaklaşın", "closer|null|False|Yaklaşın", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|Biraz daha yaklaşın.|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: true);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 0.55..y0 = 0.4..y1 = 0.55..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["closer|null|False|Yaklaşın", "closer|Tek sayfa görünüyor, tam sığıyor. Yaklaşın.|False|Yaklaşın", "closer|null|False|Yaklaşın", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|Biraz daha yaklaşın.|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın", "closer|null|False|Yaklaşın"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: false);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["blurry|null|False|Görüntü net değil", "blurry|Bulanık, sabit tutun.|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|Hâlâ bulanık, yaklaşın.|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|Bulanık, uzaklaşın.|False|Görüntü net değil"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: true);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 0.2..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["blurry|null|False|Görüntü net değil", "blurry|Tek sayfa görünüyor, tam sığıyor. Bulanık, sabit tutun.|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|Hâlâ bulanık, yaklaşın.|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|null|False|Görüntü net değil", "blurry|Bulanık, uzaklaşın.|False|Görüntü net değil"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: false);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 7.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 7.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 8.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 8.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 8.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 8.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 9.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 9.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 9.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 9.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 10.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 10.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 10.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 10.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 11.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 11.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 11.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 11.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 12.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 12.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|Parlama. Kamerayı eğin.|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|Parlama. Kamerayı eğin.|False|Parlama var — açıyı ya da ışığı değiştirin", "ok|null|False|Konum uygun — sabit tutun", "ok|null|False|Konum uygun — sabit tutun", "ok|null|True|Konum uygun — sabit tutun", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: true);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 7.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 7.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 8.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 8.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 8.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 8.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 9.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 9.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 9.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 9.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 10.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 10.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 10.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 10.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 11.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 11.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 11.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 11.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 12.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.1..glyphs = 200..glyphShare = 0.95), 12.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|Tek sayfa görünüyor, tam sığıyor. Parlama. Kamerayı eğin.|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|null|False|Parlama var — açıyı ya da ışığı değiştirin", "glare|Parlama. Kamerayı eğin.|False|Parlama var — açıyı ya da ışığı değiştirin", "ok|null|False|Konum uygun — sabit tutun", "ok|null|False|Konum uygun — sabit tutun", "ok|null|True|Konum uygun — sabit tutun", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: false);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["move_left|null|False|Epey sola", "move_left|Epey sola.|False|Epey sola", "move_left|null|False|Epey sola", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|Doğru. Epey daha sola.|False|Epey sola", "ok|Tamam, sabit tutun.|False|Konum uygun — sabit tutun", "ok|null|False|Konum uygun — sabit tutun", "ok|null|True|Konum uygun — sabit tutun", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…"]);
    }
    {
      final eng = gd.GuidanceEngine(describe: true);
      final got = <String>[];
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 0.75, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.0, 0.1); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 1.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.7..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 2.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 3.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 4.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 5.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 6.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.05..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 7.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 8.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 9.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 10.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 11.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.0, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.25, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.5, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      { final r = eng.step((gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.4..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95), 12.75, 1.0); got.add('${r.advice}|${r.speak}|${r.capture ? 'True' : 'False'}|${r.status}'); }
      expect(got, ["move_left|null|False|Epey sola", "move_left|Tek sayfa görünüyor, sol tarafı kesik. Epey sola.|False|Epey sola", "move_left|null|False|Epey sola", "null|null|False|Kamera hareket ediyor…", "null|null|False|Kamera hareket ediyor…", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|null|False|Epey sola", "move_left|Doğru. Epey daha sola.|False|Epey sola", "ok|Tamam. Tek sayfa görünüyor, tam sığıyor.|False|Konum uygun — sabit tutun", "ok|null|False|Konum uygun — sabit tutun", "ok|null|True|Konum uygun — sabit tutun", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…", "null|null|False|Çekiliyor…"]);
    }
    expect(gd.GuidanceEngine().phrase('move_left', again: false, trend: 'steady', stuck: false), "Azıcık sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: false, trend: 'steady', stuck: true), "Daha fazla sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: false, trend: 'better', stuck: false), "Doğru. Azıcık daha sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: false, trend: 'better', stuck: true), "Doğru. Azıcık daha sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: false, trend: 'worse', stuck: false), "Ters yön. Azıcık sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: false, trend: 'worse', stuck: true), "Ters yön. Azıcık sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: false, trend: 'overshoot', stuck: false), "Fazla oldu. Azıcık sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: false, trend: 'overshoot', stuck: true), "Fazla oldu. Azıcık sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: true, trend: 'steady', stuck: false), "Biraz daha sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: true, trend: 'steady', stuck: true), "Daha fazla sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: true, trend: 'better', stuck: false), "Doğru. Azıcık daha sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: true, trend: 'better', stuck: true), "Doğru. Azıcık daha sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: true, trend: 'worse', stuck: false), "Ters yön. Azıcık sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: true, trend: 'worse', stuck: true), "Ters yön. Azıcık sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: true, trend: 'overshoot', stuck: false), "Fazla oldu. Azıcık sola.");
    expect(gd.GuidanceEngine().phrase('move_left', again: true, trend: 'overshoot', stuck: true), "Fazla oldu. Azıcık sola.");
    expect(gd.GuidanceEngine().statusText('move_left'), "Azıcık sola");
    expect(gd.GuidanceEngine().phrase('move_right', again: false, trend: 'steady', stuck: false), "Azıcık sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: false, trend: 'steady', stuck: true), "Daha fazla sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: false, trend: 'better', stuck: false), "Doğru. Azıcık daha sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: false, trend: 'better', stuck: true), "Doğru. Azıcık daha sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: false, trend: 'worse', stuck: false), "Ters yön. Azıcık sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: false, trend: 'worse', stuck: true), "Ters yön. Azıcık sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: false, trend: 'overshoot', stuck: false), "Fazla oldu. Azıcık sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: false, trend: 'overshoot', stuck: true), "Fazla oldu. Azıcık sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: true, trend: 'steady', stuck: false), "Biraz daha sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: true, trend: 'steady', stuck: true), "Daha fazla sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: true, trend: 'better', stuck: false), "Doğru. Azıcık daha sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: true, trend: 'better', stuck: true), "Doğru. Azıcık daha sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: true, trend: 'worse', stuck: false), "Ters yön. Azıcık sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: true, trend: 'worse', stuck: true), "Ters yön. Azıcık sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: true, trend: 'overshoot', stuck: false), "Fazla oldu. Azıcık sağa.");
    expect(gd.GuidanceEngine().phrase('move_right', again: true, trend: 'overshoot', stuck: true), "Fazla oldu. Azıcık sağa.");
    expect(gd.GuidanceEngine().statusText('move_right'), "Azıcık sağa");
    expect(gd.GuidanceEngine().phrase('move_up', again: false, trend: 'steady', stuck: false), "Azıcık yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: false, trend: 'steady', stuck: true), "Daha fazla yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: false, trend: 'better', stuck: false), "Doğru. Azıcık daha yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: false, trend: 'better', stuck: true), "Doğru. Azıcık daha yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: false, trend: 'worse', stuck: false), "Ters yön. Azıcık yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: false, trend: 'worse', stuck: true), "Ters yön. Azıcık yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: false, trend: 'overshoot', stuck: false), "Fazla oldu. Azıcık yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: false, trend: 'overshoot', stuck: true), "Fazla oldu. Azıcık yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: true, trend: 'steady', stuck: false), "Biraz daha yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: true, trend: 'steady', stuck: true), "Daha fazla yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: true, trend: 'better', stuck: false), "Doğru. Azıcık daha yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: true, trend: 'better', stuck: true), "Doğru. Azıcık daha yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: true, trend: 'worse', stuck: false), "Ters yön. Azıcık yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: true, trend: 'worse', stuck: true), "Ters yön. Azıcık yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: true, trend: 'overshoot', stuck: false), "Fazla oldu. Azıcık yukarı.");
    expect(gd.GuidanceEngine().phrase('move_up', again: true, trend: 'overshoot', stuck: true), "Fazla oldu. Azıcık yukarı.");
    expect(gd.GuidanceEngine().statusText('move_up'), "Azıcık yukarı");
    expect(gd.GuidanceEngine().phrase('move_down', again: false, trend: 'steady', stuck: false), "Azıcık aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: false, trend: 'steady', stuck: true), "Daha fazla aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: false, trend: 'better', stuck: false), "Doğru. Azıcık daha aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: false, trend: 'better', stuck: true), "Doğru. Azıcık daha aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: false, trend: 'worse', stuck: false), "Ters yön. Azıcık aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: false, trend: 'worse', stuck: true), "Ters yön. Azıcık aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: false, trend: 'overshoot', stuck: false), "Fazla oldu. Azıcık aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: false, trend: 'overshoot', stuck: true), "Fazla oldu. Azıcık aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: true, trend: 'steady', stuck: false), "Biraz daha aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: true, trend: 'steady', stuck: true), "Daha fazla aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: true, trend: 'better', stuck: false), "Doğru. Azıcık daha aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: true, trend: 'better', stuck: true), "Doğru. Azıcık daha aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: true, trend: 'worse', stuck: false), "Ters yön. Azıcık aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: true, trend: 'worse', stuck: true), "Ters yön. Azıcık aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: true, trend: 'overshoot', stuck: false), "Fazla oldu. Azıcık aşağı.");
    expect(gd.GuidanceEngine().phrase('move_down', again: true, trend: 'overshoot', stuck: true), "Fazla oldu. Azıcık aşağı.");
    expect(gd.GuidanceEngine().statusText('move_down'), "Azıcık aşağı");
    expect(gd.GuidanceEngine().phrase('farther', again: false, trend: 'steady', stuck: false), "Uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: false, trend: 'steady', stuck: true), "Daha fazla uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: false, trend: 'better', stuck: false), "Uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: false, trend: 'better', stuck: true), "Daha fazla uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: false, trend: 'worse', stuck: false), "Uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: false, trend: 'worse', stuck: true), "Daha fazla uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: false, trend: 'overshoot', stuck: false), "Fazla oldu. Uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: false, trend: 'overshoot', stuck: true), "Fazla oldu. Uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: true, trend: 'steady', stuck: false), "Biraz daha uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: true, trend: 'steady', stuck: true), "Daha fazla uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: true, trend: 'better', stuck: false), "Biraz daha uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: true, trend: 'better', stuck: true), "Daha fazla uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: true, trend: 'worse', stuck: false), "Biraz daha uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: true, trend: 'worse', stuck: true), "Daha fazla uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: true, trend: 'overshoot', stuck: false), "Fazla oldu. Uzaklaşın.");
    expect(gd.GuidanceEngine().phrase('farther', again: true, trend: 'overshoot', stuck: true), "Fazla oldu. Uzaklaşın.");
    expect(gd.GuidanceEngine().statusText('farther'), "Uzaklaşın");
    expect(gd.GuidanceEngine().phrase('closer', again: false, trend: 'steady', stuck: false), "Biraz yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: false, trend: 'steady', stuck: true), "Daha fazla yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: false, trend: 'better', stuck: false), "Doğru. Biraz daha yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: false, trend: 'better', stuck: true), "Doğru. Biraz daha yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: false, trend: 'worse', stuck: false), "Ters yön. Yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: false, trend: 'worse', stuck: true), "Ters yön. Yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: false, trend: 'overshoot', stuck: false), "Fazla oldu. Yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: false, trend: 'overshoot', stuck: true), "Fazla oldu. Yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: true, trend: 'steady', stuck: false), "Biraz daha yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: true, trend: 'steady', stuck: true), "Daha fazla yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: true, trend: 'better', stuck: false), "Doğru. Biraz daha yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: true, trend: 'better', stuck: true), "Doğru. Biraz daha yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: true, trend: 'worse', stuck: false), "Ters yön. Yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: true, trend: 'worse', stuck: true), "Ters yön. Yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: true, trend: 'overshoot', stuck: false), "Fazla oldu. Yaklaşın.");
    expect(gd.GuidanceEngine().phrase('closer', again: true, trend: 'overshoot', stuck: true), "Fazla oldu. Yaklaşın.");
    expect(gd.GuidanceEngine().statusText('closer'), "Biraz yaklaşın");
    expect(gd.GuidanceEngine().phrase('no_text', again: false, trend: 'steady', stuck: false), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: false, trend: 'steady', stuck: true), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: false, trend: 'better', stuck: false), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: false, trend: 'better', stuck: true), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: false, trend: 'worse', stuck: false), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: false, trend: 'worse', stuck: true), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: false, trend: 'overshoot', stuck: false), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: false, trend: 'overshoot', stuck: true), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: true, trend: 'steady', stuck: false), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: true, trend: 'steady', stuck: true), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: true, trend: 'better', stuck: false), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: true, trend: 'better', stuck: true), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: true, trend: 'worse', stuck: false), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: true, trend: 'worse', stuck: true), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: true, trend: 'overshoot', stuck: false), "Yazı yok.");
    expect(gd.GuidanceEngine().phrase('no_text', again: true, trend: 'overshoot', stuck: true), "Yazı yok.");
    expect(gd.GuidanceEngine().statusText('no_text'), "Yazı yok");
    expect(gd.GuidanceEngine().phrase('blurry', again: false, trend: 'steady', stuck: false), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: false, trend: 'steady', stuck: true), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: false, trend: 'better', stuck: false), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: false, trend: 'better', stuck: true), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: false, trend: 'worse', stuck: false), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: false, trend: 'worse', stuck: true), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: false, trend: 'overshoot', stuck: false), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: false, trend: 'overshoot', stuck: true), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: true, trend: 'steady', stuck: false), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: true, trend: 'steady', stuck: true), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: true, trend: 'better', stuck: false), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: true, trend: 'better', stuck: true), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: true, trend: 'worse', stuck: false), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: true, trend: 'worse', stuck: true), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: true, trend: 'overshoot', stuck: false), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().phrase('blurry', again: true, trend: 'overshoot', stuck: true), "Bulanık, sabit tutun.");
    expect(gd.GuidanceEngine().statusText('blurry'), "Görüntü net değil");
    expect(gd.GuidanceEngine().phrase('glare', again: false, trend: 'steady', stuck: false), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: false, trend: 'steady', stuck: true), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: false, trend: 'better', stuck: false), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: false, trend: 'better', stuck: true), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: false, trend: 'worse', stuck: false), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: false, trend: 'worse', stuck: true), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: false, trend: 'overshoot', stuck: false), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: false, trend: 'overshoot', stuck: true), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: true, trend: 'steady', stuck: false), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: true, trend: 'steady', stuck: true), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: true, trend: 'better', stuck: false), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: true, trend: 'better', stuck: true), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: true, trend: 'worse', stuck: false), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: true, trend: 'worse', stuck: true), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: true, trend: 'overshoot', stuck: false), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().phrase('glare', again: true, trend: 'overshoot', stuck: true), "Parlama. Kamerayı eğin.");
    expect(gd.GuidanceEngine().statusText('glare'), "Parlama var — açıyı ya da ışığı değiştirin");
    expect(gd.GuidanceEngine().phrase('ok', again: false, trend: 'steady', stuck: false), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: false, trend: 'steady', stuck: true), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: false, trend: 'better', stuck: false), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: false, trend: 'better', stuck: true), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: false, trend: 'worse', stuck: false), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: false, trend: 'worse', stuck: true), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: false, trend: 'overshoot', stuck: false), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: false, trend: 'overshoot', stuck: true), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: true, trend: 'steady', stuck: false), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: true, trend: 'steady', stuck: true), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: true, trend: 'better', stuck: false), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: true, trend: 'better', stuck: true), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: true, trend: 'worse', stuck: false), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: true, trend: 'worse', stuck: true), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: true, trend: 'overshoot', stuck: false), "Çekiyorum.");
    expect(gd.GuidanceEngine().phrase('ok', again: true, trend: 'overshoot', stuck: true), "Çekiyorum.");
    expect(gd.GuidanceEngine().statusText('ok'), "Konum uygun — sabit tutun");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false)], null), "Tek sayfa görünüyor, tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "Tek sayfa görünüyor, kenarlarıyla birlikte tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfa kadraja sığmıyor, yalnız bir kısmı görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "Tek sayfa görünüyor, tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın sol ve alt kenarları kadrajın dışında kalıyor.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false)], null), "Tek sayfa görünüyor, sol tarafı kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "Tek sayfa görünüyor, sol tarafı kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "Tek sayfa görünüyor, sol tarafı kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "Tek sayfa görünüyor, sol tarafı kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "Tek sayfa görünüyor, sol tarafı kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "Tek sayfa görünüyor, sol tarafı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: true)], null), "Tek sayfa görünüyor, alt ve üst kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: true)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "Tek sayfa görünüyor, alt ve üst kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: true)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "Tek sayfa görünüyor, alt ve üst kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: true)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "Tek sayfa görünüyor, alt ve üst kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: true)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "Tek sayfa görünüyor, alt ve üst kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: true)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "Tek sayfa görünüyor, alt ve üst kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], null), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: true, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], null), "İki sayfa görünüyor. Sağdaki tam sığıyor, soldakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: true, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "İki sayfa görünüyor. Sağdaki tam sığıyor, soldakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: true, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "İki sayfa görünüyor. Sağdaki tam sığıyor, soldakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: true, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "İki sayfa görünüyor. Sağdaki tam sığıyor, soldakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: true, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "İki sayfa görünüyor. Sağdaki tam sığıyor, soldakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: true, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "İki sayfa görünüyor. Sağdaki tam sığıyor, soldakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], null), "İki sayfa görünüyor. Soldaki tam sığıyor, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "İki sayfa görünüyor. Soldaki tam sığıyor, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "İki sayfa görünüyor. Soldaki tam sığıyor, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "İki sayfa görünüyor. Soldaki tam sığıyor, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "İki sayfa görünüyor. Soldaki tam sığıyor, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "İki sayfa görünüyor. Soldaki tam sığıyor, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], null), "İki sayfa görünüyor, ikisinin de bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "İki sayfa görünüyor, ikisinin de bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "İki sayfa görünüyor, ikisinin de bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "İki sayfa görünüyor, ikisinin de bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "İki sayfa görünüyor, ikisinin de bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "İki sayfa görünüyor, ikisinin de bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], null), "İki sayfa görünüyor. Soldakinin üst kısmı kesik, sağdakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "İki sayfa görünüyor. Soldakinin üst kısmı kesik, sağdakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "İki sayfa görünüyor. Soldakinin üst kısmı kesik, sağdakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "İki sayfa görünüyor. Soldakinin üst kısmı kesik, sağdakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "İki sayfa görünüyor. Soldakinin üst kısmı kesik, sağdakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "İki sayfa görünüyor. Soldakinin üst kısmı kesik, sağdakinin bir bölümü görünüyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], null), "Üç bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "Üç bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "Üç bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "Üç bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "Üç bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "Üç bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], null), "Üç bölüm görünüyor. Ortadaki tam sığıyor, soldakinin üst kısmı kesik, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "Üç bölüm görünüyor. Ortadaki tam sığıyor, soldakinin üst kısmı kesik, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "Üç bölüm görünüyor. Ortadaki tam sığıyor, soldakinin üst kısmı kesik, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "Üç bölüm görünüyor. Ortadaki tam sığıyor, soldakinin üst kısmı kesik, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "Üç bölüm görünüyor. Ortadaki tam sığıyor, soldakinin üst kısmı kesik, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: true)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "Üç bölüm görünüyor. Ortadaki tam sığıyor, soldakinin üst kısmı kesik, sağdakinin alt kısmı kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], null), "Üç bölüm görünüyor, hepsi kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "Üç bölüm görünüyor, hepsi kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "Üç bölüm görünüyor, hepsi kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "Üç bölüm görünüyor, hepsi kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "Üç bölüm görünüyor, hepsi kesik.");
    expect(gd.describeScene([gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false), gd.Part(left: true, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "Üç bölüm görünüyor, hepsi kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], null), "Dört bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "Dört bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "Dört bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "Dört bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "Dört bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "Dört bölüm görünüyor, hepsi tam sığıyor.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], null), "Dört bölüm görünüyor, bazıları kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9)), "Dört bölüm görünüyor, bazıları kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9)), "Dört bölüm görünüyor, bazıları kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.9)), "Dört bölüm görünüyor, bazıları kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.9)), "Dört bölüm görünüyor, bazıları kesik.");
    expect(gd.describeScene([gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: true, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false), gd.Part(left: false, right: false, top: false, bottom: false)], gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.9)), "Dört bölüm görünüyor, bazıları kesik.");
    {
      final e = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.8, gd.bandInsets('normal'));
    expect(e.gap('left'), closeTo(0.1, 1e-09));
    expect(e.state('left'), "clear");
    expect(e.gap('right'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('right'), "clear");
    expect(e.gap('top'), closeTo(0.02500000000000001, 1e-09));
    expect(e.state('top'), "unclear");
    expect(e.gap('bottom'), closeTo(0.050000000000000044, 1e-09));
    expect(e.state('bottom'), "clear");
    expect(e.summary, "kenarı belirsiz");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.68, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.2, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.8, gd.bandInsets('right90'));
    expect(e.gap('left'), closeTo(0.1, 1e-09));
    expect(e.state('left'), "clear");
    expect(e.gap('right'), closeTo(0.02499999999999998, 1e-09));
    expect(e.state('right'), "unclear");
    expect(e.gap('top'), closeTo(0.1, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(0.050000000000000044, 1e-09));
    expect(e.state('bottom'), "clear");
    expect(e.summary, "kenarı belirsiz");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.68, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.18500000000000003, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.7400000000000001, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.8, gd.bandInsets('left90'));
    expect(e.gap('left'), closeTo(0.02500000000000001, 1e-09));
    expect(e.state('left'), "unclear");
    expect(e.gap('right'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('right'), "clear");
    expect(e.gap('top'), closeTo(0.1, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(0.050000000000000044, 1e-09));
    expect(e.state('bottom'), "clear");
    expect(e.summary, "kenarı belirsiz");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.68, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.26, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8150000000000001, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.8, gd.bandInsets('rotate180'));
    expect(e.gap('left'), closeTo(0.1, 1e-09));
    expect(e.state('left'), "clear");
    expect(e.gap('right'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('right'), "clear");
    expect(e.gap('top'), closeTo(0.1, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(-0.024999999999999953, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.68, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.2, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.2775, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.6475, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.8, gd.bandInsets('normal'));
    expect(e.gap('left'), closeTo(0.1, 1e-09));
    expect(e.state('left'), "clear");
    expect(e.gap('right'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('right'), "clear");
    expect(e.gap('top'), closeTo(0.02500000000000001, 1e-09));
    expect(e.state('top'), "unclear");
    expect(e.gap('bottom'), closeTo(0.0, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.72, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.2, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.8, gd.bandInsets('right90'));
    expect(e.gap('left'), closeTo(0.1, 1e-09));
    expect(e.state('left'), "clear");
    expect(e.gap('right'), closeTo(0.02499999999999998, 1e-09));
    expect(e.state('right'), "unclear");
    expect(e.gap('top'), closeTo(0.1, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(0.0, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.72, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.18500000000000003, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.7400000000000001, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.8, gd.bandInsets('left90'));
    expect(e.gap('left'), closeTo(0.02500000000000001, 1e-09));
    expect(e.state('left'), "unclear");
    expect(e.gap('right'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('right'), "clear");
    expect(e.gap('top'), closeTo(0.1, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(0.0, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.72, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.26, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8150000000000001, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.8, gd.bandInsets('rotate180'));
    expect(e.gap('left'), closeTo(0.1, 1e-09));
    expect(e.state('left'), "clear");
    expect(e.gap('right'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('right'), "clear");
    expect(e.gap('top'), closeTo(0.1, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(-0.075, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.72, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.2, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.2775, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.6475, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.8, gd.bandInsets('normal'));
    expect(e.gap('left'), closeTo(0.0, 1e-09));
    expect(e.state('left'), "cut");
    expect(e.gap('right'), closeTo(0.0, 1e-09));
    expect(e.state('right'), "cut");
    expect(e.gap('top'), closeTo(-0.075, 1e-09));
    expect(e.state('top'), "cut");
    expect(e.gap('bottom'), closeTo(0.0, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: sol, sağ, üst, alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(1.0, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.2, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.8, gd.bandInsets('right90'));
    expect(e.gap('left'), closeTo(0.0, 1e-09));
    expect(e.state('left'), "cut");
    expect(e.gap('right'), closeTo(-0.075, 1e-09));
    expect(e.state('right'), "cut");
    expect(e.gap('top'), closeTo(0.0, 1e-09));
    expect(e.state('top'), "cut");
    expect(e.gap('bottom'), closeTo(0.0, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: sol, sağ, üst, alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(1.0, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.18500000000000003, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.7400000000000001, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.8, gd.bandInsets('left90'));
    expect(e.gap('left'), closeTo(-0.075, 1e-09));
    expect(e.state('left'), "cut");
    expect(e.gap('right'), closeTo(0.0, 1e-09));
    expect(e.state('right'), "cut");
    expect(e.gap('top'), closeTo(0.0, 1e-09));
    expect(e.state('top'), "cut");
    expect(e.gap('bottom'), closeTo(0.0, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: sol, sağ, üst, alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(1.0, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.26, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8150000000000001, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)], 0.8, gd.bandInsets('rotate180'));
    expect(e.gap('left'), closeTo(0.0, 1e-09));
    expect(e.state('left'), "cut");
    expect(e.gap('right'), closeTo(0.0, 1e-09));
    expect(e.state('right'), "cut");
    expect(e.gap('top'), closeTo(0.0, 1e-09));
    expect(e.state('top'), "cut");
    expect(e.gap('bottom'), closeTo(-0.075, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: sol, sağ, üst, alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(1.0, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.2, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.2775, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.6475, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.8, gd.bandInsets('normal'));
    expect(e.gap('left'), closeTo(0.02, 1e-09));
    expect(e.state('left'), "unclear");
    expect(e.gap('right'), closeTo(0.020000000000000018, 1e-09));
    expect(e.state('right'), "unclear");
    expect(e.gap('top'), closeTo(0.125, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('bottom'), "clear");
    expect(e.summary, "kenarı belirsiz");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.6507499999999999, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.2, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.8, gd.bandInsets('right90'));
    expect(e.gap('left'), closeTo(0.02, 1e-09));
    expect(e.state('left'), "unclear");
    expect(e.gap('right'), closeTo(-0.05499999999999998, 1e-09));
    expect(e.state('right'), "cut");
    expect(e.gap('top'), closeTo(0.2, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('bottom'), "clear");
    expect(e.summary, "kesik kenar: sağ");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.6507499999999999, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.18500000000000003, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.7400000000000001, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.8, gd.bandInsets('left90'));
    expect(e.gap('left'), closeTo(-0.05499999999999999, 1e-09));
    expect(e.state('left'), "cut");
    expect(e.gap('right'), closeTo(0.020000000000000018, 1e-09));
    expect(e.state('right'), "unclear");
    expect(e.gap('top'), closeTo(0.2, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('bottom'), "clear");
    expect(e.summary, "kesik kenar: sol");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.6507499999999999, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.26, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8150000000000001, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.02, 0.2), (0.98, 0.21), (0.97, 0.9), (0.03, 0.88)], 0.8, gd.bandInsets('rotate180'));
    expect(e.gap('left'), closeTo(0.02, 1e-09));
    expect(e.state('left'), "unclear");
    expect(e.gap('right'), closeTo(0.020000000000000018, 1e-09));
    expect(e.state('right'), "unclear");
    expect(e.gap('top'), closeTo(0.2, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(0.02499999999999998, 1e-09));
    expect(e.state('bottom'), "unclear");
    expect(e.summary, "kenarı belirsiz");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.6507499999999999, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.2, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.2775, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.6475, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.8, gd.bandInsets('normal'));
    expect(e.gap('left'), closeTo(0.0, 1e-09));
    expect(e.state('left'), "cut");
    expect(e.gap('right'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('right'), "clear");
    expect(e.gap('top'), closeTo(0.02500000000000001, 1e-09));
    expect(e.state('top'), "unclear");
    expect(e.gap('bottom'), closeTo(0.0, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: sol, alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.81, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.2, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.8, gd.bandInsets('right90'));
    expect(e.gap('left'), closeTo(0.0, 1e-09));
    expect(e.state('left'), "cut");
    expect(e.gap('right'), closeTo(0.02499999999999998, 1e-09));
    expect(e.state('right'), "unclear");
    expect(e.gap('top'), closeTo(0.1, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(0.0, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: sol, alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.81, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.18500000000000003, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.7400000000000001, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.8, gd.bandInsets('left90'));
    expect(e.gap('left'), closeTo(-0.075, 1e-09));
    expect(e.state('left'), "cut");
    expect(e.gap('right'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('right'), "clear");
    expect(e.gap('top'), closeTo(0.1, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(0.0, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: sol, alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.81, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.26, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8150000000000001, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.3, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.7, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final e = gd.PageEdges([(0.0, 0.1), (0.9, 0.1), (0.9, 1.0), (0.0, 1.0)], 0.8, gd.bandInsets('rotate180'));
    expect(e.gap('left'), closeTo(0.0, 1e-09));
    expect(e.state('left'), "cut");
    expect(e.gap('right'), closeTo(0.09999999999999998, 1e-09));
    expect(e.state('right'), "clear");
    expect(e.gap('top'), closeTo(0.1, 1e-09));
    expect(e.state('top'), "clear");
    expect(e.gap('bottom'), closeTo(-0.075, 1e-09));
    expect(e.state('bottom'), "cut");
    expect(e.summary, "kesik kenar: sol, alt");
    expect(e.allClear, false);
    expect(e.area, closeTo(0.81, 1e-09));
    expect(e.isReliable, true);
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$1, closeTo(0.2, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$2, closeTo(0.8, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$3, closeTo(0.2775, 1e-09));
    expect(e.inFrame(0.2, 0.8, 0.3, 0.7).$4, closeTo(0.6475, 1e-09));
    expect(e.surrounds(0.2, 0.8, 0.3, 0.7, 0.01), true);
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = null;
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "Tek sayfa görünüyor, tam sığıyor.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, false);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "Tek sayfa görünüyor, tam sığıyor.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, false);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = null;
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "Tek sayfa görünüyor, sol tarafı kesik.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "Tek sayfa görünüyor, sol tarafı kesik.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "Tek sayfa görünüyor, sol tarafı kesik.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.3..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = null;
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "Tek sayfa görünüyor, sağ tarafı kesik.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.3..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "Tek sayfa görünüyor, sağ tarafı kesik.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.3..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "Tek sayfa görünüyor, sağ tarafı kesik.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95..columns = [gd.ColumnBox(0.05, 0.45, 0.2, 0.8, 300, 0.9), gd.ColumnBox(0.55, 0.95, 0.2, 0.8, 300, 0.9)])..edges = null;
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95..columns = [gd.ColumnBox(0.05, 0.45, 0.2, 0.8, 300, 0.9), gd.ColumnBox(0.55, 0.95, 0.2, 0.8, 300, 0.9)])..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, false);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95..columns = [gd.ColumnBox(0.05, 0.45, 0.2, 0.8, 300, 0.9), gd.ColumnBox(0.55, 0.95, 0.2, 0.8, 300, 0.9)])..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, false);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95..columns = [gd.ColumnBox(0.05, 0.45, 0.2, 0.8, 300, 0.9), gd.ColumnBox(0.55, 0.95, 0.2, 0.8, 300, 0.9)])..edges = null;
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95..columns = [gd.ColumnBox(0.05, 0.45, 0.2, 0.8, 300, 0.9), gd.ColumnBox(0.55, 0.95, 0.2, 0.8, 300, 0.9)])..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.5..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95..columns = [gd.ColumnBox(0.05, 0.45, 0.2, 0.8, 300, 0.9), gd.ColumnBox(0.55, 0.95, 0.2, 0.8, 300, 0.9)])..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.3..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95..columns = [gd.ColumnBox(0.05, 0.45, 0.2, 0.8, 300, 0.9), gd.ColumnBox(0.55, 0.95, 0.2, 0.8, 300, 0.9)])..edges = null;
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.3..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95..columns = [gd.ColumnBox(0.05, 0.45, 0.2, 0.8, 300, 0.9), gd.ColumnBox(0.55, 0.95, 0.2, 0.8, 300, 0.9)])..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    }
    {
      final m = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.3..x1 = 1.0..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95..columns = [gd.ColumnBox(0.05, 0.45, 0.2, 0.8, 300, 0.9), gd.ColumnBox(0.55, 0.95, 0.2, 0.8, 300, 0.9)])..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9, gd.bandInsets('normal'));
    expect(gd.usableEdges(m) == null, true);
    expect(gd.describeScene(gd.sceneParts(m, gd.GuidanceConfig()), gd.usableEdges(m)), "İki sayfa görünüyor, ikisi de tam sığıyor.");
    }
    {
      final tr = gd.PageEdgeTracker();
    expect(tr.due(0.0), true);
      tr.ingest(gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9), 0.0);
    expect(tr.due(0.5), false);
    expect(tr.due(0.6), true);
      tr.ingest(gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9), 0.6);
    expect(tr.due(1.2), true);
      tr.ingest(gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9), 1.2);
    expect(tr.due(2.0), false);
    expect(tr.due(3.0), false);
    expect(tr.due(4.3), true);
      tr.ingest(gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9), 4.3);
    expect(tr.due(7.4), true);
      tr.ingest(gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9), 7.4);
    }
  });
  test('karenin sorunu, hareket takibi ve deneme teşhisi', () {
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: null, tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: null, tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: null, tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: null, tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: null), "overflow");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 5.0), "overflow");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 15.0), "overflow");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: -20.0), "overflow");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: null), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 5.0), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 15.0), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: -20.0), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: null), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 5.0), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 15.0), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: -20.0), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: null, tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: null, tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: null, tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: null, tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: null), "overflow");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 5.0), "overflow");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 15.0), "overflow");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: -20.0), "overflow");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: null), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 5.0), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 15.0), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: -20.0), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: null), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 5.0), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 15.0), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: -20.0), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: null), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 5.0), null);
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 15.0), "tilt_rising");
    expect(gd.judgeShot(damaged: false, unreadable: false, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: -20.0), "tilt_falling");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: null, tilt: null), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: null, tilt: 5.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: null, tilt: 15.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: null, tilt: -20.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: null), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 5.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 15.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: -20.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: null), "no_text");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 5.0), "no_text");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 15.0), "no_text");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: -20.0), "no_text");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: null), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 5.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 15.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: -20.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: null), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 5.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 15.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: -20.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: null), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 5.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 15.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: -20.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: null), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 5.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 15.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: -20.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: null), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 5.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 15.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: -20.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: null), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 5.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 15.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: -20.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: null), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 5.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 15.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: -20.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: null), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 5.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 15.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: -20.0), "motion");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: null, tilt: null), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: null, tilt: 5.0), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: null, tilt: 15.0), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: null, tilt: -20.0), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: null), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 5.0), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 15.0), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: -20.0), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: null), "no_text");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 5.0), "no_text");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 15.0), "no_text");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: -20.0), "no_text");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: null), "too_close");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 5.0), "too_close");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 15.0), "too_close");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: -20.0), "too_close");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: null), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 5.0), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 15.0), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: -20.0), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: null), "small");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 5.0), "small");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 15.0), "small");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: -20.0), "small");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: null), "too_close");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 5.0), "too_close");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 15.0), "too_close");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: -20.0), "too_close");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: null), "glare");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 5.0), "glare");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 15.0), "glare");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: -20.0), "glare");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: null), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 5.0), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 15.0), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: -20.0), "cut_left");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: null), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 5.0), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 15.0), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: -20.0), "cut_right");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: null), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 5.0), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 15.0), "focus");
    expect(gd.judgeShot(damaged: false, unreadable: true, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: -20.0), "focus");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: null, tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: null, tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: null, tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: null, tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: null, tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: null, tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: null, tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: null, tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: false, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: null, tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: null, tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: null, tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: null, tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: false, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: null, tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: null, tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: null, tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: null, tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('ok', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('no_text', fill: 0.0), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.8), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('blurry', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('closer', fill: 0.3), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('farther', fill: 0.9), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('glare', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_left', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_right', fill: 0.5), tilt: -20.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: null), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 5.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: 15.0), "damaged");
    expect(gd.judgeShot(damaged: true, unreadable: true, still: true, advice: gd.GuidanceDecision('move_up', fill: 0.5), tilt: -20.0), "damaged");
    expect(two(gd.mainFaults({"glare": 3, "cut_right": 8})), ["glare", null]);
    expect(gd.mainHint({"glare": 3, "cut_right": 8}, 3), null);
    expect(gd.issuesLog({"glare": 3, "cut_right": 8}), "ışık parlaması 3, yazı sağda kesik 8");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 4), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"small": 5})), ["small", null]);
    expect(gd.mainHint({"small": 5}, 0), null);
    expect(gd.issuesLog({"small": 5}), "yazı çok küçük 5");
    expect(two(gd.mainFaults({"focus": 5, "tilt_rising": 5})), ["focus", null]);
    expect(gd.mainHint({"focus": 5, "tilt_rising": 5}, 8), "tilt_rising");
    expect(gd.issuesLog({"focus": 5, "tilt_rising": 5}), "netlik sorunu 5, sayfa eğik (sağa yükselen) 5");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 0), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 3), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"no_text": 5, "too_close": 8})), ["too_close", "no_text"]);
    expect(gd.mainHint({"no_text": 5, "too_close": 8}, 3), null);
    expect(gd.issuesLog({"no_text": 5, "too_close": 8}), "kamera çok yakın 8, kadrajda yazı yok 5");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 8), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"damaged": 3})), ["damaged", null]);
    expect(gd.mainHint({"damaged": 3}, 3), null);
    expect(gd.issuesLog({"damaged": 3}), "blok bozulması 3");
    expect(two(gd.mainFaults({"motion": 1, "no_text": 5})), ["no_text", null]);
    expect(gd.mainHint({"motion": 1, "no_text": 5}, 12), null);
    expect(gd.issuesLog({"motion": 1, "no_text": 5}), "hareket bulanıklığı 1, kadrajda yazı yok 5");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 12), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"tilt_falling": 1, "no_text": 3, "motion": 8, "glare": 1})), ["motion", null]);
    expect(gd.mainHint({"tilt_falling": 1, "no_text": 3, "motion": 8, "glare": 1}, 8), null);
    expect(gd.issuesLog({"tilt_falling": 1, "no_text": 3, "motion": 8, "glare": 1}), "hareket bulanıklığı 8, ışık parlaması 1, kadrajda yazı yok 3, sayfa eğik (sağa alçalan) 1");
    expect(two(gd.mainFaults({"tilt_falling": 1, "damaged": 8})), ["damaged", null]);
    expect(gd.mainHint({"tilt_falling": 1, "damaged": 8}, 4), null);
    expect(gd.issuesLog({"tilt_falling": 1, "damaged": 8}), "blok bozulması 8, sayfa eğik (sağa alçalan) 1");
    expect(two(gd.mainFaults({"small": 5, "cut_right": 3, "no_text": 8})), ["no_text", "small"]);
    expect(gd.mainHint({"small": 5, "cut_right": 3, "no_text": 8}, 12), null);
    expect(gd.issuesLog({"small": 5, "cut_right": 3, "no_text": 8}), "kadrajda yazı yok 8, yazı çok küçük 5, yazı sağda kesik 3");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 8), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"cut_right": 5, "no_text": 1})), ["no_text", null]);
    expect(gd.mainHint({"cut_right": 5, "no_text": 1}, 8), "cut_right");
    expect(gd.issuesLog({"cut_right": 5, "no_text": 1}), "kadrajda yazı yok 1, yazı sağda kesik 5");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 12), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"glare": 1, "damaged": 5, "small": 5, "motion": 1})), ["damaged", "small"]);
    expect(gd.mainHint({"glare": 1, "damaged": 5, "small": 5, "motion": 1}, 3), null);
    expect(gd.issuesLog({"glare": 1, "damaged": 5, "small": 5, "motion": 1}), "blok bozulması 5, hareket bulanıklığı 1, ışık parlaması 1, yazı çok küçük 5");
    expect(two(gd.mainFaults({"cut_right": 1})), null);
    expect(gd.mainHint({"cut_right": 1}, 4), null);
    expect(gd.issuesLog({"cut_right": 1}), "yazı sağda kesik 1");
    expect(two(gd.mainFaults({"focus": 8})), ["focus", null]);
    expect(gd.mainHint({"focus": 8}, 4), null);
    expect(gd.issuesLog({"focus": 8}), "netlik sorunu 8");
    expect(two(gd.mainFaults({"focus": 5, "damaged": 5, "motion": 3})), ["damaged", "focus"]);
    expect(gd.mainHint({"focus": 5, "damaged": 5, "motion": 3}, 0), null);
    expect(gd.issuesLog({"focus": 5, "damaged": 5, "motion": 3}), "blok bozulması 5, hareket bulanıklığı 3, netlik sorunu 5");
    expect(two(gd.mainFaults({"tilt_falling": 5})), null);
    expect(gd.mainHint({"tilt_falling": 5}, 4), "tilt_falling");
    expect(gd.issuesLog({"tilt_falling": 5}), "sayfa eğik (sağa alçalan) 5");
    expect(two(gd.mainFaults({"cut_left": 3, "small": 1, "no_text": 8})), ["no_text", null]);
    expect(gd.mainHint({"cut_left": 3, "small": 1, "no_text": 8}, 12), null);
    expect(gd.issuesLog({"cut_left": 3, "small": 1, "no_text": 8}), "kadrajda yazı yok 8, yazı çok küçük 1, yazı solda kesik 3");
    expect(two(gd.mainFaults({"tilt_rising": 3})), null);
    expect(gd.mainHint({"tilt_rising": 3}, 0), null);
    expect(gd.issuesLog({"tilt_rising": 3}), "sayfa eğik (sağa yükselen) 3");
    expect(two(gd.mainFaults({"small": 1})), ["small", null]);
    expect(gd.mainHint({"small": 1}, 3), null);
    expect(gd.issuesLog({"small": 1}), "yazı çok küçük 1");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 8), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"focus": 5})), ["focus", null]);
    expect(gd.mainHint({"focus": 5}, 12), null);
    expect(gd.issuesLog({"focus": 5}), "netlik sorunu 5");
    expect(two(gd.mainFaults({"cut_left": 1, "no_text": 1, "tilt_falling": 3})), ["no_text", null]);
    expect(gd.mainHint({"cut_left": 1, "no_text": 1, "tilt_falling": 3}, 8), null);
    expect(gd.issuesLog({"cut_left": 1, "no_text": 1, "tilt_falling": 3}), "kadrajda yazı yok 1, yazı solda kesik 1, sayfa eğik (sağa alçalan) 3");
    expect(two(gd.mainFaults({"motion": 3})), ["motion", null]);
    expect(gd.mainHint({"motion": 3}, 12), null);
    expect(gd.issuesLog({"motion": 3}), "hareket bulanıklığı 3");
    expect(two(gd.mainFaults({"tilt_rising": 3})), null);
    expect(gd.mainHint({"tilt_rising": 3}, 4), null);
    expect(gd.issuesLog({"tilt_rising": 3}), "sayfa eğik (sağa yükselen) 3");
    expect(two(gd.mainFaults({"motion": 3})), ["motion", null]);
    expect(gd.mainHint({"motion": 3}, 4), null);
    expect(gd.issuesLog({"motion": 3}), "hareket bulanıklığı 3");
    expect(two(gd.mainFaults({"cut_right": 1, "tilt_falling": 8, "no_text": 5, "motion": 8})), ["motion", "no_text"]);
    expect(gd.mainHint({"cut_right": 1, "tilt_falling": 8, "no_text": 5, "motion": 8}, 0), null);
    expect(gd.issuesLog({"cut_right": 1, "tilt_falling": 8, "no_text": 5, "motion": 8}), "hareket bulanıklığı 8, kadrajda yazı yok 5, yazı sağda kesik 1, sayfa eğik (sağa alçalan) 8");
    expect(two(gd.mainFaults({"glare": 8, "no_text": 8, "cut_right": 1, "tilt_falling": 1, "cut_left": 8})), ["glare", "no_text"]);
    expect(gd.mainHint({"glare": 8, "no_text": 8, "cut_right": 1, "tilt_falling": 1, "cut_left": 8}, 12), "cut_left");
    expect(gd.issuesLog({"glare": 8, "no_text": 8, "cut_right": 1, "tilt_falling": 1, "cut_left": 8}), "ışık parlaması 8, kadrajda yazı yok 8, yazı solda kesik 8, yazı sağda kesik 1, sayfa eğik (sağa alçalan) 1");
    expect(two(gd.mainFaults({"damaged": 1, "cut_left": 3, "cut_right": 1, "glare": 5, "no_text": 8, "tilt_rising": 8})), ["no_text", "glare"]);
    expect(gd.mainHint({"damaged": 1, "cut_left": 3, "cut_right": 1, "glare": 5, "no_text": 8, "tilt_rising": 8}, 4), "tilt_rising");
    expect(gd.issuesLog({"damaged": 1, "cut_left": 3, "cut_right": 1, "glare": 5, "no_text": 8, "tilt_rising": 8}), "blok bozulması 1, ışık parlaması 5, kadrajda yazı yok 8, yazı solda kesik 3, yazı sağda kesik 1, sayfa eğik (sağa yükselen) 8");
    expect(two(gd.mainFaults({"glare": 1, "tilt_rising": 8})), ["glare", null]);
    expect(gd.mainHint({"glare": 1, "tilt_rising": 8}, 8), "tilt_rising");
    expect(gd.issuesLog({"glare": 1, "tilt_rising": 8}), "ışık parlaması 1, sayfa eğik (sağa yükselen) 8");
    expect(two(gd.mainFaults({"focus": 1, "cut_left": 1})), ["focus", null]);
    expect(gd.mainHint({"focus": 1, "cut_left": 1}, 12), null);
    expect(gd.issuesLog({"focus": 1, "cut_left": 1}), "netlik sorunu 1, yazı solda kesik 1");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 3), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"no_text": 5, "cut_left": 5, "glare": 5, "motion": 8, "small": 3, "cut_right": 1})), ["motion", "glare"]);
    expect(gd.mainHint({"no_text": 5, "cut_left": 5, "glare": 5, "motion": 8, "small": 3, "cut_right": 1}, 12), null);
    expect(gd.issuesLog({"no_text": 5, "cut_left": 5, "glare": 5, "motion": 8, "small": 3, "cut_right": 1}), "hareket bulanıklığı 8, ışık parlaması 5, kadrajda yazı yok 5, yazı çok küçük 3, yazı solda kesik 5, yazı sağda kesik 1");
    expect(two(gd.mainFaults({"glare": 5, "damaged": 3, "too_close": 5})), ["too_close", "glare"]);
    expect(gd.mainHint({"glare": 5, "damaged": 3, "too_close": 5}, 3), null);
    expect(gd.issuesLog({"glare": 5, "damaged": 3, "too_close": 5}), "blok bozulması 3, kamera çok yakın 5, ışık parlaması 5");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 0), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"damaged": 1})), ["damaged", null]);
    expect(gd.mainHint({"damaged": 1}, 3), null);
    expect(gd.issuesLog({"damaged": 1}), "blok bozulması 1");
    expect(two(gd.mainFaults({"too_close": 3, "cut_right": 3, "damaged": 1})), ["too_close", null]);
    expect(gd.mainHint({"too_close": 3, "cut_right": 3, "damaged": 1}, 8), null);
    expect(gd.issuesLog({"too_close": 3, "cut_right": 3, "damaged": 1}), "blok bozulması 1, kamera çok yakın 3, yazı sağda kesik 3");
    expect(two(gd.mainFaults({"overflow": 8, "motion": 1, "too_close": 1, "cut_right": 3})), ["motion", "too_close"]);
    expect(gd.mainHint({"overflow": 8, "motion": 1, "too_close": 1, "cut_right": 3}, 4), "overflow");
    expect(gd.issuesLog({"overflow": 8, "motion": 1, "too_close": 1, "cut_right": 3}), "hareket bulanıklığı 1, kamera çok yakın 1, yazı sağda kesik 3, yazı kadraja sığmıyor 8");
    expect(two(gd.mainFaults({"small": 5, "motion": 1, "no_text": 1, "damaged": 5, "glare": 5})), ["damaged", "glare"]);
    expect(gd.mainHint({"small": 5, "motion": 1, "no_text": 1, "damaged": 5, "glare": 5}, 4), null);
    expect(gd.issuesLog({"small": 5, "motion": 1, "no_text": 1, "damaged": 5, "glare": 5}), "blok bozulması 5, hareket bulanıklığı 1, ışık parlaması 5, kadrajda yazı yok 1, yazı çok küçük 5");
    expect(two(gd.mainFaults({"glare": 3, "no_text": 5, "focus": 8, "small": 5})), ["focus", "no_text"]);
    expect(gd.mainHint({"glare": 3, "no_text": 5, "focus": 8, "small": 5}, 4), null);
    expect(gd.issuesLog({"glare": 3, "no_text": 5, "focus": 8, "small": 5}), "netlik sorunu 8, ışık parlaması 3, kadrajda yazı yok 5, yazı çok küçük 5");
    expect(two(gd.mainFaults({"focus": 3, "tilt_falling": 5, "overflow": 3})), ["focus", null]);
    expect(gd.mainHint({"focus": 3, "tilt_falling": 5, "overflow": 3}, 3), null);
    expect(gd.issuesLog({"focus": 3, "tilt_falling": 5, "overflow": 3}), "netlik sorunu 3, yazı kadraja sığmıyor 3, sayfa eğik (sağa alçalan) 5");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 4), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"tilt_rising": 5, "damaged": 5, "motion": 1, "no_text": 8, "glare": 5})), ["no_text", "damaged"]);
    expect(gd.mainHint({"tilt_rising": 5, "damaged": 5, "motion": 1, "no_text": 8, "glare": 5}, 8), "tilt_rising");
    expect(gd.issuesLog({"tilt_rising": 5, "damaged": 5, "motion": 1, "no_text": 8, "glare": 5}), "blok bozulması 5, hareket bulanıklığı 1, ışık parlaması 5, kadrajda yazı yok 8, sayfa eğik (sağa yükselen) 5");
    expect(two(gd.mainFaults({"small": 1, "too_close": 3, "cut_left": 8})), ["too_close", null]);
    expect(gd.mainHint({"small": 1, "too_close": 3, "cut_left": 8}, 8), "cut_left");
    expect(gd.issuesLog({"small": 1, "too_close": 3, "cut_left": 8}), "kamera çok yakın 3, yazı çok küçük 1, yazı solda kesik 8");
    expect(two(gd.mainFaults({"focus": 1, "overflow": 8, "tilt_rising": 1})), ["focus", null]);
    expect(gd.mainHint({"focus": 1, "overflow": 8, "tilt_rising": 1}, 8), "overflow");
    expect(gd.issuesLog({"focus": 1, "overflow": 8, "tilt_rising": 1}), "netlik sorunu 1, yazı kadraja sığmıyor 8, sayfa eğik (sağa yükselen) 1");
    expect(two(gd.mainFaults({"small": 1, "damaged": 1})), ["damaged", "small"]);
    expect(gd.mainHint({"small": 1, "damaged": 1}, 8), null);
    expect(gd.issuesLog({"small": 1, "damaged": 1}), "blok bozulması 1, yazı çok küçük 1");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 12), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"glare": 3})), ["glare", null]);
    expect(gd.mainHint({"glare": 3}, 8), null);
    expect(gd.issuesLog({"glare": 3}), "ışık parlaması 3");
    expect(two(gd.mainFaults({"too_close": 3, "cut_left": 1})), ["too_close", null]);
    expect(gd.mainHint({"too_close": 3, "cut_left": 1}, 3), null);
    expect(gd.issuesLog({"too_close": 3, "cut_left": 1}), "kamera çok yakın 3, yazı solda kesik 1");
    expect(two(gd.mainFaults({"cut_left": 1, "overflow": 1, "motion": 5})), ["motion", null]);
    expect(gd.mainHint({"cut_left": 1, "overflow": 1, "motion": 5}, 4), null);
    expect(gd.issuesLog({"cut_left": 1, "overflow": 1, "motion": 5}), "hareket bulanıklığı 5, yazı solda kesik 1, yazı kadraja sığmıyor 1");
    expect(two(gd.mainFaults({"glare": 1, "cut_right": 1, "damaged": 8, "cut_left": 8})), ["damaged", null]);
    expect(gd.mainHint({"glare": 1, "cut_right": 1, "damaged": 8, "cut_left": 8}, 12), "cut_left");
    expect(gd.issuesLog({"glare": 1, "cut_right": 1, "damaged": 8, "cut_left": 8}), "blok bozulması 8, ışık parlaması 1, yazı solda kesik 8, yazı sağda kesik 1");
    expect(two(gd.mainFaults(<String, int>{})), null);
    expect(gd.mainHint(<String, int>{}, 4), null);
    expect(gd.issuesLog(<String, int>{}), "yok");
    expect(two(gd.mainFaults({"motion": 3, "cut_right": 3})), ["motion", null]);
    expect(gd.mainHint({"motion": 3, "cut_right": 3}, 12), null);
    expect(gd.issuesLog({"motion": 3, "cut_right": 3}), "hareket bulanıklığı 3, yazı sağda kesik 3");
    expect(two(gd.mainFaults({"tilt_falling": 3, "tilt_rising": 3, "cut_left": 8, "small": 8})), ["small", null]);
    expect(gd.mainHint({"tilt_falling": 3, "tilt_rising": 3, "cut_left": 8, "small": 8}, 3), null);
    expect(gd.issuesLog({"tilt_falling": 3, "tilt_rising": 3, "cut_left": 8, "small": 8}), "yazı çok küçük 8, yazı solda kesik 8, sayfa eğik (sağa yükselen) 3, sayfa eğik (sağa alçalan) 3");
    expect(two(gd.mainFaults({"cut_left": 1})), null);
    expect(gd.mainHint({"cut_left": 1}, 8), null);
    expect(gd.issuesLog({"cut_left": 1}), "yazı solda kesik 1");
    expect(gd.issueSentence('damaged', fast: false), "Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun.");
    expect(gd.faultText('damaged', second: null, fast: false), "Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun.");
    expect(gd.faultText('damaged', second: "focus", fast: false), "Görüntüde blok bozulmaları var. Ayrıca bazı karelerde yazı net değil. Kamerayı her yerde bir iki saniye sabit tutun.");
    expect(gd.faultText('damaged', second: "damaged", fast: false), "Görüntüde blok bozulmaları var. Ayrıca bazı karelerde blok bozulması var. Kamerayı her yerde bir iki saniye sabit tutun.");
    expect(gd.issueSentence('damaged', fast: true), "Görüntüde blok bozulmaları var. Kamerayı daha yavaş kaydırın.");
    expect(gd.faultText('damaged', second: null, fast: true), "Görüntüde blok bozulmaları var. Kamerayı daha yavaş kaydırın.");
    expect(gd.faultText('damaged', second: "focus", fast: true), "Görüntüde blok bozulmaları var. Ayrıca bazı karelerde yazı net değil. Kamerayı daha yavaş kaydırın.");
    expect(gd.faultText('damaged', second: "damaged", fast: true), "Görüntüde blok bozulmaları var. Ayrıca bazı karelerde blok bozulması var. Kamerayı daha yavaş kaydırın.");
    expect(gd.issueSentence('motion', fast: false), "Kamera hareket ederken görüntü bulanık çıkıyor. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun.");
    expect(gd.faultText('motion', second: null, fast: false), "Kamera hareket ederken görüntü bulanık çıkıyor. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun.");
    expect(gd.faultText('motion', second: "focus", fast: false), "Kamera hareket ederken görüntü bulanık çıkıyor. Ayrıca bazı karelerde yazı net değil. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun.");
    expect(gd.faultText('motion', second: "damaged", fast: false), "Kamera hareket ederken görüntü bulanık çıkıyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun.");
    expect(gd.issueSentence('motion', fast: true), "Kamera hareket ederken görüntü bulanık çıkıyor. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun.");
    expect(gd.faultText('motion', second: null, fast: true), "Kamera hareket ederken görüntü bulanık çıkıyor. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun.");
    expect(gd.faultText('motion', second: "focus", fast: true), "Kamera hareket ederken görüntü bulanık çıkıyor. Ayrıca bazı karelerde yazı net değil. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun.");
    expect(gd.faultText('motion', second: "damaged", fast: true), "Kamera hareket ederken görüntü bulanık çıkıyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun.");
    expect(gd.issueSentence('focus', fast: false), "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun.");
    expect(gd.faultText('focus', second: null, fast: false), "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun.");
    expect(gd.faultText('focus', second: "focus", fast: false), "Kamera dururken de yazı net değil. Ayrıca bazı karelerde yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun.");
    expect(gd.faultText('focus', second: "damaged", fast: false), "Kamera dururken de yazı net değil. Ayrıca bazı karelerde blok bozulması var. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun.");
    expect(gd.issueSentence('focus', fast: true), "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun.");
    expect(gd.faultText('focus', second: null, fast: true), "Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun.");
    expect(gd.faultText('focus', second: "focus", fast: true), "Kamera dururken de yazı net değil. Ayrıca bazı karelerde yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun.");
    expect(gd.faultText('focus', second: "damaged", fast: true), "Kamera dururken de yazı net değil. Ayrıca bazı karelerde blok bozulması var. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun.");
    expect(gd.issueSentence('too_close', fast: false), "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('too_close', second: null, fast: false), "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('too_close', second: "focus", fast: false), "Yazı net değil; kamera sayfaya çok yakın. Ayrıca bazı karelerde yazı net değil. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('too_close', second: "damaged", fast: false), "Yazı net değil; kamera sayfaya çok yakın. Ayrıca bazı karelerde blok bozulması var. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.issueSentence('too_close', fast: true), "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('too_close', second: null, fast: true), "Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('too_close', second: "focus", fast: true), "Yazı net değil; kamera sayfaya çok yakın. Ayrıca bazı karelerde yazı net değil. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('too_close', second: "damaged", fast: true), "Yazı net değil; kamera sayfaya çok yakın. Ayrıca bazı karelerde blok bozulması var. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.issueSentence('glare', fast: false), "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin.");
    expect(gd.faultText('glare', second: null, fast: false), "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin.");
    expect(gd.faultText('glare', second: "focus", fast: false), "Sayfada ışık parlaması var. Ayrıca bazı karelerde yazı net değil. Kameranın ya da sayfanın açısını biraz değiştirin.");
    expect(gd.faultText('glare', second: "damaged", fast: false), "Sayfada ışık parlaması var. Ayrıca bazı karelerde blok bozulması var. Kameranın ya da sayfanın açısını biraz değiştirin.");
    expect(gd.issueSentence('glare', fast: true), "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin.");
    expect(gd.faultText('glare', second: null, fast: true), "Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin.");
    expect(gd.faultText('glare', second: "focus", fast: true), "Sayfada ışık parlaması var. Ayrıca bazı karelerde yazı net değil. Kameranın ya da sayfanın açısını biraz değiştirin.");
    expect(gd.faultText('glare', second: "damaged", fast: true), "Sayfada ışık parlaması var. Ayrıca bazı karelerde blok bozulması var. Kameranın ya da sayfanın açısını biraz değiştirin.");
    expect(gd.issueSentence('no_text', fast: false), "Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun.");
    expect(gd.faultText('no_text', second: null, fast: false), "Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun.");
    expect(gd.faultText('no_text', second: "focus", fast: false), "Kadrajda yazı görünmüyor. Ayrıca bazı karelerde yazı net değil. Kamerayı sayfaya doğrultun.");
    expect(gd.faultText('no_text', second: "damaged", fast: false), "Kadrajda yazı görünmüyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı sayfaya doğrultun.");
    expect(gd.issueSentence('no_text', fast: true), "Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun.");
    expect(gd.faultText('no_text', second: null, fast: true), "Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun.");
    expect(gd.faultText('no_text', second: "focus", fast: true), "Kadrajda yazı görünmüyor. Ayrıca bazı karelerde yazı net değil. Kamerayı sayfaya doğrultun.");
    expect(gd.faultText('no_text', second: "damaged", fast: true), "Kadrajda yazı görünmüyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı sayfaya doğrultun.");
    expect(gd.issueSentence('small', fast: false), "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın.");
    expect(gd.faultText('small', second: null, fast: false), "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın.");
    expect(gd.faultText('small', second: "focus", fast: false), "Yazı çok küçük görünüyor; kamera sayfadan uzak. Ayrıca bazı karelerde yazı net değil. Kamerayı sayfaya biraz yaklaştırın.");
    expect(gd.faultText('small', second: "damaged", fast: false), "Yazı çok küçük görünüyor; kamera sayfadan uzak. Ayrıca bazı karelerde blok bozulması var. Kamerayı sayfaya biraz yaklaştırın.");
    expect(gd.issueSentence('small', fast: true), "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın.");
    expect(gd.faultText('small', second: null, fast: true), "Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın.");
    expect(gd.faultText('small', second: "focus", fast: true), "Yazı çok küçük görünüyor; kamera sayfadan uzak. Ayrıca bazı karelerde yazı net değil. Kamerayı sayfaya biraz yaklaştırın.");
    expect(gd.faultText('small', second: "damaged", fast: true), "Yazı çok küçük görünüyor; kamera sayfadan uzak. Ayrıca bazı karelerde blok bozulması var. Kamerayı sayfaya biraz yaklaştırın.");
    expect(gd.issueSentence('cut_left', fast: false), "Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın.");
    expect(gd.faultText('cut_left', second: null, fast: false), "Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın.");
    expect(gd.faultText('cut_left', second: "focus", fast: false), "Yazı sol kenarda kesiliyor. Ayrıca bazı karelerde yazı net değil. Kamerayı biraz sola kaydırın.");
    expect(gd.faultText('cut_left', second: "damaged", fast: false), "Yazı sol kenarda kesiliyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı biraz sola kaydırın.");
    expect(gd.issueSentence('cut_left', fast: true), "Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın.");
    expect(gd.faultText('cut_left', second: null, fast: true), "Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın.");
    expect(gd.faultText('cut_left', second: "focus", fast: true), "Yazı sol kenarda kesiliyor. Ayrıca bazı karelerde yazı net değil. Kamerayı biraz sola kaydırın.");
    expect(gd.faultText('cut_left', second: "damaged", fast: true), "Yazı sol kenarda kesiliyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı biraz sola kaydırın.");
    expect(gd.issueSentence('cut_right', fast: false), "Yazı sağ kenarda kesiliyor. Kamerayı biraz sağa kaydırın.");
    expect(gd.faultText('cut_right', second: null, fast: false), "Yazı sağ kenarda kesiliyor. Kamerayı biraz sağa kaydırın.");
    expect(gd.faultText('cut_right', second: "focus", fast: false), "Yazı sağ kenarda kesiliyor. Ayrıca bazı karelerde yazı net değil. Kamerayı biraz sağa kaydırın.");
    expect(gd.faultText('cut_right', second: "damaged", fast: false), "Yazı sağ kenarda kesiliyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı biraz sağa kaydırın.");
    expect(gd.issueSentence('cut_right', fast: true), "Yazı sağ kenarda kesiliyor. Kamerayı biraz sağa kaydırın.");
    expect(gd.faultText('cut_right', second: null, fast: true), "Yazı sağ kenarda kesiliyor. Kamerayı biraz sağa kaydırın.");
    expect(gd.faultText('cut_right', second: "focus", fast: true), "Yazı sağ kenarda kesiliyor. Ayrıca bazı karelerde yazı net değil. Kamerayı biraz sağa kaydırın.");
    expect(gd.faultText('cut_right', second: "damaged", fast: true), "Yazı sağ kenarda kesiliyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı biraz sağa kaydırın.");
    expect(gd.issueSentence('overflow', fast: false), "Yazı kadraja sığmıyor, iki yandan taşıyor. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('overflow', second: null, fast: false), "Yazı kadraja sığmıyor, iki yandan taşıyor. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('overflow', second: "focus", fast: false), "Yazı kadraja sığmıyor, iki yandan taşıyor. Ayrıca bazı karelerde yazı net değil. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('overflow', second: "damaged", fast: false), "Yazı kadraja sığmıyor, iki yandan taşıyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.issueSentence('overflow', fast: true), "Yazı kadraja sığmıyor, iki yandan taşıyor. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('overflow', second: null, fast: true), "Yazı kadraja sığmıyor, iki yandan taşıyor. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('overflow', second: "focus", fast: true), "Yazı kadraja sığmıyor, iki yandan taşıyor. Ayrıca bazı karelerde yazı net değil. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.faultText('overflow', second: "damaged", fast: true), "Yazı kadraja sığmıyor, iki yandan taşıyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı sayfadan biraz uzaklaştırın.");
    expect(gd.issueSentence('tilt_rising', fast: false), "Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin.");
    expect(gd.faultText('tilt_rising', second: null, fast: false), "Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin.");
    expect(gd.faultText('tilt_rising', second: "focus", fast: false), "Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Ayrıca bazı karelerde yazı net değil. Kamerayı saat yönünün tersine biraz çevirin.");
    expect(gd.faultText('tilt_rising', second: "damaged", fast: false), "Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı saat yönünün tersine biraz çevirin.");
    expect(gd.issueSentence('tilt_rising', fast: true), "Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin.");
    expect(gd.faultText('tilt_rising', second: null, fast: true), "Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin.");
    expect(gd.faultText('tilt_rising', second: "focus", fast: true), "Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Ayrıca bazı karelerde yazı net değil. Kamerayı saat yönünün tersine biraz çevirin.");
    expect(gd.faultText('tilt_rising', second: "damaged", fast: true), "Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı saat yönünün tersine biraz çevirin.");
    expect(gd.issueSentence('tilt_falling', fast: false), "Sayfa eğik görünüyor: satırlar sağa doğru alçalıyor. Kamerayı saat yönünde biraz çevirin.");
    expect(gd.faultText('tilt_falling', second: null, fast: false), "Sayfa eğik görünüyor: satırlar sağa doğru alçalıyor. Kamerayı saat yönünde biraz çevirin.");
    expect(gd.faultText('tilt_falling', second: "focus", fast: false), "Sayfa eğik görünüyor: satırlar sağa doğru alçalıyor. Ayrıca bazı karelerde yazı net değil. Kamerayı saat yönünde biraz çevirin.");
    expect(gd.faultText('tilt_falling', second: "damaged", fast: false), "Sayfa eğik görünüyor: satırlar sağa doğru alçalıyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı saat yönünde biraz çevirin.");
    expect(gd.issueSentence('tilt_falling', fast: true), "Sayfa eğik görünüyor: satırlar sağa doğru alçalıyor. Kamerayı saat yönünde biraz çevirin.");
    expect(gd.faultText('tilt_falling', second: null, fast: true), "Sayfa eğik görünüyor: satırlar sağa doğru alçalıyor. Kamerayı saat yönünde biraz çevirin.");
    expect(gd.faultText('tilt_falling', second: "focus", fast: true), "Sayfa eğik görünüyor: satırlar sağa doğru alçalıyor. Ayrıca bazı karelerde yazı net değil. Kamerayı saat yönünde biraz çevirin.");
    expect(gd.faultText('tilt_falling', second: "damaged", fast: true), "Sayfa eğik görünüyor: satırlar sağa doğru alçalıyor. Ayrıca bazı karelerde blok bozulması var. Kamerayı saat yönünde biraz çevirin.");
    expect(gd.tiltMedian(<(double, double)>[]), null);
    expect(gd.tiltMedian([(10.0, 0.3), (10.0, 0.3), (10.0, 0.3)]), null);
    expect(gd.tiltMedian([(10.0, 0.3), (12.0, 0.3), (14.0, 0.3), (16.0, 0.2)]), 13.0);
    expect(gd.tiltMedian([(1.0, 0.1), (1.0, 0.1), (1.0, 0.1), (1.0, 0.1), (1.0, 0.1), (1.0, 0.1)]), null);
    expect(gd.tiltMedian([(-20.0, 0.5), (-18.0, 0.4), (-16.0, 0.3), (3.0, 0.2), (40.0, 0.9)]), -16.0);
    {
      final r = gd.summarizeMotion(<(double, double, double, double)>[], 2);
    expect(r.samples, 0);
    expect(r.medianSpeed, closeTo(0.0, 1e-09));
    expect(r.fastShare, closeTo(0.0, 1e-09));
    expect(r.movingShare, closeTo(0.0, 1e-09));
    expect(r.extentX, closeTo(0.0, 1e-09));
    expect(r.extentY, closeTo(0.0, 1e-09));
    expect(r.isFast, false);
    expect(r.barelyMoved, false);
    expect(r.logText, "0 ölçüm, 2 başarısız, ortanca hız 0.00 kare/sn, hızlı pay %0, kıpırdayan pay %0, gezilen alan yatay 0.00 dikey 0.00 kare");
    }
    {
      final r = gd.summarizeMotion([(0.0, -0.0059, -0.0076, 0.1), (0.1, -0.0578, 0.022, 0.1), (0.2, -0.079, 0.0002, 0.1), (0.30000000000000004, 0.0637, -0.0252, 0.1), (0.4, 0.0087, 0.007, 0.1)], 2);
    expect(r.samples, 5);
    expect(r.medianSpeed, closeTo(0.6184529084740406, 1e-09));
    expect(r.fastShare, closeTo(0.6, 1e-09));
    expect(r.movingShare, closeTo(1.0, 1e-09));
    expect(r.extentX, closeTo(0.1427, 1e-09));
    expect(r.extentY, closeTo(0.0252, 1e-09));
    expect(r.isFast, false);
    expect(r.barelyMoved, false);
    expect(r.logText, "5 ölçüm, 2 başarısız, ortanca hız 0.62 kare/sn, hızlı pay %60, kıpırdayan pay %100, gezilen alan yatay 0.14 dikey 0.03 kare");
    }
    {
      final r = gd.summarizeMotion([(0.0, -0.0735, -0.0073, 0.1), (0.1, 0.0326, -0.0029, 0.1), (0.2, 0.036, -0.0206, 0.1), (0.30000000000000004, -0.0419, -0.0233, 0.1), (0.4, 0.001, 0.0254, 0.1), (0.5, 0.0145, 0.0165, 0.1), (0.6000000000000001, -0.0186, 0.0148, 0.1), (0.7000000000000001, -0.0637, -0.0125, 0.1), (0.8, 0.0279, 0.0135, 0.1), (0.9, -0.0125, -0.0247, 0.1), (1.0, -0.0373, -0.0174, 0.1), (1.1, -0.035, 0.0186, 0.1), (1.2000000000000002, -0.0481, 0.0232, 0.1), (1.3, 0.0607, -0.0267, 0.1), (1.4000000000000001, -0.0194, -0.0005, 0.1), (1.5, -0.0762, -0.0045, 0.1), (1.6, 0.065, -0.0233, 0.1), (1.7000000000000002, 0.0155, -0.0227, 0.1), (1.8, 0.0126, 0.0237, 0.1), (1.9000000000000001, -0.0475, -0.0295, 0.1), (2.0, -0.0666, 0.0024, 0.1), (2.1, -0.0772, -0.0249, 0.1), (2.2, -0.0005, 0.0253, 0.1), (2.3000000000000003, -0.0128, -0.0061, 0.1), (2.4000000000000004, 0.0222, -0.0244, 0.1)], 2);
    expect(r.samples, 25);
    expect(r.medianSpeed, closeTo(0.3963533776820881, 1e-09));
    expect(r.fastShare, closeTo(0.36, 1e-09));
    expect(r.movingShare, closeTo(1.0, 1e-09));
    expect(r.extentX, closeTo(0.36499999999999994, 1e-09));
    expect(r.extentY, closeTo(0.1115, 1e-09));
    expect(r.isFast, false);
    expect(r.barelyMoved, false);
    expect(r.logText, "25 ölçüm, 2 başarısız, ortanca hız 0.40 kare/sn, hızlı pay %36, kıpırdayan pay %100, gezilen alan yatay 0.36 dikey 0.11 kare");
    }
    {
      final r = gd.summarizeMotion([(0.0, 0.0128, -0.0196, 0.1), (0.1, 0.0174, 0.0275, 0.1), (0.2, -0.0713, 0.0033, 0.1), (0.30000000000000004, 0.017, -0.021, 0.1), (0.4, -0.0371, 0.0297, 0.1), (0.5, 0.0797, -0.0227, 0.1), (0.6000000000000001, 0.0329, 0.0271, 0.1), (0.7000000000000001, -0.0421, 0.0067, 0.1), (0.8, -0.0731, -0.008, 0.1), (0.9, 0.0279, 0.0054, 0.1), (1.0, 0.0439, -0.0248, 0.1), (1.1, -0.0244, 0.0218, 0.1), (1.2000000000000002, 0.0135, -0.0029, 0.1), (1.3, -0.0157, 0.0292, 0.1), (1.4000000000000001, 0.0119, -0.0289, 0.1), (1.5, 0.0479, -0.0103, 0.1), (1.6, -0.0106, -0.0172, 0.1), (1.7000000000000002, -0.009, -0.0105, 0.1), (1.8, -0.0658, 0.0078, 0.1), (1.9000000000000001, -0.0635, 0.017, 0.1), (2.0, -0.0759, 0.0168, 0.1), (2.1, 0.0492, -0.0002, 0.1), (2.2, 0.0335, -0.0151, 0.1), (2.3000000000000003, 0.038, -0.0045, 0.1), (2.4000000000000004, -0.043, 0.0278, 0.1), (2.5, -0.0159, -0.0076, 0.1), (2.6, 0.0576, -0.0078, 0.1), (2.7, 0.0268, -0.0197, 0.1), (2.8000000000000003, 0.0549, -0.0145, 0.1), (2.9000000000000004, -0.0719, 0.0285, 0.1), (3.0, -0.0524, 0.0268, 0.1), (3.1, 0.0778, 0.0064, 0.1), (3.2, -0.0781, -0.0263, 0.1), (3.3000000000000003, -0.0466, -0.0067, 0.1), (3.4000000000000004, 0.0178, 0.028, 0.1), (3.5, -0.0233, -0.0216, 0.1), (3.6, 0.0099, -0.0218, 0.1), (3.7, -0.0661, 0.0034, 0.1), (3.8000000000000003, 0.0314, -0.0261, 0.1), (3.9000000000000004, -0.0078, 0.0122, 0.1), (4.0, 0.0423, -0.007, 0.1), (4.1000000000000005, 0.0619, -0.0199, 0.1), (4.2, 0.0345, 0.0163, 0.1), (4.3, 0.0608, -0.0003, 0.1), (4.4, -0.0641, -0.0271, 0.1), (4.5, 0.0046, -0.0196, 0.1), (4.6000000000000005, 0.0207, -0.0249, 0.1), (4.7, 0.0448, -0.0167, 0.1), (4.800000000000001, -0.0779, -0.0194, 0.1), (4.9, -0.0069, 0.0036, 0.1), (5.0, -0.0179, -0.0196, 0.1), (5.1000000000000005, -0.0029, 0.0268, 0.1), (5.2, 0.0057, 0.0265, 0.1), (5.300000000000001, -0.0754, 0.0296, 0.1), (5.4, 0.0622, 0.0027, 0.1), (5.5, 0.0038, 0.0022, 0.1), (5.6000000000000005, 0.0655, -0.0261, 0.1), (5.7, 0.0228, 0.0025, 0.1), (5.800000000000001, -0.0319, 0.0135, 0.1), (5.9, 0.0353, -0.0238, 0.1)], 2);
    expect(r.samples, 60);
    expect(r.medianSpeed, closeTo(0.42624171546201334, 1e-09));
    expect(r.fastShare, closeTo(0.36666666666666664, 1e-09));
    expect(r.movingShare, closeTo(1.0, 1e-09));
    expect(r.extentX, closeTo(0.26680000000000004, 1e-09));
    expect(r.extentY, closeTo(0.19870000000000002, 1e-09));
    expect(r.isFast, false);
    expect(r.barelyMoved, true);
    expect(r.logText, "60 ölçüm, 2 başarısız, ortanca hız 0.43 kare/sn, hızlı pay %37, kıpırdayan pay %100, gezilen alan yatay 0.27 dikey 0.20 kare");
    }
    expect(gd.CaptureDiagnosis(windows: 0, readableWindows: 0, medianSharpness: 0.0, numbers: <int>[], damagedWindows: 0, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).hint, "good");
    expect(gd.CaptureDiagnosis(windows: 0, readableWindows: 0, medianSharpness: 0.0, numbers: <int>[], damagedWindows: 0, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).unsendable, false);
    expect(gd.CaptureDiagnosis(windows: 0, readableWindows: 0, medianSharpness: 0.0, numbers: <int>[], damagedWindows: 0, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).spoken, "");
    expect(gd.CaptureDiagnosis(windows: 0, readableWindows: 0, medianSharpness: 0.0, numbers: <int>[], damagedWindows: 0, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).report(30, 300, 25, 20), "Deneme çekimi raporu\n\nSüre: 30 sn; ölçülen kare: 300 (yaklaşık saniyede 10)\nYazı tanımadan geçen pencere: 0; yazısı okunan: 0 (%0)\nNetlik (ortanca): 0; bulanık eşiği: 60\nBozuk (bloklaşmış) pencere: 0; bu pencereler PDF'e yalnız sağlam kare yetmezse girer\nPDF'e giren kare: 25 (yazısı okunan: 20)\nGörülen soru numaraları: yok\nArada görünmeyen numaralar: yok\n\nSonuç: Yazı yeterince okundu; bu kadrajla çekim yapılabilir.");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 0, medianSharpness: 20.0, numbers: <int>[], damagedWindows: 3, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).hint, "blurry");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 0, medianSharpness: 20.0, numbers: <int>[], damagedWindows: 3, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).unsendable, true);
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 0, medianSharpness: 20.0, numbers: <int>[], damagedWindows: 3, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).spoken, "Görüntüler bulanık; kamera sayfaya çok yakın ya da odak dışı olabilir. Bir sonraki çekimde biraz uzaklaşıp sabit tutun.");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 0, medianSharpness: 20.0, numbers: <int>[], damagedWindows: 3, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).report(30, 300, 25, 20), "Deneme çekimi raporu\n\nSüre: 30 sn; ölçülen kare: 300 (yaklaşık saniyede 10)\nYazı tanımadan geçen pencere: 30; yazısı okunan: 0 (%0)\nNetlik (ortanca): 20; bulanık eşiği: 60\nBozuk (bloklaşmış) pencere: 3; bu pencereler PDF'e yalnız sağlam kare yetmezse girer\nPDF'e giren kare: 25 (yazısı okunan: 20)\nGörülen soru numaraları: yok\nArada görünmeyen numaralar: yok\n\nSonuç: Görüntüler bulanık; kamera sayfaya çok yakın ya da odak dışı olabilir. Bir sonraki çekimde biraz uzaklaşıp sabit tutun.");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 0, medianSharpness: 200.0, numbers: <int>[], damagedWindows: 3, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).hint, "no_text");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 0, medianSharpness: 200.0, numbers: <int>[], damagedWindows: 3, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).unsendable, true);
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 0, medianSharpness: 200.0, numbers: <int>[], damagedWindows: 3, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).spoken, "Hiçbir karede yazı okunamadı; sayfa kadrajda olmayabilir ya da yazı çok küçük. Kamerayı sayfaya doğrultup sabit tutun.");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 0, medianSharpness: 200.0, numbers: <int>[], damagedWindows: 3, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).report(30, 300, 25, 20), "Deneme çekimi raporu\n\nSüre: 30 sn; ölçülen kare: 300 (yaklaşık saniyede 10)\nYazı tanımadan geçen pencere: 30; yazısı okunan: 0 (%0)\nNetlik (ortanca): 200; bulanık eşiği: 60\nBozuk (bloklaşmış) pencere: 3; bu pencereler PDF'e yalnız sağlam kare yetmezse girer\nPDF'e giren kare: 25 (yazısı okunan: 20)\nGörülen soru numaraları: yok\nArada görünmeyen numaralar: yok\n\nSonuç: Hiçbir karede yazı okunamadı; sayfa kadrajda olmayabilir ya da yazı çok küçük. Kamerayı sayfaya doğrultup sabit tutun.");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 5, medianSharpness: 200.0, numbers: [1], damagedWindows: 0, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).hint, "mostly_unreadable");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 5, medianSharpness: 200.0, numbers: [1], damagedWindows: 0, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).unsendable, false);
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 5, medianSharpness: 200.0, numbers: [1], damagedWindows: 0, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).spoken, "Karelerin çoğunda yazı okunamadı; kamerayı daha sabit tutun ve sayfaya çok yaklaşmayın.");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 5, medianSharpness: 200.0, numbers: [1], damagedWindows: 0, issues: <String, int>{}, judgedFrames: 0, validFrames: 0).report(30, 300, 25, 20), "Deneme çekimi raporu\n\nSüre: 30 sn; ölçülen kare: 300 (yaklaşık saniyede 10)\nYazı tanımadan geçen pencere: 30; yazısı okunan: 5 (%17)\nNetlik (ortanca): 200; bulanık eşiği: 60\nBozuk (bloklaşmış) pencere: 0; bu pencereler PDF'e yalnız sağlam kare yetmezse girer\nPDF'e giren kare: 25 (yazısı okunan: 20)\nGörülen soru numaraları: 1\nArada görünmeyen numaralar: yok\n\nSonuç: Karelerin çoğunda yazı okunamadı; kamerayı daha sabit tutun ve sayfaya çok yaklaşmayın.");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 20, medianSharpness: 300.0, numbers: [1, 2, 4, 7], damagedWindows: 2, issues: {"cut_left": 10}, judgedFrames: 20, validFrames: 18).hint, "good");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 20, medianSharpness: 300.0, numbers: [1, 2, 4, 7], damagedWindows: 2, issues: {"cut_left": 10}, judgedFrames: 20, validFrames: 18).unsendable, false);
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 20, medianSharpness: 300.0, numbers: [1, 2, 4, 7], damagedWindows: 2, issues: {"cut_left": 10}, judgedFrames: 20, validFrames: 18).spoken, "Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın.");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 20, medianSharpness: 300.0, numbers: [1, 2, 4, 7], damagedWindows: 2, issues: {"cut_left": 10}, judgedFrames: 20, validFrames: 18).report(30, 300, 25, 20), "Deneme çekimi raporu\n\nSüre: 30 sn; ölçülen kare: 300 (yaklaşık saniyede 10)\nYazı tanımadan geçen pencere: 30; yazısı okunan: 20 (%67)\nNetlik (ortanca): 300; bulanık eşiği: 60\nBozuk (bloklaşmış) pencere: 2; bu pencereler PDF'e yalnız sağlam kare yetmezse girer\nKarelerin sorunları (20 karenin 18 tanesi geçerli): yazı solda kesik 10\nPDF'e giren kare: 25 (yazısı okunan: 20)\nGörülen soru numaraları: 1, 2, 4, 7\nArada görünmeyen numaralar: 3, 5, 6\n\nSonuç: Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın.");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 20, medianSharpness: 300.0, numbers: [1, 2], damagedWindows: 2, issues: {"damaged": 12, "motion": 8}, judgedFrames: 20, validFrames: 6).hint, "good");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 20, medianSharpness: 300.0, numbers: [1, 2], damagedWindows: 2, issues: {"damaged": 12, "motion": 8}, judgedFrames: 20, validFrames: 6).unsendable, false);
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 20, medianSharpness: 300.0, numbers: [1, 2], damagedWindows: 2, issues: {"damaged": 12, "motion": 8}, judgedFrames: 20, validFrames: 6).spoken, "Görüntüde blok bozulmaları var. Ayrıca bazı karelerde hareket bulanıklığı var. Kamerayı her yerde bir iki saniye sabit tutun.");
    expect(gd.CaptureDiagnosis(windows: 30, readableWindows: 20, medianSharpness: 300.0, numbers: [1, 2], damagedWindows: 2, issues: {"damaged": 12, "motion": 8}, judgedFrames: 20, validFrames: 6).report(30, 300, 25, 20), "Deneme çekimi raporu\n\nSüre: 30 sn; ölçülen kare: 300 (yaklaşık saniyede 10)\nYazı tanımadan geçen pencere: 30; yazısı okunan: 20 (%67)\nNetlik (ortanca): 300; bulanık eşiği: 60\nBozuk (bloklaşmış) pencere: 2; bu pencereler PDF'e yalnız sağlam kare yetmezse girer\nKarelerin sorunları (20 karenin 6 tanesi geçerli): blok bozulması 12, hareket bulanıklığı 8\nPDF'e giren kare: 25 (yazısı okunan: 20)\nGörülen soru numaraları: 1, 2\nArada görünmeyen numaralar: yok\n\nSonuç: Görüntüde blok bozulmaları var. Ayrıca bazı karelerde hareket bulanıklığı var. Kamerayı her yerde bir iki saniye sabit tutun.");
    expect(gd.gaps(<int>[]), []);
    expect(gd.numberList(<int>[]), "");
    expect(gd.gaps([1, 2, 3]), []);
    expect(gd.numberList([1, 2, 3]), "1, 2 ve 3");
    expect(gd.gaps([1, 3, 6, 10]), [2, 4, 5]);
    expect(gd.numberList([1, 3, 6, 10]), "1, 3, 6 ve 10");
    expect(gd.gaps([5, 7, 8, 11, 12, 15]), [6, 9, 10, 13, 14]);
    expect(gd.numberList([5, 7, 8, 11, 12, 15]), "5, 7, 8, 11, 12 ve 15");
    expect(gd.incompleteAnswers([4, 9], [1, 4, 9]), [4, 9]);
    expect(gd.incompleteAnswers([1, 2, 3, 4], [1, 2, 3, 4]), []);
  });
  test('yazı satırlarından kadraj notu, soru parçaları ve kapsam', () {
    final m0 = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.85..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = null;
    final m1 = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.85..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 0.95), (0.1, 0.95)], 0.9, gd.bandInsets('normal'));
    final m2 = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.0..x1 = 0.6..y0 = 0.2..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = null;
    final m3 = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.3..x1 = 0.6..y0 = 0.55..y1 = 0.8..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9, gd.bandInsets('normal'));
    final m4 = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.1..y1 = 0.5..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9, gd.bandInsets('normal'));
    final m5 = (gd.PageMetrics()..hasPage = true..hasText = true..x0 = 0.2..x1 = 0.8..y0 = 0.2..y1 = 0.85..cells = 600..sharp = 1.0..glare = 0.0..glyphs = 200..glyphShare = 0.95)..edges = gd.PageEdges([(0.1, 0.1), (0.9, 0.1), (0.9, 1.0), (0.1, 1.0)], 0.9, gd.bandInsets('normal'));
    final ms = [m0, m1, m2, m3, m4, m5];
    expect(fr.isPlausibleWord("Deneme"), true);
    expect(fr.isPlausibleWord("dEnEme"), false);
    expect(fr.isPlausibleWord("xyz"), false);
    expect(fr.isPlausibleWord("A"), true);
    expect(fr.isPlausibleWord("Ab"), true);
    expect(fr.isPlausibleWord("24"), true);
    expect(fr.isPlausibleWord("12345"), false);
    expect(fr.isPlausibleWord("kitap-defter"), true);
    expect(fr.isPlausibleWord("ÖĞRENCİ"), true);
    expect(fr.isPlausibleWord("'tis"), true);
    expect(fr.words("12. Aşağıdakilerden hangisi doğrudur bir soru"), ["12", "Aşağıdakilerden", "hangisi", "doğrudur", "bir", "soru"]);
    expect(fr.plausibleRatio("12. Aşağıdakilerden hangisi doğrudur bir soru"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("12. Aşağıdakilerden hangisi doğrudur bir soru"), 1);
    expect((fr.rowWords("12. Aşağıdakilerden hangisi doğrudur bir soru").toList()..sort()), ["aşağıdakilerden", "bir", "doğrudur", "hangisi", "soru"]);
    expect(fr.words("metni devam ediyor burada uzun bir satır"), ["metni", "devam", "ediyor", "burada", "uzun", "bir", "satır"]);
    expect(fr.plausibleRatio("metni devam ediyor burada uzun bir satır"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("metni devam ediyor burada uzun bir satır"), 1);
    expect((fr.rowWords("metni devam ediyor burada uzun bir satır").toList()..sort()), ["bir", "burada", "devam", "ediyor", "metni", "satır", "uzun"]);
    expect(fr.words("A) birinci seçenek metni"), ["A", "birinci", "seçenek", "metni"]);
    expect(fr.plausibleRatio("A) birinci seçenek metni"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("A) birinci seçenek metni"), 0);
    expect((fr.rowWords("A) birinci seçenek metni").toList()..sort()), ["birinci", "metni", "seçenek"]);
    expect(fr.words("B) ikinci seçenek metni"), ["B", "ikinci", "seçenek", "metni"]);
    expect(fr.plausibleRatio("B) ikinci seçenek metni"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("B) ikinci seçenek metni"), 0);
    expect((fr.rowWords("B) ikinci seçenek metni").toList()..sort()), ["ikinci", "metni", "seçenek"]);
    expect(fr.words("C) üçüncü seçenek metni"), ["C", "üçüncü", "seçenek", "metni"]);
    expect(fr.plausibleRatio("C) üçüncü seçenek metni"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("C) üçüncü seçenek metni"), 0);
    expect((fr.rowWords("C) üçüncü seçenek metni").toList()..sort()), ["metni", "seçenek", "üçüncü"]);
    expect(fr.words("D) dördüncü seçenek metni"), ["D", "dördüncü", "seçenek", "metni"]);
    expect(fr.plausibleRatio("D) dördüncü seçenek metni"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("D) dördüncü seçenek metni"), 0);
    expect((fr.rowWords("D) dördüncü seçenek metni").toList()..sort()), ["dördüncü", "metni", "seçenek"]);
    expect(fr.words("E) beşinci seçenek metni"), ["E", "beşinci", "seçenek", "metni"]);
    expect(fr.plausibleRatio("E) beşinci seçenek metni"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("E) beşinci seçenek metni"), 0);
    expect((fr.rowWords("E) beşinci seçenek metni").toList()..sort()), ["beşinci", "metni", "seçenek"]);
    expect(fr.words("13. Bir sonraki soru başlıyor ama"), ["13", "Bir", "sonraki", "soru", "başlıyor", "ama"]);
    expect(fr.plausibleRatio("13. Bir sonraki soru başlıyor ama"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("13. Bir sonraki soru başlıyor ama"), 2);
    expect((fr.rowWords("13. Bir sonraki soru başlıyor ama").toList()..sort()), ["ama", "başlıyor", "bir", "sonraki", "soru"]);
    expect(fr.words("devamında küçük harfle süren satır"), ["devamında", "küçük", "harfle", "süren", "satır"]);
    expect(fr.plausibleRatio("devamında küçük harfle süren satır"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("devamında küçük harfle süren satır"), 0);
    expect((fr.rowWords("devamında küçük harfle süren satır").toList()..sort()), ["devamında", "harfle", "küçük", "satır", "süren"]);
    expect(fr.words("Paragraf metni burada sürüyor ve bitmiyor"), ["Paragraf", "metni", "burada", "sürüyor", "ve", "bitmiyor"]);
    expect(fr.plausibleRatio("Paragraf metni burada sürüyor ve bitmiyor"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("Paragraf metni burada sürüyor ve bitmiyor"), 1);
    expect((fr.rowWords("Paragraf metni burada sürüyor ve bitmiyor").toList()..sort()), ["bitmiyor", "burada", "metni", "paragraf", "sürüyor"]);
    expect(fr.words("Cümle burada bitiyor."), ["Cümle", "burada", "bitiyor"]);
    expect(fr.plausibleRatio("Cümle burada bitiyor."), closeTo(1.0, 1e-09));
    expect(imaging.textSense("Cümle burada bitiyor."), 0);
    expect((fr.rowWords("Cümle burada bitiyor.").toList()..sort()), ["bitiyor", "burada", "cümle"]);
    expect(fr.words("A) The first option"), ["A", "The", "first", "option"]);
    expect(fr.plausibleRatio("A) The first option"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("A) The first option"), 1);
    expect((fr.rowWords("A) The first option").toList()..sort()), ["first", "option", "the"]);
    expect(fr.words("E in which stage"), ["E", "in", "which", "stage"]);
    expect(fr.plausibleRatio("E in which stage"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("E in which stage"), 2);
    expect((fr.rowWords("E in which stage").toList()..sort()), ["stage", "which"]);
    expect(fr.words("xyz qwrt"), ["xyz", "qwrt"]);
    expect(fr.plausibleRatio("xyz qwrt"), closeTo(0.0, 1e-09));
    expect(imaging.textSense("xyz qwrt"), 0);
    expect((fr.rowWords("xyz qwrt").toList()..sort()), ["qwrt", "xyz"]);
    expect(fr.words("24"), ["24"]);
    expect(fr.plausibleRatio("24"), closeTo(0.0, 1e-09));
    expect(imaging.textSense("24"), 0);
    expect((fr.rowWords("24").toList()..sort()), []);
    expect(fr.words("(E) son şık"), ["E", "son", "şık"]);
    expect(fr.plausibleRatio("(E) son şık"), closeTo(1.0, 1e-09));
    expect(imaging.textSense("(E) son şık"), 0);
    expect((fr.rowWords("(E) son şık").toList()..sort()), ["son", "şık"]);
    expect(imaging.textSense("de an in xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt xqzt "), 2);
    expect(imaging.textSense("de da ve in on it ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek ızağ rbek "), 2);
    expect(imaging.textSense("the of and to in the of and to in the of and to in lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem lorem "), 15);
    expect(imaging.textSense("Bu bir deneme ve çok güzel bir metin için yazıldı Bu bir deneme ve çok güzel bir metin için yazıldı Bu bir deneme ve çok güzel bir metin için yazıldı Bu bir deneme ve çok güzel bir metin için yazıldı Bu bir deneme ve çok güzel bir metin için yazıldı Bu bir deneme ve çok güzel bir metin için yazıldı Bu bir deneme ve çok güzel bir metin için yazıldı Bu bir deneme ve çok güzel bir metin için yazıldı Bu bir deneme ve çok güzel bir metin için yazıldı Bu bir deneme ve çok güzel bir metin için yazıldı Bu bir deneme ve çok güzel bir metin için yazıldı Bu bir deneme ve çok güzel bir metin için yazıldı "), 72);
    expect(imaging.textSense("de xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq "), 1);
    expect(imaging.textSense("de xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq "), 1);
    expect(imaging.textSense("de da xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq xq "), 2);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("Paragraf metni burada sürüyor ve bitmiyor", 0.0, 0.08, 0.3, 0.12), ("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.0, 0.12, 0.3, 0.16), ("(E) son şık", 0.1, 0.22, 0.6, 0.25)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 82);
    expect(v.sense, 2);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 1);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: ilk satır kenara dayalı");
    expect(v.questions, [12]);
    expect(v.nextQuestion, 13);
    expect(v.topCut, true);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta E son şık ile bitiyor.");
    expect(v.shortCoverage, "Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: E son şık.");
    expect((v.wordSet.toList()..sort()), ["aşağıdakilerden", "doğrudur", "hangisi", "soru"]);
    expect((v.anchor.toList()..sort()), ["aşağıdakilerden", "doğrudur", "hangisi", "soru"]);
    expect(v.anchorHead, "12 Aşağıdakilerden hangisi doğrudur");
    expect(fr.questionsText(v), "12. soru tamam, sıradaki 13. soru.");
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: E son şık."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: E son şık."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: E son şık."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: E son şık."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.08, 0.15, 0.0, 0.3), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.12, 0.15, 0.0, 0.3), SpotLine("(E) son şık", 0.22, 0.35, 0.1, 0.6)]).map((p) => p.summary).toList(), ["12:E"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("Cümle burada bitiyor.", 0.05, 0.0, 1.0, 0.03), ("D) dördüncü seçenek metni", 0.0, 0.12, 0.5, 0.15), ("13. Bir sonraki soru başlıyor ama", 0.0, 0.14, 0.08, 0.17), ("D) dördüncü seçenek metni", 0.1, 0.29, 0.8, 0.33), ("metni devam ediyor burada uzun bir satır", 0.05, 0.33, 0.35, 0.36)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 76);
    expect(v.sense, 1);
    expect(v.ignored, 1);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: şık satırıyla başlıyor");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte D dördüncü seçenek metni ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(v.shortCoverage, "Üstte: D dördüncü seçenek metni. Altta: burada uzun bir satır.");
    expect((v.wordSet.toList()..sort()), ["burada", "devam", "dördüncü", "ediyor", "metni", "satır", "seçenek", "uzun"]);
    expect((v.anchor.toList()..sort()), ["burada", "devam", "dördüncü", "ediyor", "metni", "satır", "seçenek", "uzun"]);
    expect(v.anchorHead, "D dördüncü seçenek metni");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte D dördüncü seçenek metni ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: D dördüncü seçenek metni. Altta: burada uzun bir satır."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte D dördüncü seçenek metni ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: D dördüncü seçenek metni. Altta: burada uzun bir satır."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: D dördüncü seçenek metni. Altta: burada uzun bir satır."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte D dördüncü seçenek metni ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte D dördüncü seçenek metni ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: D dördüncü seçenek metni. Altta: burada uzun bir satır."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte D dördüncü seçenek metni ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: D dördüncü seçenek metni. Altta: burada uzun bir satır."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte D dördüncü seçenek metni ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: D dördüncü seçenek metni. Altta: burada uzun bir satır."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: D dördüncü seçenek metni. Altta: burada uzun bir satır."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.525, 0.05, 1.0), SpotLine("D) dördüncü seçenek metni", 0.12, 0.25, 0.0, 0.5), SpotLine("13. Bir sonraki soru başlıyor ama", 0.14, 0.04, 0.0, 0.08), SpotLine("D) dördüncü seçenek metni", 0.29, 0.45, 0.1, 0.8), SpotLine("metni devam ediyor burada uzun bir satır", 0.33, 0.19999999999999998, 0.05, 0.35)]).map((p) => p.summary).toList(), ["?:d"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("E) beşinci seçenek metni", 0.005, 0.08, 0.505, 1.0), ("A) The first option", 0.05, 0.12, 0.55, 0.16), ("24", 0.05, 0.19, 0.35, 0.22), ("Cümle burada bitiyor.", 0.0, 0.29, 0.95, 0.33), ("E) beşinci seçenek metni", 0.05, 0.36, 0.75, 0.4)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 53);
    expect(v.sense, 1);
    expect(v.ignored, 2);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: şık satırıyla başlıyor");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte A The first option ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(v.shortCoverage, "Üstte: A The first option. Altta: E beşinci seçenek metni.");
    expect((v.wordSet.toList()..sort()), ["beşinci", "bitiyor", "burada", "cümle", "first", "metni", "option", "seçenek"]);
    expect((v.anchor.toList()..sort()), ["beşinci", "bitiyor", "burada", "cümle", "first", "metni", "option", "seçenek"]);
    expect(v.anchorHead, "A The first option");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte A The first option ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: A The first option. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: A The first option. Altta: E beşinci seçenek metni."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte A The first option ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: A The first option. Altta: E beşinci seçenek metni."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte A The first option ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte A The first option ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte A The first option ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: A The first option. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: A The first option. Altta: E beşinci seçenek metni."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte A The first option ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: A The first option. Altta: E beşinci seçenek metni."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("E) beşinci seçenek metni", 0.08, 0.255, 0.005, 0.505), SpotLine("A) The first option", 0.12, 0.30000000000000004, 0.05, 0.55), SpotLine("24", 0.19, 0.19999999999999998, 0.05, 0.35), SpotLine("Cümle burada bitiyor.", 0.29, 0.475, 0.0, 0.95), SpotLine("E) beşinci seçenek metni", 0.36, 0.4, 0.05, 0.75)]).map((p) => p.summary).toList(), ["?:aE"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("Paragraf metni burada sürüyor ve bitmiyor", 0.05, 0.0, 0.4, 0.03), ("(E) son şık", 0.6, 0.07, 0.95, 0.11), ("Cümle burada bitiyor.", 0.05, 0.22, 0.35, 0.26), ("A) The first option", 0.6, 0.21, 0.9, 0.25), ("13. Bir sonraki soru başlıyor ama", 0.05, 0.28, 0.4, 0.31), ("A) The first option", 0.6, 0.43, 0.95, 0.46), ("xyz qwrt", 0.05, 0.47, 0.4, 0.51), ("D) dördüncü seçenek metni", 0.55, 0.54, 0.85, 0.57)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 146);
    expect(v.sense, 5);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: sol ilk satır kenara dayalı; üst: sağ şık satırıyla başlıyor");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, true);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üst satır yarım kalıyor; ilk tam satır solda Cümle burada bitiyor, sağda E son şık ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(v.shortCoverage, "Üst satır kesik; ilk tam: solda Cümle burada bitiyor, sağda E son şık. Altta: solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni.");
    expect((v.wordSet.toList()..sort()), ["başlıyor", "bitiyor", "burada", "cümle", "dördüncü", "first", "metni", "option", "seçenek", "sonraki", "soru"]);
    expect((v.anchor.toList()..sort()), ["başlıyor", "dördüncü", "first", "metni", "option", "seçenek", "sonraki", "soru"]);
    expect(v.anchorHead, "13 Bir sonraki soru");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır solda Cümle burada bitiyor, sağda E son şık ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda Cümle burada bitiyor, sağda E son şık. Altta: solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır solda Cümle burada bitiyor, sağda E son şık ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda Cümle burada bitiyor, sağda E son şık. Altta: solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: solda Cümle burada bitiyor, sağda E son şık. Altta: solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üst satır yarım kalıyor; ilk tam satır solda Cümle burada bitiyor, sağda E son şık ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üst satır yarım kalıyor; ilk tam satır solda Cümle burada bitiyor, sağda E son şık ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: solda Cümle burada bitiyor, sağda E son şık. Altta: solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üst satır yarım kalıyor; ilk tam satır solda Cümle burada bitiyor, sağda E son şık ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üst satır kesik; ilk tam: solda Cümle burada bitiyor, sağda E son şık. Altta: solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üst satır yarım kalıyor; ilk tam satır solda Cümle burada bitiyor, sağda E son şık ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda Cümle burada bitiyor, sağda E son şık. Altta: solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: solda Cümle burada bitiyor, sağda E son şık. Altta: solda sonraki soru başlıyor ama, sağda D dördüncü seçenek metni."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.0, 0.225, 0.05, 0.4), SpotLine("(E) son şık", 0.07, 0.7749999999999999, 0.6, 0.95), SpotLine("Cümle burada bitiyor.", 0.22, 0.19999999999999998, 0.05, 0.35), SpotLine("A) The first option", 0.21, 0.75, 0.6, 0.9), SpotLine("13. Bir sonraki soru başlıyor ama", 0.28, 0.225, 0.05, 0.4), SpotLine("A) The first option", 0.43, 0.7749999999999999, 0.6, 0.95), SpotLine("xyz qwrt", 0.47, 0.225, 0.05, 0.4), SpotLine("D) dördüncü seçenek metni", 0.54, 0.7, 0.55, 0.85)]).map((p) => p.summary).toList(), ["13:AD", "?:AE"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("E in which stage", 0.2, 0.05, 0.5, 0.09), ("Cümle burada bitiyor.", 0.1, 0.12, 1.0, 0.15), ("24", 0.005, 0.14, 0.955, 0.17), ("13. Bir sonraki soru başlıyor ama", 0.0, 0.26, 0.08, 0.3), ("A) The first option", 0.1, 0.28, 0.4, 0.32), ("A) birinci seçenek metni", 0.0, 0.43, 0.7, 0.47), ("metni devam ediyor burada uzun bir satır", 0.0, 0.5, 0.95, 0.54), ("metni devam ediyor burada uzun bir satır", 0.05, 0.49, 0.35, 0.53), ("Paragraf metni burada sürüyor ve bitmiyor", 0.2, 0.64, 0.9, 0.68), ("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.05, 0.63, 0.35, 1.0), ("E in which stage", 0.2, 0.7, 0.7, 0.74), ("D) dördüncü seçenek metni", 0.45, 0.82, 0.75, 0.86)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 230);
    expect(v.sense, 7);
    expect(v.ignored, 2);
    expect(v.completeQuestions, 1);
    expect(v.topComplete, true);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, [12]);
    expect(v.nextQuestion, 13);
    expect(v.topCut, false);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üstte solda A The first option, sağda Cümle burada bitiyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E in which stage, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(v.shortCoverage, "Üstte: solda A The first option, sağda Cümle burada bitiyor. Alt satır kesik; son tam: solda E in which stage, sağda D dördüncü seçenek metni.");
    expect((v.wordSet.toList()..sort()), ["birinci", "bitiyor", "bitmiyor", "burada", "cümle", "devam", "dördüncü", "ediyor", "first", "metni", "option", "paragraf", "satır", "seçenek", "stage", "sürüyor", "uzun", "which"]);
    expect((v.anchor.toList()..sort()), ["bitmiyor", "burada", "dördüncü", "metni", "paragraf", "seçenek", "stage", "sürüyor", "which"]);
    expect(v.anchorHead, "Paragraf metni burada sürüyor");
    expect(fr.questionsText(v), "12. soru tamam, sıradaki 13. soru.");
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda A The first option, sağda Cümle burada bitiyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E in which stage, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda A The first option, sağda Cümle burada bitiyor. Alt satır kesik; son tam: solda E in which stage, sağda D dördüncü seçenek metni."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda A The first option, sağda Cümle burada bitiyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E in which stage, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda A The first option, sağda Cümle burada bitiyor. Alt satır kesik; son tam: solda E in which stage, sağda D dördüncü seçenek metni."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte solda A The first option, sağda Cümle burada bitiyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E in which stage, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte solda A The first option, sağda Cümle burada bitiyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E in which stage, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte solda A The first option, sağda Cümle burada bitiyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E in which stage, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: solda A The first option, sağda Cümle burada bitiyor. Alt satır kesik; son tam: solda E in which stage, sağda D dördüncü seçenek metni."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte solda A The first option, sağda Cümle burada bitiyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E in which stage, sağda D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda A The first option, sağda Cümle burada bitiyor. Alt satır kesik; son tam: solda E in which stage, sağda D dördüncü seçenek metni."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("E in which stage", 0.05, 0.35, 0.2, 0.5), SpotLine("Cümle burada bitiyor.", 0.12, 0.55, 0.1, 1.0), SpotLine("24", 0.14, 0.48, 0.005, 0.955), SpotLine("13. Bir sonraki soru başlıyor ama", 0.26, 0.04, 0.0, 0.08), SpotLine("A) The first option", 0.28, 0.25, 0.1, 0.4), SpotLine("A) birinci seçenek metni", 0.43, 0.35, 0.0, 0.7), SpotLine("metni devam ediyor burada uzun bir satır", 0.5, 0.475, 0.0, 0.95), SpotLine("metni devam ediyor burada uzun bir satır", 0.49, 0.19999999999999998, 0.05, 0.35), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.64, 0.55, 0.2, 0.9), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.63, 0.19999999999999998, 0.05, 0.35), SpotLine("E in which stage", 0.7, 0.44999999999999996, 0.2, 0.7), SpotLine("D) dördüncü seçenek metni", 0.82, 0.6, 0.45, 0.75)]).map((p) => p.summary).toList(), ["<13:e", "13:aDE"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("E) beşinci seçenek metni", 0.0, 0.05, 0.3, 1.0)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 1);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["halves", "Tam sayfa olmuyor; yarım yarım çekin."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("E) beşinci seçenek metni", 0.05, 0.15, 0.0, 0.3)]).map((p) => p.summary).toList(), ["?:E"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("metni devam ediyor burada uzun bir satır", 0.1, 0.05, 0.3, 0.09)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 34);
    expect(v.sense, 1);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, true);
    expect(v.cutReason, "üst: önceki satırın devamı (küçük harfle başlıyor)");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte metni devam ediyor burada ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(v.shortCoverage, "Üstte: metni devam ediyor burada. Altta: burada uzun bir satır.");
    expect((v.wordSet.toList()..sort()), ["burada", "devam", "ediyor", "metni", "satır", "uzun"]);
    expect((v.anchor.toList()..sort()), ["burada", "devam", "ediyor", "metni", "satır", "uzun"]);
    expect(v.anchorHead, "metni devam ediyor burada");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte metni devam ediyor burada ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: metni devam ediyor burada. Altta: burada uzun bir satır."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, biraz sağa. Üstte: metni devam ediyor burada. Altta: burada uzun bir satır."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, biraz yukarı. Üstte: metni devam ediyor burada. Altta: burada uzun bir satır."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: metni devam ediyor burada. Altta: burada uzun bir satır."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte metni devam ediyor burada ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: metni devam ediyor burada. Altta: burada uzun bir satır."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte metni devam ediyor burada ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte metni devam ediyor burada ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte metni devam ediyor burada ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: metni devam ediyor burada. Altta: burada uzun bir satır."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, biraz sağa. Üstte: metni devam ediyor burada. Altta: burada uzun bir satır."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, biraz yukarı. Üstte: metni devam ediyor burada. Altta: burada uzun bir satır."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: metni devam ediyor burada. Altta: burada uzun bir satır."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte metni devam ediyor burada ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: metni devam ediyor burada. Altta: burada uzun bir satır."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("metni devam ediyor burada uzun bir satır", 0.05, 0.2, 0.1, 0.3)]).map((p) => p.summary).toList(), []);
    {
      final v = fr.makeViewLines(<fr.FullLine>[], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["halves", "Tam sayfa olmuyor; yarım yarım çekin."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[]).map((p) => p.summary).toList(), []);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("24", 0.1, 0.0, 0.4, 0.04), ("D) dördüncü seçenek metni", 0.55, 0.07, 0.85, 0.11), ("A) birinci seçenek metni", 0.1, 0.19, 0.4, 1.0), ("E in which stage", 0.6, 0.26, 0.9, 0.3), ("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.1, 0.33, 0.4, 0.37), ("E) beşinci seçenek metni", 0.6, 0.4, 0.95, 0.43), ("13. Bir sonraki soru başlıyor ama", 0.1, 0.5, 0.3, 0.53), ("E) beşinci seçenek metni", 0.6, 0.57, 0.9, 0.6)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 140);
    expect(v.sense, 5);
    expect(v.ignored, 2);
    expect(v.completeQuestions, 2);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: ilk satır kenara dayalı");
    expect(v.questions, [12, 13]);
    expect(v.nextQuestion, 14);
    expect(v.topCut, true);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni ile bitiyor.");
    expect(v.shortCoverage, "Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage. Altta: solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni.");
    expect((v.wordSet.toList()..sort()), ["aşağıdakilerden", "başlıyor", "beşinci", "doğrudur", "hangisi", "metni", "seçenek", "sonraki", "soru", "stage", "which"]);
    expect((v.anchor.toList()..sort()), ["başlıyor", "beşinci", "metni", "seçenek", "sonraki", "soru"]);
    expect(v.anchorHead, "E beşinci seçenek metni");
    expect(fr.questionsText(v), "12. ve 13. sorular tamam, sıradaki 14. soru.");
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage. Altta: solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage. Altta: solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage. Altta: solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage ile başlıyor. Altta solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda E in which stage. Altta: solda sonraki soru başlıyor ama, sağda E beşinci seçenek metni."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("24", 0.0, 0.25, 0.1, 0.4), SpotLine("D) dördüncü seçenek metni", 0.07, 0.7, 0.55, 0.85), SpotLine("A) birinci seçenek metni", 0.19, 0.25, 0.1, 0.4), SpotLine("E in which stage", 0.26, 0.75, 0.6, 0.9), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.33, 0.25, 0.1, 0.4), SpotLine("E) beşinci seçenek metni", 0.4, 0.7749999999999999, 0.6, 0.95), SpotLine("13. Bir sonraki soru başlıyor ama", 0.5, 0.2, 0.1, 0.3), SpotLine("E) beşinci seçenek metni", 0.57, 0.75, 0.6, 0.9)]).map((p) => p.summary).toList(), ["?:AE", "?:DE"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("A) The first option", 0.2, 0.08, 1.0, 0.12), ("xyz qwrt", 0.05, 0.07, 0.35, 0.11), ("metni devam ediyor burada uzun bir satır", 0.45, 0.22, 1.0, 0.26), ("C) üçüncü seçenek metni", 0.1, 0.26, 1.0, 0.29), ("C) üçüncü seçenek metni", 0.45, 0.28, 0.53, 1.0), ("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.2, 0.35, 0.5, 0.38), ("xyz qwrt", 0.05, 0.42, 1.0, 0.45), ("metni devam ediyor burada uzun bir satır", 0.05, 0.49, 1.0, 0.53), ("E) beşinci seçenek metni", 0.2, 0.64, 0.28, 0.68), ("metni devam ediyor burada uzun bir satır", 0.005, 0.68, 0.305, 1.0), ("Paragraf metni burada sürüyor ve bitmiyor", 0.0, 0.75, 0.7, 1.0), ("devamında küçük harfle süren satır", 0.45, 0.82, 1.0, 0.86)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 275);
    expect(v.sense, 6);
    expect(v.ignored, 1);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: sol ilk satır kenara dayalı; alt: sol son satır kenara dayalı; üst: sağ ilk satır kenara dayalı");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, true);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E beşinci seçenek metni, sağda küçük harfle süren satır ile bitiyor.");
    expect(v.shortCoverage, "Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada. Alt satır kesik; son tam: solda E beşinci seçenek metni, sağda küçük harfle süren satır.");
    expect((v.wordSet.toList()..sort()), ["aşağıdakilerden", "beşinci", "burada", "devam", "devamında", "doğrudur", "ediyor", "hangisi", "harfle", "küçük", "metni", "satır", "seçenek", "soru", "süren", "uzun", "üçüncü"]);
    expect((v.anchor.toList()..sort()), ["beşinci", "burada", "devam", "devamında", "ediyor", "harfle", "küçük", "metni", "satır", "seçenek", "süren", "uzun"]);
    expect(v.anchorHead, "metni devam ediyor burada");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E beşinci seçenek metni, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada. Alt satır kesik; son tam: solda E beşinci seçenek metni, sağda küçük harfle süren satır."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E beşinci seçenek metni, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada. Alt satır kesik; son tam: solda E beşinci seçenek metni, sağda küçük harfle süren satır."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; metni devam ediyor burada satırı kalsın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada. Alt satır kesik; son tam: solda E beşinci seçenek metni, sağda küçük harfle süren satır."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E beşinci seçenek metni, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E beşinci seçenek metni, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; metni devam ediyor burada satırı kalsın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada. Alt satır kesik; son tam: solda E beşinci seçenek metni, sağda küçük harfle süren satır."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E beşinci seçenek metni, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada. Alt satır kesik; son tam: solda E beşinci seçenek metni, sağda küçük harfle süren satır."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üst satır yarım kalıyor; ilk tam satır solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E beşinci seçenek metni, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada. Alt satır kesik; son tam: solda E beşinci seçenek metni, sağda küçük harfle süren satır."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; metni devam ediyor burada satırı kalsın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: solda 12 Aşağıdakilerden hangisi doğrudur, sağda metni devam ediyor burada. Alt satır kesik; son tam: solda E beşinci seçenek metni, sağda küçük harfle süren satır."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("A) The first option", 0.08, 0.6, 0.2, 1.0), SpotLine("xyz qwrt", 0.07, 0.19999999999999998, 0.05, 0.35), SpotLine("metni devam ediyor burada uzun bir satır", 0.22, 0.725, 0.45, 1.0), SpotLine("C) üçüncü seçenek metni", 0.26, 0.55, 0.1, 1.0), SpotLine("C) üçüncü seçenek metni", 0.28, 0.49, 0.45, 0.53), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.35, 0.35, 0.2, 0.5), SpotLine("xyz qwrt", 0.42, 0.525, 0.05, 1.0), SpotLine("metni devam ediyor burada uzun bir satır", 0.49, 0.525, 0.05, 1.0), SpotLine("E) beşinci seçenek metni", 0.64, 0.24000000000000002, 0.2, 0.28), SpotLine("metni devam ediyor burada uzun bir satır", 0.68, 0.155, 0.005, 0.305), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.75, 0.35, 0.0, 0.7), SpotLine("devamında küçük harfle süren satır", 0.82, 0.725, 0.45, 1.0)]).map((p) => p.summary).toList(), ["?:ace", "?:c"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("D) dördüncü seçenek metni", 0.005, 0.0, 0.305, 1.0), ("D) dördüncü seçenek metni", 0.2, 0.15, 0.5, 0.18), ("metni devam ediyor burada uzun bir satır", 0.45, 0.19, 0.75, 0.22), ("A) birinci seçenek metni", 0.0, 0.29, 0.08, 0.32), ("devamında küçük harfle süren satır", 0.2, 0.28, 1.0, 0.31)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 85);
    expect(v.sense, 1);
    expect(v.ignored, 2);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, true);
    expect(v.cutReason, "üst: şık satırıyla başlıyor; alt: paragraf sürüyor (dolu satır, cümle bitmemiş)");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte D dördüncü seçenek metni ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(v.shortCoverage, "Üstte: D dördüncü seçenek metni. Altta: küçük harfle süren satır.");
    expect((v.wordSet.toList()..sort()), ["burada", "devam", "devamında", "dördüncü", "ediyor", "harfle", "küçük", "metni", "satır", "seçenek", "süren", "uzun"]);
    expect((v.anchor.toList()..sort()), ["burada", "devam", "devamında", "dördüncü", "ediyor", "harfle", "küçük", "metni", "satır", "seçenek", "süren", "uzun"]);
    expect(v.anchorHead, "D dördüncü seçenek metni");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte D dördüncü seçenek metni ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: D dördüncü seçenek metni. Altta: küçük harfle süren satır."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; D dördüncü seçenek metni satırı kalsın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: D dördüncü seçenek metni. Altta: küçük harfle süren satır."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte D dördüncü seçenek metni ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: D dördüncü seçenek metni. Altta: küçük harfle süren satır."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte D dördüncü seçenek metni ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte D dördüncü seçenek metni ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte D dördüncü seçenek metni ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: D dördüncü seçenek metni. Altta: küçük harfle süren satır."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; D dördüncü seçenek metni satırı kalsın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: D dördüncü seçenek metni. Altta: küçük harfle süren satır."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte D dördüncü seçenek metni ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: D dördüncü seçenek metni. Altta: küçük harfle süren satır."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("D) dördüncü seçenek metni", 0.0, 0.155, 0.005, 0.305), SpotLine("D) dördüncü seçenek metni", 0.15, 0.35, 0.2, 0.5), SpotLine("metni devam ediyor burada uzun bir satır", 0.19, 0.6, 0.45, 0.75), SpotLine("A) birinci seçenek metni", 0.29, 0.04, 0.0, 0.08), SpotLine("devamında küçük harfle süren satır", 0.28, 0.6, 0.2, 1.0)]).map((p) => p.summary).toList(), ["?:AD", "?:d"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("metni devam ediyor burada uzun bir satır", 0.1, 0.05, 0.8, 0.08)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["halves", "Tam sayfa olmuyor; yarım yarım çekin."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("metni devam ediyor burada uzun bir satır", 0.05, 0.45, 0.1, 0.8)]).map((p) => p.summary).toList(), []);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("A) The first option", 0.0, 0.05, 0.08, 0.09)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 1);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("A) The first option", 0.05, 0.04, 0.0, 0.08)]).map((p) => p.summary).toList(), ["?:A"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("Paragraf metni burada sürüyor ve bitmiyor", 0.0, 0.05, 0.5, 0.09), ("A) The first option", 0.005, 0.07, 0.085, 1.0), ("C) üçüncü seçenek metni", 0.45, 0.14, 1.0, 0.18), ("Cümle burada bitiyor.", 0.45, 0.29, 1.0, 0.33), ("(E) son şık", 0.0, 0.33, 0.5, 0.37), ("(E) son şık", 0.05, 0.35, 0.13, 0.39), ("24", 0.005, 0.5, 0.085, 0.53), ("devamında küçük harfle süren satır", 0.05, 0.49, 0.75, 1.0)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 117);
    expect(v.sense, 1);
    expect(v.ignored, 2);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, true);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, "alt: son satır kenara dayalı");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üstte solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda Cümle burada bitiyor ile bitiyor.");
    expect(v.shortCoverage, "Üstte: solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda Cümle burada bitiyor.");
    expect((v.wordSet.toList()..sort()), ["bitiyor", "bitmiyor", "burada", "cümle", "metni", "paragraf", "seçenek", "sürüyor", "üçüncü"]);
    expect((v.anchor.toList()..sort()), ["bitiyor", "burada", "cümle"]);
    expect(v.anchorHead, "Cümle burada bitiyor");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda Cümle burada bitiyor."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda Cümle burada bitiyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; Cümle burada bitiyor satırı kalsın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good_part", "Parça. Yukarı kaydırın; Cümle burada bitiyor satırı kalsın."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; Cümle burada bitiyor satırı kalsın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good_part", "Parça. Yukarı kaydırın; Cümle burada bitiyor satırı kalsın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda Cümle burada bitiyor."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda Paragraf metni burada sürüyor, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda Cümle burada bitiyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; Cümle burada bitiyor satırı kalsın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good_part", "Parça. Yukarı kaydırın; Cümle burada bitiyor satırı kalsın."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.05, 0.25, 0.0, 0.5), SpotLine("A) The first option", 0.07, 0.045000000000000005, 0.005, 0.085), SpotLine("C) üçüncü seçenek metni", 0.14, 0.725, 0.45, 1.0), SpotLine("Cümle burada bitiyor.", 0.29, 0.725, 0.45, 1.0), SpotLine("(E) son şık", 0.33, 0.25, 0.0, 0.5), SpotLine("(E) son şık", 0.35, 0.09, 0.05, 0.13), SpotLine("24", 0.5, 0.045000000000000005, 0.005, 0.085), SpotLine("devamında küçük harfle süren satır", 0.49, 0.4, 0.05, 0.75)]).map((p) => p.summary).toList(), ["?:Ae", "?:c"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[]).map((p) => p.summary).toList(), []);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("E) beşinci seçenek metni", 0.0, 0.05, 0.7, 0.08)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 20);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, true);
    expect(v.cutReason, "üst: şık satırıyla başlıyor");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte E beşinci seçenek metni ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(v.shortCoverage, "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni.");
    expect((v.wordSet.toList()..sort()), ["beşinci", "metni", "seçenek"]);
    expect((v.anchor.toList()..sort()), ["beşinci", "metni", "seçenek"]);
    expect(v.anchorHead, "E beşinci seçenek metni");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte E beşinci seçenek metni ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte E beşinci seçenek metni ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte E beşinci seçenek metni ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte E beşinci seçenek metni ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["halves", "Tam sayfa olmuyor; yarım yarım çekin."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte E beşinci seçenek metni ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte E beşinci seçenek metni ile başlıyor. Altta E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: E beşinci seçenek metni. Altta: E beşinci seçenek metni."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("E) beşinci seçenek metni", 0.05, 0.35, 0.0, 0.7)]).map((p) => p.summary).toList(), ["?:E"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[]).map((p) => p.summary).toList(), []);
    {
      final v = fr.makeViewLines(<fr.FullLine>[], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["halves", "Tam sayfa olmuyor; yarım yarım çekin."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[]).map((p) => p.summary).toList(), []);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("D) dördüncü seçenek metni", 0.005, 0.0, 0.505, 0.04), ("E in which stage", 0.005, 0.12, 0.305, 0.15), ("devamında küçük harfle süren satır", 0.1, 0.14, 0.8, 0.17), ("E in which stage", 0.05, 0.26, 0.13, 1.0), ("(E) son şık", 0.05, 0.33, 0.75, 0.37), ("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.0, 0.4, 0.95, 0.43), ("E) beşinci seçenek metni", 0.2, 0.5, 1.0, 0.54), ("A) The first option", 0.1, 0.57, 1.0, 0.61), ("devamında küçük harfle süren satır", 0.1, 0.56, 0.8, 0.6), ("devamında küçük harfle süren satır", 0.45, 0.71, 0.95, 0.74), ("xyz qwrt", 0.2, 0.7, 0.7, 0.74), ("Paragraf metni burada sürüyor ve bitmiyor", 0.1, 0.82, 0.8, 1.0)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 227);
    expect(v.sense, 5);
    expect(v.ignored, 1);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, true);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, "alt: son satır kenara dayalı");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üstte solda E in which stage, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda küçük harfle süren satır, sağda küçük harfle süren satır ile bitiyor.");
    expect(v.shortCoverage, "Üstte: solda E in which stage, sağda E beşinci seçenek metni. Alt satır kesik; son tam: solda küçük harfle süren satır, sağda küçük harfle süren satır.");
    expect((v.wordSet.toList()..sort()), ["aşağıdakilerden", "beşinci", "devamında", "doğrudur", "first", "hangisi", "harfle", "küçük", "metni", "option", "satır", "seçenek", "soru", "stage", "süren", "which"]);
    expect((v.anchor.toList()..sort()), ["devamında", "first", "harfle", "küçük", "option", "satır", "süren"]);
    expect(v.anchorHead, "devamında küçük harfle süren");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda E in which stage, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda küçük harfle süren satır, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda E in which stage, sağda E beşinci seçenek metni. Alt satır kesik; son tam: solda küçük harfle süren satır, sağda küçük harfle süren satır."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; devamında küçük harfle süren satırı kalsın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good_part", "Parça. Yukarı kaydırın; devamında küçük harfle süren satırı kalsın."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda E in which stage, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda küçük harfle süren satır, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda E in which stage, sağda E beşinci seçenek metni. Alt satır kesik; son tam: solda küçük harfle süren satır, sağda küçük harfle süren satır."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte solda E in which stage, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda küçük harfle süren satır, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte solda E in which stage, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda küçük harfle süren satır, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte solda E in which stage, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda küçük harfle süren satır, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: solda E in which stage, sağda E beşinci seçenek metni. Alt satır kesik; son tam: solda küçük harfle süren satır, sağda küçük harfle süren satır."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; devamında küçük harfle süren satırı kalsın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good_part", "Parça. Yukarı kaydırın; devamında küçük harfle süren satırı kalsın."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte solda E in which stage, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda küçük harfle süren satır, sağda küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda E in which stage, sağda E beşinci seçenek metni. Alt satır kesik; son tam: solda küçük harfle süren satır, sağda küçük harfle süren satır."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("D) dördüncü seçenek metni", 0.0, 0.255, 0.005, 0.505), SpotLine("E in which stage", 0.12, 0.155, 0.005, 0.305), SpotLine("devamında küçük harfle süren satır", 0.14, 0.45, 0.1, 0.8), SpotLine("E in which stage", 0.26, 0.09, 0.05, 0.13), SpotLine("(E) son şık", 0.33, 0.4, 0.05, 0.75), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.4, 0.475, 0.0, 0.95), SpotLine("E) beşinci seçenek metni", 0.5, 0.6, 0.2, 1.0), SpotLine("A) The first option", 0.57, 0.55, 0.1, 1.0), SpotLine("devamında küçük harfle süren satır", 0.56, 0.45, 0.1, 0.8), SpotLine("devamında küçük harfle süren satır", 0.71, 0.7, 0.45, 0.95), SpotLine("xyz qwrt", 0.7, 0.44999999999999996, 0.2, 0.7), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.82, 0.45, 0.1, 0.8)]).map((p) => p.summary).toList(), ["?:aDe"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("Cümle burada bitiyor.", 0.0, 0.0, 0.95, 0.04), ("Paragraf metni burada sürüyor ve bitmiyor", 0.005, 0.07, 0.955, 0.11), ("B) ikinci seçenek metni", 0.1, 0.22, 0.18, 0.25), ("D) dördüncü seçenek metni", 0.1, 0.29, 0.18, 0.32), ("A) birinci seçenek metni", 0.005, 0.28, 0.505, 1.0)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 114);
    expect(v.sense, 1);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: ilk satır kenara dayalı");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, true);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üst satır yarım kalıyor; ilk tam satır Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır D dördüncü seçenek metni ile bitiyor.");
    expect(v.shortCoverage, "Üst satır kesik; ilk tam: Paragraf metni burada sürüyor. Alt satır kesik; son tam: D dördüncü seçenek metni.");
    expect((v.wordSet.toList()..sort()), ["bitmiyor", "burada", "dördüncü", "ikinci", "metni", "paragraf", "seçenek", "sürüyor"]);
    expect((v.anchor.toList()..sort()), ["bitmiyor", "burada", "dördüncü", "ikinci", "metni", "paragraf", "seçenek", "sürüyor"]);
    expect(v.anchorHead, "Paragraf metni burada sürüyor");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: Paragraf metni burada sürüyor. Alt satır kesik; son tam: D dördüncü seçenek metni."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: Paragraf metni burada sürüyor. Alt satır kesik; son tam: D dördüncü seçenek metni."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: Paragraf metni burada sürüyor. Alt satır kesik; son tam: D dördüncü seçenek metni."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üst satır yarım kalıyor; ilk tam satır Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üst satır yarım kalıyor; ilk tam satır Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: Paragraf metni burada sürüyor. Alt satır kesik; son tam: D dördüncü seçenek metni."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üst satır yarım kalıyor; ilk tam satır Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üst satır kesik; ilk tam: Paragraf metni burada sürüyor. Alt satır kesik; son tam: D dördüncü seçenek metni."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üst satır yarım kalıyor; ilk tam satır Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır D dördüncü seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: Paragraf metni burada sürüyor. Alt satır kesik; son tam: D dördüncü seçenek metni."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: Paragraf metni burada sürüyor. Alt satır kesik; son tam: D dördüncü seçenek metni."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.475, 0.0, 0.95), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.07, 0.48, 0.005, 0.955), SpotLine("B) ikinci seçenek metni", 0.22, 0.14, 0.1, 0.18), SpotLine("D) dördüncü seçenek metni", 0.29, 0.14, 0.1, 0.18), SpotLine("A) birinci seçenek metni", 0.28, 0.255, 0.005, 0.505)]).map((p) => p.summary).toList(), ["?:ABD"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("(E) son şık", 0.1, 0.08, 0.45, 0.11), ("B) ikinci seçenek metni", 0.6, 0.12, 0.9, 0.16), ("A) birinci seçenek metni", 0.1, 0.14, 0.45, 0.18), ("xyz qwrt", 0.55, 0.29, 0.85, 0.32), ("Paragraf metni burada sürüyor ve bitmiyor", 0.05, 0.33, 0.4, 0.37), ("metni devam ediyor burada uzun bir satır", 0.6, 0.4, 0.9, 0.43), ("A) birinci seçenek metni", 0.1, 0.47, 0.45, 0.51), ("devamında küçük harfle süren satır", 0.55, 0.57, 0.75, 1.0)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 143);
    expect(v.sense, 2);
    expect(v.ignored, 1);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: sol şık satırıyla başlıyor; üst: sağ şık satırıyla başlıyor; alt: sağ paragraf sürüyor (dolu satır, cümle bitmemiş)");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte solda E son şık, sağda B ikinci seçenek metni ile başlıyor. Altta solda A birinci seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(v.shortCoverage, "Üstte: solda E son şık, sağda B ikinci seçenek metni. Altta: solda A birinci seçenek metni, sağda burada uzun bir satır.");
    expect((v.wordSet.toList()..sort()), ["birinci", "bitmiyor", "burada", "devam", "ediyor", "ikinci", "metni", "paragraf", "satır", "seçenek", "sürüyor", "uzun"]);
    expect((v.anchor.toList()..sort()), ["birinci", "bitmiyor", "burada", "devam", "ediyor", "metni", "paragraf", "satır", "seçenek", "sürüyor", "uzun"]);
    expect(v.anchorHead, "Paragraf metni burada sürüyor");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda E son şık, sağda B ikinci seçenek metni ile başlıyor. Altta solda A birinci seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda E son şık, sağda B ikinci seçenek metni. Altta: solda A birinci seçenek metni, sağda burada uzun bir satır."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; Paragraf metni burada sürüyor satırı kalsın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: solda E son şık, sağda B ikinci seçenek metni. Altta: solda A birinci seçenek metni, sağda burada uzun bir satır."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda E son şık, sağda B ikinci seçenek metni ile başlıyor. Altta solda A birinci seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda E son şık, sağda B ikinci seçenek metni. Altta: solda A birinci seçenek metni, sağda burada uzun bir satır."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte solda E son şık, sağda B ikinci seçenek metni ile başlıyor. Altta solda A birinci seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte solda E son şık, sağda B ikinci seçenek metni ile başlıyor. Altta solda A birinci seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte solda E son şık, sağda B ikinci seçenek metni ile başlıyor. Altta solda A birinci seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: solda E son şık, sağda B ikinci seçenek metni. Altta: solda A birinci seçenek metni, sağda burada uzun bir satır."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; Paragraf metni burada sürüyor satırı kalsın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: solda E son şık, sağda B ikinci seçenek metni. Altta: solda A birinci seçenek metni, sağda burada uzun bir satır."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte solda E son şık, sağda B ikinci seçenek metni ile başlıyor. Altta solda A birinci seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda E son şık, sağda B ikinci seçenek metni. Altta: solda A birinci seçenek metni, sağda burada uzun bir satır."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("(E) son şık", 0.08, 0.275, 0.1, 0.45), SpotLine("B) ikinci seçenek metni", 0.12, 0.75, 0.6, 0.9), SpotLine("A) birinci seçenek metni", 0.14, 0.275, 0.1, 0.45), SpotLine("xyz qwrt", 0.29, 0.7, 0.55, 0.85), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.33, 0.225, 0.05, 0.4), SpotLine("metni devam ediyor burada uzun bir satır", 0.4, 0.75, 0.6, 0.9), SpotLine("A) birinci seçenek metni", 0.47, 0.275, 0.1, 0.45), SpotLine("devamında küçük harfle süren satır", 0.57, 0.65, 0.55, 0.75)]).map((p) => p.summary).toList(), ["?:AE", "?:B"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("13. Bir sonraki soru başlıyor ama", 0.1, 0.05, 0.18, 0.09), ("13. Bir sonraki soru başlıyor ama", 0.05, 0.15, 0.35, 0.19), ("A) birinci seçenek metni", 0.2, 0.22, 0.9, 1.0), ("devamında küçük harfle süren satır", 0.45, 0.26, 1.0, 1.0), ("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.0, 0.33, 0.7, 0.36), ("E) beşinci seçenek metni", 0.45, 0.4, 1.0, 0.43), ("Cümle burada bitiyor.", 0.0, 0.47, 0.5, 0.51), ("E in which stage", 0.05, 0.49, 1.0, 0.52), ("D) dördüncü seçenek metni", 0.2, 0.61, 0.7, 0.64), ("A) birinci seçenek metni", 0.005, 0.63, 0.505, 0.67), ("B) ikinci seçenek metni", 0.1, 0.7, 0.4, 0.74), ("D) dördüncü seçenek metni", 0.05, 0.85, 0.35, 0.89)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 248);
    expect(v.sense, 5);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, true);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, "alt: E'den sonra çok satır var");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üstte solda 13 Bir sonraki soru, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda D dördüncü seçenek metni, sağda E in which stage ile bitiyor.");
    expect(v.shortCoverage, "Üstte: solda 13 Bir sonraki soru, sağda E beşinci seçenek metni. Alt satır kesik; son tam: solda D dördüncü seçenek metni, sağda E in which stage.");
    expect((v.wordSet.toList()..sort()), ["aşağıdakilerden", "başlıyor", "beşinci", "birinci", "bitiyor", "burada", "cümle", "doğrudur", "dördüncü", "hangisi", "ikinci", "metni", "seçenek", "sonraki", "soru", "stage", "which"]);
    expect((v.anchor.toList()..sort()), ["birinci", "dördüncü", "ikinci", "metni", "seçenek"]);
    expect(v.anchorHead, "A birinci seçenek metni");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda 13 Bir sonraki soru, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda D dördüncü seçenek metni, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda 13 Bir sonraki soru, sağda E beşinci seçenek metni. Alt satır kesik; son tam: solda D dördüncü seçenek metni, sağda E in which stage."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda 13 Bir sonraki soru, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda D dördüncü seçenek metni, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda 13 Bir sonraki soru, sağda E beşinci seçenek metni. Alt satır kesik; son tam: solda D dördüncü seçenek metni, sağda E in which stage."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; A birinci seçenek metni satırı kalsın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good_part", "Parça. Yukarı kaydırın; A birinci seçenek metni satırı kalsın."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte solda 13 Bir sonraki soru, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda D dördüncü seçenek metni, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte solda 13 Bir sonraki soru, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda D dördüncü seçenek metni, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; A birinci seçenek metni satırı kalsın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good_part", "Parça. Yukarı kaydırın; A birinci seçenek metni satırı kalsın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte solda 13 Bir sonraki soru, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda D dördüncü seçenek metni, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: solda 13 Bir sonraki soru, sağda E beşinci seçenek metni. Alt satır kesik; son tam: solda D dördüncü seçenek metni, sağda E in which stage."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte solda 13 Bir sonraki soru, sağda E beşinci seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda D dördüncü seçenek metni, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda 13 Bir sonraki soru, sağda E beşinci seçenek metni. Alt satır kesik; son tam: solda D dördüncü seçenek metni, sağda E in which stage."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; A birinci seçenek metni satırı kalsın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good_part", "Parça. Yukarı kaydırın; A birinci seçenek metni satırı kalsın."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("13. Bir sonraki soru başlıyor ama", 0.05, 0.14, 0.1, 0.18), SpotLine("13. Bir sonraki soru başlıyor ama", 0.15, 0.19999999999999998, 0.05, 0.35), SpotLine("A) birinci seçenek metni", 0.22, 0.55, 0.2, 0.9), SpotLine("devamında küçük harfle süren satır", 0.26, 0.725, 0.45, 1.0), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.33, 0.35, 0.0, 0.7), SpotLine("E) beşinci seçenek metni", 0.4, 0.725, 0.45, 1.0), SpotLine("Cümle burada bitiyor.", 0.47, 0.25, 0.0, 0.5), SpotLine("E in which stage", 0.49, 0.525, 0.05, 1.0), SpotLine("D) dördüncü seçenek metni", 0.61, 0.44999999999999996, 0.2, 0.7), SpotLine("A) birinci seçenek metni", 0.63, 0.255, 0.005, 0.505), SpotLine("B) ikinci seçenek metni", 0.7, 0.25, 0.1, 0.4), SpotLine("D) dördüncü seçenek metni", 0.85, 0.19999999999999998, 0.05, 0.35)]).map((p) => p.summary).toList(), ["13:", "13:aBDe", "?:e"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("Cümle burada bitiyor.", 0.2, 0.0, 0.5, 0.04), ("devamında küçük harfle süren satır", 0.005, 0.12, 0.705, 0.15), ("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.45, 0.14, 1.0, 0.17), ("C) üçüncü seçenek metni", 0.0, 0.29, 0.7, 0.32), ("metni devam ediyor burada uzun bir satır", 0.005, 0.36, 0.085, 0.39), ("B) ikinci seçenek metni", 0.1, 0.4, 1.0, 0.44), ("Paragraf metni burada sürüyor ve bitmiyor", 0.0, 0.47, 0.7, 0.51), ("(E) son şık", 0.0, 0.57, 0.7, 0.6), ("C) üçüncü seçenek metni", 0.1, 0.56, 1.0, 0.6), ("E in which stage", 0.1, 0.71, 1.0, 0.74), ("devamında küçük harfle süren satır", 0.05, 0.7, 0.35, 0.74), ("Paragraf metni burada sürüyor ve bitmiyor", 0.0, 0.77, 0.7, 0.8)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 248);
    expect(v.sense, 5);
    expect(v.ignored, 1);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: önceki satırın devamı (küçük harfle başlıyor)");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta solda burada sürüyor ve bitmiyor, sağda E in which stage ile bitiyor.");
    expect(v.shortCoverage, "Üstte: solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur. Altta: solda burada sürüyor ve bitmiyor, sağda E in which stage.");
    expect((v.wordSet.toList()..sort()), ["aşağıdakilerden", "bitmiyor", "burada", "devamında", "doğrudur", "hangisi", "harfle", "ikinci", "küçük", "metni", "paragraf", "satır", "seçenek", "soru", "stage", "süren", "sürüyor", "which", "üçüncü"]);
    expect((v.anchor.toList()..sort()), ["bitmiyor", "burada", "devamında", "harfle", "küçük", "metni", "paragraf", "satır", "stage", "süren", "sürüyor", "which"]);
    expect(v.anchorHead, "devamında küçük harfle süren");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta solda burada sürüyor ve bitmiyor, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur. Altta: solda burada sürüyor ve bitmiyor, sağda E in which stage."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur. Altta: solda burada sürüyor ve bitmiyor, sağda E in which stage."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta solda burada sürüyor ve bitmiyor, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur. Altta: solda burada sürüyor ve bitmiyor, sağda E in which stage."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta solda burada sürüyor ve bitmiyor, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta solda burada sürüyor ve bitmiyor, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta solda burada sürüyor ve bitmiyor, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur. Altta: solda burada sürüyor ve bitmiyor, sağda E in which stage."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur. Altta: solda burada sürüyor ve bitmiyor, sağda E in which stage."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta solda burada sürüyor ve bitmiyor, sağda E in which stage ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda devamında küçük harfle süren, sağda 12 Aşağıdakilerden hangisi doğrudur. Altta: solda burada sürüyor ve bitmiyor, sağda E in which stage."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.35, 0.2, 0.5), SpotLine("devamında küçük harfle süren satır", 0.12, 0.355, 0.005, 0.705), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.14, 0.725, 0.45, 1.0), SpotLine("C) üçüncü seçenek metni", 0.29, 0.35, 0.0, 0.7), SpotLine("metni devam ediyor burada uzun bir satır", 0.36, 0.045000000000000005, 0.005, 0.085), SpotLine("B) ikinci seçenek metni", 0.4, 0.55, 0.1, 1.0), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.47, 0.35, 0.0, 0.7), SpotLine("(E) son şık", 0.57, 0.35, 0.0, 0.7), SpotLine("C) üçüncü seçenek metni", 0.56, 0.55, 0.1, 1.0), SpotLine("E in which stage", 0.71, 0.55, 0.1, 1.0), SpotLine("devamında küçük harfle süren satır", 0.7, 0.19999999999999998, 0.05, 0.35), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.77, 0.35, 0.0, 0.7)]).map((p) => p.summary).toList(), ["?:bce", "12:!"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("xyz qwrt", 0.2, 0.0, 0.9, 0.03), ("xyz qwrt", 0.45, 0.07, 0.75, 0.1), ("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.2, 0.19, 0.7, 0.23), ("A) birinci seçenek metni", 0.005, 0.21, 0.955, 0.25), ("metni devam ediyor burada uzun bir satır", 0.2, 0.28, 0.7, 0.32)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 100);
    expect(v.sense, 2);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: ilk satır kenara dayalı");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, true);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(v.shortCoverage, "Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: burada uzun bir satır.");
    expect((v.wordSet.toList()..sort()), ["aşağıdakilerden", "birinci", "burada", "devam", "doğrudur", "ediyor", "hangisi", "metni", "satır", "seçenek", "soru", "uzun"]);
    expect((v.anchor.toList()..sort()), ["aşağıdakilerden", "birinci", "burada", "devam", "doğrudur", "ediyor", "hangisi", "metni", "satır", "seçenek", "soru", "uzun"]);
    expect(v.anchorHead, "12 Aşağıdakilerden hangisi doğrudur");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: burada uzun bir satır."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: burada uzun bir satır."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: burada uzun bir satır."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: burada uzun bir satır."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: burada uzun bir satır."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üst satır yarım kalıyor; ilk tam satır 12 Aşağıdakilerden hangisi doğrudur ile başlıyor. Altta burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: burada uzun bir satır."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: 12 Aşağıdakilerden hangisi doğrudur. Altta: burada uzun bir satır."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("xyz qwrt", 0.0, 0.55, 0.2, 0.9), SpotLine("xyz qwrt", 0.07, 0.6, 0.45, 0.75), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.19, 0.44999999999999996, 0.2, 0.7), SpotLine("A) birinci seçenek metni", 0.21, 0.48, 0.005, 0.955), SpotLine("metni devam ediyor burada uzun bir satır", 0.28, 0.44999999999999996, 0.2, 0.7)]).map((p) => p.summary).toList(), ["?:A", "12:"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("Cümle burada bitiyor.", 0.2, 0.0, 1.0, 0.04), ("13. Bir sonraki soru başlıyor ama", 0.0, 0.15, 0.5, 1.0), ("13. Bir sonraki soru başlıyor ama", 0.45, 0.14, 1.0, 0.18), ("Paragraf metni burada sürüyor ve bitmiyor", 0.2, 0.29, 1.0, 0.32), ("metni devam ediyor burada uzun bir satır", 0.1, 0.28, 0.18, 0.32)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 124);
    expect(v.sense, 6);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, true);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üstte 13 Bir sonraki soru ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(v.shortCoverage, "Üstte: 13 Bir sonraki soru. Alt satır kesik; son tam: burada sürüyor ve bitmiyor.");
    expect((v.wordSet.toList()..sort()), ["başlıyor", "bitmiyor", "burada", "devam", "ediyor", "metni", "paragraf", "satır", "sonraki", "soru", "sürüyor", "uzun"]);
    expect((v.anchor.toList()..sort()), ["başlıyor", "bitmiyor", "burada", "devam", "ediyor", "metni", "paragraf", "satır", "sonraki", "soru", "sürüyor", "uzun"]);
    expect(v.anchorHead, "13 Bir sonraki soru");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte 13 Bir sonraki soru ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: 13 Bir sonraki soru. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: 13 Bir sonraki soru. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte 13 Bir sonraki soru ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: 13 Bir sonraki soru. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte 13 Bir sonraki soru ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte 13 Bir sonraki soru ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte 13 Bir sonraki soru ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: 13 Bir sonraki soru. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: 13 Bir sonraki soru. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte 13 Bir sonraki soru ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: 13 Bir sonraki soru. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.6, 0.2, 1.0), SpotLine("13. Bir sonraki soru başlıyor ama", 0.15, 0.25, 0.0, 0.5), SpotLine("13. Bir sonraki soru başlıyor ama", 0.14, 0.725, 0.45, 1.0), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.29, 0.6, 0.2, 1.0), SpotLine("metni devam ediyor burada uzun bir satır", 0.28, 0.14, 0.1, 0.18)]).map((p) => p.summary).toList(), ["13:!", "13:!"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("Paragraf metni burada sürüyor ve bitmiyor", 0.1, 0.05, 0.4, 0.09), ("metni devam ediyor burada uzun bir satır", 0.05, 0.12, 1.0, 0.15), ("metni devam ediyor burada uzun bir satır", 0.45, 0.19, 1.0, 0.22), ("devamında küçük harfle süren satır", 0.005, 0.26, 0.955, 0.3), ("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.005, 0.36, 0.085, 0.4)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 98);
    expect(v.sense, 2);
    expect(v.ignored, 1);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, true);
    expect(v.cutReason, "üst: önceki satırın devamı (küçük harfle başlıyor); alt: paragraf sürüyor (dolu satır, cümle bitmemiş)");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte metni devam ediyor burada ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(v.shortCoverage, "Üstte: metni devam ediyor burada. Altta: küçük harfle süren satır.");
    expect((v.wordSet.toList()..sort()), ["burada", "devam", "devamında", "ediyor", "harfle", "küçük", "metni", "satır", "süren", "uzun"]);
    expect((v.anchor.toList()..sort()), ["burada", "devam", "devamında", "ediyor", "harfle", "küçük", "metni", "satır", "süren", "uzun"]);
    expect(v.anchorHead, "metni devam ediyor burada");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte metni devam ediyor burada ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: metni devam ediyor burada. Altta: küçük harfle süren satır."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte metni devam ediyor burada ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: metni devam ediyor burada. Altta: küçük harfle süren satır."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; metni devam ediyor burada satırı kalsın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: metni devam ediyor burada. Altta: küçük harfle süren satır."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte metni devam ediyor burada ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte metni devam ediyor burada ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; metni devam ediyor burada satırı kalsın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: metni devam ediyor burada. Altta: küçük harfle süren satır."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte metni devam ediyor burada ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: metni devam ediyor burada. Altta: küçük harfle süren satır."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte metni devam ediyor burada ile başlıyor. Altta küçük harfle süren satır ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: metni devam ediyor burada. Altta: küçük harfle süren satır."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; metni devam ediyor burada satırı kalsın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: metni devam ediyor burada. Altta: küçük harfle süren satır."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.05, 0.25, 0.1, 0.4), SpotLine("metni devam ediyor burada uzun bir satır", 0.12, 0.525, 0.05, 1.0), SpotLine("metni devam ediyor burada uzun bir satır", 0.19, 0.725, 0.45, 1.0), SpotLine("devamında küçük harfle süren satır", 0.26, 0.48, 0.005, 0.955), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.36, 0.045000000000000005, 0.005, 0.085)]).map((p) => p.summary).toList(), ["12:"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("C) üçüncü seçenek metni", 0.005, 0.05, 0.505, 0.08), ("(E) son şık", 0.45, 0.12, 0.95, 0.16), ("Cümle burada bitiyor.", 0.1, 0.19, 0.8, 0.23)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 25);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, true);
    expect(v.cutReason, "üst: şık satırıyla başlıyor");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte E son şık ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(v.shortCoverage, "Üstte: E son şık. Altta: Cümle burada bitiyor.");
    expect((v.wordSet.toList()..sort()), ["bitiyor", "burada", "cümle"]);
    expect((v.anchor.toList()..sort()), ["bitiyor", "burada", "cümle"]);
    expect(v.anchorHead, "E son şık");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte E son şık ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: E son şık. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, biraz sağa. Üstte: E son şık. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, biraz yukarı. Üstte: E son şık. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: E son şık. Altta: Cümle burada bitiyor."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte E son şık ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: E son şık. Altta: Cümle burada bitiyor."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte E son şık ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte E son şık ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte E son şık ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: E son şık. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, biraz sağa. Üstte: E son şık. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, biraz yukarı. Üstte: E son şık. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: E son şık. Altta: Cümle burada bitiyor."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte E son şık ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: E son şık. Altta: Cümle burada bitiyor."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("C) üçüncü seçenek metni", 0.05, 0.255, 0.005, 0.505), SpotLine("(E) son şık", 0.12, 0.7, 0.45, 0.95), SpotLine("Cümle burada bitiyor.", 0.19, 0.45, 0.1, 0.8)]).map((p) => p.summary).toList(), ["?:C", "?:E"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("A) birinci seçenek metni", 0.45, 0.0, 1.0, 0.04), ("Paragraf metni burada sürüyor ve bitmiyor", 0.005, 0.15, 0.955, 0.18), ("Cümle burada bitiyor.", 0.005, 0.14, 0.705, 0.18)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 54);
    expect(v.sense, 1);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, true);
    expect(v.bottomComplete, true);
    expect(v.paragraph, true);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte Cümle burada bitiyor ile başlıyor. Altta burada sürüyor ve bitmiyor ile bitiyor.");
    expect(v.shortCoverage, "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor.");
    expect((v.wordSet.toList()..sort()), ["bitiyor", "bitmiyor", "burada", "cümle", "metni", "paragraf", "sürüyor"]);
    expect((v.anchor.toList()..sort()), ["bitiyor", "bitmiyor", "burada", "cümle", "metni", "paragraf", "sürüyor"]);
    expect(v.anchorHead, "Cümle burada bitiyor");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte Cümle burada bitiyor ile başlıyor. Altta burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte Cümle burada bitiyor ile başlıyor. Altta burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte Cümle burada bitiyor ile başlıyor. Altta burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte Cümle burada bitiyor ile başlıyor. Altta burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte Cümle burada bitiyor ile başlıyor. Altta burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte Cümle burada bitiyor ile başlıyor. Altta burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: Cümle burada bitiyor. Altta: burada sürüyor ve bitmiyor."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("A) birinci seçenek metni", 0.0, 0.725, 0.45, 1.0), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.15, 0.48, 0.005, 0.955), SpotLine("Cümle burada bitiyor.", 0.14, 0.355, 0.005, 0.705)]).map((p) => p.summary).toList(), ["?:a"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("Cümle burada bitiyor.", 0.005, 0.0, 0.505, 0.03), ("Paragraf metni burada sürüyor ve bitmiyor", 0.005, 0.15, 0.955, 1.0), ("A) The first option", 0.0, 0.22, 0.08, 0.26), ("Paragraf metni burada sürüyor ve bitmiyor", 0.2, 0.21, 1.0, 0.24), ("C) üçüncü seçenek metni", 0.1, 0.33, 0.18, 0.37), ("13. Bir sonraki soru başlıyor ama", 0.2, 0.35, 0.9, 0.39), ("E in which stage", 0.1, 0.5, 0.6, 0.53), ("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.2, 0.57, 1.0, 0.6), ("A) The first option", 0.45, 0.61, 1.0, 0.64), ("xyz qwrt", 0.05, 0.68, 0.35, 0.71), ("D) dördüncü seçenek metni", 0.005, 0.7, 0.085, 0.73), ("metni devam ediyor burada uzun bir satır", 0.05, 0.85, 0.13, 0.89)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 226);
    expect(v.sense, 9);
    expect(v.ignored, 2);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, "alt: oluğu aşan satır kenara dayalı; üst: sol şık satırıyla başlıyor");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üstte solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda burada uzun bir satır, sağda A The first option ile bitiyor.");
    expect(v.shortCoverage, "Üstte: solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor. Alt satır kesik; son tam: solda burada uzun bir satır, sağda A The first option.");
    expect((v.wordSet.toList()..sort()), ["aşağıdakilerden", "başlıyor", "bitmiyor", "burada", "devam", "doğrudur", "ediyor", "first", "hangisi", "metni", "option", "paragraf", "satır", "seçenek", "sonraki", "soru", "stage", "sürüyor", "uzun", "which", "üçüncü"]);
    expect((v.anchor.toList()..sort()), ["aşağıdakilerden", "burada", "devam", "doğrudur", "ediyor", "first", "hangisi", "metni", "option", "satır", "seçenek", "soru", "stage", "uzun", "which", "üçüncü"]);
    expect(v.anchorHead, "C üçüncü seçenek metni");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda burada uzun bir satır, sağda A The first option ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor. Alt satır kesik; son tam: solda burada uzun bir satır, sağda A The first option."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; C üçüncü seçenek metni satırı kalsın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor. Alt satır kesik; son tam: solda burada uzun bir satır, sağda A The first option."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda burada uzun bir satır, sağda A The first option ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor. Alt satır kesik; son tam: solda burada uzun bir satır, sağda A The first option."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda burada uzun bir satır, sağda A The first option ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda burada uzun bir satır, sağda A The first option ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda burada uzun bir satır, sağda A The first option ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor. Alt satır kesik; son tam: solda burada uzun bir satır, sağda A The first option."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; C üçüncü seçenek metni satırı kalsın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor. Alt satır kesik; son tam: solda burada uzun bir satır, sağda A The first option."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır solda burada uzun bir satır, sağda A The first option ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda C üçüncü seçenek metni, sağda Paragraf metni burada sürüyor. Alt satır kesik; son tam: solda burada uzun bir satır, sağda A The first option."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.255, 0.005, 0.505), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.15, 0.48, 0.005, 0.955), SpotLine("A) The first option", 0.22, 0.04, 0.0, 0.08), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.21, 0.6, 0.2, 1.0), SpotLine("C) üçüncü seçenek metni", 0.33, 0.14, 0.1, 0.18), SpotLine("13. Bir sonraki soru başlıyor ama", 0.35, 0.55, 0.2, 0.9), SpotLine("E in which stage", 0.5, 0.35, 0.1, 0.6), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.57, 0.6, 0.2, 1.0), SpotLine("A) The first option", 0.61, 0.725, 0.45, 1.0), SpotLine("xyz qwrt", 0.68, 0.19999999999999998, 0.05, 0.35), SpotLine("D) dördüncü seçenek metni", 0.7, 0.045000000000000005, 0.005, 0.085), SpotLine("metni devam ediyor burada uzun bir satır", 0.85, 0.09, 0.05, 0.13)]).map((p) => p.summary).toList(), ["<12:ACE", "12:aD!"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("D) dördüncü seçenek metni", 0.1, 0.08, 0.4, 0.12), ("Cümle burada bitiyor.", 0.55, 0.07, 0.75, 0.11), ("(E) son şık", 0.1, 0.22, 0.3, 0.26)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 46);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, true);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte Cümle burada bitiyor ile başlıyor. Altta E son şık ile bitiyor.");
    expect(v.shortCoverage, "Üstte: Cümle burada bitiyor. Altta: E son şık.");
    expect((v.wordSet.toList()..sort()), ["bitiyor", "burada", "cümle", "dördüncü", "metni", "seçenek"]);
    expect((v.anchor.toList()..sort()), ["bitiyor", "burada", "cümle", "dördüncü", "metni", "seçenek"]);
    expect(v.anchorHead, "Cümle burada bitiyor");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte Cümle burada bitiyor ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: E son şık."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte Cümle burada bitiyor ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: E son şık."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: Cümle burada bitiyor. Altta: E son şık."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte Cümle burada bitiyor ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte Cümle burada bitiyor ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: Cümle burada bitiyor. Altta: E son şık."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte Cümle burada bitiyor ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: Cümle burada bitiyor. Altta: E son şık."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte Cümle burada bitiyor ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: E son şık."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: Cümle burada bitiyor. Altta: E son şık."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("D) dördüncü seçenek metni", 0.08, 0.25, 0.1, 0.4), SpotLine("Cümle burada bitiyor.", 0.07, 0.65, 0.55, 0.75), SpotLine("(E) son şık", 0.22, 0.2, 0.1, 0.3)]).map((p) => p.summary).toList(), ["?:DE"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("B) ikinci seçenek metni", 0.005, 0.0, 0.955, 0.04)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("B) ikinci seçenek metni", 0.0, 0.48, 0.005, 0.955)]).map((p) => p.summary).toList(), ["?:B"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("B) ikinci seçenek metni", 0.2, 0.0, 0.7, 0.03), ("24", 0.45, 0.12, 0.53, 0.15), ("xyz qwrt", 0.05, 0.19, 0.55, 0.23), ("24", 0.1, 0.29, 1.0, 1.0), ("Paragraf metni burada sürüyor ve bitmiyor", 0.05, 0.36, 1.0, 0.4), ("A) birinci seçenek metni", 0.005, 0.35, 0.085, 0.39), ("A) birinci seçenek metni", 0.005, 0.5, 0.955, 1.0), ("Paragraf metni burada sürüyor ve bitmiyor", 0.0, 0.57, 0.3, 0.6), ("A) birinci seçenek metni", 0.2, 0.61, 0.7, 0.65), ("metni devam ediyor burada uzun bir satır", 0.2, 0.63, 0.28, 0.66), ("C) üçüncü seçenek metni", 0.0, 0.7, 0.3, 0.73), ("A) birinci seçenek metni", 0.1, 0.85, 0.6, 0.89)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 192);
    expect(v.sense, 3);
    expect(v.ignored, 3);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, true);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üstte Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır A birinci seçenek metni ile bitiyor.");
    expect(v.shortCoverage, "Üstte: Paragraf metni burada sürüyor. Alt satır kesik; son tam: A birinci seçenek metni.");
    expect((v.wordSet.toList()..sort()), ["birinci", "bitmiyor", "burada", "devam", "ediyor", "metni", "paragraf", "satır", "seçenek", "sürüyor", "uzun", "üçüncü"]);
    expect((v.anchor.toList()..sort()), ["birinci", "burada", "devam", "ediyor", "metni", "satır", "seçenek", "uzun", "üçüncü"]);
    expect(v.anchorHead, "metni devam ediyor burada");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır A birinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Paragraf metni burada sürüyor. Alt satır kesik; son tam: A birinci seçenek metni."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır A birinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Paragraf metni burada sürüyor. Alt satır kesik; son tam: A birinci seçenek metni."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: Paragraf metni burada sürüyor. Alt satır kesik; son tam: A birinci seçenek metni."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır A birinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır A birinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: Paragraf metni burada sürüyor. Alt satır kesik; son tam: A birinci seçenek metni."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır A birinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: Paragraf metni burada sürüyor. Alt satır kesik; son tam: A birinci seçenek metni."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte Paragraf metni burada sürüyor ile başlıyor. Alt satır yarım kalıyor; son tam satır A birinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Paragraf metni burada sürüyor. Alt satır kesik; son tam: A birinci seçenek metni."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: Paragraf metni burada sürüyor. Alt satır kesik; son tam: A birinci seçenek metni."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("B) ikinci seçenek metni", 0.0, 0.44999999999999996, 0.2, 0.7), SpotLine("24", 0.12, 0.49, 0.45, 0.53), SpotLine("xyz qwrt", 0.19, 0.30000000000000004, 0.05, 0.55), SpotLine("24", 0.29, 0.55, 0.1, 1.0), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.36, 0.525, 0.05, 1.0), SpotLine("A) birinci seçenek metni", 0.35, 0.045000000000000005, 0.005, 0.085), SpotLine("A) birinci seçenek metni", 0.5, 0.48, 0.005, 0.955), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.57, 0.15, 0.0, 0.3), SpotLine("A) birinci seçenek metni", 0.61, 0.44999999999999996, 0.2, 0.7), SpotLine("metni devam ediyor burada uzun bir satır", 0.63, 0.24000000000000002, 0.2, 0.28), SpotLine("C) üçüncü seçenek metni", 0.7, 0.15, 0.0, 0.3), SpotLine("A) birinci seçenek metni", 0.85, 0.35, 0.1, 0.6)]).map((p) => p.summary).toList(), ["?:abC"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[]).map((p) => p.summary).toList(), []);
    {
      final v = fr.makeViewLines(<fr.FullLine>[], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["halves", "Tam sayfa olmuyor; yarım yarım çekin."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[]).map((p) => p.summary).toList(), []);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("C) üçüncü seçenek metni", 0.1, 0.08, 0.6, 1.0), ("A) The first option", 0.1, 0.15, 0.18, 0.19), ("B) ikinci seçenek metni", 0.2, 0.19, 0.7, 0.23), ("(E) son şık", 0.2, 0.21, 0.28, 1.0), ("devamında küçük harfle süren satır", 0.45, 0.36, 0.53, 0.39), ("devamında küçük harfle süren satır", 0.1, 0.43, 0.8, 0.47), ("13. Bir sonraki soru başlıyor ama", 0.0, 0.42, 0.5, 1.0), ("Paragraf metni burada sürüyor ve bitmiyor", 0.0, 0.49, 0.3, 0.52)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 127);
    expect(v.sense, 4);
    expect(v.ignored, 3);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: şık satırıyla başlıyor");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(v.shortCoverage, "Üstte: A The first option. Alt satır kesik; son tam: burada sürüyor ve bitmiyor.");
    expect((v.wordSet.toList()..sort()), ["bitmiyor", "burada", "devamında", "first", "harfle", "ikinci", "küçük", "metni", "option", "paragraf", "satır", "seçenek", "süren", "sürüyor"]);
    expect((v.anchor.toList()..sort()), ["bitmiyor", "burada", "devamında", "harfle", "ikinci", "küçük", "metni", "paragraf", "satır", "seçenek", "süren", "sürüyor"]);
    expect(v.anchorHead, "B ikinci seçenek metni");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: A The first option. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: A The first option. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: A The first option. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: A The first option. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: A The first option. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: A The first option. Alt satır kesik; son tam: burada sürüyor ve bitmiyor."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("C) üçüncü seçenek metni", 0.08, 0.35, 0.1, 0.6), SpotLine("A) The first option", 0.15, 0.14, 0.1, 0.18), SpotLine("B) ikinci seçenek metni", 0.19, 0.44999999999999996, 0.2, 0.7), SpotLine("(E) son şık", 0.21, 0.24000000000000002, 0.2, 0.28), SpotLine("devamında küçük harfle süren satır", 0.36, 0.49, 0.45, 0.53), SpotLine("devamında küçük harfle süren satır", 0.43, 0.45, 0.1, 0.8), SpotLine("13. Bir sonraki soru başlıyor ama", 0.42, 0.25, 0.0, 0.5), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.49, 0.15, 0.0, 0.3)]).map((p) => p.summary).toList(), ["?:ABCe"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["halves", "Tam sayfa olmuyor; yarım yarım çekin."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[]).map((p) => p.summary).toList(), []);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("(E) son şık", 0.0, 0.08, 0.08, 0.11), ("E) beşinci seçenek metni", 0.0, 0.07, 0.08, 0.11), ("B) ikinci seçenek metni", 0.005, 0.19, 0.705, 0.22), ("E) beşinci seçenek metni", 0.45, 0.21, 0.95, 0.25), ("devamında küçük harfle süren satır", 0.2, 0.36, 0.28, 0.39), ("Paragraf metni burada sürüyor ve bitmiyor", 0.1, 0.35, 0.6, 0.39), ("13. Bir sonraki soru başlıyor ama", 0.0, 0.42, 0.3, 0.45), ("B) ikinci seçenek metni", 0.05, 0.54, 0.75, 0.58), ("(E) son şık", 0.05, 0.61, 0.75, 0.64), ("C) üçüncü seçenek metni", 0.45, 0.71, 0.95, 0.75), ("B) ikinci seçenek metni", 0.45, 0.75, 1.0, 0.79), ("devamında küçük harfle süren satır", 0.0, 0.85, 0.95, 0.88)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 226);
    expect(v.sense, 3);
    expect(v.ignored, 2);
    expect(v.completeQuestions, 1);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: sol şık satırıyla başlıyor; üst: sağ şık satırıyla başlıyor");
    expect(v.questions, [13]);
    expect(v.nextQuestion, 14);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte solda B ikinci seçenek metni, sağda E beşinci seçenek metni ile başlıyor. Altta solda küçük harfle süren satır, sağda B ikinci seçenek metni ile bitiyor.");
    expect(v.shortCoverage, "Üstte: solda B ikinci seçenek metni, sağda E beşinci seçenek metni. Altta: solda küçük harfle süren satır, sağda B ikinci seçenek metni.");
    expect((v.wordSet.toList()..sort()), ["başlıyor", "beşinci", "bitmiyor", "burada", "devamında", "harfle", "ikinci", "küçük", "metni", "paragraf", "satır", "seçenek", "sonraki", "soru", "süren", "sürüyor", "üçüncü"]);
    expect((v.anchor.toList()..sort()), ["başlıyor", "beşinci", "ikinci", "metni", "seçenek", "sonraki", "soru", "üçüncü"]);
    expect(v.anchorHead, "E beşinci seçenek metni");
    expect(fr.questionsText(v), "13. soru tamam, sıradaki 14. soru.");
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda B ikinci seçenek metni, sağda E beşinci seçenek metni ile başlıyor. Altta solda küçük harfle süren satır, sağda B ikinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda B ikinci seçenek metni, sağda E beşinci seçenek metni. Altta: solda küçük harfle süren satır, sağda B ikinci seçenek metni."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda B ikinci seçenek metni, sağda E beşinci seçenek metni ile başlıyor. Altta solda küçük harfle süren satır, sağda B ikinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda B ikinci seçenek metni, sağda E beşinci seçenek metni. Altta: solda küçük harfle süren satır, sağda B ikinci seçenek metni."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte solda B ikinci seçenek metni, sağda E beşinci seçenek metni ile başlıyor. Altta solda küçük harfle süren satır, sağda B ikinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte solda B ikinci seçenek metni, sağda E beşinci seçenek metni ile başlıyor. Altta solda küçük harfle süren satır, sağda B ikinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte solda B ikinci seçenek metni, sağda E beşinci seçenek metni ile başlıyor. Altta solda küçük harfle süren satır, sağda B ikinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: solda B ikinci seçenek metni, sağda E beşinci seçenek metni. Altta: solda küçük harfle süren satır, sağda B ikinci seçenek metni."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["taken", "Uygun."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["taken", "Uygun."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte solda B ikinci seçenek metni, sağda E beşinci seçenek metni ile başlıyor. Altta solda küçük harfle süren satır, sağda B ikinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda B ikinci seçenek metni, sağda E beşinci seçenek metni. Altta: solda küçük harfle süren satır, sağda B ikinci seçenek metni."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("(E) son şık", 0.08, 0.04, 0.0, 0.08), SpotLine("E) beşinci seçenek metni", 0.07, 0.04, 0.0, 0.08), SpotLine("B) ikinci seçenek metni", 0.19, 0.355, 0.005, 0.705), SpotLine("E) beşinci seçenek metni", 0.21, 0.7, 0.45, 0.95), SpotLine("devamında küçük harfle süren satır", 0.36, 0.24000000000000002, 0.2, 0.28), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.35, 0.35, 0.1, 0.6), SpotLine("13. Bir sonraki soru başlıyor ama", 0.42, 0.15, 0.0, 0.3), SpotLine("B) ikinci seçenek metni", 0.54, 0.4, 0.05, 0.75), SpotLine("(E) son şık", 0.61, 0.4, 0.05, 0.75), SpotLine("C) üçüncü seçenek metni", 0.71, 0.7, 0.45, 0.95), SpotLine("B) ikinci seçenek metni", 0.75, 0.725, 0.45, 1.0), SpotLine("devamında küçük harfle süren satır", 0.85, 0.475, 0.0, 0.95)]).map((p) => p.summary).toList(), ["?:be", "?:bCE"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("D) dördüncü seçenek metni", 0.1, 0.05, 0.4, 0.09), ("A) The first option", 0.0, 0.07, 0.3, 0.1), ("Paragraf metni burada sürüyor ve bitmiyor", 0.2, 0.22, 0.28, 0.26), ("A) birinci seçenek metni", 0.45, 0.26, 1.0, 0.29), ("B) ikinci seçenek metni", 0.0, 0.28, 0.08, 0.31), ("E in which stage", 0.2, 0.4, 0.28, 0.44), ("xyz qwrt", 0.0, 0.5, 0.7, 0.54), ("E in which stage", 0.1, 0.54, 1.0, 0.57), ("metni devam ediyor burada uzun bir satır", 0.2, 0.56, 1.0, 0.59), ("C) üçüncü seçenek metni", 0.2, 0.63, 0.7, 0.67), ("D) dördüncü seçenek metni", 0.005, 0.75, 0.085, 0.78), ("devamında küçük harfle süren satır", 0.45, 0.85, 0.53, 0.88)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 157);
    expect(v.sense, 7);
    expect(v.ignored, 3);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: ilk satır kenara dayalı");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, true);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üst satır yarım kalıyor; ilk tam satır solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni ile başlıyor. Altta solda C üçüncü seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(v.shortCoverage, "Üst satır kesik; ilk tam: solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni. Altta: solda C üçüncü seçenek metni, sağda burada uzun bir satır.");
    expect((v.wordSet.toList()..sort()), ["birinci", "bitmiyor", "burada", "devam", "ediyor", "metni", "paragraf", "satır", "seçenek", "stage", "sürüyor", "uzun", "which", "üçüncü"]);
    expect((v.anchor.toList()..sort()), ["burada", "devam", "ediyor", "metni", "satır", "seçenek", "stage", "uzun", "which", "üçüncü"]);
    expect(v.anchorHead, "E in which stage");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni ile başlıyor. Altta solda C üçüncü seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni. Altta: solda C üçüncü seçenek metni, sağda burada uzun bir satır."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor; ilk tam satır solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni ile başlıyor. Altta solda C üçüncü seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni. Altta: solda C üçüncü seçenek metni, sağda burada uzun bir satır."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni. Altta: solda C üçüncü seçenek metni, sağda burada uzun bir satır."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üst satır yarım kalıyor; ilk tam satır solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni ile başlıyor. Altta solda C üçüncü seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üst satır yarım kalıyor; ilk tam satır solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni ile başlıyor. Altta solda C üçüncü seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni. Altta: solda C üçüncü seçenek metni, sağda burada uzun bir satır."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üst satır yarım kalıyor; ilk tam satır solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni ile başlıyor. Altta solda C üçüncü seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üst satır kesik; ilk tam: solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni. Altta: solda C üçüncü seçenek metni, sağda burada uzun bir satır."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üst satır yarım kalıyor; ilk tam satır solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni ile başlıyor. Altta solda C üçüncü seçenek metni, sağda burada uzun bir satır ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik; ilk tam: solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni. Altta: solda C üçüncü seçenek metni, sağda burada uzun bir satır."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üst satır kesik; ilk tam: solda Paragraf metni burada sürüyor, sağda A birinci seçenek metni. Altta: solda C üçüncü seçenek metni, sağda burada uzun bir satır."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("D) dördüncü seçenek metni", 0.05, 0.25, 0.1, 0.4), SpotLine("A) The first option", 0.07, 0.15, 0.0, 0.3), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.22, 0.24000000000000002, 0.2, 0.28), SpotLine("A) birinci seçenek metni", 0.26, 0.725, 0.45, 1.0), SpotLine("B) ikinci seçenek metni", 0.28, 0.04, 0.0, 0.08), SpotLine("E in which stage", 0.4, 0.24000000000000002, 0.2, 0.28), SpotLine("xyz qwrt", 0.5, 0.35, 0.0, 0.7), SpotLine("E in which stage", 0.54, 0.55, 0.1, 1.0), SpotLine("metni devam ediyor burada uzun bir satır", 0.56, 0.6, 0.2, 1.0), SpotLine("C) üçüncü seçenek metni", 0.63, 0.44999999999999996, 0.2, 0.7), SpotLine("D) dördüncü seçenek metni", 0.75, 0.045000000000000005, 0.005, 0.085), SpotLine("devamında küçük harfle süren satır", 0.85, 0.49, 0.45, 0.53)]).map((p) => p.summary).toList(), ["?:ABCDe", "?:a"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("metni devam ediyor burada uzun bir satır", 0.0, 0.05, 0.5, 0.09), ("B) ikinci seçenek metni", 0.2, 0.15, 0.28, 0.18), ("24", 0.0, 0.19, 0.08, 0.23), ("metni devam ediyor burada uzun bir satır", 0.2, 0.29, 0.5, 0.32), ("A) The first option", 0.2, 0.33, 0.28, 1.0), ("devamında küçük harfle süren satır", 0.0, 0.4, 0.95, 0.43), ("A) birinci seçenek metni", 0.005, 0.5, 0.085, 0.53), ("B) ikinci seçenek metni", 0.45, 0.57, 0.53, 0.6), ("(E) son şık", 0.005, 0.61, 0.305, 0.65), ("devamında küçük harfle süren satır", 0.2, 0.71, 0.9, 0.74), ("24", 0.005, 0.7, 0.505, 0.74), ("E) beşinci seçenek metni", 0.2, 0.82, 0.9, 0.86)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 174);
    expect(v.sense, 2);
    expect(v.ignored, 5);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: önceki satırın devamı (küçük harfle başlıyor)");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte solda metni devam ediyor burada, sağda devamında küçük harfle süren ile başlıyor. Altta solda E son şık, sağda E beşinci seçenek metni ile bitiyor.");
    expect(v.shortCoverage, "Üstte: solda metni devam ediyor burada, sağda devamında küçük harfle süren. Altta: solda E son şık, sağda E beşinci seçenek metni.");
    expect((v.wordSet.toList()..sort()), ["beşinci", "burada", "devam", "devamında", "ediyor", "harfle", "ikinci", "küçük", "metni", "satır", "seçenek", "süren", "uzun"]);
    expect((v.anchor.toList()..sort()), ["beşinci", "devamında", "harfle", "küçük", "metni", "satır", "seçenek", "süren"]);
    expect(v.anchorHead, "E son şık");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda metni devam ediyor burada, sağda devamında küçük harfle süren ile başlıyor. Altta solda E son şık, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda metni devam ediyor burada, sağda devamında küçük harfle süren. Altta: solda E son şık, sağda E beşinci seçenek metni."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: solda metni devam ediyor burada, sağda devamında küçük harfle süren. Altta: solda E son şık, sağda E beşinci seçenek metni."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda metni devam ediyor burada, sağda devamında küçük harfle süren ile başlıyor. Altta solda E son şık, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda metni devam ediyor burada, sağda devamında küçük harfle süren. Altta: solda E son şık, sağda E beşinci seçenek metni."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte solda metni devam ediyor burada, sağda devamında küçük harfle süren ile başlıyor. Altta solda E son şık, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte solda metni devam ediyor burada, sağda devamında küçük harfle süren ile başlıyor. Altta solda E son şık, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte solda metni devam ediyor burada, sağda devamında küçük harfle süren ile başlıyor. Altta solda E son şık, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: solda metni devam ediyor burada, sağda devamında küçük harfle süren. Altta: solda E son şık, sağda E beşinci seçenek metni."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: solda metni devam ediyor burada, sağda devamında küçük harfle süren. Altta: solda E son şık, sağda E beşinci seçenek metni."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte solda metni devam ediyor burada, sağda devamında küçük harfle süren ile başlıyor. Altta solda E son şık, sağda E beşinci seçenek metni ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda metni devam ediyor burada, sağda devamında küçük harfle süren. Altta: solda E son şık, sağda E beşinci seçenek metni."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("metni devam ediyor burada uzun bir satır", 0.05, 0.25, 0.0, 0.5), SpotLine("B) ikinci seçenek metni", 0.15, 0.24000000000000002, 0.2, 0.28), SpotLine("24", 0.19, 0.04, 0.0, 0.08), SpotLine("metni devam ediyor burada uzun bir satır", 0.29, 0.35, 0.2, 0.5), SpotLine("A) The first option", 0.33, 0.24000000000000002, 0.2, 0.28), SpotLine("devamında küçük harfle süren satır", 0.4, 0.475, 0.0, 0.95), SpotLine("A) birinci seçenek metni", 0.5, 0.045000000000000005, 0.005, 0.085), SpotLine("B) ikinci seçenek metni", 0.57, 0.49, 0.45, 0.53), SpotLine("(E) son şık", 0.61, 0.155, 0.005, 0.305), SpotLine("devamında küçük harfle süren satır", 0.71, 0.55, 0.2, 0.9), SpotLine("24", 0.7, 0.255, 0.005, 0.505), SpotLine("E) beşinci seçenek metni", 0.82, 0.55, 0.2, 0.9)]).map((p) => p.summary).toList(), ["?:Ae", "?:ABE", "?:B"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("Cümle burada bitiyor.", 0.0, 0.05, 0.3, 0.09)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 18);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, true);
    expect(v.bottomComplete, true);
    expect(v.paragraph, true);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte Cümle burada bitiyor ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(v.shortCoverage, "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor.");
    expect((v.wordSet.toList()..sort()), ["bitiyor", "burada", "cümle"]);
    expect((v.anchor.toList()..sort()), ["bitiyor", "burada", "cümle"]);
    expect(v.anchorHead, "Cümle burada bitiyor");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte Cümle burada bitiyor ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte Cümle burada bitiyor ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte Cümle burada bitiyor ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte Cümle burada bitiyor ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["halves", "Tam sayfa olmuyor; yarım yarım çekin."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte Cümle burada bitiyor ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte Cümle burada bitiyor ile başlıyor. Altta Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üstte: Cümle burada bitiyor. Altta: Cümle burada bitiyor."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.05, 0.15, 0.0, 0.3)]).map((p) => p.summary).toList(), []);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("E) beşinci seçenek metni", 0.2, 0.0, 1.0, 0.03), ("devamında küçük harfle süren satır", 0.1, 0.15, 0.8, 0.18), ("(E) son şık", 0.005, 0.22, 0.705, 0.25)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 37);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, true);
    expect(v.cutReason, "üst: önceki satırın devamı (küçük harfle başlıyor)");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üstte devamında küçük harfle süren ile başlıyor. Altta E son şık ile bitiyor.");
    expect(v.shortCoverage, "Üstte: devamında küçük harfle süren. Altta: E son şık.");
    expect((v.wordSet.toList()..sort()), ["devamında", "harfle", "küçük", "satır", "süren"]);
    expect((v.anchor.toList()..sort()), ["devamında", "harfle", "küçük", "satır", "süren"]);
    expect(v.anchorHead, "devamında küçük harfle süren");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte devamında küçük harfle süren ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: devamında küçük harfle süren. Altta: E son şık."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, biraz sağa. Üstte: devamında küçük harfle süren. Altta: E son şık."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, biraz yukarı. Üstte: devamında küçük harfle süren. Altta: E son şık."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: devamında küçük harfle süren. Altta: E son şık."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte devamında küçük harfle süren ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: devamında küçük harfle süren. Altta: E son şık."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte devamında küçük harfle süren ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte devamında küçük harfle süren ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte devamında küçük harfle süren ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: devamında küçük harfle süren. Altta: E son şık."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, biraz sağa. Üstte: devamında küçük harfle süren. Altta: E son şık."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, biraz yukarı. Üstte: devamında küçük harfle süren. Altta: E son şık."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: devamında küçük harfle süren. Altta: E son şık."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte devamında küçük harfle süren ile başlıyor. Altta E son şık ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: devamında küçük harfle süren. Altta: E son şık."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("E) beşinci seçenek metni", 0.0, 0.6, 0.2, 1.0), SpotLine("devamında küçük harfle süren satır", 0.15, 0.45, 0.1, 0.8), SpotLine("(E) son şık", 0.22, 0.355, 0.005, 0.705)]).map((p) => p.summary).toList(), ["?:e"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("B) ikinci seçenek metni", 0.1, 0.05, 0.45, 0.09), ("C) üçüncü seçenek metni", 0.55, 0.12, 0.75, 0.16), ("E in which stage", 0.1, 0.14, 0.3, 0.17), ("metni devam ediyor burada uzun bir satır", 0.6, 0.21, 0.95, 0.24), ("(E) son şık", 0.1, 0.36, 0.45, 0.4), ("A) The first option", 0.6, 0.43, 0.9, 0.46), ("A) The first option", 0.05, 0.5, 0.4, 1.0), ("Paragraf metni burada sürüyor ve bitmiyor", 0.55, 0.49, 0.9, 0.52)], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 139);
    expect(v.sense, 6);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, "alt: sol son satır kenara dayalı; üst: sağ şık satırıyla başlıyor; alt: sağ paragraf sürüyor (dolu satır, cümle bitmemiş)");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üstte solda E in which stage, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda burada sürüyor ve bitmiyor ile bitiyor.");
    expect(v.shortCoverage, "Üstte: solda E in which stage, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda burada sürüyor ve bitmiyor.");
    expect((v.wordSet.toList()..sort()), ["bitmiyor", "burada", "devam", "ediyor", "first", "metni", "option", "paragraf", "satır", "seçenek", "stage", "sürüyor", "uzun", "which", "üçüncü"]);
    expect((v.anchor.toList()..sort()), ["bitmiyor", "burada", "first", "metni", "option", "paragraf", "sürüyor"]);
    expect(v.anchorHead, "E son şık");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda E in which stage, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda E in which stage, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte solda E in which stage, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda E in which stage, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; E son şık satırı kalsın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: solda E in which stage, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte solda E in which stage, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte solda E in which stage, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; E son şık satırı kalsın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: solda E in which stage, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte solda E in which stage, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: solda E in which stage, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda burada sürüyor ve bitmiyor."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte solda E in which stage, sağda C üçüncü seçenek metni ile başlıyor. Alt satır yarım kalıyor; son tam satır solda E son şık, sağda burada sürüyor ve bitmiyor ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: solda E in which stage, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda burada sürüyor ve bitmiyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_part", "Orta parça, örtüşüyor. Aşağı kaydırın; E son şık satırı kalsın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: solda E in which stage, sağda C üçüncü seçenek metni. Alt satır kesik; son tam: solda E son şık, sağda burada sürüyor ve bitmiyor."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("B) ikinci seçenek metni", 0.05, 0.275, 0.1, 0.45), SpotLine("C) üçüncü seçenek metni", 0.12, 0.65, 0.55, 0.75), SpotLine("E in which stage", 0.14, 0.2, 0.1, 0.3), SpotLine("metni devam ediyor burada uzun bir satır", 0.21, 0.7749999999999999, 0.6, 0.95), SpotLine("(E) son şık", 0.36, 0.275, 0.1, 0.45), SpotLine("A) The first option", 0.43, 0.75, 0.6, 0.9), SpotLine("A) The first option", 0.5, 0.225, 0.05, 0.4), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.49, 0.7250000000000001, 0.55, 0.9)]).map((p) => p.summary).toList(), ["?:ABE", "?:AC"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("xyz qwrt", 0.1, 0.0, 0.4, 0.03)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 7);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, true);
    expect(v.cutReason, "üst: ilk satır kenara dayalı");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, true);
    expect(v.bottomCut, false);
    expect(v.coverageText, "Üst satır yarım kalıyor.");
    expect(v.shortCoverage, "Üst satır kesik.");
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Üst satır kesik."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Üst satır kesik."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Üst satır kesik."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Üst satır kesik."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Üst satır kesik."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üst satır yarım kalıyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üst satır yarım kalıyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üst satır yarım kalıyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üst satır yarım kalıyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üst satır kesik."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Alt boş. Üst satır kesik."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Alt boş. Üst satır kesik."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Alt boş. Üst satır kesik."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Alt boş. Üst satır kesik."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Alt boş. Üst satır kesik."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üst satır yarım kalıyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üst satır kesik."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("xyz qwrt", 0.0, 0.25, 0.1, 0.4)]).map((p) => p.summary).toList(), []);
    {
      final v = fr.makeViewLines(<fr.FullLine>[("A) The first option", 0.05, 0.08, 0.75, 0.11), ("C) üçüncü seçenek metni", 0.05, 0.15, 0.35, 1.0), ("D) dördüncü seçenek metni", 0.05, 0.14, 0.55, 1.0), ("Cümle burada bitiyor.", 0.1, 0.21, 0.6, 1.0), ("Cümle burada bitiyor.", 0.1, 0.28, 0.18, 0.32)], skipTop: 0.0, aspect: 1.7777777777777777);
    expect(v.chars, 72);
    expect(v.sense, 1);
    expect(v.ignored, 1);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, true);
    expect(v.paragraph, false);
    expect(v.cutReason, "üst: şık satırıyla başlıyor");
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, true);
    expect(v.coverageText, "Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır Cümle burada bitiyor ile bitiyor.");
    expect(v.shortCoverage, "Üstte: A The first option. Alt satır kesik; son tam: Cümle burada bitiyor.");
    expect((v.wordSet.toList()..sort()), ["bitiyor", "burada", "cümle", "first", "option"]);
    expect((v.anchor.toList()..sort()), ["bitiyor", "burada", "cümle", "first", "option"]);
    expect(v.anchorHead, "A The first option");
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: A The first option. Alt satır kesik; son tam: Cümle burada bitiyor."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: A The first option. Alt satır kesik; son tam: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[1], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: A The first option. Alt satır kesik; son tam: Cümle burada bitiyor."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[3], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: A The first option. Alt satır kesik; son tam: Cümle burada bitiyor."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş. Üstte: A The first option. Alt satır kesik; son tam: Cümle burada bitiyor."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Üstte A The first option ile başlıyor. Alt satır yarım kalıyor; son tam satır Cümle burada bitiyor ile bitiyor.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Üstte: A The first option. Alt satır kesik; son tam: Cümle burada bitiyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["incomplete", "Metin kesik, uzaklaşın."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good_lower", "Alt parça, örtüşüyor."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["incomplete", "Örtüşme yok, biraz sola."]);
    expect(two(fr.note(ms[5], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["incomplete", "Metin kesik, biraz aşağı. Üstte: A The first option. Alt satır kesik; son tam: Cümle burada bitiyor."]);
    }
    expect(fr.pieces(<SpotLine>[SpotLine("A) The first option", 0.08, 0.4, 0.05, 0.75), SpotLine("C) üçüncü seçenek metni", 0.15, 0.19999999999999998, 0.05, 0.35), SpotLine("D) dördüncü seçenek metni", 0.14, 0.30000000000000004, 0.05, 0.55), SpotLine("Cümle burada bitiyor.", 0.21, 0.35, 0.1, 0.6), SpotLine("Cümle burada bitiyor.", 0.28, 0.14, 0.1, 0.18)]).map((p) => p.summary).toList(), ["?:ACD"]);
    {
      final v = fr.makeViewLines(<fr.FullLine>[], skipTop: 0.075, aspect: 1.7777777777777777);
    expect(v.chars, 0);
    expect(v.sense, 0);
    expect(v.ignored, 0);
    expect(v.completeQuestions, 0);
    expect(v.topComplete, false);
    expect(v.bottomComplete, false);
    expect(v.paragraph, false);
    expect(v.cutReason, null);
    expect(v.questions, []);
    expect(v.nextQuestion, null);
    expect(v.topCut, false);
    expect(v.bottomCut, false);
    expect(v.coverageText, null);
    expect(v.shortCoverage, null);
    expect((v.wordSet.toList()..sort()), []);
    expect((v.anchor.toList()..sort()), []);
    expect(v.anchorHead, null);
    expect(fr.questionsText(v), null);
    expect(fr.describe(ms[0], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[0], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Uygun."]);
    expect(two(fr.note(ms[0], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Uygun."]);
    expect(fr.describe(ms[1], v), "Tek sayfa görünüyor, tam sığıyor. Kadraj uygun.");
    expect(two(fr.note(ms[1], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    expect(fr.describe(ms[2], v), "Tek sayfa görünüyor, sol tarafı kesik. Sol taraf kesik. Kamerayı epey sola kaydırın.");
    expect(two(fr.note(ms[2], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["cut_left", "Epey yukarı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["cut_left", "Epey sola."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["cut_left", "Epey aşağı."]);
    expect(two(fr.note(ms[2], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["cut_left", "Epey sağa."]);
    expect(fr.describe(ms[3], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Yazı küçük kalıyor. Biraz yaklaşın.");
    expect(two(fr.note(ms[3], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["too_small", "Yaklaşın."]);
    expect(fr.describe(ms[4], v), "Tek sayfa görünüyor, tam sığıyor. Yazı kadrajın üst yarısında, alt taraf boş.");
    expect(two(fr.note(ms[4], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'any', continuing: null, turn: 1)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'whole', continuing: null, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: true, turn: 0)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: false, turn: 3)), ["good", "Alt boş."]);
    expect(two(fr.note(ms[4], v, firstReadable: true, plan: 'halves', continuing: null, turn: 2)), ["good", "Alt boş."]);
    expect(fr.describe(ms[5], v), "Tek sayfa görünüyor, yazı tam sığıyor. Sayfanın alt kenarı kadrajın dışında kalıyor. Kadraj uygun.");
    expect(two(fr.note(ms[5], v, firstReadable: false, plan: 'any', continuing: null, turn: 0)), ["good", "Uygun."]);
    }
    expect(fr.pieces(<SpotLine>[]).map((p) => p.summary).toList(), []);
    {
      final f = [fr.pieces(<SpotLine>[SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.08, 0.15, 0.0, 0.3), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.12, 0.15, 0.0, 0.3), SpotLine("(E) son şık", 0.22, 0.35, 0.1, 0.6)]), fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.525, 0.05, 1.0), SpotLine("D) dördüncü seçenek metni", 0.12, 0.25, 0.0, 0.5), SpotLine("13. Bir sonraki soru başlıyor ama", 0.14, 0.04, 0.0, 0.08), SpotLine("D) dördüncü seçenek metni", 0.29, 0.45, 0.1, 0.8), SpotLine("metni devam ediyor burada uzun bir satır", 0.33, 0.19999999999999998, 0.05, 0.35)]), fr.pieces(<SpotLine>[SpotLine("E) beşinci seçenek metni", 0.08, 0.255, 0.005, 0.505), SpotLine("A) The first option", 0.12, 0.30000000000000004, 0.05, 0.55), SpotLine("24", 0.19, 0.19999999999999998, 0.05, 0.35), SpotLine("Cümle burada bitiyor.", 0.29, 0.475, 0.0, 0.95), SpotLine("E) beşinci seçenek metni", 0.36, 0.4, 0.05, 0.75)]), fr.pieces(<SpotLine>[SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.0, 0.225, 0.05, 0.4), SpotLine("(E) son şık", 0.07, 0.7749999999999999, 0.6, 0.95), SpotLine("Cümle burada bitiyor.", 0.22, 0.19999999999999998, 0.05, 0.35), SpotLine("A) The first option", 0.21, 0.75, 0.6, 0.9), SpotLine("13. Bir sonraki soru başlıyor ama", 0.28, 0.225, 0.05, 0.4), SpotLine("A) The first option", 0.43, 0.7749999999999999, 0.6, 0.95), SpotLine("xyz qwrt", 0.47, 0.225, 0.05, 0.4), SpotLine("D) dördüncü seçenek metni", 0.54, 0.7, 0.55, 0.85)]), fr.pieces(<SpotLine>[SpotLine("E in which stage", 0.05, 0.35, 0.2, 0.5), SpotLine("Cümle burada bitiyor.", 0.12, 0.55, 0.1, 1.0), SpotLine("24", 0.14, 0.48, 0.005, 0.955), SpotLine("13. Bir sonraki soru başlıyor ama", 0.26, 0.04, 0.0, 0.08), SpotLine("A) The first option", 0.28, 0.25, 0.1, 0.4), SpotLine("A) birinci seçenek metni", 0.43, 0.35, 0.0, 0.7), SpotLine("metni devam ediyor burada uzun bir satır", 0.5, 0.475, 0.0, 0.95), SpotLine("metni devam ediyor burada uzun bir satır", 0.49, 0.19999999999999998, 0.05, 0.35), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.64, 0.55, 0.2, 0.9), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.63, 0.19999999999999998, 0.05, 0.35), SpotLine("E in which stage", 0.7, 0.44999999999999996, 0.2, 0.7), SpotLine("D) dördüncü seçenek metni", 0.82, 0.6, 0.45, 0.75)]), fr.pieces(<SpotLine>[SpotLine("E) beşinci seçenek metni", 0.05, 0.15, 0.0, 0.3)])];
      final cov = fr.makeCoverage([...f, ...f]);
    expect(cov.logText, "denetlenen 13:ADE; beklenen son şık belirsiz; bağlanamayan parça 0; tam görülmeyen yok");
    expect(cov.incomplete, []);
    expect(fr.unseen({1, 12, 13, 24}, cov), [1, 12, 13, 24]);
    }
    {
      final f = [fr.pieces(<SpotLine>[SpotLine("E in which stage", 0.05, 0.35, 0.2, 0.5), SpotLine("Cümle burada bitiyor.", 0.12, 0.55, 0.1, 1.0), SpotLine("24", 0.14, 0.48, 0.005, 0.955), SpotLine("13. Bir sonraki soru başlıyor ama", 0.26, 0.04, 0.0, 0.08), SpotLine("A) The first option", 0.28, 0.25, 0.1, 0.4), SpotLine("A) birinci seçenek metni", 0.43, 0.35, 0.0, 0.7), SpotLine("metni devam ediyor burada uzun bir satır", 0.5, 0.475, 0.0, 0.95), SpotLine("metni devam ediyor burada uzun bir satır", 0.49, 0.19999999999999998, 0.05, 0.35), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.64, 0.55, 0.2, 0.9), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.63, 0.19999999999999998, 0.05, 0.35), SpotLine("E in which stage", 0.7, 0.44999999999999996, 0.2, 0.7), SpotLine("D) dördüncü seçenek metni", 0.82, 0.6, 0.45, 0.75)]), fr.pieces(<SpotLine>[SpotLine("E) beşinci seçenek metni", 0.05, 0.15, 0.0, 0.3)]), fr.pieces(<SpotLine>[SpotLine("24", 0.0, 0.25, 0.1, 0.4), SpotLine("D) dördüncü seçenek metni", 0.07, 0.7, 0.55, 0.85), SpotLine("A) birinci seçenek metni", 0.19, 0.25, 0.1, 0.4), SpotLine("E in which stage", 0.26, 0.75, 0.6, 0.9), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.33, 0.25, 0.1, 0.4), SpotLine("E) beşinci seçenek metni", 0.4, 0.7749999999999999, 0.6, 0.95), SpotLine("13. Bir sonraki soru başlıyor ama", 0.5, 0.2, 0.1, 0.3), SpotLine("E) beşinci seçenek metni", 0.57, 0.75, 0.6, 0.9)]), fr.pieces(<SpotLine>[SpotLine("A) The first option", 0.08, 0.6, 0.2, 1.0), SpotLine("xyz qwrt", 0.07, 0.19999999999999998, 0.05, 0.35), SpotLine("metni devam ediyor burada uzun bir satır", 0.22, 0.725, 0.45, 1.0), SpotLine("C) üçüncü seçenek metni", 0.26, 0.55, 0.1, 1.0), SpotLine("C) üçüncü seçenek metni", 0.28, 0.49, 0.45, 0.53), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.35, 0.35, 0.2, 0.5), SpotLine("xyz qwrt", 0.42, 0.525, 0.05, 1.0), SpotLine("metni devam ediyor burada uzun bir satır", 0.49, 0.525, 0.05, 1.0), SpotLine("E) beşinci seçenek metni", 0.64, 0.24000000000000002, 0.2, 0.28), SpotLine("metni devam ediyor burada uzun bir satır", 0.68, 0.155, 0.005, 0.305), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.75, 0.35, 0.0, 0.7), SpotLine("devamında küçük harfle süren satır", 0.82, 0.725, 0.45, 1.0)]), fr.pieces(<SpotLine>[SpotLine("D) dördüncü seçenek metni", 0.0, 0.155, 0.005, 0.305), SpotLine("D) dördüncü seçenek metni", 0.15, 0.35, 0.2, 0.5), SpotLine("metni devam ediyor burada uzun bir satır", 0.19, 0.6, 0.45, 0.75), SpotLine("A) birinci seçenek metni", 0.29, 0.04, 0.0, 0.08), SpotLine("devamında küçük harfle süren satır", 0.28, 0.6, 0.2, 1.0)]), fr.pieces(<SpotLine>[SpotLine("A) The first option", 0.05, 0.04, 0.0, 0.08)])];
      final cov = fr.makeCoverage([...f, ...f]);
    expect(cov.logText, "denetlenen 13:ACDE; beklenen son şık belirsiz; bağlanamayan parça 2; tam görülmeyen yok");
    expect(cov.incomplete, []);
    expect(fr.unseen({1, 12, 13, 24}, cov), [1, 12, 13, 24]);
    }
    {
      final f = [fr.pieces(<SpotLine>[SpotLine("D) dördüncü seçenek metni", 0.0, 0.155, 0.005, 0.305), SpotLine("D) dördüncü seçenek metni", 0.15, 0.35, 0.2, 0.5), SpotLine("metni devam ediyor burada uzun bir satır", 0.19, 0.6, 0.45, 0.75), SpotLine("A) birinci seçenek metni", 0.29, 0.04, 0.0, 0.08), SpotLine("devamında küçük harfle süren satır", 0.28, 0.6, 0.2, 1.0)]), fr.pieces(<SpotLine>[SpotLine("A) The first option", 0.05, 0.04, 0.0, 0.08)]), fr.pieces(<SpotLine>[SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.05, 0.25, 0.0, 0.5), SpotLine("A) The first option", 0.07, 0.045000000000000005, 0.005, 0.085), SpotLine("C) üçüncü seçenek metni", 0.14, 0.725, 0.45, 1.0), SpotLine("Cümle burada bitiyor.", 0.29, 0.725, 0.45, 1.0), SpotLine("(E) son şık", 0.33, 0.25, 0.0, 0.5), SpotLine("(E) son şık", 0.35, 0.09, 0.05, 0.13), SpotLine("24", 0.5, 0.045000000000000005, 0.005, 0.085), SpotLine("devamında küçük harfle süren satır", 0.49, 0.4, 0.05, 0.75)]), fr.pieces(<SpotLine>[SpotLine("E) beşinci seçenek metni", 0.05, 0.35, 0.0, 0.7)]), fr.pieces(<SpotLine>[SpotLine("D) dördüncü seçenek metni", 0.0, 0.255, 0.005, 0.505), SpotLine("E in which stage", 0.12, 0.155, 0.005, 0.305), SpotLine("devamında küçük harfle süren satır", 0.14, 0.45, 0.1, 0.8), SpotLine("E in which stage", 0.26, 0.09, 0.05, 0.13), SpotLine("(E) son şık", 0.33, 0.4, 0.05, 0.75), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.4, 0.475, 0.0, 0.95), SpotLine("E) beşinci seçenek metni", 0.5, 0.6, 0.2, 1.0), SpotLine("A) The first option", 0.57, 0.55, 0.1, 1.0), SpotLine("devamında küçük harfle süren satır", 0.56, 0.45, 0.1, 0.8), SpotLine("devamında küçük harfle süren satır", 0.71, 0.7, 0.45, 0.95), SpotLine("xyz qwrt", 0.7, 0.44999999999999996, 0.2, 0.7), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.82, 0.45, 0.1, 0.8)]), fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.475, 0.0, 0.95), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.07, 0.48, 0.005, 0.955), SpotLine("B) ikinci seçenek metni", 0.22, 0.14, 0.1, 0.18), SpotLine("D) dördüncü seçenek metni", 0.29, 0.14, 0.1, 0.18), SpotLine("A) birinci seçenek metni", 0.28, 0.255, 0.005, 0.505)])];
      final cov = fr.makeCoverage([...f, ...f]);
    expect(cov.logText, "denetlenecek soru yok (hiçbir soru iki karede numarası, kökü ve şıklarıyla görülmedi)");
    expect(cov.incomplete, []);
    expect(fr.unseen({1, 12, 13, 24}, cov), [1, 12, 13, 24]);
    }
    {
      final f = [fr.pieces(<SpotLine>[SpotLine("D) dördüncü seçenek metni", 0.0, 0.255, 0.005, 0.505), SpotLine("E in which stage", 0.12, 0.155, 0.005, 0.305), SpotLine("devamında küçük harfle süren satır", 0.14, 0.45, 0.1, 0.8), SpotLine("E in which stage", 0.26, 0.09, 0.05, 0.13), SpotLine("(E) son şık", 0.33, 0.4, 0.05, 0.75), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.4, 0.475, 0.0, 0.95), SpotLine("E) beşinci seçenek metni", 0.5, 0.6, 0.2, 1.0), SpotLine("A) The first option", 0.57, 0.55, 0.1, 1.0), SpotLine("devamında küçük harfle süren satır", 0.56, 0.45, 0.1, 0.8), SpotLine("devamında küçük harfle süren satır", 0.71, 0.7, 0.45, 0.95), SpotLine("xyz qwrt", 0.7, 0.44999999999999996, 0.2, 0.7), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.82, 0.45, 0.1, 0.8)]), fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.475, 0.0, 0.95), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.07, 0.48, 0.005, 0.955), SpotLine("B) ikinci seçenek metni", 0.22, 0.14, 0.1, 0.18), SpotLine("D) dördüncü seçenek metni", 0.29, 0.14, 0.1, 0.18), SpotLine("A) birinci seçenek metni", 0.28, 0.255, 0.005, 0.505)]), fr.pieces(<SpotLine>[SpotLine("(E) son şık", 0.08, 0.275, 0.1, 0.45), SpotLine("B) ikinci seçenek metni", 0.12, 0.75, 0.6, 0.9), SpotLine("A) birinci seçenek metni", 0.14, 0.275, 0.1, 0.45), SpotLine("xyz qwrt", 0.29, 0.7, 0.55, 0.85), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.33, 0.225, 0.05, 0.4), SpotLine("metni devam ediyor burada uzun bir satır", 0.4, 0.75, 0.6, 0.9), SpotLine("A) birinci seçenek metni", 0.47, 0.275, 0.1, 0.45), SpotLine("devamında küçük harfle süren satır", 0.57, 0.65, 0.55, 0.75)]), fr.pieces(<SpotLine>[SpotLine("13. Bir sonraki soru başlıyor ama", 0.05, 0.14, 0.1, 0.18), SpotLine("13. Bir sonraki soru başlıyor ama", 0.15, 0.19999999999999998, 0.05, 0.35), SpotLine("A) birinci seçenek metni", 0.22, 0.55, 0.2, 0.9), SpotLine("devamında küçük harfle süren satır", 0.26, 0.725, 0.45, 1.0), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.33, 0.35, 0.0, 0.7), SpotLine("E) beşinci seçenek metni", 0.4, 0.725, 0.45, 1.0), SpotLine("Cümle burada bitiyor.", 0.47, 0.25, 0.0, 0.5), SpotLine("E in which stage", 0.49, 0.525, 0.05, 1.0), SpotLine("D) dördüncü seçenek metni", 0.61, 0.44999999999999996, 0.2, 0.7), SpotLine("A) birinci seçenek metni", 0.63, 0.255, 0.005, 0.505), SpotLine("B) ikinci seçenek metni", 0.7, 0.25, 0.1, 0.4), SpotLine("D) dördüncü seçenek metni", 0.85, 0.19999999999999998, 0.05, 0.35)]), fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.35, 0.2, 0.5), SpotLine("devamında küçük harfle süren satır", 0.12, 0.355, 0.005, 0.705), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.14, 0.725, 0.45, 1.0), SpotLine("C) üçüncü seçenek metni", 0.29, 0.35, 0.0, 0.7), SpotLine("metni devam ediyor burada uzun bir satır", 0.36, 0.045000000000000005, 0.005, 0.085), SpotLine("B) ikinci seçenek metni", 0.4, 0.55, 0.1, 1.0), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.47, 0.35, 0.0, 0.7), SpotLine("(E) son şık", 0.57, 0.35, 0.0, 0.7), SpotLine("C) üçüncü seçenek metni", 0.56, 0.55, 0.1, 1.0), SpotLine("E in which stage", 0.71, 0.55, 0.1, 1.0), SpotLine("devamında küçük harfle süren satır", 0.7, 0.19999999999999998, 0.05, 0.35), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.77, 0.35, 0.0, 0.7)]), fr.pieces(<SpotLine>[SpotLine("xyz qwrt", 0.0, 0.55, 0.2, 0.9), SpotLine("xyz qwrt", 0.07, 0.6, 0.45, 0.75), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.19, 0.44999999999999996, 0.2, 0.7), SpotLine("A) birinci seçenek metni", 0.21, 0.48, 0.005, 0.955), SpotLine("metni devam ediyor burada uzun bir satır", 0.28, 0.44999999999999996, 0.2, 0.7)])];
      final cov = fr.makeCoverage([...f, ...f]);
    expect(cov.logText, "denetlenen 13:ABCDE; beklenen son şık belirsiz; bağlanamayan parça 0; tam görülmeyen yok");
    expect(cov.incomplete, []);
    expect(fr.unseen({1, 12, 13, 24}, cov), [1, 12, 13, 24]);
    }
    {
      final f = [fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.35, 0.2, 0.5), SpotLine("devamında küçük harfle süren satır", 0.12, 0.355, 0.005, 0.705), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.14, 0.725, 0.45, 1.0), SpotLine("C) üçüncü seçenek metni", 0.29, 0.35, 0.0, 0.7), SpotLine("metni devam ediyor burada uzun bir satır", 0.36, 0.045000000000000005, 0.005, 0.085), SpotLine("B) ikinci seçenek metni", 0.4, 0.55, 0.1, 1.0), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.47, 0.35, 0.0, 0.7), SpotLine("(E) son şık", 0.57, 0.35, 0.0, 0.7), SpotLine("C) üçüncü seçenek metni", 0.56, 0.55, 0.1, 1.0), SpotLine("E in which stage", 0.71, 0.55, 0.1, 1.0), SpotLine("devamında küçük harfle süren satır", 0.7, 0.19999999999999998, 0.05, 0.35), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.77, 0.35, 0.0, 0.7)]), fr.pieces(<SpotLine>[SpotLine("xyz qwrt", 0.0, 0.55, 0.2, 0.9), SpotLine("xyz qwrt", 0.07, 0.6, 0.45, 0.75), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.19, 0.44999999999999996, 0.2, 0.7), SpotLine("A) birinci seçenek metni", 0.21, 0.48, 0.005, 0.955), SpotLine("metni devam ediyor burada uzun bir satır", 0.28, 0.44999999999999996, 0.2, 0.7)]), fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.6, 0.2, 1.0), SpotLine("13. Bir sonraki soru başlıyor ama", 0.15, 0.25, 0.0, 0.5), SpotLine("13. Bir sonraki soru başlıyor ama", 0.14, 0.725, 0.45, 1.0), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.29, 0.6, 0.2, 1.0), SpotLine("metni devam ediyor burada uzun bir satır", 0.28, 0.14, 0.1, 0.18)]), fr.pieces(<SpotLine>[SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.05, 0.25, 0.1, 0.4), SpotLine("metni devam ediyor burada uzun bir satır", 0.12, 0.525, 0.05, 1.0), SpotLine("metni devam ediyor burada uzun bir satır", 0.19, 0.725, 0.45, 1.0), SpotLine("devamında küçük harfle süren satır", 0.26, 0.48, 0.005, 0.955), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.36, 0.045000000000000005, 0.005, 0.085)]), fr.pieces(<SpotLine>[SpotLine("C) üçüncü seçenek metni", 0.05, 0.255, 0.005, 0.505), SpotLine("(E) son şık", 0.12, 0.7, 0.45, 0.95), SpotLine("Cümle burada bitiyor.", 0.19, 0.45, 0.1, 0.8)]), fr.pieces(<SpotLine>[SpotLine("A) birinci seçenek metni", 0.0, 0.725, 0.45, 1.0), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.15, 0.48, 0.005, 0.955), SpotLine("Cümle burada bitiyor.", 0.14, 0.355, 0.005, 0.705)])];
      final cov = fr.makeCoverage([...f, ...f]);
    expect(cov.logText, "denetlenecek soru yok (hiçbir soru iki karede numarası, kökü ve şıklarıyla görülmedi)");
    expect(cov.incomplete, []);
    expect(fr.unseen({1, 12, 13, 24}, cov), [1, 12, 13, 24]);
    }
    {
      final f = [fr.pieces(<SpotLine>[SpotLine("C) üçüncü seçenek metni", 0.05, 0.255, 0.005, 0.505), SpotLine("(E) son şık", 0.12, 0.7, 0.45, 0.95), SpotLine("Cümle burada bitiyor.", 0.19, 0.45, 0.1, 0.8)]), fr.pieces(<SpotLine>[SpotLine("A) birinci seçenek metni", 0.0, 0.725, 0.45, 1.0), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.15, 0.48, 0.005, 0.955), SpotLine("Cümle burada bitiyor.", 0.14, 0.355, 0.005, 0.705)]), fr.pieces(<SpotLine>[SpotLine("Cümle burada bitiyor.", 0.0, 0.255, 0.005, 0.505), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.15, 0.48, 0.005, 0.955), SpotLine("A) The first option", 0.22, 0.04, 0.0, 0.08), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.21, 0.6, 0.2, 1.0), SpotLine("C) üçüncü seçenek metni", 0.33, 0.14, 0.1, 0.18), SpotLine("13. Bir sonraki soru başlıyor ama", 0.35, 0.55, 0.2, 0.9), SpotLine("E in which stage", 0.5, 0.35, 0.1, 0.6), SpotLine("12. Aşağıdakilerden hangisi doğrudur bir soru", 0.57, 0.6, 0.2, 1.0), SpotLine("A) The first option", 0.61, 0.725, 0.45, 1.0), SpotLine("xyz qwrt", 0.68, 0.19999999999999998, 0.05, 0.35), SpotLine("D) dördüncü seçenek metni", 0.7, 0.045000000000000005, 0.005, 0.085), SpotLine("metni devam ediyor burada uzun bir satır", 0.85, 0.09, 0.05, 0.13)]), fr.pieces(<SpotLine>[SpotLine("D) dördüncü seçenek metni", 0.08, 0.25, 0.1, 0.4), SpotLine("Cümle burada bitiyor.", 0.07, 0.65, 0.55, 0.75), SpotLine("(E) son şık", 0.22, 0.2, 0.1, 0.3)]), fr.pieces(<SpotLine>[SpotLine("B) ikinci seçenek metni", 0.0, 0.48, 0.005, 0.955)]), fr.pieces(<SpotLine>[SpotLine("B) ikinci seçenek metni", 0.0, 0.44999999999999996, 0.2, 0.7), SpotLine("24", 0.12, 0.49, 0.45, 0.53), SpotLine("xyz qwrt", 0.19, 0.30000000000000004, 0.05, 0.55), SpotLine("24", 0.29, 0.55, 0.1, 1.0), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.36, 0.525, 0.05, 1.0), SpotLine("A) birinci seçenek metni", 0.35, 0.045000000000000005, 0.005, 0.085), SpotLine("A) birinci seçenek metni", 0.5, 0.48, 0.005, 0.955), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.57, 0.15, 0.0, 0.3), SpotLine("A) birinci seçenek metni", 0.61, 0.44999999999999996, 0.2, 0.7), SpotLine("metni devam ediyor burada uzun bir satır", 0.63, 0.24000000000000002, 0.2, 0.28), SpotLine("C) üçüncü seçenek metni", 0.7, 0.15, 0.0, 0.3), SpotLine("A) birinci seçenek metni", 0.85, 0.35, 0.1, 0.6)])];
      final cov = fr.makeCoverage([...f, ...f]);
    expect(cov.logText, "denetlenen 12:ADE; beklenen son şık belirsiz; bağlanamayan parça 8; tam görülmeyen yok");
    expect(cov.incomplete, []);
    expect(fr.unseen({1, 12, 13, 24}, cov), [1, 12, 13, 24]);
    }
    {
      final f = [fr.pieces(<SpotLine>[SpotLine("B) ikinci seçenek metni", 0.0, 0.48, 0.005, 0.955)]), fr.pieces(<SpotLine>[SpotLine("B) ikinci seçenek metni", 0.0, 0.44999999999999996, 0.2, 0.7), SpotLine("24", 0.12, 0.49, 0.45, 0.53), SpotLine("xyz qwrt", 0.19, 0.30000000000000004, 0.05, 0.55), SpotLine("24", 0.29, 0.55, 0.1, 1.0), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.36, 0.525, 0.05, 1.0), SpotLine("A) birinci seçenek metni", 0.35, 0.045000000000000005, 0.005, 0.085), SpotLine("A) birinci seçenek metni", 0.5, 0.48, 0.005, 0.955), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.57, 0.15, 0.0, 0.3), SpotLine("A) birinci seçenek metni", 0.61, 0.44999999999999996, 0.2, 0.7), SpotLine("metni devam ediyor burada uzun bir satır", 0.63, 0.24000000000000002, 0.2, 0.28), SpotLine("C) üçüncü seçenek metni", 0.7, 0.15, 0.0, 0.3), SpotLine("A) birinci seçenek metni", 0.85, 0.35, 0.1, 0.6)]), fr.pieces(<SpotLine>[SpotLine("C) üçüncü seçenek metni", 0.08, 0.35, 0.1, 0.6), SpotLine("A) The first option", 0.15, 0.14, 0.1, 0.18), SpotLine("B) ikinci seçenek metni", 0.19, 0.44999999999999996, 0.2, 0.7), SpotLine("(E) son şık", 0.21, 0.24000000000000002, 0.2, 0.28), SpotLine("devamında küçük harfle süren satır", 0.36, 0.49, 0.45, 0.53), SpotLine("devamında küçük harfle süren satır", 0.43, 0.45, 0.1, 0.8), SpotLine("13. Bir sonraki soru başlıyor ama", 0.42, 0.25, 0.0, 0.5), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.49, 0.15, 0.0, 0.3)]), fr.pieces(<SpotLine>[SpotLine("(E) son şık", 0.08, 0.04, 0.0, 0.08), SpotLine("E) beşinci seçenek metni", 0.07, 0.04, 0.0, 0.08), SpotLine("B) ikinci seçenek metni", 0.19, 0.355, 0.005, 0.705), SpotLine("E) beşinci seçenek metni", 0.21, 0.7, 0.45, 0.95), SpotLine("devamında küçük harfle süren satır", 0.36, 0.24000000000000002, 0.2, 0.28), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.35, 0.35, 0.1, 0.6), SpotLine("13. Bir sonraki soru başlıyor ama", 0.42, 0.15, 0.0, 0.3), SpotLine("B) ikinci seçenek metni", 0.54, 0.4, 0.05, 0.75), SpotLine("(E) son şık", 0.61, 0.4, 0.05, 0.75), SpotLine("C) üçüncü seçenek metni", 0.71, 0.7, 0.45, 0.95), SpotLine("B) ikinci seçenek metni", 0.75, 0.725, 0.45, 1.0), SpotLine("devamında küçük harfle süren satır", 0.85, 0.475, 0.0, 0.95)]), fr.pieces(<SpotLine>[SpotLine("D) dördüncü seçenek metni", 0.05, 0.25, 0.1, 0.4), SpotLine("A) The first option", 0.07, 0.15, 0.0, 0.3), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.22, 0.24000000000000002, 0.2, 0.28), SpotLine("A) birinci seçenek metni", 0.26, 0.725, 0.45, 1.0), SpotLine("B) ikinci seçenek metni", 0.28, 0.04, 0.0, 0.08), SpotLine("E in which stage", 0.4, 0.24000000000000002, 0.2, 0.28), SpotLine("xyz qwrt", 0.5, 0.35, 0.0, 0.7), SpotLine("E in which stage", 0.54, 0.55, 0.1, 1.0), SpotLine("metni devam ediyor burada uzun bir satır", 0.56, 0.6, 0.2, 1.0), SpotLine("C) üçüncü seçenek metni", 0.63, 0.44999999999999996, 0.2, 0.7), SpotLine("D) dördüncü seçenek metni", 0.75, 0.045000000000000005, 0.005, 0.085), SpotLine("devamında küçük harfle süren satır", 0.85, 0.49, 0.45, 0.53)]), fr.pieces(<SpotLine>[SpotLine("metni devam ediyor burada uzun bir satır", 0.05, 0.25, 0.0, 0.5), SpotLine("B) ikinci seçenek metni", 0.15, 0.24000000000000002, 0.2, 0.28), SpotLine("24", 0.19, 0.04, 0.0, 0.08), SpotLine("metni devam ediyor burada uzun bir satır", 0.29, 0.35, 0.2, 0.5), SpotLine("A) The first option", 0.33, 0.24000000000000002, 0.2, 0.28), SpotLine("devamında küçük harfle süren satır", 0.4, 0.475, 0.0, 0.95), SpotLine("A) birinci seçenek metni", 0.5, 0.045000000000000005, 0.005, 0.085), SpotLine("B) ikinci seçenek metni", 0.57, 0.49, 0.45, 0.53), SpotLine("(E) son şık", 0.61, 0.155, 0.005, 0.305), SpotLine("devamında küçük harfle süren satır", 0.71, 0.55, 0.2, 0.9), SpotLine("24", 0.7, 0.255, 0.005, 0.505), SpotLine("E) beşinci seçenek metni", 0.82, 0.55, 0.2, 0.9)])];
      final cov = fr.makeCoverage([...f, ...f]);
    expect(cov.logText, "denetlenecek soru yok (hiçbir soru iki karede numarası, kökü ve şıklarıyla görülmedi)");
    expect(cov.incomplete, []);
    expect(fr.unseen({1, 12, 13, 24}, cov), [1, 12, 13, 24]);
    }
    {
      final f = [fr.pieces(<SpotLine>[SpotLine("D) dördüncü seçenek metni", 0.05, 0.25, 0.1, 0.4), SpotLine("A) The first option", 0.07, 0.15, 0.0, 0.3), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.22, 0.24000000000000002, 0.2, 0.28), SpotLine("A) birinci seçenek metni", 0.26, 0.725, 0.45, 1.0), SpotLine("B) ikinci seçenek metni", 0.28, 0.04, 0.0, 0.08), SpotLine("E in which stage", 0.4, 0.24000000000000002, 0.2, 0.28), SpotLine("xyz qwrt", 0.5, 0.35, 0.0, 0.7), SpotLine("E in which stage", 0.54, 0.55, 0.1, 1.0), SpotLine("metni devam ediyor burada uzun bir satır", 0.56, 0.6, 0.2, 1.0), SpotLine("C) üçüncü seçenek metni", 0.63, 0.44999999999999996, 0.2, 0.7), SpotLine("D) dördüncü seçenek metni", 0.75, 0.045000000000000005, 0.005, 0.085), SpotLine("devamında küçük harfle süren satır", 0.85, 0.49, 0.45, 0.53)]), fr.pieces(<SpotLine>[SpotLine("metni devam ediyor burada uzun bir satır", 0.05, 0.25, 0.0, 0.5), SpotLine("B) ikinci seçenek metni", 0.15, 0.24000000000000002, 0.2, 0.28), SpotLine("24", 0.19, 0.04, 0.0, 0.08), SpotLine("metni devam ediyor burada uzun bir satır", 0.29, 0.35, 0.2, 0.5), SpotLine("A) The first option", 0.33, 0.24000000000000002, 0.2, 0.28), SpotLine("devamında küçük harfle süren satır", 0.4, 0.475, 0.0, 0.95), SpotLine("A) birinci seçenek metni", 0.5, 0.045000000000000005, 0.005, 0.085), SpotLine("B) ikinci seçenek metni", 0.57, 0.49, 0.45, 0.53), SpotLine("(E) son şık", 0.61, 0.155, 0.005, 0.305), SpotLine("devamında küçük harfle süren satır", 0.71, 0.55, 0.2, 0.9), SpotLine("24", 0.7, 0.255, 0.005, 0.505), SpotLine("E) beşinci seçenek metni", 0.82, 0.55, 0.2, 0.9)]), fr.pieces(<SpotLine>[SpotLine("E) beşinci seçenek metni", 0.0, 0.6, 0.2, 1.0), SpotLine("devamında küçük harfle süren satır", 0.15, 0.45, 0.1, 0.8), SpotLine("(E) son şık", 0.22, 0.355, 0.005, 0.705)]), fr.pieces(<SpotLine>[SpotLine("B) ikinci seçenek metni", 0.05, 0.275, 0.1, 0.45), SpotLine("C) üçüncü seçenek metni", 0.12, 0.65, 0.55, 0.75), SpotLine("E in which stage", 0.14, 0.2, 0.1, 0.3), SpotLine("metni devam ediyor burada uzun bir satır", 0.21, 0.7749999999999999, 0.6, 0.95), SpotLine("(E) son şık", 0.36, 0.275, 0.1, 0.45), SpotLine("A) The first option", 0.43, 0.75, 0.6, 0.9), SpotLine("A) The first option", 0.5, 0.225, 0.05, 0.4), SpotLine("Paragraf metni burada sürüyor ve bitmiyor", 0.49, 0.7250000000000001, 0.55, 0.9)]), fr.pieces(<SpotLine>[SpotLine("A) The first option", 0.08, 0.4, 0.05, 0.75), SpotLine("C) üçüncü seçenek metni", 0.15, 0.19999999999999998, 0.05, 0.35), SpotLine("D) dördüncü seçenek metni", 0.14, 0.30000000000000004, 0.05, 0.55), SpotLine("Cümle burada bitiyor.", 0.21, 0.35, 0.1, 0.6), SpotLine("Cümle burada bitiyor.", 0.28, 0.14, 0.1, 0.18)])];
      final cov = fr.makeCoverage([...f, ...f]);
    expect(cov.logText, "denetlenecek soru yok (hiçbir soru iki karede numarası, kökü ve şıklarıyla görülmedi)");
    expect(cov.incomplete, []);
    expect(fr.unseen({1, 12, 13, 24}, cov), [1, 12, 13, 24]);
    }
    {
      final f = [fr.pieces(<SpotLine>[SpotLine("A) The first option", 0.08, 0.4, 0.05, 0.75), SpotLine("C) üçüncü seçenek metni", 0.15, 0.19999999999999998, 0.05, 0.35), SpotLine("D) dördüncü seçenek metni", 0.14, 0.30000000000000004, 0.05, 0.55), SpotLine("Cümle burada bitiyor.", 0.21, 0.35, 0.1, 0.6), SpotLine("Cümle burada bitiyor.", 0.28, 0.14, 0.1, 0.18)])];
      final cov = fr.makeCoverage([...f, ...f]);
    expect(cov.logText, "denetlenecek soru yok (hiçbir soru iki karede numarası, kökü ve şıklarıyla görülmedi)");
    expect(cov.incomplete, []);
    expect(fr.unseen({1, 12, 13, 24}, cov), [1, 12, 13, 24]);
    }
  });
  test('yazı yönü', () {
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, null]);
    }
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, true]);
    }
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, false]);
    }
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, null]);
    }
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, null]);
    }
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, null]);
    }
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, null]);
    }
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, true]);
    }
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, false]);
    }
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, null]);
    }
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, true]);
    }
    {
      final t = {'normal': (10, 0), 'right90': (120, 5), 'left90': (20, 0), 'rotate180': (5, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 5, false]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, null]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, null]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, null]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, null]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, false]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, true]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, null]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, false]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, true]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, null]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, null]);
    }
    {
      final t = {'normal': (100, 4), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 4, null]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, null]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, null]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, null]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, null]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, false]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, true]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, null]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, false]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, true]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, null]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, null]);
    }
    {
      final t = {'normal': (100, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (90, 4)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 4, null]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 0, null]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 0, null]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 0, null]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 3, null]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 3, null]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 3, null]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 3, null]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 3, null]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 3, null]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 3, null]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 3, true]);
    }
    {
      final t = {'normal': (30, 0), 'right90': (70, 3), 'left90': (95, 0), 'rotate180': (10, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 3, false]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 0, null]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 0, null]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 0, null]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 0, null]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 0, null]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 0, null]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 0, null]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 0, null]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 0, null]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 0, null]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 0, null]);
    }
    {
      final t = {'normal': (0, 0), 'right90': (0, 0), 'left90': (0, 0), 'rotate180': (0, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 0, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 1, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 1, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 1, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 4, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 4, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 4, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 4, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 4, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 4, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 0, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 0, null]);
    }
    {
      final t = {'normal': (70, 1), 'right90': (65, 4), 'left90': (61, 4), 'rotate180': (50, 0)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["rotate180", 0, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 2), 'right90': (2000, 2), 'left90': (2400, 92), 'rotate180': (2030, 2)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1500, 1), 'right90': (2300, 80), 'left90': (1600, 0), 'rotate180': (1400, 2)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["right90", 80, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 92, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 13, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 13, null]);
    }
    {
      final t = {'normal': (1800, 13), 'right90': (2000, 4), 'left90': (2400, 92), 'rotate180': (2030, 5)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 13, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 30, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 30, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('normal', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 30, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 70, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 70, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('right90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 70, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 70, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 70, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('left90', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["left90", 70, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => null, sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 30, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["right90", "left90"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 30, null]);
    }
    {
      final t = {'normal': (2000, 30), 'right90': (1900, 3), 'left90': (2100, 70), 'rotate180': (1800, 2)};
      final r = imaging.findOrientation<int>('rotate180', (q) => (t[q]!.$2, t[q]!.$1), hint: () => ["normal", "rotate180"], sense: (v) => v ?? 0);
    expect([r.$1, r.$2, r.$3], ["normal", 30, null]);
    }
  });
  test('sayfa denetimi ve kamera ayarı cümleleri', () {
    expect(reviewQualityText(2, valid: 12, damaged: 9, blurry: 0, issues: {"cut_right": 2, "cut_left": 2, "tilt_rising": 9}, fast: false), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 9, 0, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 9, blurry: 0, issues: {"cut_right": 2, "cut_left": 2, "tilt_rising": 9}, fast: true), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 9, 0, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 3, blurry: 0, issues: <String, int>{}, fast: false), "İkinci sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 3, 0, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 3, blurry: 0, issues: <String, int>{}, fast: true), "İkinci sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 3, 0, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 9, blurry: 6, issues: <String, int>{}, fast: false), "İkinci sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 9, 6, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 9, blurry: 6, issues: <String, int>{}, fast: true), "İkinci sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewText(3, 9, 6, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 2, issues: <String, int>{}, fast: false), "İkinci sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 3, 2, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 2, issues: <String, int>{}, fast: true), "İkinci sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewText(3, 3, 2, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 0, issues: {"tilt_rising": 1, "focus": 1, "overflow": 1, "damaged": 2}, fast: false), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 0, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 0, issues: {"tilt_rising": 1, "focus": 1, "overflow": 1, "damaged": 2}, fast: true), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Kamerayı daha yavaş kaydırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 0, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 6, issues: {"no_text": 2, "cut_left": 2, "overflow": 5}, fast: false), "İkinci sayfa okunamadı. Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 6, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 6, issues: {"no_text": 2, "cut_left": 2, "overflow": 5}, fast: true), "İkinci sayfa okunamadı. Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 6, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 9, blurry: 2, issues: <String, int>{}, fast: false), "İkinci sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 9, 2, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 9, blurry: 2, issues: <String, int>{}, fast: true), "İkinci sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewText(3, 9, 2, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 0, blurry: 6, issues: {"cut_right": 5, "motion": 2, "glare": 5}, fast: false), "İkinci sayfa okunamadı. Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 6, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 0, blurry: 6, issues: {"cut_right": 5, "motion": 2, "glare": 5}, fast: true), "İkinci sayfa okunamadı. Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 6, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 2, issues: <String, int>{}, fast: false), "İkinci sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 2, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 2, issues: <String, int>{}, fast: true), "İkinci sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewText(3, 0, 2, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 3, blurry: 6, issues: {"motion": 2, "damaged": 2, "tilt_rising": 1}, fast: false), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Ayrıca bazı karelerde hareket bulanıklığı var. Kamerayı her yerde bir iki saniye sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 6, fast: false), "Üçüncü sayfa okunamadı: bulanıklık ve blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 3, blurry: 6, issues: {"motion": 2, "damaged": 2, "tilt_rising": 1}, fast: true), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Ayrıca bazı karelerde hareket bulanıklığı var. Kamerayı daha yavaş kaydırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 6, fast: true), "Üçüncü sayfa okunamadı: bulanıklık ve blok bozulmaları var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 3, blurry: 2, issues: {"small": 2, "motion": 5, "overflow": 5}, fast: false), "İkinci sayfa okunamadı. Kamera hareket ederken görüntü bulanık çıkıyor. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 2, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 3, blurry: 2, issues: {"small": 2, "motion": 5, "overflow": 5}, fast: true), "İkinci sayfa okunamadı. Kamera hareket ederken görüntü bulanık çıkıyor. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 2, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 0, issues: <String, int>{}, fast: false), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 0, fast: false), "Üçüncü sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 0, issues: <String, int>{}, fast: true), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 0, fast: true), "Üçüncü sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 0, blurry: 2, issues: {"tilt_falling": 1}, fast: false), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 2, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 0, blurry: 2, issues: {"tilt_falling": 1}, fast: true), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 2, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 2, issues: {"focus": 2, "tilt_rising": 9, "cut_right": 2}, fast: false), "İkinci sayfa okunamadı. Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 2, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 2, issues: {"focus": 2, "tilt_rising": 9, "cut_right": 2}, fast: true), "İkinci sayfa okunamadı. Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 2, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 0, issues: {"motion": 2, "small": 1, "tilt_rising": 5}, fast: false), "İkinci sayfa okunamadı. Kamera hareket ederken görüntü bulanık çıkıyor. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 0, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 0, issues: {"motion": 2, "small": 1, "tilt_rising": 5}, fast: true), "İkinci sayfa okunamadı. Kamera hareket ederken görüntü bulanık çıkıyor. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 0, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 9, blurry: 6, issues: {"focus": 9}, fast: false), "İkinci sayfa okunamadı. Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 6, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 9, blurry: 6, issues: {"focus": 9}, fast: true), "İkinci sayfa okunamadı. Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 6, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 0, blurry: 0, issues: <String, int>{}, fast: false), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 0, fast: false), "Üçüncü sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 0, blurry: 0, issues: <String, int>{}, fast: true), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 0, fast: true), "Üçüncü sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 0, blurry: 0, issues: {"glare": 5, "damaged": 5, "overflow": 9}, fast: false), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 0, fast: false), "Üçüncü sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 0, blurry: 0, issues: {"glare": 5, "damaged": 5, "overflow": 9}, fast: true), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 0, fast: true), "Üçüncü sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 2, issues: {"overflow": 2}, fast: false), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 9, 2, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 2, issues: {"overflow": 2}, fast: true), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 9, 2, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 2, issues: {"overflow": 2, "cut_left": 9}, fast: false), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 2, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 2, issues: {"overflow": 2, "cut_left": 9}, fast: true), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 2, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 6, issues: {"tilt_rising": 2}, fast: false), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 6, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 6, issues: {"tilt_rising": 2}, fast: true), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 6, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 6, issues: {"tilt_falling": 2}, fast: false), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 9, 6, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 6, issues: {"tilt_falling": 2}, fast: true), "İkinci sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 9, 6, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 0, blurry: 6, issues: {"too_close": 1, "tilt_rising": 9, "small": 1, "cut_left": 1}, fast: false), "İkinci sayfa okunamadı. Yazı net değil; kamera sayfaya çok yakın. Ayrıca bazı karelerde yazı çok küçük. Kamerayı sayfadan biraz uzaklaştırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 6, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 0, blurry: 6, issues: {"too_close": 1, "tilt_rising": 9, "small": 1, "cut_left": 1}, fast: true), "İkinci sayfa okunamadı. Yazı net değil; kamera sayfaya çok yakın. Ayrıca bazı karelerde yazı çok küçük. Kamerayı sayfadan biraz uzaklaştırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 6, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 2, issues: {"too_close": 5, "small": 9}, fast: false), "İkinci sayfa okunamadı. Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 2, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 2, issues: {"too_close": 5, "small": 9}, fast: true), "İkinci sayfa okunamadı. Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 2, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 0, issues: {"focus": 9, "motion": 1, "tilt_falling": 5, "too_close": 2}, fast: false), "İkinci sayfa okunamadı. Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 0, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 0, issues: {"focus": 9, "motion": 1, "tilt_falling": 5, "too_close": 2}, fast: true), "İkinci sayfa okunamadı. Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 0, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 3, blurry: 2, issues: <String, int>{}, fast: false), "İkinci sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 3, 2, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 3, blurry: 2, issues: <String, int>{}, fast: true), "İkinci sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewText(3, 3, 2, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 3, blurry: 2, issues: {"damaged": 1}, fast: false), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 2, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 3, blurry: 2, issues: {"damaged": 1}, fast: true), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Kamerayı daha yavaş kaydırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 2, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 0, issues: {"overflow": 2, "focus": 9, "motion": 5, "no_text": 2}, fast: false), "İkinci sayfa okunamadı. Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 0, fast: false), "Üçüncü sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 0, issues: {"overflow": 2, "focus": 9, "motion": 5, "no_text": 2}, fast: true), "İkinci sayfa okunamadı. Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 0, fast: true), "Üçüncü sayfa okunamadı: yeterli görüntü gelmedi. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 2, issues: {"no_text": 1, "glare": 1, "damaged": 9}, fast: false), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 2, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 2, issues: {"no_text": 1, "glare": 1, "damaged": 9}, fast: true), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Kamerayı daha yavaş kaydırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 2, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 6, issues: {"focus": 1, "motion": 9}, fast: false), "İkinci sayfa okunamadı. Kamera hareket ederken görüntü bulanık çıkıyor. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 6, fast: false), "Üçüncü sayfa okunamadı: bulanıklık ve blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 6, issues: {"focus": 1, "motion": 9}, fast: true), "İkinci sayfa okunamadı. Kamera hareket ederken görüntü bulanık çıkıyor. Kamerayı daha yavaş kaydırın, her yerde kısa bir an durun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 6, fast: true), "Üçüncü sayfa okunamadı: bulanıklık ve blok bozulmaları var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 9, blurry: 6, issues: <String, int>{}, fast: false), "İkinci sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 9, 6, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 9, blurry: 6, issues: <String, int>{}, fast: true), "İkinci sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewText(3, 9, 6, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 2, issues: {"no_text": 5}, fast: false), "İkinci sayfa okunamadı. Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 2, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 2, damaged: 9, blurry: 2, issues: {"no_text": 5}, fast: true), "İkinci sayfa okunamadı. Kadrajda yazı görünmüyor. Kamerayı sayfaya doğrultun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 2, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 2, issues: <String, int>{}, fast: false), "İkinci sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewText(3, 0, 2, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 2, issues: <String, int>{}, fast: true), "İkinci sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewText(3, 0, 2, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 2, issues: {"damaged": 1, "overflow": 1, "small": 1, "tilt_rising": 1}, fast: false), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Ayrıca bazı karelerde yazı çok küçük. Kamerayı her yerde bir iki saniye sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 2, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 2, issues: {"damaged": 1, "overflow": 1, "small": 1, "tilt_rising": 1}, fast: true), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Ayrıca bazı karelerde yazı çok küçük. Kamerayı daha yavaş kaydırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 2, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 6, issues: {"tilt_falling": 9, "no_text": 9, "small": 9}, fast: false), "İkinci sayfa okunamadı. Kadrajda yazı görünmüyor. Ayrıca bazı karelerde yazı çok küçük. Kamerayı sayfaya doğrultun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 6, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 6, issues: {"tilt_falling": 9, "no_text": 9, "small": 9}, fast: true), "İkinci sayfa okunamadı. Kadrajda yazı görünmüyor. Ayrıca bazı karelerde yazı çok küçük. Kamerayı sayfaya doğrultun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 6, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 9, blurry: 6, issues: {"damaged": 9, "glare": 1, "overflow": 2, "motion": 1}, fast: false), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Kamerayı her yerde bir iki saniye sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 6, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 9, blurry: 6, issues: {"damaged": 9, "glare": 1, "overflow": 2, "motion": 1}, fast: true), "İkinci sayfa okunamadı. Görüntüde blok bozulmaları var. Kamerayı daha yavaş kaydırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 9, 6, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları ve bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 2, issues: {"glare": 5, "damaged": 2, "no_text": 2}, fast: false), "İkinci sayfa okunamadı. Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 2, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 0, blurry: 2, issues: {"glare": 5, "damaged": 2, "no_text": 2}, fast: true), "İkinci sayfa okunamadı. Sayfada ışık parlaması var. Kameranın ya da sayfanın açısını biraz değiştirin. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 2, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 0, issues: {"cut_left": 9, "too_close": 5, "no_text": 2}, fast: false), "İkinci sayfa okunamadı. Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 0, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 0, issues: {"cut_left": 9, "too_close": 5, "no_text": 2}, fast: true), "İkinci sayfa okunamadı. Yazı net değil; kamera sayfaya çok yakın. Kamerayı sayfadan biraz uzaklaştırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 0, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 0, issues: {"small": 2}, fast: false), "İkinci sayfa okunamadı. Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 0, fast: false), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 12, damaged: 3, blurry: 0, issues: {"small": 2}, fast: true), "İkinci sayfa okunamadı. Yazı çok küçük görünüyor; kamera sayfadan uzak. Kamerayı sayfaya biraz yaklaştırın. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 3, 0, fast: true), "Üçüncü sayfa okunamadı: blok bozulmaları var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 6, issues: {"focus": 9}, fast: false), "İkinci sayfa okunamadı. Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 6, fast: false), "Üçüncü sayfa okunamadı: bulanıklık var. Bu sayfayı yeniden, yavaşça tarayın.");
    expect(reviewQualityText(2, valid: 5, damaged: 0, blurry: 6, issues: {"focus": 9}, fast: true), "İkinci sayfa okunamadı. Kamera dururken de yazı net değil. Kamera ile sayfa arasındaki mesafeyi biraz değiştirip sabit tutun. Bu sayfayı yeniden tarayın.");
    expect(reviewText(3, 0, 6, fast: true), "Üçüncü sayfa okunamadı: bulanıklık var; kamera hızlı kaydırıldı. Bu sayfayı yeniden, daha yavaş tarayın.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: false, hint: null, fault: null), "Birinci sayfa tamam. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: false, hint: null, fault: "focus"), "Birinci sayfa tamam. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: false, hint: "cut_left", fault: null), "Birinci sayfa tamam. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: false, hint: "cut_left", fault: "focus"), "Birinci sayfa tamam. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: false, hint: "tilt_rising", fault: null), "Birinci sayfa tamam. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: false, hint: "tilt_rising", fault: "focus"), "Birinci sayfa tamam. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: true, hint: null, fault: null), "Birinci sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: true, hint: null, fault: "focus"), "Birinci sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: true, hint: "cut_left", fault: null), "Birinci sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: true, hint: "cut_left", fault: "focus"), "Birinci sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: true, hint: "tilt_rising", fault: null), "Birinci sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: const <int>[], barelyMoved: true, hint: "tilt_rising", fault: "focus"), "Birinci sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: false, hint: null, fault: null), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: false, hint: null, fault: "focus"), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: false, hint: "cut_left", fault: null), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: false, hint: "cut_left", fault: "focus"), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: false, hint: "tilt_rising", fault: null), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: false, hint: "tilt_rising", fault: "focus"), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: true, hint: null, fault: null), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: true, hint: null, fault: "focus"), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: true, hint: "cut_left", fault: null), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: true, hint: "cut_left", fault: "focus"), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: true, hint: "tilt_rising", fault: null), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: true, seen: [1, 2, 3], barelyMoved: true, hint: "tilt_rising", fault: "focus"), "Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: false, hint: null, fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: false, hint: null, fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: false, hint: "cut_left", fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: false, hint: "cut_left", fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: false, hint: "tilt_rising", fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: false, hint: "tilt_rising", fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: true, hint: null, fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: true, hint: null, fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: true, hint: "cut_left", fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: true, hint: "cut_left", fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: true, hint: "tilt_rising", fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: const <int>[], barelyMoved: true, hint: "tilt_rising", fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: false, hint: null, fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: false, hint: null, fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: false, hint: "cut_left", fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: false, hint: "cut_left", fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: false, hint: "tilt_rising", fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: false, hint: "tilt_rising", fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: true, hint: null, fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: true, hint: null, fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: true, hint: "cut_left", fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: true, hint: "cut_left", fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: true, hint: "tilt_rising", fault: null), "Birinci sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(1, good: false, seen: [1, 2, 3], barelyMoved: true, hint: "tilt_rising", fault: "focus"), "Birinci sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: false, hint: null, fault: null), "Dördüncü sayfa tamam. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: false, hint: null, fault: "focus"), "Dördüncü sayfa tamam. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: false, hint: "cut_left", fault: null), "Dördüncü sayfa tamam. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: false, hint: "cut_left", fault: "focus"), "Dördüncü sayfa tamam. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: false, hint: "tilt_rising", fault: null), "Dördüncü sayfa tamam. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: false, hint: "tilt_rising", fault: "focus"), "Dördüncü sayfa tamam. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: true, hint: null, fault: null), "Dördüncü sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: true, hint: null, fault: "focus"), "Dördüncü sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: true, hint: "cut_left", fault: null), "Dördüncü sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: true, hint: "cut_left", fault: "focus"), "Dördüncü sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: true, hint: "tilt_rising", fault: null), "Dördüncü sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: const <int>[], barelyMoved: true, hint: "tilt_rising", fault: "focus"), "Dördüncü sayfa tamam. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: false, hint: null, fault: null), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: false, hint: null, fault: "focus"), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: false, hint: "cut_left", fault: null), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: false, hint: "cut_left", fault: "focus"), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: false, hint: "tilt_rising", fault: null), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: false, hint: "tilt_rising", fault: "focus"), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: true, hint: null, fault: null), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: true, hint: null, fault: "focus"), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: true, hint: "cut_left", fault: null), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: true, hint: "cut_left", fault: "focus"), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Yazı sol kenarda kesiliyor. Kamerayı biraz sola kaydırın. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: true, hint: "tilt_rising", fault: null), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: true, seen: [1, 2, 3], barelyMoved: true, hint: "tilt_rising", fault: "focus"), "Dördüncü sayfa tamam. Görülen sorular: 1, 2 ve 3. Kamera az kaydırıldı; sayfanın tamamı görünmemiş olabilir. Sayfa eğik görünüyor: satırlar sağa doğru yükseliyor. Kamerayı saat yönünün tersine biraz çevirin. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: false, hint: null, fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: false, hint: null, fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: false, hint: "cut_left", fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: false, hint: "cut_left", fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: false, hint: "tilt_rising", fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: false, hint: "tilt_rising", fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: true, hint: null, fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: true, hint: null, fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: true, hint: "cut_left", fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: true, hint: "cut_left", fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: true, hint: "tilt_rising", fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: const <int>[], barelyMoved: true, hint: "tilt_rising", fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: false, hint: null, fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: false, hint: null, fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: false, hint: "cut_left", fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: false, hint: "cut_left", fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: false, hint: "tilt_rising", fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: false, hint: "tilt_rising", fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: true, hint: null, fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: true, hint: null, fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: true, hint: "cut_left", fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: true, hint: "cut_left", fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: true, hint: "tilt_rising", fault: null), "Dördüncü sayfa yine zayıf; eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(nextPageText(4, good: false, seen: [1, 2, 3], barelyMoved: true, hint: "tilt_rising", fault: "focus"), "Dördüncü sayfa yine zayıf (netlik sorunu); eldeki görüntüler gönderilecek. Sonraki sayfaya geçin.");
    expect(isRough(0, 0, 0, 0), false);
    expect(isRough(0, 0, 0, 2), false);
    expect(isRough(0, 0, 0, 4), false);
    expect(isRough(0, 0, 1, 0), false);
    expect(isRough(0, 0, 1, 2), false);
    expect(isRough(0, 0, 1, 4), false);
    expect(isRough(0, 2, 0, 0), false);
    expect(isRough(0, 2, 0, 2), false);
    expect(isRough(0, 2, 0, 4), false);
    expect(isRough(0, 2, 1, 0), false);
    expect(isRough(0, 2, 1, 2), false);
    expect(isRough(0, 2, 1, 4), false);
    expect(isRough(0, 5, 0, 0), false);
    expect(isRough(0, 5, 0, 2), false);
    expect(isRough(0, 5, 0, 4), false);
    expect(isRough(0, 5, 1, 0), false);
    expect(isRough(0, 5, 1, 2), false);
    expect(isRough(0, 5, 1, 4), false);
    expect(isRough(3, 0, 0, 0), false);
    expect(isRough(3, 0, 0, 2), false);
    expect(isRough(3, 0, 0, 4), false);
    expect(isRough(3, 0, 1, 0), false);
    expect(isRough(3, 0, 1, 2), false);
    expect(isRough(3, 0, 1, 4), false);
    expect(isRough(3, 2, 0, 0), false);
    expect(isRough(3, 2, 0, 2), false);
    expect(isRough(3, 2, 0, 4), false);
    expect(isRough(3, 2, 1, 0), false);
    expect(isRough(3, 2, 1, 2), false);
    expect(isRough(3, 2, 1, 4), false);
    expect(isRough(3, 5, 0, 0), true);
    expect(isRough(3, 5, 0, 2), true);
    expect(isRough(3, 5, 0, 4), true);
    expect(isRough(3, 5, 1, 0), true);
    expect(isRough(3, 5, 1, 2), true);
    expect(isRough(3, 5, 1, 4), true);
    expect(isRough(6, 0, 0, 0), false);
    expect(isRough(6, 0, 0, 2), false);
    expect(isRough(6, 0, 0, 4), false);
    expect(isRough(6, 0, 1, 0), false);
    expect(isRough(6, 0, 1, 2), false);
    expect(isRough(6, 0, 1, 4), false);
    expect(isRough(6, 2, 0, 0), false);
    expect(isRough(6, 2, 0, 2), true);
    expect(isRough(6, 2, 0, 4), true);
    expect(isRough(6, 2, 1, 0), false);
    expect(isRough(6, 2, 1, 2), false);
    expect(isRough(6, 2, 1, 4), true);
    expect(isRough(6, 5, 0, 0), false);
    expect(isRough(6, 5, 0, 2), true);
    expect(isRough(6, 5, 0, 4), true);
    expect(isRough(6, 5, 1, 0), false);
    expect(isRough(6, 5, 1, 2), true);
    expect(isRough(6, 5, 1, 4), true);
    expect(roughText(false), "Görüntüde blok bozulmaları var; kamerayı her yerde bir iki saniye sabit tutun.");
    expect(roughText(true), "Görüntüde blok bozulmaları var; kamerayı daha yavaş kaydırın.");
    expect(pageNote(<int>[], <int>[], auto: false), "");
    expect(pageNote(<int>[], <int>[], auto: true), "");
    expect(pageNote(<int>[], [4], auto: false), "");
    expect(pageNote(<int>[], [4], auto: true), "");
    expect(pageNote(<int>[], [1, 3], auto: false), "");
    expect(pageNote(<int>[], [1, 3], auto: true), "");
    expect(pageNote(<int>[], [1, 3, 4, 5], auto: false), "");
    expect(pageNote(<int>[], [1, 3, 4, 5], auto: true), "");
    expect(pageNote([1, 2, 4, 5, 8], <int>[], auto: false), "Soru 3, 6 ve 7 cevaplanamadı. İsterseniz yeniden tarayın.");
    expect(pageNote([1, 2, 4, 5, 8], <int>[], auto: true), "");
    expect(pageNote([1, 2, 4, 5, 8], [4], auto: false), "Soru 3, 6 ve 7 cevaplanamadı. İsterseniz yeniden tarayın. Taramada tam görünmeyen soru: 4. Cevabı kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 2, 4, 5, 8], [4], auto: true), "Taramada tam görünmeyen soru: 4. Cevabı kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 2, 4, 5, 8], [1, 3], auto: false), "Soru 3, 6 ve 7 cevaplanamadı. İsterseniz yeniden tarayın. Taramada tam görünmeyen soru: 1. Cevabı kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 2, 4, 5, 8], [1, 3], auto: true), "Taramada tam görünmeyen soru: 1. Cevabı kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 2, 4, 5, 8], [1, 3, 4, 5], auto: false), "Soru 3, 6 ve 7 cevaplanamadı. İsterseniz yeniden tarayın. Taramada tam görünmeyen sorular: 1, 4 ve 5. Cevapları kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 2, 4, 5, 8], [1, 3, 4, 5], auto: true), "Taramada tam görünmeyen sorular: 1, 4 ve 5. Cevapları kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29], <int>[], auto: false), "Aradaki birkaç soru cevaplanamadı. İsterseniz o sayfayı yeniden tarayın.");
    expect(pageNote([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29], <int>[], auto: true), "");
    expect(pageNote([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29], [4], auto: false), "Aradaki birkaç soru cevaplanamadı. İsterseniz o sayfayı yeniden tarayın.");
    expect(pageNote([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29], [4], auto: true), "");
    expect(pageNote([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29], [1, 3], auto: false), "Aradaki birkaç soru cevaplanamadı. İsterseniz o sayfayı yeniden tarayın. Taramada tam görünmeyen sorular: 1 ve 3. Cevapları kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29], [1, 3], auto: true), "Taramada tam görünmeyen sorular: 1 ve 3. Cevapları kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29], [1, 3, 4, 5], auto: false), "Aradaki birkaç soru cevaplanamadı. İsterseniz o sayfayı yeniden tarayın. Taramada tam görünmeyen sorular: 1, 3 ve 5. Cevapları kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29], [1, 3, 4, 5], auto: true), "Taramada tam görünmeyen sorular: 1, 3 ve 5. Cevapları kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 3], <int>[], auto: false), "Soru 2 cevaplanamadı. İsterseniz yeniden tarayın.");
    expect(pageNote([1, 3], <int>[], auto: true), "");
    expect(pageNote([1, 3], [4], auto: false), "Soru 2 cevaplanamadı. İsterseniz yeniden tarayın.");
    expect(pageNote([1, 3], [4], auto: true), "");
    expect(pageNote([1, 3], [1, 3], auto: false), "Soru 2 cevaplanamadı. İsterseniz yeniden tarayın. Taramada tam görünmeyen sorular: 1 ve 3. Cevapları kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 3], [1, 3], auto: true), "Taramada tam görünmeyen sorular: 1 ve 3. Cevapları kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 3], [1, 3, 4, 5], auto: false), "Soru 2 cevaplanamadı. İsterseniz yeniden tarayın. Taramada tam görünmeyen sorular: 1 ve 3. Cevapları kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(pageNote([1, 3], [1, 3, 4, 5], auto: true), "Taramada tam görünmeyen sorular: 1 ve 3. Cevapları kesin olmayabilir; isterseniz yeniden tarayın.");
    expect(cameraFrame(false, 'normal', already: false), "Kadraj yatay yapıldı. Görüntü yönü normal.");
    expect(cameraFrame(false, 'normal', already: true), "Kadraj zaten yatay.");
    expect(cameraFrame(true, 'normal', already: false), "Kadraj dikey yapıldı. Görüntü yönü normal.");
    expect(cameraFrame(true, 'normal', already: true), "Kadraj zaten dikey.");
    expect(cameraOrientation('normal', already: false), "Görüntü yönü normal yapıldı.");
    expect(cameraOrientation('normal', already: true), "Görüntü yönü zaten normal.");
    expect(cameraFrame(false, 'right90', already: false), "Kadraj yatay yapıldı. Görüntü yönü doksan derece sağa.");
    expect(cameraFrame(false, 'right90', already: true), "Kadraj zaten yatay.");
    expect(cameraFrame(true, 'right90', already: false), "Kadraj dikey yapıldı. Görüntü yönü doksan derece sağa.");
    expect(cameraFrame(true, 'right90', already: true), "Kadraj zaten dikey.");
    expect(cameraOrientation('right90', already: false), "Görüntü yönü doksan derece sağa yapıldı.");
    expect(cameraOrientation('right90', already: true), "Görüntü yönü zaten doksan derece sağa.");
    expect(cameraFrame(false, 'left90', already: false), "Kadraj yatay yapıldı. Görüntü yönü doksan derece sola.");
    expect(cameraFrame(false, 'left90', already: true), "Kadraj zaten yatay.");
    expect(cameraFrame(true, 'left90', already: false), "Kadraj dikey yapıldı. Görüntü yönü doksan derece sola.");
    expect(cameraFrame(true, 'left90', already: true), "Kadraj zaten dikey.");
    expect(cameraOrientation('left90', already: false), "Görüntü yönü doksan derece sola yapıldı.");
    expect(cameraOrientation('left90', already: true), "Görüntü yönü zaten doksan derece sola.");
    expect(cameraFrame(false, 'rotate180', already: false), "Kadraj yatay yapıldı. Görüntü yönü yüz seksen derece, ters.");
    expect(cameraFrame(false, 'rotate180', already: true), "Kadraj zaten yatay.");
    expect(cameraFrame(true, 'rotate180', already: false), "Kadraj dikey yapıldı. Görüntü yönü yüz seksen derece, ters.");
    expect(cameraFrame(true, 'rotate180', already: true), "Kadraj zaten dikey.");
    expect(cameraOrientation('rotate180', already: false), "Görüntü yönü yüz seksen derece, ters yapıldı.");
    expect(cameraOrientation('rotate180', already: true), "Görüntü yönü zaten yüz seksen derece, ters.");
    expect(cameraOrientationRefused(false), "Yatay kadrajda görüntü yalnızca normal ya da yüz seksen derece olabilir. Sağa ya da sola çevirmek için önce kadrajı dikey yapın.");
    expect(cameraOrientationRefused(true), "Dikey kadrajda görüntü yalnızca doksan derece sağa ya da sola çevrilebilir.");
    expect(cameraEnhancement(0, already: false), "Fotoğraf iyileştirme kapatıldı.");
    expect(cameraEnhancement(0, already: true), "Fotoğraf iyileştirme zaten kapalı.");
    expect(cameraEnhancement(1, already: false), "Fotoğraf iyileştirme hafif yapıldı.");
    expect(cameraEnhancement(1, already: true), "Fotoğraf iyileştirme zaten hafif.");
    expect(cameraEnhancement(2, already: false), "Fotoğraf iyileştirme güçlü yapıldı.");
    expect(cameraEnhancement(2, already: true), "Fotoğraf iyileştirme zaten güçlü.");
    expect(cameraVideoSend(true, already: true), "Video zaten Gemini'ye gönderiliyor.");
    expect(cameraVideoSend(true, already: false), "Video Gemini'ye de gönderilecek.");
    expect(cameraVideoSend(false, already: true), "Video zaten Gemini'ye gönderilmiyor.");
    expect(cameraVideoSend(false, already: false), "Video Gemini'ye gönderilmeyecek; yalnız fotoğraf gider.");
    expect(cameraVideoSeconds(3, clamped: true, already: true), "Soru videosu zaten sayfa başına 3 saniye.");
    expect(cameraVideoSeconds(3, clamped: true, already: false), "Süre 3 ile 15 saniye arasında olabilir. Soru videosu sayfa başına 3 saniye yapıldı.");
    expect(cameraVideoSeconds(3, clamped: false, already: true), "Soru videosu zaten sayfa başına 3 saniye.");
    expect(cameraVideoSeconds(3, clamped: false, already: false), "Soru videosu sayfa başına 3 saniye yapıldı.");
    expect(cameraVideoSeconds(8, clamped: true, already: true), "Soru videosu zaten sayfa başına 8 saniye.");
    expect(cameraVideoSeconds(8, clamped: true, already: false), "Süre 3 ile 15 saniye arasında olabilir. Soru videosu sayfa başına 8 saniye yapıldı.");
    expect(cameraVideoSeconds(8, clamped: false, already: true), "Soru videosu zaten sayfa başına 8 saniye.");
    expect(cameraVideoSeconds(8, clamped: false, already: false), "Soru videosu sayfa başına 8 saniye yapıldı.");
    expect(cameraVideoSeconds(15, clamped: true, already: true), "Soru videosu zaten sayfa başına 15 saniye.");
    expect(cameraVideoSeconds(15, clamped: true, already: false), "Süre 3 ile 15 saniye arasında olabilir. Soru videosu sayfa başına 15 saniye yapıldı.");
    expect(cameraVideoSeconds(15, clamped: false, already: true), "Soru videosu zaten sayfa başına 15 saniye.");
    expect(cameraVideoSeconds(15, clamped: false, already: false), "Soru videosu sayfa başına 15 saniye yapıldı.");
    expect(trialIntro(10), "Deneme çekimi başlıyor: 10 saniye. Hiçbir şey Gemini'ye gönderilmeyecek. Sayfaları gerçek çekimdeki gibi gösterin.");
    expect(trialIntro(60), "Deneme çekimi başlıyor: 60 saniye. Hiçbir şey Gemini'ye gönderilmeyecek. Sayfaları gerçek çekimdeki gibi gösterin.");
    expect(trialIntro(120), "Deneme çekimi başlıyor: 120 saniye. Hiçbir şey Gemini'ye gönderilmeyecek. Sayfaları gerçek çekimdeki gibi gösterin.");
    expect(trialDone("", place: "telefonda kayıt klasöründeki"), "Deneme bitti. Yazı yeterince okundu; bu kadrajla çekim yapılabilir. Video, PDF ve rapor telefonda kayıt klasöründeki Deneme klasörüne yazıldı.");
    expect(trialDone("", place: "bilgisayarda kayıt klasöründeki"), "Deneme bitti. Yazı yeterince okundu; bu kadrajla çekim yapılabilir. Video, PDF ve rapor bilgisayarda kayıt klasöründeki Deneme klasörüne yazıldı.");
    expect(trialDone("Yazı kadraja sığmıyor, iki yandan taşıyor. Kamerayı sayfadan biraz uzaklaştırın.", place: "telefonda kayıt klasöründeki"), "Deneme bitti. Yazı kadraja sığmıyor, iki yandan taşıyor. Kamerayı sayfadan biraz uzaklaştırın. Video, PDF ve rapor telefonda kayıt klasöründeki Deneme klasörüne yazıldı.");
    expect(trialDone("Yazı kadraja sığmıyor, iki yandan taşıyor. Kamerayı sayfadan biraz uzaklaştırın.", place: "bilgisayarda kayıt klasöründeki"), "Deneme bitti. Yazı kadraja sığmıyor, iki yandan taşıyor. Kamerayı sayfadan biraz uzaklaştırın. Video, PDF ve rapor bilgisayarda kayıt klasöründeki Deneme klasörüne yazıldı.");
    expect(trialDone(''), "Deneme bitti. Yazı yeterince okundu; bu kadrajla çekim yapılabilir. Video, PDF ve rapor telefonda kayıt klasöründeki Deneme klasörüne yazıldı.");
    expect(saySlowDown, "Görüntüde blok bozulmaları var; kamerayı daha yavaş kaydırın.");
    expect(sayHoldStill, "Görüntüde blok bozulmaları var; kamerayı her yerde bir iki saniye sabit tutun.");
    expect(slowDownEvery, 20);
    expect(earlyFinishAfter, 20);
    expect(minRoughFrames, 8);
    expect(roughShare, 0.5);
    expect(sayManyMissing, "Aradaki birkaç soru cevaplanamadı. İsterseniz o sayfayı yeniden tarayın.");
    expect(maxListedMissing, 6);
  });
}
