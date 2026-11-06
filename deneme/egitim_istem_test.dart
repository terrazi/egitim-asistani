// Kaggle eğitim defteri için: eğitim sorularının (EGITIM_GIRDI, JSONL; tools/egitim_verisi.py
// üretir) uygulamadaki yönerge ve biçim kurallarıyla birebir sohbet örneklerine çevrilmesi.
//   EGITIM_GIRDI=egitim/sorular.jsonl EGITIM_CIKTI=egitim/sohbet.jsonl HIZLI=evet \
//   flutter test deneme/egitim_istem_test.dart
//
// Hedef cevap uygulamanın biçim kuralına (GBNF) uyar: sayısalda BİLİNMEYEN / DENKLEM /
// İSTENEN / SONUÇ / CEVAP; diğerlerinde "A) seçenek: gerekçe | DOĞRU" satırları ve CEVAP.
// Sayısal örneklerin denklemi uygulamanın denklem çözücüsüyle doğrulanır.
import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/rag/embedder.dart';
import 'package:egitim_asistani/rag/exam_domain.dart';
import 'package:egitim_asistani/rag/index_store.dart';
import 'package:egitim_asistani/rag/math_expr.dart';
import 'package:egitim_asistani/rag/question_parser.dart';
import 'package:egitim_asistani/rag/retriever.dart';
import 'package:egitim_asistani/rag/solver.dart';
import 'package:flutter_test/flutter_test.dart';

final RegExp _mathTok = RegExp(r'^(?:[-0-9xX+*/()., ^%!|;√π]|C\(|P\(|sqrt\(|ebob\(|ekok\(|mod\(|pi|sin\(|cos\(|tan\()+$');

int _toks(String side) => RegExp(r'C\(|P\(|sqrt\(|ebob\(|ekok\(|mod\(|pi|sin\(|cos\(|tan\(|.').allMatches(side).length;

void main() {
  test('eğitim soruları uygulamadaki yönergeyle sohbet örneğine çevrilir', () {
    final env = Platform.environment;
    final input = env['EGITIM_GIRDI'];
    final output = env['EGITIM_CIKTI'];
    if (input == null || output == null) {
      markTestSkipped('EGITIM_GIRDI / EGITIM_CIKTI verilmedi');
      return;
    }
    final tmp = Directory.systemTemp.createTempSync('egitim');
    final store = IndexStore.open('${tmp.path}/d.db');
    // HIZLI: evet (2B'nin varsayılanı), otomatik (4B'nin varsayılanı: kelime/paragraf kısa,
    // sayısal ve mantık tam yönerge), hayir (hep tam yönerge).
    final hizli = env['HIZLI'];
    final solver = QuestionSolver(store: store, retriever: Retriever(store, HashingEmbedder()))
      ..autoSpeed = hizli == 'otomatik'
      ..compact = hizli != 'hayir' && hizli != 'otomatik';
    // Telefondaki gibi İngilizce–Türkçe sözlük: kelime sorularında şık tanımları yönergede yer alır.
    final dictGz = File('deneme/sozluk/kutuphane.sqlite.gz');
    if (dictGz.existsSync()) {
      final path = '${tmp.path}/sozluk.sqlite';
      File(path).writeAsBytesSync(gzip.decode(dictGz.readAsBytesSync()));
      final dict = IndexStore.open(path, label: 'Sözlük');
      solver.dictionary = () => dict;
    }
    final out = StringBuffer();
    var written = 0;
    final skipped = <String, int>{};
    final domains = <String, int>{};
    void skip(String why) => skipped[why] = (skipped[why] ?? 0) + 1;

    for (final line in File(input).readAsLinesSync()) {
      if (line.trim().isEmpty) continue;
      final item = jsonDecode(line) as Map<String, dynamic>;
      final q = parseQuestion(item['soru'] as String);
      final turns = solver.trainingTurns(q);
      if (turns == null || q.kind != QuestionKind.coktanSecmeli || q.options.length < 2) {
        skip('soru biçimi');
        continue;
      }
      // Uygulamadan gelen örneklerin alanı ('?') uygulamanın kendi tanımasına bırakılır (sayısal hariç:
      // denklem satırları olmadan sayısal hedef yazılamaz).
      if (item['alan'] == '?' && turns.domain == 'matematik') {
        skip('kullanıcı örneği (sayısal)');
        continue;
      }
      if (item['alan'] != '?' && turns.domain != item['alan']) {
        skip('alan ${item['alan']} → ${turns.domain}');
        continue;
      }
      final letter = item['cevap'] as String;
      final correct = q.option(letter);
      if (correct == null) {
        skip('cevap şıkkı');
        continue;
      }
      String target;
      if (turns.domain == 'matematik') {
        final bil = item['bilinmeyen'] as String, den = item['denklem'] as String, ist = item['istenen'] as String;
        final sides = den.split('=');
        if (sides.length != 2 ||
            !sides.every((s) => s.trim().isNotEmpty && _mathTok.hasMatch(s) && _toks(s) <= 70) ||
            !_mathTok.hasMatch(ist) ||
            _toks(ist) > 70 ||
            bil.length < 2 ||
            bil.length > 80) {
          skip('biçim kuralına uymuyor');
          continue;
        }
        final x = Equation.parse(den)?.solve();
        final want = Equation.expression(ist);
        final v = x == null || want == null ? null : want(x);
        final target0 = parseNumber(correct.text);
        if (v == null || target0 == null || (v - target0).abs() > 1e-6 * (1 + target0.abs())) {
          skip('denklem doğrulanamadı');
          continue;
        }
        target = 'BİLİNMEYEN: x = $bil\nDENKLEM: $den\nİSTENEN: $ist\nSONUÇ: ${item['sonuc']}\nCEVAP: $letter';
      } else {
        final reasons = (item['gerekceler'] as Map).cast<String, String>();
        final lines = <String>[];
        var ok = true;
        for (final o in q.options) {
          final r = reasons[o.letter];
          if (r == null || r.length < 16 || r.length > 140 || r.contains('|') || r.contains('\n')) {
            ok = false;
            break;
          }
          lines.add('${o.letter}) ${QuestionSolver.lineHead(o.text)}: $r | ${o.letter == letter ? 'DOĞRU' : 'YANLIŞ'}');
        }
        if (!ok) {
          skip('gerekçe');
          continue;
        }
        final result = turns.domain == 'mantik' ? 'SONUÇ: ${item['sonuc']}\n' : '';
        target = '$result${lines.join('\n')}\nCEVAP: $letter';
      }
      // Uygulamada yalnızca sayısal ve mantık sorularında model önce düşünür.
      final think = turns.domain == 'matematik' || turns.domain == 'mantik' ? (item['dusunce'] as String? ?? '') : '';
      domains[turns.domain] = (domains[turns.domain] ?? 0) + 1;
      out.writeln(jsonEncode({
        'tur': item['tur'],
        'alan': turns.domain,
        'messages': [
          {'role': 'system', 'content': turns.system},
          {'role': 'user', 'content': turns.user},
          {'role': 'assistant', 'content': target, 'reasoning_content': think},
        ],
      }));
      written++;
    }
    File(output).writeAsStringSync(out.toString());
    // ignore: avoid_print
    print('Sohbet örneği: $written. Alanlar: $domains. Atılan: $skipped');
    expect(written, greaterThan(0));
  });
}
