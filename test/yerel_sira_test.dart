import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:egitim_asistani/app_services.dart';
import 'package:egitim_asistani/rag/cloud_engines.dart';
import 'package:egitim_asistani/rag/local_mode.dart';
import 'package:egitim_asistani/sinav/exam_answers.dart';
import 'package:egitim_asistani/sinav/exam_flow.dart';
import 'package:egitim_asistani/sinav/pdf_pages.dart';
import 'package:egitim_asistani/ui/engines_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Yerel yapay zeka yapay zeka listesinde: dört yer (kapalı, ilk sırada, son sırada, yalnız ötekilere ulaşılamazsa) Windows'taki
/// test_win/yerel.py ile aynı davranır.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in const ['egitim/system', 'com.llfbandit.record/messages']) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async => null);
    }
  });

  Future<AppServices> services(WidgetTester tester, Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues({'cloudEnabled': true, 'examSolver': 'multi', 'examReadAnswers': false, ...prefs});
    final s = await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('ea_yerel_sira');
      return AppServices.createAt(dir.path, libraryRoot: '${dir.path}/kutuphaneler');
    });
    final cfg = EngineConfig.defaults()
        .withKey(AiFirm.gemini, 'ANAHTAR')
        .withModel(AiFirm.gemini, 0, const AiModel(firm: AiFirm.gemini, id: 'gemini-x', name: 'Gemini X', sinav: true, rank: 1))!
        .withRace(waitSeconds: 0);
    await tester.runAsync(() => s!.settings.setEngines(cfg));
    return s!;
  }

  /// Öteki model: [option] şıkkını [delay] sonra verir; [fail] ise HTTP 500.
  void cloud(AppServices s, {String option = 'A', int delay = 20, bool fail = false, List<String>? log}) {
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async {
      await Future<void>.delayed(Duration(milliseconds: delay));
      log?.add('oteki');
      if (fail) return (status: 500, body: '{"error":{"message":"sunucu hatası"}}');
      return (
        status: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'Soru 1: $option şıkkı — gerekçe'},
                ],
              },
            },
          ],
        }),
      );
    });
  }

  /// Yerel model: [raw] cevabını [delay] sonra verir.
  void local(AppServices s, String raw, {int delay = 5, List<String>? log, List<String>? prompts}) {
    s.localChat = (system, prompt) async {
      expect(system, localExamSystem);
      prompts?.add(prompt);
      await Future<void>.delayed(Duration(milliseconds: delay));
      log?.add('yerel');
      return raw;
    };
  }

  Future<String> ask(AppServices s, AiModel m) => s.askModel(m, system: 'S', text: 'Soru 1 metni');

  Future<(RaceAnswer?, Object?, List<(String, bool, bool, List<String>)>)> solve(WidgetTester tester, AppServices s,
      {Future<String?> Function()? localText, int? expected}) async {
    final seen = <(String, bool, bool, List<String>)>[];
    RaceAnswer? out;
    Object? error;
    await tester.runAsync(() async {
      try {
        out = await s.solveSinav(
          (m) => ask(s, m),
          localText: localText ?? () async => '1. İki artı iki kaçtır?\nA) 3\nB) 4',
          expected: expected,
          onAnswer: (a, {required bool first, required bool speak}) => seen.add((a.model.label, first, speak, a.notes)),
        );
      } catch (e) {
        error = e;
      }
    });
    return (out, error, seen);
  }

  testWidgets('yalnız ötekilere ulaşılamazsa (varsayılan): ötekiler cevaplarsa yerel model hiç sorulmaz', (tester) async {
    final s = await services(tester, const {});
    expect(s.settings.localMode, 'fallback');
    final log = <String>[];
    cloud(s, log: log);
    local(s, 'Soru 1, B', log: log);
    expect(s.localMode, 'fallback');
    final (out, error, seen) = await solve(tester, s);
    expect(error, isNull);
    expect(out!.model.label, 'Gemini X');
    expect(log, ['oteki']);
    expect(seen.single.$1, 'Gemini X');
  });

  testWidgets('yalnız ötekilere ulaşılamazsa: öteki hata verince yerel model cevaplar, not düşülür', (tester) async {
    final s = await services(tester, const {});
    cloud(s, fail: true);
    final prompts = <String>[];
    local(s, '<think>x</think>**Soru 1:** b', prompts: prompts);
    final (out, error, seen) = await solve(tester, s, expected: 7);
    expect(error, isNull);
    expect(out!.model.label, localName);
    expect(out.text, 'Soru 1, B');
    expect(out.notes.first, localNoteFallback);
    expect(out.notes[1], startsWith('Ötekilerin hatası:'));
    expect(seen.single.$1, localName);
    expect(seen.single.$2, isTrue);
    expect(prompts.single, contains('Numarası okunamayan ilk soru 7. sorudur.'));
    expect(prompts.single, contains('İki artı iki'));
  });

  testWidgets('yalnız ötekilere ulaşılamazsa: soru yazısı yoksa ötekilerin hatası olduğu gibi kalır', (tester) async {
    final s = await services(tester, const {});
    cloud(s, fail: true);
    final log = <String>[];
    local(s, 'Soru 1, B', log: log);
    final (out, error, _) = await solve(tester, s, localText: () async => '  ');
    expect(out, isNull);
    expect(error, isA<EngineError>());
    expect((error as EngineError).message, contains('sunucu hatası'));
    expect(log, isEmpty, reason: 'yazı yoksa yerel model sorulmaz');
  });

  testWidgets('son sırada: önce ötekinin cevabı, sonra yerel model; farklı dediği soru nota ve sese eklenir', (tester) async {
    final s = await services(tester, const {'localMode': 'last'});
    final log = <String>[];
    cloud(s, option: 'A', log: log);
    local(s, 'Soru 1, B', log: log);
    final (out, error, seen) = await solve(tester, s);
    expect(error, isNull);
    expect(log, ['oteki', 'yerel']);
    expect(seen.single.$1, 'Gemini X', reason: 'ötekinin cevabı yerel model beklenmeden okunur');
    expect(out!.model.label, 'Gemini X');
    expect(out.notes.last, 'Yerel model 1 soruda farklı cevap verdi (Soru 1: B).');
    expect(out.localSay, 'Yerel model 1. soruda B dedi.');
  });

  testWidgets('yerel model çalışırken "meşgul" bildirilir (Sınav ekranı kamerayı kapatır); iş bitince kalkar', (tester) async {
    final s = await services(tester, const {'localMode': 'last'});
    cloud(s, option: 'A');
    final busy = <bool>[];
    s.localBusy.addListener(() => busy.add(s.localBusy.value));
    var during = false;
    s.localChat = (system, prompt) async {
      during = s.localBusy.value;
      return 'Soru 1, B';
    };
    await solve(tester, s);
    expect(during, isTrue, reason: 'model düşünürken meşgul');
    expect(busy, [true, false]);
    expect(s.localBusy.value, isFalse);
  });

  testWidgets('yerel model sırayla çalışır: aynı anda iki istek gelirse ikincisi birincinin bitmesini bekler', (tester) async {
    final s = await services(tester, const {});
    cloud(s, fail: true);
    var running = 0, peak = 0;
    s.localChat = (system, prompt) async {
      running++;
      if (running > peak) peak = running;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      running--;
      return 'Soru 1, C';
    };
    await tester.runAsync(() async {
      final results = await Future.wait([
        for (var i = 0; i < 3; i++)
          s.solveSinav((m) => ask(s, m), localText: () async => 'Soru metni $i'),
      ]);
      expect(results.map((r) => r.text).toSet(), {'Soru 1, C'});
    });
    expect(peak, 1);
    expect(s.localBusy.value, isFalse);
  });

  testWidgets('son sırada: yerel model de aynı derse yalnız not düşülür, söylenmez', (tester) async {
    final s = await services(tester, const {'localMode': 'last'});
    cloud(s, option: 'B');
    local(s, 'Soru 1, B');
    final (out, _, _) = await solve(tester, s);
    expect(out!.notes.last, 'Yerel model de aynı cevabı verdi (1 soru).');
    expect(out.localSay, '');
  });

  testWidgets('son sırada: ötekiler cevap veremezse yerel modelin cevabı kullanılır', (tester) async {
    final s = await services(tester, const {'localMode': 'last'});
    cloud(s, fail: true);
    local(s, 'Soru 1, C');
    final (out, error, seen) = await solve(tester, s);
    expect(error, isNull);
    expect(out!.model.label, localName);
    expect(out.notes.first, localNoteFallback);
    expect(seen.single.$1, localName);
  });

  testWidgets('ilk sırada: önce yerel modelin cevabı okunur, ötekinin farklı cevabı gelince yenilenip yeniden okunur', (tester) async {
    final s = await services(tester, const {'localMode': 'first'});
    final log = <String>[];
    cloud(s, option: 'A', delay: 80, log: log);
    local(s, 'Soru 1, B', delay: 5, log: log);
    final (out, error, seen) = await solve(tester, s);
    expect(error, isNull);
    expect(log, ['yerel', 'oteki']);
    expect(seen.length, 2);
    expect(seen[0].$1, localName);
    expect(seen[0].$2, isTrue, reason: 'ilk cevap');
    expect(seen[0].$3, isTrue, reason: 'okunur');
    expect(seen[0].$4, [localNoteFirst]);
    expect(seen[1].$1, 'Gemini X');
    expect(seen[1].$2, isFalse);
    expect(seen[1].$3, isTrue, reason: 'farklı: yeniden okunur');
    expect(out!.model.label, 'Gemini X');
    expect(out.notes.last, 'Gemini X farklı cevap verdi; cevap onunla yenilendi.');
  });

  testWidgets('ilk sırada: öteki önce gelse de yerel model beklenir; aynı cevap yeniden okunmaz', (tester) async {
    final s = await services(tester, const {'localMode': 'first'});
    cloud(s, option: 'B', delay: 5);
    local(s, 'Soru 1, B', delay: 80);
    final (out, _, seen) = await solve(tester, s);
    expect(seen.map((x) => x.$1).toList(), [localName, 'Gemini X']);
    expect(seen[1].$3, isFalse, reason: 'aynı cevap yeniden okunmaz');
    expect(out!.notes.last, 'Gemini X yerel modelle aynı cevabı verdi.');
  });

  testWidgets('ilk sırada: ötekiler cevap veremezse yerel modelin cevabı kalır', (tester) async {
    final s = await services(tester, const {'localMode': 'first'});
    cloud(s, fail: true);
    local(s, 'Soru 1, D');
    final (out, error, seen) = await solve(tester, s);
    expect(error, isNull);
    expect(out!.model.label, localName);
    expect(out.notes.last, startsWith('Öteki modeller cevap veremedi:'));
    expect(seen.single.$1, localName);
  });

  testWidgets('ilk sırada: yerel model cevap veremezse ötekinin cevabı ilk cevap olur', (tester) async {
    final s = await services(tester, const {'localMode': 'first'});
    cloud(s, option: 'A');
    local(s, 'Bilmiyorum.');
    final (out, _, seen) = await solve(tester, s);
    expect(seen.single.$1, 'Gemini X');
    expect(seen.single.$2, isTrue);
    expect(seen.single.$3, isTrue);
    expect(out!.model.label, 'Gemini X');
    expect(out.notes, contains('Yerel model cevap veremedi: cevap satırı yok'), reason: 'neden önce cevap vermediği nota yazılır');
  });

  testWidgets('ilk sırada: soru yazısı okunamadıysa ötekinin cevabına not düşülür', (tester) async {
    final s = await services(tester, const {'localMode': 'first'});
    cloud(s, option: 'A');
    local(s, 'Soru 1, B');
    final (out, _, _) = await solve(tester, s, localText: () async => '');
    expect(out!.model.label, 'Gemini X');
    expect(out.notes, contains(localNoteNoText));
  });

  testWidgets('yalnız yerel model: öteki modeller hiç sorulmaz, cevap yerel modelden okunur', (tester) async {
    final s = await services(tester, const {'localMode': 'only'});
    final log = <String>[];
    cloud(s, option: 'A', log: log);
    local(s, 'Soru 1, B', log: log);
    final (out, error, seen) = await solve(tester, s);
    expect(error, isNull);
    expect(log, ['yerel'], reason: 'öteki model sorulmaz');
    expect(out!.model.label, localName);
    expect(seen.single.$1, localName);
    expect(seen.single.$2, isTrue);
    expect(seen.single.$3, isTrue);
  });

  testWidgets('yalnız yerel model: yerel modele yazı verilemeyen iş ötekilere gitmez; model kurulu değilse açık hata', (tester) async {
    final s = await services(tester, const {'localMode': 'only'});
    final log = <String>[];
    cloud(s, option: 'A', log: log);
    local(s, 'Soru 1, B', log: log);
    Object? error;
    await tester.runAsync(() async {
      try {
        await s.solveSinav((m) => ask(s, m));
      } catch (e) {
        error = e;
      }
    });
    expect(error, isA<EngineError>());
    expect((error as EngineError).message, localNoteOnlyUnsupported);
    expect(log, isEmpty);
    // Model kurulu değil: ötekilere geçilmez
    final t = await services(tester, const {'localMode': 'only'});
    cloud(t, option: 'A', log: log);
    expect(t.localMode, 'only');
    final (out, err, _) = await solve(tester, t);
    expect(out, isNull);
    expect((err as EngineError).message, contains('model kurulu değil'));
    expect(log, isEmpty);
  });

  testWidgets('kapalı ya da model kurulu değil: yerel model kullanılmaz', (tester) async {
    final s = await services(tester, const {'localMode': 'off'});
    cloud(s, fail: true);
    final log = <String>[];
    local(s, 'Soru 1, B', log: log);
    expect(s.localMode, 'off');
    final (out, error, _) = await solve(tester, s);
    expect(out, isNull);
    expect(error, isA<EngineError>());
    expect(log, isEmpty);
    // Model kurulu değil (sınama işlevi de yok): ayar "ilk sırada" olsa da kapalı sayılır
    final t = await services(tester, const {'localMode': 'first'});
    expect(t.localMode, 'off');
  });

  testWidgets('Sınav: PDF gönderiminde ötekiler cevap veremezse yerel model PDF yazısını çözer; anahtarsız da gönderilir', (tester) async {
    final s = await services(tester, const {'examPdfPages': 10});
    // Anahtar silinir: öteki model yok. Yerel model listede olduğu için gönderim yine yapılır.
    await tester.runAsync(() => s.settings.setEngines(EngineConfig.defaults()));
    final prompts = <String>[];
    local(s, 'Soru 1, B\nSoru 2, c', prompts: prompts);
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_yerel_pdf'));
    final flow = ExamFlow(
      s,
      root: () async => dir,
      pdfReader: (path, {onPage, cancelled}) async => [
        PdfPageShot(Uint8List.fromList([0xFF, 0xD8, 1]), '1. Birinci soru\nA) x\nB) y'),
        PdfPageShot(Uint8List.fromList([0xFF, 0xD8, 2]), '2. İkinci soru\nA) x\nC) z'),
      ],
    );
    await tester.runAsync(() => flow.sendPdf('/yok/sorular.pdf', name: 'sorular.pdf'));
    expect(flow.error, '');
    expect(prompts.single, contains('Birinci soru'));
    expect(prompts.single, contains('İkinci soru'));
    expect(flow.session.rows.map((r) => (r.number, r.option)).toList(), [(1, 'B'), (2, 'C')]);
    // Öteki model girilmemiş: yerel model tek başına sorulur, "anahtar girilmemiş" denenmez
    expect(flow.notes, contains(localNoteNoCloud));
    flow.dispose();
  });

  testWidgets('öteki model girilmemişse: "anahtar girilmemiş" yerine yerel modelin hatası; tarama saklanmaz uyarısı yerine yerel neden', (tester) async {
    for (final mode in const ['fallback', 'first', 'last']) {
      final s = await services(tester, {'localMode': mode});
      await tester.runAsync(() => s.settings.setEngines(EngineConfig.defaults()));
      final log = <String>[];
      cloud(s, log: log);
      s.localChat = (system, prompt) async => throw Exception('Generation failed (Exception: Tokenization failed or prompt too long)');
      final (out, error, _) = await solve(tester, s);
      expect(out, isNull, reason: mode);
      expect((error as EngineError).message, startsWith('Yerel model cevap veremedi'), reason: mode);
      expect(error.message, isNot(contains('anahtar')), reason: mode);
      expect(log, isEmpty, reason: mode);
      // Yerel model cevap verince cevap ondan gelir, not düşülür
      local(s, 'Soru 1, B');
      final (ok, err, seen) = await solve(tester, s);
      expect(err, isNull, reason: mode);
      expect(ok!.model.label, localName, reason: mode);
      expect(seen.single.$4, contains(localNoteNoCloud), reason: mode);
    }
  });

  testWidgets('uzun soru yazısı (iPhone, bağlam 2048): parçalara bölünüp sırayla sorulur; kamera bir kez kapanır', (tester) async {
    final s = await services(tester, const {'localMode': 'only'});
    s.localContext = 2048;
    final prompts = <String>[];
    var limit = 3300;
    s.localChat = (system, prompt) async {
      prompts.add(prompt);
      if (prompt.length > limit) throw Exception('Generation failed (Exception: Tokenization failed or prompt too long)');
      final nums = RegExp(r'^(\d+)\. Soru', multiLine: true).allMatches(prompt).map((m) => m.group(1));
      return nums.map((n) => 'Soru $n, B').join('\n');
    };
    final busy = <bool>[];
    s.localBusy.addListener(() => busy.add(s.localBusy.value));
    final text = [for (var n = 1; n <= 12; n++) '$n. Soru $n metni ${'uzun söz ' * 60}\nA) bir\nB) iki\nC) üç'].join('\n');
    expect(text.length, greaterThan(6000));
    final (out, error, _) = await solve(tester, s, localText: () async => text, expected: 1);
    expect(error, isNull);
    expect(parseAnswerLines(answersPart(out!.text)).map((a) => a.number).toList(), [for (var n = 1; n <= 12; n++) n]);
    expect(prompts.length, greaterThan(1));
    expect(prompts.every((p) => p.length <= 3300), isTrue);
    expect(busy, [true, false]);
    // Bir parça yine sığmazsa ikiye bölünür
    s.localContext = 4096;
    limit = 3800;
    prompts.clear();
    final (out2, error2, _) = await solve(tester, s, localText: () async => text, expected: 1);
    expect(error2, isNull);
    expect(parseAnswerLines(answersPart(out2!.text)).length, 12);
    expect(prompts.first.length, greaterThan(3800));
    expect(prompts.skip(1).every((p) => p.length <= 3800), isTrue);
  });

  testWidgets('Sınav: son sırada PDF gönderiminde yerel modelin farklı dediği "sıradaki soru"dan önce söylenir', (tester) async {
    final s = await services(tester, const {'examPdfPages': 10, 'localMode': 'last', 'examReadAnswers': true});
    cloud(s, option: 'A');
    local(s, 'Soru 1, B');
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_yerel_pdf2'));
    final flow = ExamFlow(
      s,
      root: () async => dir,
      pdfReader: (path, {onPage, cancelled}) async => [PdfPageShot(Uint8List.fromList([0xFF, 0xD8, 1]), '1. Birinci soru\nA) x\nB) y')],
    );
    final said = <String>[];
    flow.onSay = said.add;
    await tester.runAsync(() => flow.sendPdf('/yok/sorular.pdf', name: 'sorular.pdf'));
    expect(flow.error, '');
    expect(flow.session.rows.single.option, startsWith('A'));
    expect(said, contains('Yerel model 1. soruda B dedi.'));
    expect(said.last, startsWith('Sıradaki soru'));
    expect(said.indexOf('Yerel model 1. soruda B dedi.'), lessThan(said.length - 1));
    flow.dispose();
  });

  testWidgets('ayar ekranı: yapay zeka listesinde Yerel model ve dört seçenekli sırası var', (tester) async {
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    final s = await services(tester, const {});
    await tester.pumpWidget(MaterialApp(home: EnginesScreen(services: s)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(localName), findsOneWidget);
    await tester.tap(find.text(localName));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    final selector = find.byKey(const Key('localMode'));
    expect(selector, findsOneWidget);
    final dropdown = tester.widget<DropdownButton<String>>(selector);
    expect(dropdown.items!.map((e) => e.value).toList(), ['fallback', 'first', 'last', 'only', 'off']);
    expect(dropdown.value, 'fallback');
    expect(find.textContaining('Yerel model resim göremez'), findsOneWidget);
    await tester.runAsync(() async => dropdown.onChanged!('last'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(s.settings.localMode, 'last');
    expect(tester.widget<DropdownButton<String>>(selector).value, 'last');
  });
}
