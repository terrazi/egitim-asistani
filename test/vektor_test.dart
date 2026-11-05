import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:egitim_asistani/rag/index_store.dart';
import 'package:flutter_test/flutter_test.dart';

Float32List _unit(math.Random r, int d) {
  final v = Float32List(d);
  var n = 0.0;
  for (var i = 0; i < d; i++) {
    v[i] = r.nextDouble() * 2 - 1;
    n += v[i] * v[i];
  }
  n = math.sqrt(n);
  for (var i = 0; i < d; i++) {
    v[i] /= n;
  }
  return v;
}

void main() {
  test('8 bitlik bellek vektörleri tam hassasiyetle aynı sıralamayı verir', () {
    final dir = Directory.systemTemp.createTempSync('vektor');
    final store = IndexStore.open('${dir.path}/d.db');
    final r = math.Random(7);
    const d = 256, n = 600;
    final vecs = [for (var i = 0; i < n; i++) _unit(r, d)];
    final id = store.addDocument('Kitap', 'x.pdf');
    store.addChunks(id, [
      for (var i = 0; i < n; i++) (page: 1, heading: '', text: 'parça $i', vector: vecs[i]),
    ]);
    var sameTop = 0, overlap = 0;
    for (var t = 0; t < 30; t++) {
      // Sorgu: bir parçaya yakın gürültülü vektör
      final base = vecs[r.nextInt(n)];
      final noise = _unit(r, d);
      final q = Float32List(d);
      for (var i = 0; i < d; i++) {
        q[i] = base[i] * 0.8 + noise[i] * 0.2;
      }
      final exact = [
        for (var i = 0; i < n; i++)
          (i: i, s: [for (var j = 0; j < d; j++) vecs[i][j] * q[j]].reduce((a, b) => a + b)),
      ]..sort((a, b) => b.s.compareTo(a.s));
      final got = store.vectorSearch(q, limit: 5);
      final chunkIds = store.allChunks().map((c) => c.id).toList();
      final exactIds = exact.take(5).map((e) => chunkIds[e.i]).toSet();
      if (got.first.id == chunkIds[exact.first.i]) sameTop++;
      overlap += got.map((g) => g.id).where(exactIds.contains).length;
      expect((got.first.score - exact.first.s).abs(), lessThan(0.02));
    }
    expect(sameTop, 30);
    expect(overlap, greaterThanOrEqualTo(140)); // 150 içinden
    store.dispose();
    dir.deleteSync(recursive: true);
  });
}
