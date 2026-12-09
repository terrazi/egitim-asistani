import 'dart:convert';
import 'dart:io';

import 'package:egitim_asistani/rag/cloud_engines.dart';
import 'package:flutter_test/flutter_test.dart';

AiModel _m(AiFirm f, String id, {int rank = 5, bool sinav = true, bool egitim = false}) =>
    AiModel(firm: f, id: id, name: id, sinav: sinav, egitim: egitim, rank: rank);

Future<String> _later(int ms, String text) => Future<String>.delayed(Duration(milliseconds: ms), () => text);

void main() {
  group('Firma ve model ayarları', () {
    test('her firmada 6 yuva vardır; varsayılanda hiçbir model işaretli değildir', () {
      final c = EngineConfig.defaults();
      for (final f in AiFirm.values) {
        expect(c.models[f]!.length, EngineConfig.slots);
      }
      expect(c.active(AiScope.sinav), isEmpty);
      expect(c.active(AiScope.egitim), isEmpty);
    });

    test('bir firmadan bölüm başına en çok 3 model işaretlenir', () {
      var c = EngineConfig.defaults().withKey(AiFirm.gemini, 'k');
      for (var i = 0; i < 3; i++) {
        c = c.withModel(AiFirm.gemini, i, _m(AiFirm.gemini, 'g$i'))!;
      }
      expect(c.withModel(AiFirm.gemini, 3, _m(AiFirm.gemini, 'g3')), isNull, reason: 'dördüncü Sınav işareti reddedilir');
      // Eğitim ayrı sayılır: aynı firmada Eğitim için de 3 model işaretlenebilir.
      final e = c.withModel(AiFirm.gemini, 3, _m(AiFirm.gemini, 'g3', sinav: false, egitim: true));
      expect(e, isNotNull);
      expect(e!.active(AiScope.sinav).length, 3);
      expect(e.active(AiScope.egitim).length, 1);
    });

    test('anahtarı girilmemiş firmanın modelleri kullanılmaz; sıra üstünlüğe göredir', () {
      var c = EngineConfig.defaults()
          .withModel(AiFirm.claude, 0, _m(AiFirm.claude, 'c', rank: 1))!
          .withModel(AiFirm.gemini, 0, _m(AiFirm.gemini, 'g', rank: 3))!
          .withModel(AiFirm.openai, 0, _m(AiFirm.openai, 'o', rank: 2))!;
      expect(c.active(AiScope.sinav), isEmpty);
      c = c.withKey(AiFirm.gemini, 'k1').withKey(AiFirm.claude, 'k2');
      expect(c.active(AiScope.sinav).map((m) => m.id).toList(), ['c', 'g']);
      c = c.withKey(AiFirm.openai, 'k3');
      expect(c.active(AiScope.sinav).map((m) => m.id).toList(), ['c', 'o', 'g']);
    });

    test('ayar kaydedilip geri okunur; bozuk kayıt varsayılana döner', () {
      final c = EngineConfig.defaults()
          .withKey(AiFirm.modal, 'https://x.modal.run/v1')
          .withModel(AiFirm.modal, 0, _m(AiFirm.modal, 'qwen-vision', rank: 4, egitim: true))!
          .withRace(count: 3, override: false, waitSeconds: 45);
      final back = EngineConfig.decode(c.encode());
      expect(back.keys[AiFirm.modal], 'https://x.modal.run/v1');
      expect(back.models[AiFirm.modal]!.first.rank, 4);
      expect(back.models[AiFirm.modal]!.first.egitim, isTrue);
      expect(back.raceCount, 3);
      expect(back.raceOverride, isFalse);
      expect(back.raceWaitSeconds, 45);
      expect(EngineConfig.decode('{bozuk').active(AiScope.sinav), isEmpty);
      expect(EngineConfig.decode(null).models[AiFirm.gemini]!.first.id, isNotEmpty);
    });
  });

  group('Yarış (Sınav: aynı anda sorma)', () {
    final hizli = _m(AiFirm.gemini, 'hizli', rank: 2);
    final ust = _m(AiFirm.claude, 'ust', rank: 1);

    test('ilk gelen okunur; üst sıradaki gelince cevap değişir ve yeniden okunur', () async {
      final log = <String>[];
      final r = await raceModels(
        [ust, hizli],
        (m) => m.id == 'hizli' ? _later(20, 'A') : _later(120, 'B'),
        onAnswer: (a, {required bool first, required bool speak}) => log.add('${a.model.id}:$first:$speak'),
      );
      expect(log, ['hizli:true:true', 'ust:false:true']);
      expect(r.model.id, 'ust');
      expect(r.text, 'B');
    });

    test('"cevabı değiştir" kapalıysa ilk gelen kalır', () async {
      final log = <String>[];
      final r = await raceModels(
        [ust, hizli],
        (m) => m.id == 'hizli' ? _later(20, 'A') : _later(100, 'B'),
        override: false,
        onAnswer: (a, {required bool first, required bool speak}) => log.add(a.model.id),
      );
      expect(log, ['hizli']);
      expect(r.model.id, 'hizli');
    });

    test('"yeniden oku" kapalıysa cevap sessizce değişir', () async {
      final log = <String>[];
      await raceModels(
        [ust, hizli],
        (m) => m.id == 'hizli' ? _later(20, 'A') : _later(100, 'B'),
        reread: false,
        onAnswer: (a, {required bool first, required bool speak}) => log.add('${a.model.id}:$speak'),
      );
      expect(log, ['hizli:true', 'ust:false']);
    });

    test('cevap sayısı 1 ise yalnız ilk gelen değerlendirilir, üst model beklenmez', () async {
      final sw = Stopwatch()..start();
      final r = await raceModels([ust, hizli], (m) => m.id == 'hizli' ? _later(20, 'A') : _later(800, 'B'), count: 1);
      expect(r.model.id, 'hizli');
      expect(sw.elapsedMilliseconds, lessThan(500));
    });

    test('ilk gelen zaten en üst sıradaysa öbürleri beklenmez', () async {
      final sw = Stopwatch()..start();
      final r = await raceModels([ust, hizli], (m) => m.id == 'ust' ? _later(20, 'B') : _later(800, 'A'), count: 3);
      expect(r.model.id, 'ust');
      expect(sw.elapsedMilliseconds, lessThan(500));
    });

    test('bekleme süresi dolunca eldeki cevapla biter', () async {
      final sw = Stopwatch()..start();
      final r = await raceModels(
        [ust, hizli],
        (m) => m.id == 'hizli' ? _later(20, 'A') : _later(2000, 'B'),
        count: 3,
        wait: const Duration(milliseconds: 150),
      );
      expect(r.model.id, 'hizli');
      expect(sw.elapsedMilliseconds, lessThan(1200));
    });

    test('bir model hata verirse yarış sürer; hepsi hata verirse hata döner', () async {
      final errors = <String>[];
      final r = await raceModels(
        [ust, hizli],
        (m) => m.id == 'ust' ? Future<String>.error(const EngineError('kota')) : _later(30, 'A'),
        onError: (m, e) => errors.add(m.id),
      );
      expect(r.model.id, 'hizli');
      expect(errors, ['ust']);
      await expectLater(
        raceModels([ust, hizli], (m) => Future<String>.error(const EngineError('yok'))),
        throwsA(isA<EngineError>()),
      );
      await expectLater(raceModels(const [], (m) => _later(1, 'x')), throwsA(isA<EngineError>()));
    });

    test('Eğitim: modeller üstünlük sırasıyla denenir, ilk başarılı cevap döner', () async {
      final tried = <String>[];
      final r = await firstAnswer([ust, hizli], (m) {
        tried.add(m.id);
        return m.id == 'ust' ? Future<String>.error(const EngineError('kota')) : _later(5, 'açıklama');
      });
      expect(tried, ['ust', 'hizli']);
      expect(r.model.id, 'hizli');
      expect(r.text, 'açıklama');
    });
  });

  group('Firma istekleri', () {
    test('akıl yürütme ayıklanır', () {
      expect(stripReasoning('<think>uzun düşünce</think>Soru 1: A şıkkı'), 'Soru 1: A şıkkı');
      expect(stripReasoning('düşünüyorum...\n=== CEVAPLAR ===\nSoru 1: B şıkkı'), 'Soru 1: B şıkkı');
      expect(stripReasoning('  düz cevap  '), 'düz cevap');
    });

    test('Gemini: anahtar başlıkta, görüntü inlineData olarak gider', () async {
      late Uri uri;
      late Map<String, String> headers;
      late Map<String, dynamic> body;
      final e = CloudEngines(post: (u, h, b, t) async {
        uri = u;
        headers = h;
        body = (jsonDecode(b) as Map).cast<String, dynamic>();
        return (
          status: 200,
          body: jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'gizli düşünce', 'thought': true},
                    {'text': 'Soru 1: C şıkkı'},
                  ],
                },
              },
            ],
          }),
        );
      });
      final out = await e.ask(_m(AiFirm.gemini, 'gemini-3.8-flash'), 'ANAHTAR',
          system: 'sistem', text: 'çöz', jpeg: utf8.encode('jpg'));
      expect(out, 'Soru 1: C şıkkı');
      expect(uri.toString(), contains('models/gemini-3.8-flash:generateContent'));
      expect(headers['x-goog-api-key'], 'ANAHTAR');
      final parts = ((body['contents'] as List).first as Map)['parts'] as List;
      expect((parts.first as Map).containsKey('inlineData'), isTrue);
      expect((parts.last as Map)['text'], 'çöz');
    });

    test('Claude: sistem ayrı alanda, görüntü base64 blok', () async {
      late Map<String, dynamic> body;
      late Map<String, String> headers;
      final e = CloudEngines(post: (u, h, b, t) async {
        headers = h;
        body = (jsonDecode(b) as Map).cast<String, dynamic>();
        return (
          status: 200,
          body: jsonEncode({
            'content': [
              {'type': 'text', 'text': 'Cevap: D şıkkı'},
            ],
          }),
        );
      });
      final out = await e.ask(_m(AiFirm.claude, 'claude-sonnet-5-5'), 'sk-ant',
          system: 'sistem', text: 'çöz', jpeg: utf8.encode('jpg'));
      expect(out, 'Cevap: D şıkkı');
      expect(headers['x-api-key'], 'sk-ant');
      expect(headers['anthropic-version'], isNotEmpty);
      expect(body['system'], 'sistem');
      final content = ((body['messages'] as List).first as Map)['content'] as List;
      expect((content.first as Map)['type'], 'image');
    });

    test('ChatGPT: max_completion_tokens reddedilirse max_tokens ile yeniden dener', () async {
      final fields = <String>[];
      final e = CloudEngines(post: (u, h, b, t) async {
        final body = (jsonDecode(b) as Map).cast<String, dynamic>();
        fields.add(body.containsKey('max_completion_tokens') ? 'max_completion_tokens' : 'max_tokens');
        if (fields.length == 1) {
          return (status: 400, body: '{"error":{"message":"Unsupported parameter: use max_tokens instead"}}');
        }
        expect(h['Authorization'], 'Bearer sk-oa');
        return (
          status: 200,
          body: jsonEncode({
            'choices': [
              {
                'message': {'content': 'Soru 2: E şıkkı'},
              },
            ],
          }),
        );
      });
      final out = await e.ask(_m(AiFirm.openai, 'gpt-5.1'), 'sk-oa', system: 's', text: 'çöz');
      expect(out, 'Soru 2: E şıkkı');
      expect(fields, ['max_completion_tokens', 'max_tokens']);
    });

    test('Modal: /v1 adresi görme sunucusu, diğer adres "sor" (RAG) sayılır', () async {
      final seen = <String>[];
      final e = CloudEngines(post: (u, h, b, t) async {
        seen.add(u.toString());
        final body = (jsonDecode(b) as Map).cast<String, dynamic>();
        if (u.path.endsWith('/chat/completions')) {
          expect(body['model'], 'qwen-vision');
          return (
            status: 200,
            body: jsonEncode({
              'choices': [
                {
                  'message': {'content': '<think>x</think>Soru 1: A şıkkı'},
                },
              ],
            }),
          );
        }
        expect(body['soru'], 'çöz');
        return (status: 200, body: jsonEncode({'cevap': 'Kaynaklı cevap', 'kaynaklar': []}));
      });
      final m = _m(AiFirm.modal, 'qwen-vision');
      expect(await e.ask(m, 'https://a.modal.run/v1/', system: 's', text: 'çöz'), 'Soru 1: A şıkkı');
      expect(await e.ask(m, 'https://b.modal.run', system: 's', text: 'çöz'), 'Kaynaklı cevap');
      expect(seen, ['https://a.modal.run/v1/chat/completions', 'https://b.modal.run']);
    });

    test('gerçek ağ katmanı: yerel sunucuya HTTP ile gider, Türkçe metin bozulmadan döner', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final port = server.port;
      late Map<String, dynamic> got;
      String? auth;
      String? type;
      server.listen((request) async {
        auth = request.headers.value('authorization');
        type = request.headers.contentType?.mimeType;
        got = (jsonDecode(await utf8.decoder.bind(request).join()) as Map).cast<String, dynamic>();
        request.response.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
        request.response.add(utf8.encode(jsonEncode({
          'choices': [
            {
              'message': {'content': 'Soru 3: Ç şıkkı — öğrenci ığdır'},
            },
          ],
        })));
        await request.response.close();
      });
      try {
        final out = await CloudEngines().ask(
          _m(AiFirm.modal, 'qwen-vision'),
          'http://127.0.0.1:$port/v1',
          system: 'şöyle çöz',
          text: 'Soruyu çöz: ığüşöç',
          jpeg: utf8.encode('jpg'),
        );
        expect(out, 'Soru 3: Ç şıkkı — öğrenci ığdır');
        expect(auth, 'Bearer modal');
        expect(type, 'application/json');
        final messages = got['messages'] as List;
        expect((messages.first as Map)['content'], 'şöyle çöz');
        final content = (messages.last as Map)['content'] as List;
        expect(((content.first as Map)['image_url'] as Map)['url'], startsWith('data:image/jpeg;base64,'));
        expect((content.last as Map)['text'], 'Soruyu çöz: ığüşöç');
      } finally {
        await server.close(force: true);
      }
      // Sunucu kapalıyken anlaşılır hata (uygulama yedek yola geçer).
      await expectLater(
        CloudEngines(timeout: const Duration(seconds: 5))
            .ask(_m(AiFirm.modal, 'qwen-vision'), 'http://127.0.0.1:$port/v1', system: '', text: 'x'),
        throwsA(isA<EngineError>()),
      );
    });

    test('anahtar yok, yetkisiz anahtar, kota ve boş cevap anlaşılır hata verir', () async {
      final m = _m(AiFirm.claude, 'claude-sonnet-5-5');
      Future<String> withStatus(int status, String body) =>
          CloudEngines(post: (u, h, b, t) async => (status: status, body: body)).ask(m, 'k', system: '', text: 'x');
      await expectLater(CloudEngines(post: (u, h, b, t) async => (status: 200, body: '{}')).ask(m, ' ', system: '', text: 'x'),
          throwsA(isA<EngineError>()));
      await expectLater(withStatus(401, '{}'), throwsA(predicate((e) => e is EngineError && e.status == 401)));
      await expectLater(withStatus(429, '{}'), throwsA(predicate((e) => e is EngineError && e.status == 429)));
      await expectLater(withStatus(200, '{"content":[]}'), throwsA(isA<EngineError>()));
      await expectLater(withStatus(200, 'json değil'), throwsA(isA<EngineError>()));
    });
  });
}
