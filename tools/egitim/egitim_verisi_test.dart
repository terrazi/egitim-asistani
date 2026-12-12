// Yerel modeli eğitmek için veri: soru havuzunda açıklamalı çözümü olan her soru
// için programın yapay zekâya gönderdiği istemin aynısı (sistem + kullanıcı) ve
// cevap satırlarının biçimi. Örnek bankası "Yerel yapay zekâyı sına"daki gibi
// sorunun kendisini göstermez (cevap istemden okunmasın).
//
// Çalıştırma: EGITIM_CIKTI=egitim-istemleri.jsonl flutter test tools/egitim/egitim_verisi_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/rag/embedder.dart';
import 'package:egitim_asistani/rag/example_bank.dart';
import 'package:egitim_asistani/rag/index_store.dart';
import 'package:egitim_asistani/rag/question_parser.dart';
import 'package:egitim_asistani/rag/retriever.dart';
import 'package:egitim_asistani/rag/solver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('eğitim istemleri', () async {
    final out = Platform.environment['EGITIM_CIKTI'];
    if (out == null) {
      markTestSkipped('EGITIM_CIKTI verilmedi');
      return;
    }
    final tmp = Directory.systemTemp.createTempSync('egitim');
    final store = IndexStore.open('${tmp.path}/dizin.db');
    final solver = QuestionSolver(store: store, retriever: Retriever(store, HashingEmbedder()));
    final bank = '${File('assets/ornekler/ornekler.jsonl').readAsStringSync()}\n'
        '${File('assets/ornekler/ek_ornekler.jsonl').readAsStringSync()}';
    final pool = File('assets/ornekler/havuz_cozumleri.jsonl').readAsStringSync();
    solver.examples = ExampleBank.parse(bank)
      ..poolItems = ExampleBank.parsePool(pool)
      ..skipSame = true;

    final sink = File(out).openWrite();
    var n = 0;
    final domains = <String, int>{};
    for (final line in const LineSplitter().convert(pool)) {
      if (line.trim().isEmpty) continue;
      final m = jsonDecode(line) as Map<String, dynamic>;
      final soru = '${m['soru']}';
      final q = parseQuestion(soru);
      for (final compact in [false, true]) {
        final p = solver.trainingPrompt(q, compact: compact);
        if (!compact) domains[p.domain] = (domains[p.domain] ?? 0) + 1;
        sink.writeln(jsonEncode({
          'no': n,
          'compact': compact,
          'soru': soru,
          'cozum': m['cozum'],
          'kind': q.kind.name,
          'domain': p.domain,
          'system': p.system,
          'user': p.user,
          'labels': p.labels,
          'heads': p.heads,
          'negative': p.negative,
          'oncullu': p.oncullu,
          'options': [for (final o in q.options) {'letter': o.letter, 'text': o.text}],
          'statements': q.statements,
        }));
      }
      n++;
    }
    await sink.close();
    // ignore: avoid_print
    print('eğitim istemleri: $n soru, alanlar: $domains');
    expect(n, greaterThan(4000));
  });
}
