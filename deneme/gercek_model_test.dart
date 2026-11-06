// Gerçek modellerle uçtan uca deneme (telefondaki kodun aynısı):
// kitaplar dizine eklenir ve öğrenilir, sonra sorular gerçek dil modeliyle
// çözülür; doğruluk ve süreler rapora yazılır.
//
// GitHub'da "Model denemesi" iş akışı çalıştırır. Elle:
//   MODEL_DIR=.modeller DENEME_DIR=deneme/ornek flutter test deneme/gercek_model_test.dart
//
// DENEME_DIR içinde:
//   kitaplar/*.pdf   varsa telefondaki gibi PDF okuyucuyla (pdfrx / PDFium) okunur;
//   kitaplar/*.txt   PDF yoksa (pdftotext çıktısı; sayfa sonu \f)
//   sorular.jsonl    her satır {"soru": "...", "cevap": "C"}  (D/Y sorularında "D" veya "Y")
import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/ai/llama_engines.dart';
import 'package:egitim_asistani/camera/ocr_service.dart';
import 'package:egitim_asistani/rag/doc_ingest.dart';
import 'package:egitim_asistani/rag/example_bank.dart';
import 'package:egitim_asistani/rag/index_store.dart';
import 'package:egitim_asistani/rag/question_parser.dart';
import 'package:egitim_asistani/rag/retriever.dart';
import 'package:egitim_asistani/rag/solver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart' show pdfrxInitialize;
import 'package:sqlite3/sqlite3.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final env = Platform.environment;

  test('gerçek modelle kitaptan öğrenme ve soru çözme', () async {
    final modelDir = env['MODEL_DIR'];
    if (modelDir == null) {
      markTestSkipped('MODEL_DIR verilmedi');
      return;
    }
    final dataDir = env['DENEME_DIR'] ?? 'deneme/ornek';
    final deep = env['DERIN'] == 'evet';
    final context = int.tryParse(env['BAGLAM'] ?? '') ?? 4096;
    final threads = int.tryParse(env['IS_PARCACIGI'] ?? '') ?? 4;
    final modelName = File('$modelDir/ad.txt').existsSync() ? File('$modelDir/ad.txt').readAsStringSync().trim() : 'model';

    final tmp = Directory.systemTemp.createTempSync('deneme');
    var store = IndexStore.open('${tmp.path}/dizin.db');
    final embedder = LlamaEmbedder(modelPath: '$modelDir/embed.gguf', threads: threads);
    final llm = LlamaLlmEngine(
      modelPath: '$modelDir/llm.gguf',
      displayName: modelName,
      contextSize: context,
      threads: threads,
    );
    final ingestor = DocumentIngestor(store: store, embedder: embedder, ocr: OcrService(), docsDir: tmp.path);
    final report = StringBuffer();
    final sw = Stopwatch()..start();

    // 1) Kitaplar (PDF varsa telefondaki PDF okuyucusuyla)
    List<File> listBooks(String ext) => Directory('$dataDir/kitaplar')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.$ext'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final pdfs = env['KITAP_BICIMI'] == 'txt' ? <File>[] : listBooks('pdf');
    final ext = pdfs.isNotEmpty ? 'pdf' : 'txt';
    final books = pdfs.isNotEmpty ? pdfs : listBooks('txt');
    // Kitap adları (dosya adı → kitabın gerçek adı)
    final titlesFile = File('$dataDir/kitaplar/basliklar.json');
    final titles = titlesFile.existsSync()
        ? (jsonDecode(titlesFile.readAsStringSync()) as Map<String, dynamic>).cast<String, String>()
        : const <String, String>{};
    final ready = env['INDEKS_HAZIR'];
    var reused = false;
    if (ready != null && File(ready).existsSync()) {
      // Aynı kitaplar ve aynı öğrenme koduyla daha önce hazırlanmış dizin.
      store.dispose();
      File(ready).copySync('${tmp.path}/dizin.db');
      reused = true;
    } else {
      if (ext == 'pdf') await pdfrxInitialize(tmpPath: Directory.systemTemp.createTempSync('pdfrx').path);
      for (final f in books) {
        final stem = f.uri.pathSegments.last.replaceAll('.$ext', '');
        await for (final p in ingestor.ingest(f.path, titles[stem] ?? stem, ext: ext)) {
          if (p.error != null) fail('${f.path}: ${p.error}');
        }
      }
      final outIndex = env['INDEKS_CIKTI'];
      if (outIndex != null) {
        store.exportTo(outIndex);
        final db = sqlite3.open(outIndex);
        db.execute("UPDATE documents SET path = 'hazir/' || title || '.pdf'");
        db.close();
      }
    }
    if (reused) store = IndexStore.open('${tmp.path}/dizin.db');
    final ingestSec = sw.elapsedMilliseconds / 1000;
    final concepts = store.conceptCount();

    report
      ..writeln('# Gerçek model denemesi')
      ..writeln()
      ..writeln('- Dil modeli: **$modelName**, bağlam $context, $threads iş parçacığı, derin düşünme: ${deep ? 'açık' : 'kapalı'}')
      ..writeln('- Kitaplar: ${books.length} ${ext.toUpperCase()} (${store.chunkCount} parça), öğrenilen kavram/tanım: **$concepts**, '
          '${reused ? 'hazır dizin kullanıldı' : 'öğrenme süresi ${ingestSec.toStringAsFixed(0)} sn'}')
      ..writeln();
    report.writeln('## Öğrenilen kavramlardan örnekler');
    for (final c in store.listConcepts(limit: 15)) {
      report.writeln('- **${c.term}** (s. ${c.page}, ${c.kind}): ${_short(c.definition, 140)}');
    }
    report.writeln();

    // 2) Sorular
    final solver = QuestionSolver(store: store, retriever: Retriever(store, embedder), llm: llm);
    // Telefondaki varsayılan: küçük modelde hızlı çözüm (kısa bağlam). HIZLI=evet/hayir ile zorlanabilir.
    final largeLlm = File('$modelDir/llm.gguf').lengthSync() > 2 * 1024 * 1024 * 1024;
    solver.autoSpeed = env['HIZLI'] == 'otomatik';
    solver.compact = switch (env['HIZLI']) { 'evet' => true, 'hayir' || 'otomatik' => false, _ => !largeLlm };
    report.writeln('- Çözüm kipi: ${solver.autoSpeed ? 'otomatik (kelime/paragraf hızlı, sayısal ve mantık tam)' : solver.compact ? 'hızlı (kısa bağlam)' : 'tam (konu notu, örnek, ikinci tur)'}');
    // Telefondaki gibi çözümlü örnek bankası; ölçülen soruya çok benzeyen örnekler atlanır (ölçüm şişmesin).
    final bankFile = File('assets/ornekler/ornekler.jsonl');
    if (bankFile.existsSync()) {
      solver.examples = ExampleBank.parse(bankFile.readAsStringSync())..maxSimilarity = 0.45;
      report.writeln('- Çözümlü örnek bankası: ${solver.examples!.items.length} örnek (ölçülen soruya %45\'ten çok '
          'benzeyenler atlanır)');
    }
    // Telefondaki gibi İngilizce–Türkçe sözlük (kitaplar paketinde gelir): kelime sorularında şık tanımları.
    final dictGz = File('deneme/sozluk/kutuphane.sqlite.gz');
    if (dictGz.existsSync()) {
      final dictPath = '${tmp.path}/sozluk.sqlite';
      File(dictPath).writeAsBytesSync(gzip.decode(dictGz.readAsBytesSync()));
      final dict = IndexStore.open(dictPath, label: 'Sözlük');
      solver.dictionary = () => dict;
      report.writeln('- İngilizce–Türkçe sözlük: ${dict.chunkCount} madde (telefondaki kitaplar paketindeki)');
      report.writeln();
    }
    var lastRaw = '';
    QuestionSolver.debugOutput = (raw) => lastRaw = raw;
    final lines = File('$dataDir/sorular.jsonl').readAsLinesSync().where((l) => l.trim().isNotEmpty).toList();
    var correct = 0, solved = 0, evidenceCorrect = 0;
    final byType = <String, List<int>>{}; // tür → [doğru, toplam]
    var totalMs = 0;
    final rows = StringBuffer();
    final wrong = StringBuffer();
    final dump = <Map<String, Object?>>[]; // karar kurallarını sonradan denemek için
    for (var i = 0; i < lines.length; i++) {
      final item = jsonDecode(lines[i]) as Map<String, dynamic>;
      final text = item['soru'] as String;
      final key = (item['cevap'] as String).trim().toUpperCase();
      final q = parseQuestion(text);
      // Yalnızca kitaptaki kanıtla (yapay zekasız) tahmin: karşılaştırma için.
      final evidence = q.kind == QuestionKind.dogruYanlis ? null : (await solver.solve(q, useAi: false)).solution;
      final guess = evidence?.answer;
      if (guess == key) evidenceCorrect++;
      final t = Stopwatch()..start();
      lastRaw = '';
      final a = await solver.solve(q, deepThinking: deep);
      t.stop();
      totalMs += t.elapsedMilliseconds;
      final s = a.solution;
      String given;
      bool ok;
      if (q.kind == QuestionKind.dogruYanlis) {
        final f = s?.statements.isNotEmpty == true ? s!.statements.first.fits : null;
        given = f == null ? '?' : (f ? 'D' : 'Y');
      } else {
        given = s?.answer ?? '?';
      }
      ok = given == key;
      dump.add({
        'n': i + 1,
        'tur': item['tur'],
        'kind': q.kind.name,
        'negative': q.negative,
        'key': key,
        'given': given,
        'model': QuestionSolver.finalLetter(lastRaw),
        'verdicts': [
          for (final v in [...?s?.statements, ...?s?.options]) {'label': v.label, 'fits': v.fits},
        ],
        'evidence': {
          'answer': guess,
          'scores': {for (final v in evidence?.options ?? const <Verdict>[]) v.label: v.score},
          'statements': [for (final v in evidence?.statements ?? const <Verdict>[]) v.fits],
        },
        'raw': lastRaw,
      });
      if (given != '?') solved++;
      if (ok) correct++;
      final tur = item['tur'] as String?;
      if (tur != null) {
        final c = byType.putIfAbsent(tur, () => [0, 0]);
        c[1]++;
        if (ok) c[0]++;
      }
      rows.writeln('| ${i + 1} | ${q.kind.name} | $key | $given | ${ok ? '✓' : '✗'} | ${guess ?? '-'} | '
          '${(t.elapsedMilliseconds / 1000).toStringAsFixed(1)} | ${a.lowConfidence ? 'düşük' : ''} |');
      if (!ok) {
        wrong
          ..writeln('### Soru ${i + 1} (doğru: $key, verilen: $given)')
          ..writeln()
          ..writeln('```')
          ..writeln(text)
          ..writeln('```')
          ..writeln();
        for (final v in [...?s?.statements, ...?s?.options]) {
          wrong.writeln('- ${v.label}) ${v.fits == null ? '?' : (v.fits! ? 'DOĞRU' : 'YANLIŞ')} — ${_short(v.reason, 160)}');
        }
        if (a.note != null) wrong.writeln('- Not: ${a.note}');
        wrong
          ..writeln()
          ..writeln('Modelin ham çıktısı:')
          ..writeln('```')
          ..writeln(lastRaw.trim())
          ..writeln('```')
          ..writeln();
      }
      // ignore: avoid_print
      print('Soru ${i + 1}/${lines.length}: beklenen $key, verilen $given ${ok ? '✓' : '✗'} '
          '(${(t.elapsedMilliseconds / 1000).toStringAsFixed(1)} sn)');
    }

    final n = lines.length;
    report
      ..writeln('## Sonuç')
      ..writeln()
      ..writeln('**$n sorudan $correct doğru** (%${n == 0 ? 0 : (100 * correct / n).round()}); '
          'cevap verilemeyen: ${n - solved}; soru başına ortalama '
          '${n == 0 ? 0 : (totalMs / n / 1000).toStringAsFixed(1)} sn (GitHub makinesi; telefonda farklıdır).')
      ..writeln()
      ..writeln(byType.isEmpty
          ? ''
          : '| Soru türü | Doğru |\n| --- | --- |\n${byType.entries.map((e) => '| ${e.key} | ${e.value[0]}/${e.value[1]} |').join('\n')}\n')
      ..writeln('Yalnızca kitaptaki kanıtla (yapay zekasız) tahmin: **$evidenceCorrect/$n**.')
      ..writeln()
      ..writeln('| # | Tür | Doğru | Verilen | | Kanıt | Süre (sn) | Güven |')
      ..writeln('| - | - | - | - | - | - | - | - |')
      ..write(rows)
      ..writeln();
    if (wrong.isNotEmpty) {
      report
        ..writeln('## Yanlış çözülenler')
        ..writeln()
        ..write(wrong);
    }

    final out = env['RAPOR'] ?? '${tmp.path}/rapor.md';
    File(out).writeAsStringSync(report.toString());
    File('${out.replaceFirst(RegExp(r'\.md$'), '')}-dokum.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert(dump));
    // ignore: avoid_print
    print('\n${report.toString()}');

    await llm.release();
    await embedder.release();
    store.dispose();
  }, timeout: const Timeout(Duration(hours: 3)));
}

String _short(String s, int n) {
  final t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length <= n ? t : '${t.substring(0, n)}…';
}
