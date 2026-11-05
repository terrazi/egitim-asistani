/// Söz kesme (Gemini Live benzeri): asistan konuşurken kullanıcı araya
/// girerse ne dediğine göre karar verilir.
///
///   "kaldığın yerden devam et", "devam"      → okuma kaldığı cümleden sürer
///   "dur", "sus", "yeter", "bekle"            → okuma durur (sonra "devam" denebilir)
///   başka bir soru veya söz                   → yeni söylenen esas alınır
///   boş / asistanın kendi sesinin yankısı      → hiçbir şey olmamış gibi devam
library;

import '../core/turkish_text.dart';

enum InterruptIntent { devam, dur, yeniSoru, bos }

final RegExp _continue = RegExp(
  r'\b(kaldigin yerden|kaldigimiz yerden|devam|surdur|anlatmaya devam|okumaya devam|anlatmayi surdur)',
);
final RegExp _question = RegExp(r'\b(nedir|neden|nicin|nasil|kim|kimdir|hangi|hangisi|ne zaman|nerede|kac)\b');
final RegExp _stop = RegExp(
  r'^(dur|sus|yeter|tamam|kes|bekle|stop|bu kadar|tamam yeter|yeter artik|sus artik|dur bakalim|bir dakika|tesekkurler|tesekkur ederim|sagol|sag ol)$',
);

InterruptIntent classifyInterrupt(String text) {
  final f = trFold(text);
  if (f.isEmpty) return InterruptIntent.bos;
  final words = f.split(' ');
  if (words.length <= 7 && _continue.hasMatch(f) && !_question.hasMatch(f)) return InterruptIntent.devam;
  if (words.length <= 4 && _stop.hasMatch(f)) return InterruptIntent.dur;
  return InterruptIntent.yeniSoru;
}

/// Duyulan söz, asistanın o an okuduğu cümlelerin yankısı mı? (Hoparlörden
/// çıkan ses mikrofona geri gelirse yanlışlıkla "söz kesildi" sanılmasın.)
bool looksLikeEcho(String heard, List<String> spoken) {
  final h = trContentTokens(heard).map(trStem).toSet();
  if (h.isEmpty) return true;
  final s = <String>{for (final x in spoken) ...trContentTokens(x).map(trStem)};
  if (s.isEmpty) return false;
  final hit = h.where(s.contains).length;
  return h.length >= 2 && hit / h.length >= 0.7;
}
