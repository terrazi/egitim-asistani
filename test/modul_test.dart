import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:egitim_asistani/app_services.dart';
import 'package:egitim_asistani/core/exam_timer.dart';
import 'package:egitim_asistani/rag/cloud_engines.dart';
import 'package:egitim_asistani/sinav/exam_commands.dart';
import 'package:egitim_asistani/sinav/exam_flow.dart';
import 'package:egitim_asistani/sinav/exam_frames.dart';
import 'package:egitim_asistani/sinav/exam_session.dart';
import 'package:egitim_asistani/sinav/pdf_pages.dart';
import 'package:egitim_asistani/ui/engines_screen.dart';
import 'package:egitim_asistani/ui/learn_screen.dart';
import 'package:egitim_asistani/ui/main_shell.dart';
import 'package:egitim_asistani/ui/module_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ekran sınamaları: ana ekrandaki modül seçimi, modüllerin ayrılığı,
/// zamanlayıcının yalnız Sınav'ı açması, firma/model ayarları ve Öğrenme ekranı.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Telefonun yerel kanalı testte yok: boş cevap verir.
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in const ['egitim/system', 'com.llfbandit.record/messages']) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async => null);
    }
  });

  Future<AppServices> services(WidgetTester tester, Map<String, Object> prefs) async {
    // İnternet kapalı: testte hiçbir sunucuya istek gitmez.
    SharedPreferences.setMockInitialValues({'cloudEnabled': false, ...prefs});
    final s = await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('ea_modul_test');
      final created = await AppServices.createAt(dir.path, libraryRoot: '${dir.path}/kutuphaneler');
      return created;
    });
    return s!;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  testWidgets('ana ekranda Sınav ve Eğitim modülleri seçilir; modüller ayrıdır', (tester) async {
    // Uzun ekran: model paketi uyarısı da görünürken iki modül kartı ekrana sığsın.
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    final s = await services(tester, const {});
    await tester.pumpWidget(MaterialApp(home: ModuleHome(services: s)));
    await settle(tester);
    expect(find.text('Eğitim Asistanım'), findsOneWidget);
    expect(find.text('Model paketi kurulu değil'), findsOneWidget, reason: 'paket yokken ana ekranda uyarı görünür');
    expect(find.text('Sınav'), findsOneWidget);
    expect(find.text('Eğitim'), findsOneWidget);
    expect(find.byType(MainShell), findsNothing, reason: 'modül seçilmeden hiçbir bölüm açılmaz');

    await tester.tap(find.text('Sınav'));
    await settle(tester);
    expect(find.text('Soru Çöz'), findsWidgets);
    expect(find.text('Ana ekran'), findsOneWidget);
    expect(find.text('Öğrenme'), findsNothing, reason: 'Sınav modülünde Eğitim bölümleri yoktur');
    expect(MainShell.openExams, 1);

    await tester.tap(find.text('Ana ekran'));
    await settle(tester);
    expect(find.byType(MainShell), findsNothing);
    expect(MainShell.openExams, 0);

    await tester.tap(find.text('Eğitim'));
    await settle(tester);
    expect(find.text('Kitaplarım'), findsWidgets);
    expect(find.text('Bilgi Bankası'), findsWidgets);
    expect(find.text('Soru Çöz'), findsNothing, reason: 'Eğitim modülünde Sınav bölümü yoktur');
    expect(find.byType(LearnScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('zamanlayıcı saati gelince doğrudan Sınav açılır; Eğitim asla kendiliğinden açılmaz', (tester) async {
    final now = DateTime.now();
    final s = await services(tester, {'examTimerEnabled': true, 'examTimerMinutes': now.hour * 60 + now.minute});
    await tester.pumpWidget(MaterialApp(home: ModuleHome(services: s)));
    await settle(tester);
    expect(find.text('Soru Çöz'), findsWidgets, reason: 'saatinde açılan uygulama doğrudan Sınav bölümüne girer');
    expect(find.byType(LearnScreen), findsNothing);
    expect(s.settings.examTimerFired, ExamTimer.dayKey(now));
    await tester.pumpWidget(const SizedBox());

    // Zamanlayıcı kapalıyken ana ekranda kalınır.
    final s2 = await services(tester, const {'examTimerEnabled': false});
    await tester.pumpWidget(MaterialApp(home: ModuleHome(services: s2)));
    await settle(tester);
    expect(find.byType(MainShell), findsNothing);

    // startIn ile Eğitim istenirse bile kendiliğinden açılmaz (yalnız Sınav açılabilir).
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(home: ModuleHome(services: s2, startIn: ShellMode.egitim)));
    await settle(tester);
    expect(find.byType(MainShell), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('firma ekranı: dört firma, işaretli modeller özeti ve en çok 3 model sınırı', (tester) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    final s = await services(tester, const {'cloudEnabled': true, 'examSolver': 'multi'});
    var cfg = s.settings.engines.withKey(AiFirm.claude, 'sk-ant-deneme');
    for (var i = 0; i < 3; i++) {
      cfg = cfg.withModel(AiFirm.claude, i, cfg.models[AiFirm.claude]![i].copyWith(sinav: true))!;
    }
    await tester.runAsync(() => s.settings.setEngines(cfg));
    await tester.pumpWidget(MaterialApp(home: EnginesScreen(services: s)));
    await settle(tester);
    for (final f in AiFirm.values) {
      expect(find.text(f.label), findsOneWidget);
    }
    expect(find.textContaining('Claude Sonnet 5.5 [1]'), findsOneWidget, reason: 'Sınav için işaretli modeller özeti');
    expect(s.activeModels(AiScope.sinav).length, 3);
    expect(s.activeModels(AiScope.egitim), isEmpty);
    // Ekrandan işaretleme: Gemini'nin ilk modelini Sınav için işaretle.
    await tester.tap(find.text(AiFirm.gemini.label));
    await settle(tester);
    expect(find.text('1. model'), findsOneWidget);
    expect(s.settings.engines.models[AiFirm.gemini]!.first.sinav, isFalse);
    await tester.tap(find.widgetWithText(FilterChip, 'Sınav').first);
    await settle(tester);
    expect(s.settings.engines.models[AiFirm.gemini]!.first.sinav, isTrue, reason: 'işaret ayara yazılır');
    await tester.tap(find.widgetWithText(FilterChip, 'Eğitim').first);
    await settle(tester);
    expect(s.settings.engines.models[AiFirm.gemini]!.first.egitim, isTrue);
    // Dördüncü model yuvasına kimlik yazıp Sınav için işaretlemek reddedilir.
    final fourth = cfg.withModel(AiFirm.claude, 3, const AiModel(firm: AiFirm.claude, id: 'claude-x', sinav: true));
    expect(fourth, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Sınav: işaretli modellere aynı anda sorulur; üst sıradaki model gelince cevap değişir', (tester) async {
    final s = await services(tester, const {'cloudEnabled': true, 'interactionMode': 'goruntulu', 'examSolver': 'multi'});
    final cfg = EngineConfig.defaults()
        .withKey(AiFirm.gemini, 'g-anahtar')
        .withKey(AiFirm.claude, 'c-anahtar')
        .withModel(AiFirm.gemini, 0,
            const AiModel(firm: AiFirm.gemini, id: 'gemini-x', name: 'Hızlı Gemini', sinav: true, rank: 2))!
        .withModel(AiFirm.claude, 0,
            const AiModel(firm: AiFirm.claude, id: 'claude-x', name: 'Üst Claude', sinav: true, rank: 1))!;
    await tester.runAsync(() => s.settings.setEngines(cfg));
    final asked = <String>[];
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async {
      final claude = uri.host.contains('anthropic');
      asked.add(claude ? 'claude' : 'gemini');
      await Future<void>.delayed(Duration(milliseconds: claude ? 900 : 100));
      return (
        status: 200,
        body: jsonEncode(claude
            ? {
                'content': [
                  {'type': 'text', 'text': 'Soru 1: B şıkkı — üst model'},
                ],
              }
            : {
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': 'Soru 1: A şıkkı — hızlı model'},
                      ],
                    },
                  },
                ],
              }),
      );
    });
    await tester.pumpWidget(MaterialApp(home: MainShell(services: s, mode: ShellMode.sinav, initialIndex: 1)));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Aşağıdakilerden hangisi doğrudur? A) bir B) iki');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 50));
    expect(asked.toSet(), {'gemini', 'claude'}, reason: 'iki firmaya aynı anda soruldu');
    expect(find.text('Cevaplayan: Hızlı Gemini'), findsOneWidget, reason: 'ilk gelen cevap hemen gösterilir');
    expect(tester.widget<TextField>(find.byType(TextField).first).enabled, isTrue,
        reason: 'ilk cevaptan sonra ekran serbest: üst model arka planda beklenir');
    expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget, reason: 'kamera düğmesi Sınav ekranında hep var');
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Üst sıradaki Üst Claude ile güncellendi'), findsOneWidget);
    expect(find.text('Cevaplayan: Hızlı Gemini'), findsNothing, reason: 'cevap üst sıradaki modelle değişti');
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Sınav: "durdur" bekleyen isteği bırakır, ekran serbest kalır; ek soruda önceki konuşma gider', (tester) async {
    final s = await services(tester, const {'cloudEnabled': true, 'interactionMode': 'goruntulu', 'examSolver': 'multi'});
    final cfg = EngineConfig.defaults().withKey(AiFirm.claude, 'c-anahtar').withModel(
        AiFirm.claude, 0, const AiModel(firm: AiFirm.claude, id: 'claude-x', name: 'Yavaş Claude', sinav: true, rank: 1))!;
    await tester.runAsync(() => s.settings.setEngines(cfg));
    var delayMs = 5000;
    final bodies = <String>[];
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async {
      bodies.add(body);
      await Future<void>.delayed(Duration(milliseconds: delayMs));
      return (
        status: 200,
        body: jsonEncode({
          'content': [
            {'type': 'text', 'text': 'Cevap: B şıkkı — deneme'},
          ],
        }),
      );
    });
    await tester.pumpWidget(MaterialApp(home: MainShell(services: s, mode: ShellMode.sinav, initialIndex: 1)));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'İlk soru hangisidir? A) bir B) iki');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<TextField>(find.byType(TextField).first).enabled, isFalse, reason: 'cevap beklenirken yazı alanı kapalı');
    await tester.tap(find.byIcon(Icons.stop_circle_outlined));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Durduruldu'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField).first).enabled, isTrue, reason: 'durdurunca ekran serbest');
    await tester.pump(const Duration(milliseconds: 5200)); // geç gelen cevap yok sayılır
    expect(find.textContaining('Cevaplayan: Yavaş Claude'), findsNothing);
    expect(find.text('Durduruldu'), findsOneWidget);

    // Yeni soru cevaplanır; ardından ek soruda önceki konuşma modele gider.
    delayMs = 50;
    await tester.enterText(find.byType(TextField).first, 'İkinci soru hangisidir? A) bir B) iki');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Cevaplayan: Yavaş Claude'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Neden B?');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 50));
    expect(bodies.last, contains('Önceki konuşma'));
    expect(bodies.last, contains('İkinci soru hangisidir?'));
    expect(bodies.last, contains('Yeni soru: Neden B?'));
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Sınav: tarama -> kare seçimi -> yapay zeka -> kayıt; yeni test ve kötü tarama', (tester) async {
    final s = await services(tester, const {'cloudEnabled': true, 'examReadAnswers': false, 'examScanSeconds': 10});
    final cfg = EngineConfig.defaults()
        .withKey(AiFirm.gemini, 'ANAHTAR')
        .withModel(AiFirm.gemini, 0, const AiModel(firm: AiFirm.gemini, id: 'gemini-x', name: 'Gemini X', sinav: true, rank: 1))!;
    await tester.runAsync(() => s.settings.setEngines(cfg));
    final bodies = <String>[];
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async {
      bodies.add(body);
      return (
        status: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'düşünüyorum\n=== CEVAPLAR ===\nSoru 1, A, Bir || kök bir sorusu || şık\nSoru 2, Denizli, İki'},
                ],
              },
            },
          ],
        }),
      );
    });
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_sinav'));
    var sharp = 400.0;
    var k = 0;
    final flow = ExamFlow(
      s,
      // her kare farklı bir görüntü (imza) gösterir: "aynı görüntü" diye azaltılmaz
      measure: (jpeg) async => FrameMeasure(
        sharp,
        1.0,
        Float32List(signatureRows * signatureCols)..fillRange(0, signatureRows * signatureCols, (k++ * 5).toDouble()),
        null,
      ),
      root: () async => dir,
    );
    var n = 0;
    Future<Uint8List?> grab() async {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      return Uint8List.fromList([0xFF, 0xD8, n++ & 0xFF]);
    }

    await tester.runAsync(() => flow.startScan(grab));
    expect(flow.error, '');
    expect(bodies.length, 1);
    expect('inlineData'.allMatches(bodies.single).length, greaterThan(3), reason: 'birden çok kare tek istekte gider');
    expect(bodies.single, contains('Sen bir sınav okuyucu'), reason: 'Windows ile aynı sistem talimatı');
    expect(flow.session.rows.map((r) => r.fileLine).toList(), ['1. Soru / A şıkkı / Bir', '2. Soru / D şıkkı / İki']);
    expect(flow.session.expected, 3);
    expect(flow.status, 'Hazır. 2 cevap alındı; sıradaki soru 3.');
    final files = dir!.listSync(recursive: true).whereType<File>().map((f) => f.path.split('/').last).toList();
    expect(files, contains('cevaplar.txt'));
    expect(ExamSession.decode(s.settings.examSession).expected, 3, reason: 'kaldığı yerden devam için saklanır');

    // kötü tarama (net kare yok): gönderilmez
    sharp = 5.0;
    await tester.runAsync(() => flow.startScan(grab));
    expect(bodies.length, 1);
    expect(flow.error, rejectedText);
    expect(flow.scanReport, contains('GÖNDERİLMEDİ'));

    expect(await tester.runAsync(flow.clear), isTrue);
    expect(flow.session.rows, isEmpty);
    expect(flow.session.expected, 1);
    flow.dispose();
  });

  testWidgets('Sınav: PDF parçalar hâlinde gider, cevaplar belge sırasıyla kaydedilir; bozuk parça not edilir', (tester) async {
    final s = await services(tester, const {'cloudEnabled': true, 'examReadAnswers': false, 'examPdfPages': 2, 'examSolver': 'multi'});
    final cfg = EngineConfig.defaults()
        .withKey(AiFirm.gemini, 'ANAHTAR')
        .withModel(AiFirm.gemini, 0, const AiModel(firm: AiFirm.gemini, id: 'gemini-x', name: 'Gemini X', sinav: true, rank: 1))!;
    await tester.runAsync(() => s.settings.setEngines(cfg));
    final bodies = <String>[];
    var running = 0, peak = 0;
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async {
      bodies.add(body);
      running++;
      if (running > peak) peak = running;
      // İlk parça EN GEÇ cevaplanır: kayıt yine belge sırasıyla olmalı.
      final first = body.contains('1-2. sayfa');
      await Future<void>.delayed(Duration(milliseconds: first ? 300 : 30));
      running--;
      if (body.contains('5-6. sayfa')) return (status: 500, body: '{"error":{"message":"sunucu hatası"}}');
      final n = first ? 1 : (body.contains('3-4. sayfa') ? 3 : 7);
      return (
        status: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': '=== CEVAPLAR ===\nSoru $n, A, bir || iz $n || x\nSoru ${n + 1}, B, iki || iz ${n + 1} || y'},
                ],
              },
            },
          ],
        }),
      );
    });
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_pdf'));
    final flow = ExamFlow(
      s,
      root: () async => dir,
      pdfReader: (path, {onPage, cancelled}) async => [
        for (var i = 1; i <= 7; i++) PdfPageShot(Uint8List.fromList([0xFF, 0xD8, i]), i == 1 ? 'Birinci sayfanın metni' : ''),
      ],
    );
    await tester.runAsync(() => flow.sendPdf('/yok/sorular.pdf', name: 'sorular.pdf'));
    expect(flow.error, '');
    expect(bodies.length, 4, reason: '7 sayfa, 2 sayfalık 4 parça');
    expect(peak, lessThanOrEqualTo(pdfParallel));
    expect(peak, greaterThan(1), reason: 'parçalar aynı anda sorulur');
    final firstBody = bodies.firstWhere((b) => b.contains('1-2. sayfa'));
    expect(firstBody, contains('Birinci sayfanın metni'));
    expect(firstBody, contains('sorular.pdf'));
    expect('inlineData'.allMatches(firstBody).length, 2, reason: 'parçanın iki sayfası görüntü olarak gider');
    expect(flow.session.rows.map((r) => r.fileLine.split(' / ').first).toList(), ['1. Soru', '2. Soru', '3. Soru', '4. Soru', '7. Soru', '8. Soru']);
    expect(flow.notes.single, startsWith('Sayfa 5-6 cevaplanamadı'));
    expect(flow.session.expected, 9);
    flow.dispose();
  });

  testWidgets('Sınav: tek firma seçiliyken modeller sırayla denenir; çokluda işaretliler aynı anda', (tester) async {
    final s = await services(tester, const {'cloudEnabled': true, 'examReadAnswers': false});
    s.chainPause = Duration.zero;
    var cfg = EngineConfig.defaults().withKey(AiFirm.gemini, 'G').withKey(AiFirm.claude, 'C');
    // Gemini: iki dolu yuva (işaretsiz); Claude: bir işaretli model.
    cfg = cfg.withModel(AiFirm.gemini, 0, const AiModel(firm: AiFirm.gemini, id: 'gem-1', name: 'Bir'))!;
    cfg = cfg.withModel(AiFirm.gemini, 1, const AiModel(firm: AiFirm.gemini, id: 'gem-2', name: 'İki'))!;
    for (var i = 2; i < 6; i++) {
      cfg = cfg.withModel(AiFirm.gemini, i, const AiModel(firm: AiFirm.gemini, id: ''))!;
    }
    cfg = cfg.withModel(AiFirm.claude, 0, const AiModel(firm: AiFirm.claude, id: 'claude-x', name: 'Claude X', sinav: true, rank: 1))!;
    for (var i = 1; i < 6; i++) {
      cfg = cfg.withModel(AiFirm.claude, i, const AiModel(firm: AiFirm.claude, id: ''))!;
    }
    await tester.runAsync(() => s.settings.setEngines(cfg));
    expect(s.settings.examSolver, 'gemini', reason: 'varsayılan Windows ile aynı: Yalnız Gemini');
    expect(s.examRace, isFalse);
    expect(s.activeModels(AiScope.sinav).map((m) => m.id).toList(), ['gem-1', 'gem-2'], reason: 'tek firmada işaret aranmaz');

    final asked = <String>[];
    String gemini(String text) => jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': text},
                ],
              },
            },
          ],
        });
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async {
      final u = uri.toString();
      asked.add(u.contains('gem-1') ? 'gem-1' : (u.contains('gem-2') ? 'gem-2' : 'claude'));
      if (u.contains('gem-1')) return (status: 503, body: '{"error":{"message":"meşgul"}}');
      if (u.contains('gem-2')) return (status: 200, body: gemini('=== CEVAPLAR ===\nSoru 1, C, üç || iz || x'));
      return (status: 200, body: jsonEncode({'content': [{'type': 'text', 'text': '=== CEVAPLAR ===\nSoru 1, E, beş || iz || x'}]}));
    });
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_tek'));
    PdfPageShot page(int i) => PdfPageShot(Uint8List.fromList([0xFF, 0xD8, i]), '');
    final flow = ExamFlow(s, root: () async => dir, pdfReader: (path, {onPage, cancelled}) async => [page(1)]);
    await tester.runAsync(() => flow.sendPdf('/yok/a.pdf', name: 'a.pdf'));
    expect(flow.error, '');
    expect(asked, ['gem-1', 'gem-2'], reason: 'ilk model cevap veremeyince sıradaki denenir; Claude\'a gidilmez');
    expect(flow.session.rows.single.fileLine, startsWith('1. Soru / C şıkkı'));

    await tester.runAsync(() => s.settings.setExamSolver('multi'));
    expect(s.activeModels(AiScope.sinav).map((m) => m.id).toList(), ['claude-x']);
    await tester.runAsync(flow.clear);
    asked.clear();
    await tester.runAsync(() => flow.sendPdf('/yok/a.pdf', name: 'a.pdf'));
    expect(asked, ['claude']);
    expect(flow.session.rows.single.fileLine, startsWith('1. Soru / E şıkkı'));

    await tester.runAsync(() => s.settings.setExamSolver('openai'));
    await tester.runAsync(flow.clear);
    await tester.runAsync(() => flow.sendPdf('/yok/a.pdf', name: 'a.pdf'));
    expect(flow.error, contains('Seçili yapay zekanın anahtarı'));
    flow.dispose();
  });

  test('Sınav sesli komutları: Windows ile aynı söylenişler', () {
    expect(examCommandOf('Taramayı başlat.'), ExamCommand.scan);
    expect(examCommandOf('başlat'), ExamCommand.scan);
    expect(examCommandOf('Durdur!'), ExamCommand.stop);
    expect(examCommandOf('dur'), ExamCommand.stop);
    expect(examCommandOf("PDF'i gönder"), ExamCommand.pdf);
    expect(examCommandOf('tekrar oku'), ExamCommand.repeat);
    expect(examCommandOf('cevapları oku lütfen'), ExamCommand.repeat);
    expect(examCommandOf('Yeni test'), ExamCommand.clear);
    expect(examCommandOf('durum nedir'), ExamCommand.status);
    expect(examCommandOf('DURUM'), ExamCommand.status);
    // Komut olmayanlar: okunan cevabın yankısı, uzun cümleler, benzer sözcükler
    expect(examCommandOf('Soru 1, A şıkkı'), isNull);
    expect(examCommandOf('Tarama başladı. 60 saniye.'), isNull);
    expect(examCommandOf('bence taramayı başlat demek için henüz erken'), isNull);
    expect(examCommandOf('durumu'), isNull);
    expect(examCommandOf(''), isNull);
  });

  testWidgets('Öğrenme: dosyadan yüklenen sorular havuza girer ve hemen sorulur', (tester) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    final s = await services(tester, const {});
    const pool = '{"course":"Deneme Dersi","sinav":"ara","answer":"B","text":"1. Türkiye\'nin başkenti neresidir?\\nA) İzmir\\nB) Ankara\\nC) Bursa"}\n';
    await tester.pumpWidget(MaterialApp(home: LearnScreen(services: s, poolText: pool)));
    await settle(tester);
    expect(find.byTooltip('Kendi sorularım (dosyadan soru yükle)'), findsOneWidget);
    const text = '1. Reasüransın temel amacı aşağıdakilerden hangisidir?\nA) Riski paylaşmak\nB) Primi artırmak\n'
        'C) Vergiden kaçınmak\nD) Acenteyi denetlemek\nE) Poliçeyi iptal etmek\n\nCEVAP ANAHTARI\n1-A\n';
    final dynamic state = tester.state(find.byType(LearnScreen));
    state.importText(text, 'Sigorta_Denemesi.pdf');
    await settle(tester);
    await settle(tester);
    expect(s.settings.userQuestions, contains('Sigorta Denemesi'));
    expect(find.textContaining('1 soru eklendi'), findsOneWidget);
    expect(find.textContaining('Reasüransın temel amacı'), findsOneWidget, reason: 'yüklenen ders seçilir ve sorusu ekrana gelir');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Öğrenme: yalnız yanlışlarım kipinde doğru cevaplanan soru tekrar gelmez', (tester) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    final s = await services(tester, const {'interactionMode': 'goruntulu'});
    const pool = '{"course":"Deneme Dersi","sinav":"ara","answer":"B","text":"1. Türkiye\'nin başkenti neresidir?\\nA) İzmir\\nB) Ankara\\nC) Bursa"}\n'
        '{"course":"Deneme Dersi","sinav":"final","answer":"A","text":"2. İki kere iki kaç eder?\\nA) Dört\\nB) Beş\\nC) Altı"}\n';
    await tester.pumpWidget(MaterialApp(home: LearnScreen(services: s, poolText: pool)));
    await settle(tester);
    // Ekrandaki soruya göre doğru ve yanlış şık.
    (String right, String wrong) letters() =>
        find.textContaining('başkenti').evaluate().isNotEmpty ? ('B', 'A') : ('A', 'B');
    await tester.tap(find.widgetWithText(CircleAvatar, letters().$2)); // yanlış cevap
    await settle(tester);
    expect(find.textContaining('Tekrar bekleyen: 1'), findsOneWidget);
    await tester.tap(find.byType(SwitchListTile));
    await settle(tester);
    await tester.tap(find.widgetWithText(CircleAvatar, letters().$1)); // aynı soru, bu kez doğru
    await settle(tester);
    expect(find.textContaining('Tekrar bekleyen: 0'), findsOneWidget);
    await tester.tap(find.textContaining('Sonraki soru'));
    await settle(tester);
    expect(find.textContaining('Tekrar edilecek yanlış soru kalmadı'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Öğrenme: soru sorulur, cevap işlenir, ilerleme kaydedilir', (tester) async {
    // Uzun ekran: sorunun tamamı (sonuç ve düğmeler dahil) görünür olsun.
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    final s = await services(tester, const {'interactionMode': 'goruntulu'});
    const pool = '{"course":"Deneme Dersi","sinav":"ara","answer":"B","text":"1. Türkiye\'nin başkenti neresidir?\\nA) İzmir\\nB) Ankara\\nC) Bursa"}\n'
        '{"course":"Deneme Dersi","sinav":"final","answer":"A","text":"2. İki kere iki kaç eder?\\nA) Dört\\nB) Beş\\nC) Altı"}\n';
    await tester.pumpWidget(MaterialApp(home: LearnScreen(services: s, poolText: pool)));
    await settle(tester);
    expect(find.textContaining('Bu oturum: 0 / 0'), findsOneWidget);
    expect(find.text('Sonraki soru'), findsNothing, reason: 'cevap verilmeden sonraki soru düğmesi görünmez');

    // İlk şıkkı (A) işaretle.
    final optionA = find.widgetWithText(CircleAvatar, 'A');
    expect(optionA, findsOneWidget);
    await tester.ensureVisible(optionA);
    await tester.tap(optionA);
    await settle(tester);
    expect(find.textContaining('/ 1 doğru'), findsOneWidget);
    expect(find.text('Açıkla'), findsOneWidget);
    expect(s.settings.learnProgress, isNotNull, reason: 'ilerleme kalıcı kaydedilir');

    // İnternet kapalı ve telefonda model yok: açıklama istenince anlaşılır uyarı çıkar.
    await tester.ensureVisible(find.text('Açıkla'));
    await tester.tap(find.text('Açıkla'));
    await settle(tester);
    expect(find.textContaining('Açıklama alınamadı'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('Sonraki soru'));
    await tester.tap(find.textContaining('Sonraki soru'));
    await settle(tester);
    expect(find.text('Açıkla'), findsNothing, reason: 'yeni soru cevaplanmamış gelir');
    await tester.pumpWidget(const SizedBox());
  });
}
