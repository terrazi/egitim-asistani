/// Çevrimiçi yardımın uygulamadaki kullanımı: sınav sorusunda ikinci görüş, kitap ve
/// genel kültür sorusunda web/Vikipedi araması (bulunanlar bilgi bankasına öğretilir).
library;

import '../rag/question_parser.dart';
import '../settings/settings_store.dart';
import 'online_helper.dart';

/// Ayarlardaki sağlayıcıdan model; anahtar girilmemişse null.
OnlineModel? onlineModelFrom(SettingsStore st) {
  final p = presetFor(st.onlineProvider);
  final url = st.onlineUrl.trim().isNotEmpty ? st.onlineUrl.trim() : p.url;
  final model = st.onlineModel.trim().isNotEmpty ? st.onlineModel.trim() : p.model;
  final m = OnlineModel(url: url, model: model, key: st.onlineKey, label: p.id == 'ozel' ? model : p.label.split(' ').first);
  return m.ready ? m : null;
}

class OnlineVerdict {
  const OnlineVerdict(this.letter, this.reason, this.label);
  final String letter;
  final String reason;
  final String label;
}

/// Sınav sorusunu çevrimiçi modele çözdürür.
Future<OnlineVerdict?> examSecondOpinion(OnlineModel m, ParsedQuestion q) async {
  final b = StringBuffer()
    ..writeln(q.raw)
    ..writeln()
    ..writeln('Bu bir sınav sorusu (YDS / YÖKDİL / ALES). Dikkatle çöz. Yalnızca şu biçimde cevap ver:')
    ..writeln('CEVAP: <harf>')
    ..writeln('GEREKÇE: <Türkçe, en fazla iki cümle>');
  final out = await m.chat(
      'Sen YDS, YÖKDİL ve ALES sorularında uzman, dikkatli bir öğretmensin. Cevabı dil bilgisi kurallarına, '
      'metne ve hesaba dayandırırsın; şıkları tek tek denersin.',
      b.toString());
  final letter = RegExp(r'CEVAP\s*:\s*\(?([A-Ea-e])\b').firstMatch(out)?.group(1)?.toUpperCase();
  if (letter == null || q.option(letter) == null) return null;
  final reason = RegExp(r'GEREK[ÇC]E\s*:\s*(.+)', caseSensitive: false, dotAll: true).firstMatch(out)?.group(1)?.trim() ?? '';
  return OnlineVerdict(letter, reason, m.label);
}

/// Kitapta bulunamayan soru: web/Vikipedi'de arar; model varsa kaynaklarla cevaplatır.
Future<({String? text, List<WebHit> sources})> webAnswer(String question, {OnlineModel? model, bool search = true}) async {
  final hits = search ? await searchWeb(question) : const <WebHit>[];
  if (model == null) return (text: null, sources: hits);
  final ctx = [for (var i = 0; i < hits.length && i < 4; i++) '[${i + 1}] ${hits[i].title}\n${hits[i].text}'].join('\n\n');
  final out = await model.chat(
      'Sen dikkatli bir Türkçe öğretmensin. Kısa ve doğru cevap verirsin; kaynak varsa ona dayanırsın, '
      'emin değilsen bunu söylersin.',
      '${ctx.isEmpty ? '' : 'KAYNAKLAR:\n$ctx\n\n'}SORU: $question\n\n'
      'Türkçe, en fazla 6 cümleyle cevap ver. Örnek istenirse (şiir, beyit, cümle) kaynaklardaki örnekleri aynen aktar.',
      maxTokens: 1200);
  return (text: out, sources: hits);
}
