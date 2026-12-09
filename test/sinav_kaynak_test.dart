import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/rag/cloud_engines.dart';
import 'package:egitim_asistani/sinav/exam_sources.dart';
import 'package:flutter_test/flutter_test.dart';

/// Gemini dosya deposunun yerine geçen yerel sunucu.
class FakeStoreServer {
  late HttpServer server;
  final Map<String, String> stores = {}; // ad -> başlık
  final Map<String, List<Map<String, dynamic>>> docs = {};
  final List<String> log = [];
  int _n = 0;
  String get base => 'http://127.0.0.1:${server.port}/v1beta';

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(_handle);
  }

  Future<void> stop() => server.close(force: true);

  Future<void> _handle(HttpRequest r) async {
    final body = await r.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
    final path = r.uri.path;
    log.add('${r.method} $path');
    void send(int status, Object obj) {
      r.response.statusCode = status;
      r.response.headers.contentType = ContentType.json;
      r.response.write(jsonEncode(obj));
      r.response.close();
    }

    if (r.headers.value('x-goog-api-key') != 'ANAHTAR') {
      return send(403, {'error': {'message': 'API key not valid'}});
    }
    if (path == '/v1beta/fileSearchStores' && r.method == 'GET') {
      return send(200, {
        'fileSearchStores': [for (final e in stores.entries) {'name': e.key, 'displayName': e.value}],
      });
    }
    if (path == '/v1beta/fileSearchStores' && r.method == 'POST') {
      final name = 'fileSearchStores/depo${++_n}';
      stores[name] = (jsonDecode(utf8.decode(body)) as Map)['displayName'] as String;
      docs[name] = [];
      return send(200, {'name': name});
    }
    final m = RegExp(r'^/v1beta/(fileSearchStores/[^/]+)(/documents(/[^/]+)?)?$').firstMatch(path);
    if (m != null) {
      final store = m.group(1)!;
      if (!stores.containsKey(store)) return send(404, {'error': {'message': 'yok'}});
      if (m.group(2) == null) return send(200, {'name': store});
      if (m.group(3) == null) {
        return send(200, {'documents': docs[store]});
      }
      if (r.method == 'DELETE') {
        docs[store]!.removeWhere((d) => d['name'] == '$store/documents${m.group(3)}');
        return send(200, {});
      }
    }
    final up = RegExp(r'^/upload/v1beta/(fileSearchStores/[^/:]+):uploadToFileSearchStore$').firstMatch(path);
    if (up != null) {
      final meta = jsonDecode(utf8.decode(body)) as Map;
      r.response.headers.set('x-goog-upload-url', 'http://127.0.0.1:${server.port}/yukle/${up.group(1)}?ad=${Uri.encodeQueryComponent(meta['displayName'] as String)}');
      return send(200, {});
    }
    if (path.startsWith('/yukle/')) {
      final store = path.substring('/yukle/'.length);
      final title = r.uri.queryParameters['ad']!;
      docs[store]!.add({'name': '$store/documents/b${++_n}', 'displayName': title, 'state': 'STATE_ACTIVE', 'sizeBytes': '${body.length}'});
      return send(200, {'name': '$store/operations/i$_n', 'done': true});
    }
    send(404, {'error': {'message': 'bilinmeyen yol $path'}});
  }
}

void main() {
  test('depo adları ve dosya türleri Windows ile aynı', () {
    expect(storeTitle(0), 'Sesli Kontrol Kaynaklar');
    expect(storeTitle(3), 'Sesli Kontrol Kaynaklar - Bölüm 3');
    expect(sourceMime('Kitap.PDF'), 'application/pdf');
    expect(sourceMime('not.docx'), contains('wordprocessingml'));
    expect(sourceMime('a.txt'), 'text/plain');
    expect(sourceMime('a.md'), 'text/markdown');
    expect(sourceMime('resim.png'), isNull);
    expect(SourceApi(base: 'https://x/v1beta').uploadBase, 'https://x/upload/v1beta');
    expect(SourceApi.parseOperation({'name': 'a/operations/1'}), ('a/operations/1', false, ''));
    expect(SourceApi.parseOperation({'operation': {'name': 'a/operations/2', 'done': true}}), ('a/operations/2', true, ''));
    expect(SourceApi.parseOperation({'name': 'x', 'error': {'message': 'bozuk'}}), ('', true, 'bozuk'));
  });

  test('kaynak yükleme, listeleme, silme ve isteğe giden depolar', () async {
    final fake = FakeStoreServer();
    await fake.start();
    addTearDown(fake.stop);
    var saved = <String, String>{};
    var section = 0;
    var key = 'ANAHTAR';
    final src = ExamSources(
      api: SourceApi(base: fake.base),
      key: () => key,
      section: () => section,
      readStores: () => saved,
      writeStores: (v) async => saved = v,
    )..operationPause = const Duration(milliseconds: 10);
    final dir = await Directory.systemTemp.createTemp('ea_kaynak');
    final book = File('${dir.path}/kitap.pdf')..writeAsBytesSync(List<int>.filled(2048, 37));
    final note = File('${dir.path}/not.txt')..writeAsStringSync('bölüm notu');

    await src.refresh();
    expect(src.problem, '');
    expect(src.docs[0], isEmpty);
    expect(fake.stores, isEmpty, reason: 'yalnız bakmak depo açmaz');
    expect(src.requestStores, isEmpty);

    expect(await src.add(book.path, 'kitap.pdf', 0), isTrue);
    expect(fake.stores.values.single, 'Sesli Kontrol Kaynaklar');
    expect(src.docs[0]!.single.title, 'kitap.pdf');
    expect(src.docs[0]!.single.bytes, 2048);
    expect(src.docs[0]!.single.stateText, 'hazır');
    expect(src.requestStores, [fake.stores.keys.single]);

    // Aynı adla yeniden yükleme eskisinin yerine geçer.
    expect(await src.add(book.path, 'kitap.pdf', 0), isTrue);
    expect(src.docs[0]!.length, 1);

    // Bölüm kaynağı ayrı depoya gider; isteğe ortak + seçili bölüm girer.
    section = 2;
    expect(await src.add(note.path, 'not.txt', 2), isTrue);
    expect(fake.stores.values.toSet(), {'Sesli Kontrol Kaynaklar', 'Sesli Kontrol Kaynaklar - Bölüm 2'});
    expect(src.requestStores.length, 2);
    section = 5;
    expect(src.requestStores.length, 1, reason: 'başka bölüm seçiliyken 2. bölümün deposu girmez');
    section = 2;

    expect(await src.add(note.path, 'resim.png', 0), isFalse);
    expect(src.problem, contains('dosya türü'));

    await src.remove(src.docs[2]!.single, 2);
    expect(src.docs[2], isEmpty);

    // Başka cihaz (aynı anahtar): depo adını bilmeden başlığından bulur.
    var saved2 = <String, String>{};
    final other = ExamSources(
      api: SourceApi(base: fake.base),
      key: () => key,
      section: () => 0,
      readStores: () => saved2,
      writeStores: (v) async => saved2 = v,
    );
    await other.refresh();
    expect(other.docs[0]!.single.title, 'kitap.pdf', reason: 'Windows\'tan yüklenen kaynak telefonda da görünür');
    expect(other.requestStores, src.requestStores.take(1).toList());

    key = '';
    await src.refresh();
    expect(src.problem, contains('Gemini anahtarını girin'));
    key = 'YANLIS';
    await src.refresh();
    expect(src.problem, contains('anahtarı geçersiz'));
  });

  test('Gemini isteği: dosya arama aracı ve kaynak talimatı eklenir; depo reddedilirse kaynaksız yeniden denenir', () async {
    final bodies = <Map<String, dynamic>>[];
    var reject = false;
    final engines = CloudEngines(post: (uri, headers, body, timeout) async {
      final j = (jsonDecode(body) as Map).cast<String, dynamic>();
      bodies.add(j);
      if (reject && j.containsKey('tools')) return (status: 400, body: '{"error":{"message":"store not found"}}');
      return (
        status: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'Soru 1, A, bir'},
                ],
              },
              if (j.containsKey('tools'))
                'groundingMetadata': {
                  'groundingChunks': [
                    {'retrievedContext': {'title': 'kitap.pdf'}},
                    {'retrievedContext': {'title': 'kitap.pdf'}},
                    {'retrievedContext': {'title': 'not.txt'}},
                  ],
                },
            },
          ],
        }),
      );
    });
    const model = AiModel(firm: AiFirm.gemini, id: 'gemini-4-neon', name: 'Neon');
    final notes = <String>[];
    final options = AskOptions(
      thinking: 'high',
      highResolution: true,
      timeout: const Duration(seconds: 5),
      sourceStores: const ['fileSearchStores/depo1', 'fileSearchStores/depo2'],
      sourceInstruction: 'KAYNAK TALİMATI',
      onNote: notes.add,
    );
    await engines.ask(model, 'K', system: 'SİSTEM', text: 'soru', options: options);
    expect(bodies.single['tools'], [
      {
        'file_search': {
          'file_search_store_names': ['fileSearchStores/depo1', 'fileSearchStores/depo2'],
        },
      },
    ]);
    expect((bodies.single['systemInstruction'] as Map)['parts'], [
      {'text': 'SİSTEM'},
      {'text': 'KAYNAK TALİMATI'},
    ]);
    expect((bodies.single['generationConfig'] as Map)['thinkingConfig'], {'thinkingLevel': 'high'});
    expect((bodies.single['generationConfig'] as Map).containsKey('mediaResolution'), isFalse, reason: 'görüntü yokken istenmez');
    expect(notes.single, 'Kaynaklar: cevap 3 kaynak parçasına dayandı: kitap.pdf ×2, not.txt ×1');

    bodies.clear();
    notes.clear();
    reject = true;
    final text = await engines.ask(model, 'K', system: 'SİSTEM', text: 'soru', options: options);
    expect(text, 'Soru 1, A, bir');
    expect(bodies.length, 2);
    expect(bodies[1].containsKey('tools'), isFalse);
    expect((bodies[1]['systemInstruction'] as Map)['parts'], [
      {'text': 'SİSTEM'},
    ]);
    expect(notes.single, 'Gemini kaynak deposunu kabul etmedi; cevap kaynaksız verildi.');

    // Kaynak kapalıyken araç eklenmez; Gemini 2.x'e düşünme ayarı gönderilmez.
    bodies.clear();
    await engines.ask(const AiModel(firm: AiFirm.gemini, id: 'gemini-2.5-flash'), 'K',
        system: 'S', text: 't', options: const AskOptions(thinking: 'high'));
    expect(bodies.single.containsKey('tools'), isFalse);
    expect(bodies.single.containsKey('generationConfig'), isFalse);
    expect(geminiThinkingLevel('gemma-3', 'auto'), 'high');
    expect(geminiThinkingLevel('gemini-4-neon', 'auto'), isNull);
  });
}
