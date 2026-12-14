import 'dart:math' as math;
import 'dart:typed_data';

import '../core/turkish_text.dart';

/// Anlam modeli şimdi açılmadı (küçük bellekli telefonda dil modeli bellekte, bellek az). Arama kelime eşleşmesiyle yapılır;
/// kitap parçalarının vektörü sonra hesaplanır (parça "bekleyen" kalır, boş vektörle kalıcı olarak kaydedilmez).
class EmbedderDeferred implements Exception {
  const EmbedderDeferred();

  @override
  String toString() => 'Anlam modeli şimdi açılmadı (bellek az); sonra yeniden denenecek.';
}

/// Metni vektöre çeviren motor.
abstract class Embedder {
  /// Kimlik: indeks bu kimlikle oluşturulur; motor değişirse yeniden indekslenir.
  String get id;
  int get dim;

  Future<Float32List> embedDocument({required String title, required String text});
  Future<Float32List> embedQuery(String query);

  /// Bu motor için "güçlü eşleşme" kosinüs eşiği.
  double get strongMatchThreshold;
}

/// Model gerektirmeyen, çok hafif vektörleyici: katlanmış kelime köklerinin
/// karakter 3'lülerini karma (hash) ile vektöre çevirir. Anlamı değil yazım
/// benzerliğini yakalar; FTS5 tam metin aramasını tamamlar ve konuşma
/// tanımadaki küçük yazım hatalarına dayanıklıdır. Ek indirme yoktur,
/// telefonu ısıtmaz.
///
/// İleride anlam benzerliği için EmbeddingGemma gibi bir model bu arayüzle
/// eklenebilir (kimlik değişince uygulama yeniden indeksleme ister).
class HashingEmbedder implements Embedder {
  HashingEmbedder({this.dim = 512});

  @override
  final int dim;

  @override
  String get id => 'hashing-$dim';

  @override
  double get strongMatchThreshold => 0.30;

  @override
  Future<Float32List> embedDocument({required String title, required String text}) async =>
      embedSync('$title $text');

  @override
  Future<Float32List> embedQuery(String query) async => embedSync(query);

  Float32List embedSync(String s) {
    final v = Float32List(dim);
    for (final tok in trContentTokens(s)) {
      final stem = trStem(tok);
      final padded = '#$stem#';
      for (var i = 0; i + 3 <= padded.length; i++) {
        final h = _fnv1a(padded.substring(i, i + 3));
        final idx = h % dim;
        v[idx] += ((h >> 16) & 1) == 0 ? 1.0 : -1.0;
      }
    }
    var norm = 0.0;
    for (final x in v) {
      norm += x * x;
    }
    norm = math.sqrt(norm);
    if (norm > 0) {
      for (var i = 0; i < dim; i++) {
        v[i] = v[i] / norm;
      }
    }
    return v;
  }

  static int _fnv1a(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xffffffff;
    }
    return h;
  }
}

/// Çalışırken değiştirilebilen vektörleyici: model paketi kurulunca
/// karma vektörleyiciden EmbeddingGemma'ya geçilir. Kimlik değişince
/// uygulama eski dokümanları yeniden dizinlemeyi önerir.
class SwitchableEmbedder implements Embedder {
  SwitchableEmbedder(this.inner);

  Embedder inner;

  @override
  String get id => inner.id;

  @override
  int get dim => inner.dim;

  @override
  double get strongMatchThreshold => inner.strongMatchThreshold;

  @override
  Future<Float32List> embedDocument({required String title, required String text}) =>
      inner.embedDocument(title: title, text: text);

  @override
  Future<Float32List> embedQuery(String query) => inner.embedQuery(query);
}
