/// Sayfa metinlerini aramaya uygun parçalara böler.
/// Saf Dart'tır; `Isolate.run` içinde çalıştırılabilir (arayüzü dondurmaz).
library;

class PageText {
  const PageText(this.page, this.text);
  final int page; // 1'den başlar
  final String text;
}

class ChunkDraft {
  const ChunkDraft({required this.page, required this.heading, required this.text});
  final int page;
  final String heading;
  final String text;
}

final RegExp _hyphenBreak = RegExp(r'-\s*\n\s*(?=\p{Ll})', unicode: true);

/// [targetWords] civarı kelimelik parçalar üretir; ardışık parçalar
/// [overlapWords] kelime örtüşür. Parçalar sayfa sınırını geçmez; böylece
/// gösterilen kaynak sayfası kesin olur.
List<ChunkDraft> chunkPages(
  List<PageText> pages, {
  int targetWords = 320,
  int overlapWords = 50,
}) {
  final out = <ChunkDraft>[];
  var heading = '';

  for (final p in pages) {
    // Satır sonu tirelemesini birleştir: "fotosen-\ntez" -> "fotosentez"
    final lines = p.text
        .replaceAll(_hyphenBreak, '')
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final words = <String>[];
    var fresh = 0; // son parçadan sonra eklenen yeni kelime sayısı
    var chunkHeading = heading;
    var prevEndedSentence = true;

    void emit({required bool keepOverlap}) {
      // Yalnızca örtüşmeden oluşan (yeni kelimesi olmayan) parça üretme.
      if (fresh > 0 && words.length >= 12) {
        out.add(ChunkDraft(page: p.page, heading: chunkHeading, text: words.join(' ')));
      }
      fresh = 0;
      if (keepOverlap && words.length > overlapWords) {
        final tail = words.sublist(words.length - overlapWords);
        words
          ..clear()
          ..addAll(tail);
      } else {
        words.clear();
      }
      chunkHeading = heading;
    }

    for (final line in lines) {
      if (looksLikeHeading(line, prevEndedSentence: prevEndedSentence)) {
        emit(keepOverlap: false);
        heading = line;
        chunkHeading = heading;
        prevEndedSentence = true;
        continue;
      }
      final lineWords = line.split(' ');
      words.addAll(lineWords);
      fresh += lineWords.length;
      prevEndedSentence = RegExp(r'[.!?:]$').hasMatch(line);
      if (words.length >= targetWords) emit(keepOverlap: true);
    }
    emit(keepOverlap: false);
  }
  return out;
}

/// Kaba başlık sezgisi: numaralı ("2.3 Hücre Zarı"), tamamı büyük harf,
/// "Ünite/Bölüm" ile başlayan veya önceki satır cümleyle bitmişken gelen
/// kısa, baş harfleri büyük satırlar.
bool looksLikeHeading(String line, {bool prevEndedSentence = true}) {
  final s = line.trim();
  if (s.isEmpty || s.length > 90) return false;
  if (RegExp(r'[.,;]$').hasMatch(s)) return false;
  final words = s.split(' ').where((w) => w.isNotEmpty).toList();
  if (words.length > 12) return false;

  final numbered = RegExp(r'^(\d+(\.\d+)*|[IVX]+)[.)]?\s+\p{Lu}', unicode: true).hasMatch(s);
  final hasLetter = RegExp(r'\p{L}', unicode: true).hasMatch(s);
  final allUpper = hasLetter && s == s.toUpperCase() && s.length >= 4;
  final keyword = RegExp(r'^(ünite|bölüm|konu|kısım|ders)\b', caseSensitive: false).hasMatch(s);
  final titleCase = words.every((w) => w.length <= 3 || w[0] == w[0].toUpperCase());

  return numbered ||
      allUpper ||
      keyword ||
      (prevEndedSentence && titleCase && words.length <= 6 && s.length < 60);
}
