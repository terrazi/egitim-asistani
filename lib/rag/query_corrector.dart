import '../core/turkish_text.dart';

/// Konuşma tanıma ve yazım hatalarını dokümanlarda geçen kelimelerle düzeltir.
///
/// Örnek: Whisper "fotosentez"i bazen "Foto Centez" diye yazar. Katlanmış
/// sorgu `foto centez` → `fotosentez` olur, çünkü bu kelime dokümanda geçer.
/// Yalnızca dokümanda hiç geçmeyen kelimelere dokunulur; bilinen kelimeler,
/// sayılar ve kısa kelimeler olduğu gibi kalır.
class QueryCorrector {
  QueryCorrector(this.vocab) : _byLength = _group(vocab);

  /// Katlanmış kelime -> kaç parçada geçtiği.
  final Map<String, int> vocab;
  final Map<int, List<String>> _byLength;

  static Map<int, List<String>> _group(Map<String, int> vocab) {
    final out = <int, List<String>>{};
    for (final term in vocab.keys) {
      if (term.length < 4) continue;
      (out[term.length] ??= <String>[]).add(term);
    }
    return out;
  }

  static final RegExp _digits = RegExp(r'^\d+$');

  /// Katlanmış kelime listesini düzeltilmiş hâliyle döndürür.
  List<String> correctTokens(List<String> tokens) {
    if (vocab.isEmpty) return List.of(tokens);
    final out = <String>[];
    var i = 0;
    while (i < tokens.length) {
      final t = tokens[i];
      final known = _known(t);
      // İki parçaya bölünmüş kelime: "foto centez" -> "fotosentez"
      if (i + 1 < tokens.length) {
        final next = tokens[i + 1];
        if (!known || !_known(next)) {
          final joined = '$t$next';
          final j = vocab.containsKey(joined) ? joined : _closest(joined, maxDist: 1);
          if (j != null) {
            out.add(j);
            i += 2;
            continue;
          }
        }
      }
      out.add(known ? t : (_closest(t, maxDist: t.length >= 8 ? 2 : 1) ?? t));
      i++;
    }
    return out;
  }

  bool _known(String t) =>
      t.length < 4 || vocab.containsKey(t) || _digits.hasMatch(t) || trStopwords.contains(t);

  String? _closest(String word, {required int maxDist}) {
    if (word.length < 4) return null;
    String? best;
    var bestDist = maxDist + 1;
    var bestFreq = -1;
    for (var len = word.length - maxDist; len <= word.length + maxDist; len++) {
      final bucket = _byLength[len];
      if (bucket == null) continue;
      for (final cand in bucket) {
        final d = boundedLevenshtein(word, cand, bestDist);
        if (d > maxDist) continue;
        final f = vocab[cand] ?? 0;
        if (d < bestDist || (d == bestDist && f > bestFreq)) {
          best = cand;
          bestDist = d;
          bestFreq = f;
        }
      }
    }
    return best;
  }
}

/// Düzenleme uzaklığı; [limit]'i aşınca erken çıkar ve `limit + 1` döndürür.
int boundedLevenshtein(String a, String b, int limit) {
  if ((a.length - b.length).abs() > limit) return limit + 1;
  var prev = List<int>.generate(b.length + 1, (j) => j);
  var cur = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    cur[0] = i;
    var rowMin = i;
    final ca = a.codeUnitAt(i - 1);
    for (var j = 1; j <= b.length; j++) {
      var v = prev[j - 1] + (ca == b.codeUnitAt(j - 1) ? 0 : 1);
      final del = prev[j] + 1;
      if (del < v) v = del;
      final ins = cur[j - 1] + 1;
      if (ins < v) v = ins;
      cur[j] = v;
      if (v < rowMin) rowMin = v;
    }
    if (rowMin > limit) return limit + 1;
    final t = prev;
    prev = cur;
    cur = t;
  }
  final d = prev[b.length];
  return d > limit ? limit + 1 : d;
}
