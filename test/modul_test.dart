import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:egitim_asistani/app_services.dart';
import 'package:egitim_asistani/core/exam_timer.dart';
import 'package:egitim_asistani/rag/cloud_engines.dart';
import 'package:egitim_asistani/sinav/exam_commands.dart';
import 'package:egitim_asistani/sinav/exam_flow.dart';
import 'package:egitim_asistani/sinav/exam_frames.dart';
import 'package:egitim_asistani/sinav/exam_prompts.dart';
import 'package:egitim_asistani/sinav/exam_say.dart';
import 'package:egitim_asistani/sinav/exam_session.dart';
import 'package:egitim_asistani/sinav/pdf_pages.dart';
import 'package:egitim_asistani/sinav/question_spotter.dart';
import 'package:egitim_asistani/ui/engines_screen.dart';
import 'package:egitim_asistani/ui/exam_screen.dart';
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

    expect(find.byType(NavigationBar), findsNothing, reason: 'Sesli Kontrol düzeni: alt menü yok');
    expect(find.byKey(const Key('home-ayarlar')), findsOneWidget, reason: 'sağ üstte Ayarlar');

    await tester.tap(find.text('Sınav'));
    await settle(tester);
    await tester.scrollUntilVisible(find.byKey(const Key('link-ask')), 400, scrollable: find.byType(Scrollable).first);
    expect(find.text('Soru Çöz'), findsWidgets, reason: 'Sınav ana ekranının altında Soru Çöz satırı');
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byKey(const Key('nav-ayarlar')), findsOneWidget, reason: 'Sınav ana ekranında sağ üstte Ayarlar');
    expect(find.text('Öğrenme'), findsNothing, reason: 'Sınav modülünde Eğitim bölümleri yoktur');
    expect(MainShell.openExams, 1);
    expect(MainShell.active.value, 'sinav');
    // Ses yalnız kulaklıktan: Sınav bölümünde Sınav ayarı (varsayılan açık, eski Sesli Kontrol), Eğitim'de Eğitim ayarı (kapalı)
    expect(s.examContext, isTrue);
    expect(s.settings.examHeadphonesOnly, isTrue);
    expect(s.settings.tutorHeadphonesOnly, isFalse);
    expect(s.headphonesOnlyNow, isTrue);

    // Soru Çöz satırı -> Soru Çöz ekranı; sol üstteki geri tuşu ana ekrana döndürür
    await tester.tap(find.byKey(const Key('link-ask')));
    await settle(tester);
    expect(MainShell.active.value, 'ask');
    expect(find.byKey(const Key('nav-ayarlar')), findsNothing, reason: 'Ayarlar yalnız ana ekranda');
    await tester.tap(find.byType(BackButton).last);
    await settle(tester);
    expect(MainShell.active.value, 'sinav');
    // sağ üstteki Ayarlar -> Ayarlar ekranı, geri -> ana ekran
    await tester.tap(find.byKey(const Key('nav-ayarlar')));
    await settle(tester);
    expect(MainShell.active.value, 'ayarlar');
    await tester.tap(find.byType(BackButton).last);
    await settle(tester);
    expect(MainShell.active.value, 'sinav');

    // ana ekranda geri: bölüm seçimine dönülür
    await tester.tap(find.byType(BackButton).last);
    await settle(tester);
    expect(find.byType(MainShell), findsNothing);
    expect(MainShell.openExams, 0);
    expect(s.examContext, isFalse);
    expect(s.headphonesOnlyNow, isFalse, reason: 'Eğitim/ana ekranda Eğitim ayarı (kapalı) geçerli');

    await tester.tap(find.text('Eğitim'));
    await settle(tester);
    expect(find.text('Kitaplarım'), findsWidgets);
    expect(find.text('Bilgi Bankası'), findsWidgets);
    expect(find.text('Soru Çöz'), findsNothing, reason: 'Eğitim modülünde Sınav bölümü yoktur');
    expect(s.examContext, isFalse);
    await s.settings.setTutorHeadphonesOnly(true);
    expect(s.headphonesOnlyNow, isTrue, reason: 'Eğitim ayarı açılınca Eğitim bölümünde de yalnız kulaklık');
    await s.settings.setTutorHeadphonesOnly(false);
    expect(find.byType(LearnScreen), findsNothing, reason: 'ekranlar ilk açılışlarında kurulur');
    await tester.tap(find.byKey(const Key('link-learn')));
    await settle(tester);
    expect(find.byType(LearnScreen), findsOneWidget);
    expect(MainShell.active.value, 'learn');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('zamanlayıcı saati gelince doğrudan Sınav açılır; Eğitim asla kendiliğinden açılmaz', (tester) async {
    final now = DateTime.now();
    final s = await services(tester, {'examTimerEnabled': true, 'examTimerMinutes': now.hour * 60 + now.minute});
    await tester.pumpWidget(MaterialApp(home: ModuleHome(services: s)));
    await settle(tester);
    expect(find.byType(ExamScreen), findsOneWidget, reason: 'saatinde açılan uygulama doğrudan Sınav bölümüne girer');
    expect(MainShell.active.value, 'sinav');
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

  testWidgets('Sınav: cevapları tekrarla, testi bitir, bölümler ve kaldığı yerden devam (Windows ile aynı akış)', (tester) async {
    final s = await services(tester, const {
      'cloudEnabled': true, 'examReplayGap': 0, 'examAnswerGap': 0, 'examSpokenProgress': false, 'examGapNarration': false,
      'examSection1On': true, 'examSection1Count': 3, 'examSection3On': true,
    });
    final cfg = EngineConfig.defaults()
        .withKey(AiFirm.gemini, 'ANAHTAR')
        .withModel(AiFirm.gemini, 0, const AiModel(firm: AiFirm.gemini, id: 'gemini-x', name: 'Gemini X', sinav: true, rank: 1))!;
    await tester.runAsync(() => s.settings.setEngines(cfg));
    final replies = <String>[];
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async => (
          status: 200,
          body: jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': '=== CEVAPLAR ===\n${replies.removeAt(0)}'},
                  ],
                },
              },
            ],
          }),
        ));
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_okuma'));
    PdfPageShot page(int i) => PdfPageShot(Uint8List.fromList([0xFF, 0xD8, i]), '');
    ExamFlow make() => ExamFlow(s, root: () async => dir, pdfReader: (path, {onPage, cancelled}) async => [page(1)])
      ..menuTimeout = const Duration(milliseconds: 250);
    var flow = make();
    final said = <String>[];
    flow.onSay = said.add;
    Future<void> send(String raw) async {
      replies.add(raw);
      await tester.runAsync(() => flow.sendPdf('/yok/a.pdf', name: 'a.pdf'));
    }

    /// Soru sorulunca sıradaki cevabı verir (null: bu soruşu cevapsız bırak).
    Future<void> run(Future<bool> Function() command, List<String?> answers) async {
      await tester.runAsync(() async {
        final pending = [...answers];
        final done = command();
        var finished = false;
        unawaited(done.whenComplete(() => finished = true));
        ExamMenu? seen;
        while (!finished) {
          final m = flow.menu;
          if (m != null && !identical(m, seen) && flow.phase == ExamPhase.asking) {
            seen = m;
            final next = pending.isEmpty ? null : pending.removeAt(0);
            if (next != null) flow.reply(next);
          }
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
        await done;
      });
    }

    await send('Soru 1, A, bir\nSoru 2, Bursa, iki\nSoru 7, C, yedi');
    expect(said.first, 'Birinci bölüme başlıyorum. Bu bölümde 3 soru var.');
    expect(flow.session.answers.keys.toList()..sort(), [1, 2], reason: 'bölümün soru sayısından büyük numara kaydedilmez');
    expect(flow.notes, contains('7 numaralı cevap kaydedilmedi: bu bölümde en çok 3 soru var.'));
    expect(File('${dir!.path}/${flow.session.folder}/bolum_1/cevaplar.txt').existsSync(), isTrue);

    said.clear();
    await tester.runAsync(() => flow.sayAnswer(2));
    await tester.runAsync(() => flow.sayAnswer(3));
    await tester.runAsync(flow.sayMissing);
    await tester.runAsync(flow.sayStatus);
    await tester.runAsync(flow.sayAgain);
    expect(said, [
      'Soru 2, B şıkkı, iki',
      '3 numaralı soru için kayıtlı cevap yok.',
      'Cevabı olmayan sorular: 3.',
      'Şu an birinci bölümdesiniz. Bu bölümde 3 soru var. 2 soru cevaplandı. Sıradaki soru numarası 3.',
      'Şu an birinci bölümdesiniz. Bu bölümde 3 soru var. 2 soru cevaplandı. Sıradaki soru numarası 3.',
    ]);

    // Cevapları tekrarla: Tekrar -> yeniden okur; Devam -> teste döner
    said.clear();
    await run(flow.review, ['again', 'continue']);
    expect(said.take(4).toList(), [
      'Cevaplar baştan sona okunuyor. Toplam 2 cevap.',
      'Soru 1, A şıkkı.',
      'Soru 2, B şıkkı.',
      '2 sorunun cevabı okundu. Başka cevap yok. $sayReviewMenu',
    ]);
    expect(said.where((t) => t == 'Soru 1, A şıkkı.').length, 2);
    expect(said.last, sayReviewBack);
    expect(flow.session.finished, isFalse);
    expect(flow.reply('yes'), isFalse, reason: 'soru yokken cevap kabul edilmez');

    // Menü cevapsız kalırsa iki kez hatırlatılır, sonra teste devam edilir
    said.clear();
    await run(flow.review, [null, null, null]);
    expect(said.where((t) => t.contains('defa soruyorum')).toList(),
        [sayReviewMenuAgain, sayReviewMenuAgain.replaceAll('ikinci defa', 'üçüncü defa')]);
    expect(said.last, '$sayReviewNoAnswer $sayReviewBack');

    // Bölümü tamamla: onay, okuma, Bitir, yeni bölüme evet
    said.clear();
    await run(flow.endSection, ['yes', 'finish', 'yes']);
    expect(said.first, sayConfirmSectionEnd);
    expect(said[1], '2 cevap kaydedildi. Bölümü tamamlamadan önce cevaplar sırayla okunuyor.');
    expect(said.any((t) => t.startsWith('Birinci bölüm tamamlandı. 2 cevap kaydedildi. Cevabı olmayan sorular: 3. Yeni bir bölüm ile')), isTrue);
    expect(said.last, 'İkinci bölüme başlıyorum.');
    expect([flow.session.section, flow.session.expected, flow.session.answers.length, flow.session.sectionCounts], [2, 1, 0, [2]]);

    await send('Soru 1, D, bir');
    expect(File('${dir.path}/${flow.session.folder}/bolum_2/cevaplar.txt').readAsStringSync(), contains('D şıkkı'));
    expect(File('${dir.path}/${flow.session.folder}/bolum_1/cevaplar.txt').readAsStringSync(), contains('A şıkkı'),
        reason: 'iki bölümün 1. sorusu birbirini ezmez');

    // Program yeniden açılır: cevaplar, sıradaki soru ve bölüm yerinde
    flow.dispose();
    flow = make()..onSay = said.add;
    expect([flow.session.section, flow.session.expected, flow.session.sectionPlan, flow.session.sectionCounts], [2, 2, [3, 0], [2]]);

    // Testi bitir: hayır -> sürer; evet + Bitir -> tamamlanır
    said.clear();
    await run(flow.endTest, ['no']);
    expect(said, [sayConfirmEnd, sayEndCancelled]);
    said.clear();
    await run(flow.endTest, ['yes', 'finish']);
    expect(said.last, 'Test tamamlandı. birinci bölümde 2, ikinci bölümde 1 cevap kaydedildi.');
    expect(flow.session.finished, isTrue);
    expect(flow.status, contains('Test tamamlandı'));

    // Tamamlanan testten sonraki gönderim yeni sınavı başlatır; bölümler kapatıldıysa tek parça
    await tester.runAsync(() async {
      await s.settings.setExamSectionOn(0, false);
      await s.settings.setExamSectionOn(2, false);
      await s.settings.setExamReadAtEnd(false);
    });
    said.clear();
    await send('Soru 9, E, dokuz');
    expect(said.first, sayStartingNew);
    expect([flow.session.section, flow.session.finished, flow.session.answers.keys.single], [0, false, 9]);
    said.clear();
    await run(flow.endTest, ['yes']);
    expect(said, [sayConfirmEnd, 'Test tamamlandı. 1 cevap kaydedildi. Cevabı olmayan sorular: 1, 2, 3, 4, 5, 6, 7 ve 8.'],
        reason: '"Testi bitirince cevapları oku" kapalıyken onaydan sonra doğrudan biter');
    expect(await tester.runAsync(flow.endSection), isFalse);
    expect(flow.error, sayNoSections);
    flow.dispose();
  });

  testWidgets('Sınav: otomatik tarama (soru görülünce geri sayım, tarama, soru sayısında kendiliğinden tamamlama; Başla; durdur)', (tester) async {
    final s = await services(tester, const {
      'cloudEnabled': true, 'examScanSeconds': 10, 'examAnswerGap': 0, 'examSpokenProgress': false, 'examGapNarration': false,
      'examAutoQuestionCount': 2,
    });
    final cfg = EngineConfig.defaults()
        .withKey(AiFirm.gemini, 'ANAHTAR')
        .withModel(AiFirm.gemini, 0, const AiModel(firm: AiFirm.gemini, id: 'gemini-x', name: 'Gemini X', sinav: true, rank: 1))!;
    await tester.runAsync(() => s.settings.setEngines(cfg));
    var requests = 0;
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async {
      requests++;
      return (
        status: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': '=== CEVAPLAR ===\nSoru 1, A, bir\nSoru 2, B, iki'},
                ],
              },
            },
          ],
        }),
      );
    });
    // Sınama hızlı sürsün diye bekleme süreleri kısaltılır (kurallar aynı)
    final saved = (AutoTiming.gateTick, AutoTiming.gapSeconds, AutoTiming.sequentialMaxWait, AutoTiming.minGap);
    AutoTiming.gateTick = 0.03;
    AutoTiming.gapSeconds = 1;
    AutoTiming.sequentialMaxWait = 0.4;
    AutoTiming.minGap = 0.3;
    addTearDown(() {
      AutoTiming.gateTick = saved.$1;
      AutoTiming.gapSeconds = saved.$2;
      AutoTiming.sequentialMaxWait = saved.$3;
      AutoTiming.minGap = saved.$4;
    });
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_oto'));
    var k = 0;
    ExamFlow make() => ExamFlow(
          s,
          measure: (jpeg) async => FrameMeasure(
            400,
            1.0,
            Float32List(signatureRows * signatureCols)..fillRange(0, signatureRows * signatureCols, (k++ * 5).toDouble()),
            null,
          ),
          root: () async => dir,
        );
    var flow = make();
    final said = <String>[];
    flow.onSay = said.add;
    var n = 0;
    Future<Uint8List?> grab() async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return Uint8List.fromList([0xFF, 0xD8, n++ & 0xFF]);
    }

    var seen = <int>{};
    Future<QuestionSight?> sighter(Uint8List jpeg) async => QuestionSight()
      ..numbers.addAll(seen)
      ..looks = seen.isNotEmpty;

    await tester.runAsync(() async {
      final done = flow.startAuto(grab, sighter: sighter);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(said, ['Kameranın başlaması için lütfen 1. soruyu okutunuz.']);
      expect(flow.auto, isTrue);
      expect(flow.busy, isTrue);
      seen = {2};
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(said.length, 1, reason: 'başka soru (2) ilk taramayı başlatmaz');
      seen = {1, 2};
      await done;
    });
    expect(said.sublist(1, 7), ['1. soru görüldü.', 'Beş', 'Dört', 'Üç', 'İki', 'Bir']);
    expect(requests, 1);
    expect(flow.session.finished, isTrue, reason: 'soru sayısına ulaşılınca sınav kendiliğinden tamamlanır');
    expect(said.last, '2 sorunun cevabı okundu. Başka cevap yok. Test tamamlandı. 2 cevap kaydedildi.');
    expect(said, contains('2 cevap kaydedildi. Bitirmeden önce cevaplar sırayla okunuyor.'));
    expect([flow.auto, flow.busy], [false, false]);

    // "Başla": beklemeden ve geri sayımsız başlatır; "Durdur" otomatik taramayı bitirir. Yazı tanıma yoksa bu söylenir.
    await tester.runAsync(() => s.settings.setExamAutoQuestionCount(0));
    flow.dispose();
    flow = make()..onSay = said.add;
    said.clear();
    expect(flow.autoGo(), isFalse, reason: 'otomatik tarama yokken Başla reddedilir');
    await tester.runAsync(() async {
      final done = flow.startAuto(grab);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(said.first, sayStartingNew, reason: 'tamamlanan testten sonra yeni sınav');
      expect(said, contains(sayAutoNoReader));
      expect(flow.autoGo(), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(flow.phase, ExamPhase.scanning);
      expect(said, isNot(contains('Beş')));
      await flow.stop();
      await done;
    });
    expect([flow.auto, flow.busy, flow.status], [false, false, sayAutoStopped]);
    flow.dispose();
  });

  testWidgets('Sınav: taramada süre anonsu ve sayfa denetimi (iyi sayfa: tamam + görülen sorular; kötü sayfa: neden + ek süre)', (tester) async {
    final s = await services(tester, const {
      'cloudEnabled': true, 'examScanSeconds': 10, 'examAnswerGap': 0, 'examSpokenProgress': false, 'examGapNarration': false,
      'examSeriesGuidance': true,
    });
    final cfg = EngineConfig.defaults()
        .withKey(AiFirm.gemini, 'ANAHTAR')
        .withModel(AiFirm.gemini, 0, const AiModel(firm: AiFirm.gemini, id: 'gemini-x', name: 'Gemini X', sinav: true, rank: 1))!;
    await tester.runAsync(() => s.settings.setEngines(cfg));
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async => (
          status: 200,
          body: jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': '=== CEVAPLAR ===\nSoru 1, A, bir'},
                  ],
                },
              },
            ],
          }),
        ));
    final saved = (SeriesTiming.slotSeconds, SeriesTiming.reviewSeconds, SeriesTiming.minGoodFrames);
    SeriesTiming.slotSeconds = 2;
    SeriesTiming.reviewSeconds = 4;
    SeriesTiming.minGoodFrames = 4;
    addTearDown(() {
      SeriesTiming.slotSeconds = saved.$1;
      SeriesTiming.reviewSeconds = saved.$2;
      SeriesTiming.minGoodFrames = saved.$3;
    });
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_sayfa'));
    var k = 0;
    final watch = Stopwatch()..start();
    final flow = ExamFlow(
      s,
      // ilk 4,5 saniye bulanık (netlik 5), sonra net
      measure: (jpeg) async => FrameMeasure(
        watch.elapsedMilliseconds < 4500 ? 5 : 400,
        1.0,
        Float32List(signatureRows * signatureCols)..fillRange(0, signatureRows * signatureCols, (k++ * 5).toDouble()),
        null,
      ),
      root: () async => dir,
    );
    final said = <String>[];
    flow.onSay = said.add;
    var n = 0;
    Future<Uint8List?> grab() async {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      return Uint8List.fromList([0xFF, 0xD8, n++ & 0xFF]);
    }

    Future<QuestionSight?> sighter(Uint8List jpeg) async => QuestionSight()..numbers.addAll({1, 2, 3});
    watch.reset();
    await tester.runAsync(() => flow.startScan(grab, sighter: sighter));
    expect(said, contains('2 saniye.'));
    expect(said, contains('6 saniye.'));
    expect(said, isNot(contains('30 saniye.')));
    // eski programın sayfa denetimi cümlesi: karelerin sorunu (bulanık / hareket) ve ne yapılacağı söylenir (Windows: review_quality_text)
    expect(said.where((t) => t.startsWith('Birinci sayfa okunamadı. ') && t.endsWith('Bu sayfayı yeniden tarayın.')), hasLength(1), reason: '$said');
    expect(said, contains('Birinci sayfa tamam. Görülen sorular: 1, 2 ve 3. Sonraki sayfaya geçin.'));
    expect(watch.elapsedMilliseconds, greaterThan(13000), reason: 'kötü sayfa için bir kez süre uzar');
    expect(flow.session.answers.keys.toList(), [1]);
    flow.dispose();
  });

  testWidgets('Sınav: eski kayıtları silme (son 1 saat / tümü; test sürerken silinmez)', (tester) async {
    final s = await services(tester, const {'cloudEnabled': true});
    final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('ea_temizlik')))!;
    final flow = ExamFlow(s, root: () async => dir);
    await tester.runAsync(() async {
      final old = Directory('${dir.path}/20260101090000');
      await old.create();
      await File('${old.path}/cevaplar.txt').writeAsString('x');
      await Directory('${dir.path}/20261209120000').create();
      await Directory('${dir.path}/notlarim').create();
      // "şimdi"yi ileri alarak: son 1 saatte hiçbiri yok, tümünde ikisi
      final later = DateTime.now().add(const Duration(hours: 3));
      expect(await flow.cleanupFolders('1h', now: later), isEmpty);
      expect((await flow.cleanupFolders('6h', now: later)).length, 2);
      expect((await flow.cleanupFolders('all')).length, 2);
      await expectLater(flow.cleanupFolders('yanlis'), throwsArgumentError);
      flow.session.folder = '20261209120000';
      expect(await flow.cleanup('all'), 2);
      expect(await old.exists(), isFalse);
      expect(await Directory('${dir.path}/notlarim').exists(), isTrue);
      expect(flow.session.folder, '');
      expect(await flow.cleanup('all'), 0);
    });
    expect([for (final w in cleanupWindows) w.$2], ['Son 1 saat', 'Son 6 saat', 'Son 24 saat', 'Tüm kayıtlar']);
    expect(cleanupResult(3), '3 sınav kaydı silindi.');
    expect(cleanupResult(0), 'Silinecek kayıt yok.');
    expect(cleanupQuestion(0), 'Bu sürede silinecek kayıt yok.');
    flow.dispose();
  });

  testWidgets('Sınav: tek soru çekimi (Soruyu çek): kısa çekim, tek soru talimatı, sesle okutulan paragraf birlikte gider', (tester) async {
    final s = await services(tester, const {
      'cloudEnabled': true, 'examScanSeconds': 60, 'examCaptureSeconds': 3, 'examAnswerGap': 0, 'examSpokenProgress': false,
      'examGapNarration': false,
    });
    final cfg = EngineConfig.defaults()
        .withKey(AiFirm.gemini, 'ANAHTAR')
        .withModel(AiFirm.gemini, 0, const AiModel(firm: AiFirm.gemini, id: 'gemini-x', name: 'Gemini X', sinav: true, rank: 1))!;
    await tester.runAsync(() => s.settings.setEngines(cfg));
    final bodies = <Map<String, dynamic>>[];
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async {
      bodies.add(jsonDecode(body) as Map<String, dynamic>);
      return (
        status: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'Soru 2, Denizli, dört || Aşağıdakilerden hangisi || bir'},
                ],
              },
            },
          ],
        }),
      );
    });
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_cekim'));
    var k = 0;
    final flow = ExamFlow(
      s,
      measure: (jpeg) async => FrameMeasure(
        400,
        1.0,
        Float32List(signatureRows * signatureCols)..fillRange(0, signatureRows * signatureCols, (k++ * 5).toDouble()),
        null,
      ),
      root: () async => dir,
    );
    final said = <String>[];
    flow.onSay = said.add;
    flow.session.setPassage('bir metin', [2, 3]);
    var n = 0;
    Future<Uint8List?> grab() async {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      return Uint8List.fromList([0xFF, 0xD8, n++ & 0xFF]);
    }

    final watch = Stopwatch()..start();
    await tester.runAsync(() => flow.startCapture(grab));
    expect(watch.elapsedMilliseconds, inInclusiveRange(2500, 12000));
    expect(said, contains(captureStarted(3)));
    expect(said, contains(sayCaptureSending));
    final parts = ((bodies.single['contents'] as List).first as Map)['parts'] as List;
    final text = (parts.last as Map)['text'] as String;
    expect(text, startsWith('İpucu: soru numarası görüntüden okunamazsa bu soruyu Soru 1 say.'));
    expect(text, endsWith(passageForCapture('bir metin', [2, 3])));
    expect(((bodies.single['systemInstruction'] as Map)['parts'] as List).first['text'], startsWith(captureSystem));
    expect(flow.session.answers[2]!.origin, 'soru');
    expect(flow.session.passageRemaining, [3]);
    expect(examCommandOf('Soruyu çek'), ExamCommand.capture);
    flow.dispose();
  });

  testWidgets('Sınav: sesle soru okuma, ortak paragraf, ne duydun, son soruyu sil (Windows ile aynı akış)', (tester) async {
    final s = await services(tester, const {
      'cloudEnabled': true, 'examReplayGap': 0, 'examAnswerGap': 0, 'examSpokenProgress': false, 'examGapNarration': false,
      'examAskMissingNumber': false, 'examAskNextQuestion': false, // bu sınama tek soruluk eski akışı denetler (yenileri: kadraj_test)
    });
    final cfg = EngineConfig.defaults()
        .withKey(AiFirm.gemini, 'ANAHTAR')
        .withModel(AiFirm.gemini, 0, const AiModel(firm: AiFirm.gemini, id: 'gemini-x', name: 'Gemini X', sinav: true, rank: 1))!;
    await tester.runAsync(() => s.settings.setEngines(cfg));
    final replies = <String>[];
    final bodies = <Map<String, dynamic>>[];
    s.engines = CloudEngines(post: (uri, headers, body, timeout) async {
      bodies.add(jsonDecode(body) as Map<String, dynamic>);
      return (
        status: 200,
        body: jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': replies.removeAt(0)},
                ],
              },
            },
          ],
        }),
      );
    });
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_sesli'));
    ExamFlow make() => ExamFlow(s, root: () async => dir)..menuTimeout = const Duration(milliseconds: 250);
    var flow = make();
    final said = <String>[];
    flow.onSay = said.add;
    final heard = <(String, Uint8List?, String)>[];
    flow.listener = (cancelled) async => heard.removeAt(0);
    List<dynamic> parts(int i) => ((bodies[i]['contents'] as List).first as Map)['parts'] as List;
    String textOf(int i) => (parts(i).last as Map)['text'] as String;
    Future<void> dictate() async => tester.runAsync(() => flow.startDictation());
    Future<void> run(Future<bool> Function() command, List<String?> answers) async {
      await tester.runAsync(() async {
        final pending = [...answers];
        final done = command();
        var finished = false;
        unawaited(done.whenComplete(() => finished = true));
        ExamMenu? seen;
        while (!finished) {
          final m = flow.menu;
          if (m != null && !identical(m, seen) && flow.phase == ExamPhase.asking) {
            seen = m;
            final next = pending.isEmpty ? null : pending.removeAt(0);
            if (next != null) flow.reply(next);
          }
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
        await done;
      });
    }

    // Dinleyici yokken
    final none = make();
    final noneSaid = <String>[];
    none.onSay = noneSaid.add;
    await tester.runAsync(() => none.startDictation());
    expect(noneSaid.last, sayNoListener);
    none.dispose();

    // Soru sesle okunur: PDF / görüntü gitmez, sistem talimatı sesli soru talimatıdır, ses kaydı (tek firma Gemini) gider
    final wav = wavFromPcm(Uint8List.fromList([1, 2, 3, 4]));
    heard.add(('Soru üç aşağıdakilerden hangisi a elma b armut cevapla', wav, 'word'));
    replies.add('Soru 3, Bursa, armut');
    await dictate();
    expect(said.first, sayListeningNow);
    expect(parts(0).length, 2);
    expect(((parts(0).first as Map)['inlineData'] as Map)['mimeType'], 'audio/wav');
    expect(((parts(0).first as Map)['inlineData'] as Map)['data'], base64Encode(wav));
    expect(textOf(0), spokenUserText('Soru üç aşağıdakilerden hangisi a elma b armut', 1, hasAudio: true));
    expect(((bodies[0]['systemInstruction'] as Map)['parts'] as List).first['text'], startsWith(spokenSystem));
    expect(flow.session.answers[3]!.origin, 'sesli');
    expect(said, contains(flow.session.answers[3]!.spoken));
    expect(flow.session.expected, 4);
    await tester.runAsync(() => flow.sayHeard());
    expect(said.last, 'Duyduğum: Soru üç aşağıdakilerden hangisi a elma b armut.');

    // Ayar kapalıyken ses gitmez
    await tester.runAsync(() => s.settings.setExamDictationAudio(false));
    heard.add(('soru dört cevapla', wav, 'word'));
    replies.add('Soru 4, Adana, x');
    await dictate();
    expect(parts(1).length, 1);
    expect(textOf(1), spokenUserText('soru dört', 4));
    await tester.runAsync(() => s.settings.setExamDictationAudio(true));

    // Hiçbir şey okunmadıysa yapay zekaya gidilmez
    heard.add(('', null, 'nospeech'));
    await dictate();
    expect(said.last, sayNoQuestionHeard);
    expect(bodies.length, 2);

    // Ortak paragraf: paragraf istenir, numaralar iki kez sorulur, kaydedilir; sorularla birlikte gider; hepsi cevaplanınca bırakılır
    heard.addAll([
      ('ortak paragraf tamam', null, 'word'),
      ('Bir gün Ali pazara gitmiş ve üç elma almış tamam', null, 'word'),
      ('ee şey tamam', null, 'word'),
      ('beş altı tamam', null, 'word'),
    ]);
    await dictate();
    expect([for (final t in said) if (t == sayPassagePrompt || t == sayPassageTaken || t == sayPassageTargetsAgain) t],
        [sayPassagePrompt, sayPassageTaken, sayPassageTargetsAgain]);
    expect(said.last, 'Ortak paragraf 5 ve 6 numaralı sorular için kaydedildi. Şimdi soruları okuyabilirsiniz.');
    expect(flow.session.passageText, 'Bir gün Ali pazara gitmiş ve üç elma almış');
    expect(flow.session.passageRemaining, [5, 6]);
    expect(bodies.length, 2);
    heard.add(('soru beş Ali kaç elma almış cevapla', null, 'word'));
    replies.add('Soru 5, Bursa, üç');
    await dictate();
    expect(textOf(2), spokenUserText(withPassage('soru beş Ali kaç elma almış', 'Bir gün Ali pazara gitmiş ve üç elma almış', [5, 6]), 5));
    expect(flow.session.passageRemaining, [6]);
    // Program yeniden açılınca paragraf da geri gelir
    flow.dispose();
    flow = make();
    flow.onSay = said.add;
    flow.listener = (cancelled) async => heard.removeAt(0);
    expect(flow.session.passageRemaining, [6]);
    expect(flow.session.passageText, 'Bir gün Ali pazara gitmiş ve üç elma almış');
    heard.add(('soru altı cevapla', null, 'word'));
    replies.add('Soru 6, Adana, a');
    await dictate();
    expect(textOf(3), contains('Ortak paragraf (5 ve 6 numaralı sorular için ortaktır'));
    expect(flow.session.hasPassage, isFalse);
    heard.add(('soru yedi cevapla', null, 'word'));
    replies.add('Soru 7, Adana, a');
    await dictate();
    expect(textOf(4), isNot(contains('Ortak paragraf')));

    // Numaralar iki kez anlaşılmazsa paragraf sıradaki soru için kaydedilir; paragraf boş kalırsa söylenir
    heard.addAll([('ortak paragraf kısa bir metin tamam', null, 'word'), ('şey', null, 'done'), ('', null, 'nospeech')]);
    await dictate();
    expect(said.last, passageFallback(8));
    expect(flow.session.passageAll, [8]);
    flow.session.dropPassage();
    heard.addAll([('ortak paragraf', null, 'done'), ('tamam', null, 'word')]);
    await dictate();
    expect(said.last, sayPassageEmpty);
    expect(flow.session.hasPassage, isFalse);

    // Numarayı düzelt: eski numara (ikinci denemede anlaşılır), yeni numara, onay -> kayıt taşınır
    heard.addAll([('şey tamam', null, 'word'), ('beş tamam', null, 'word'), ('dokuz tamam', null, 'word')]);
    await run(flow.renumber, ['yes']);
    expect(said, containsAllInOrder([sayAskRenumberFrom, sayNumberAgain, askRenumberTo(5), confirmRenumber(5, 9, overwrite: false)]));
    expect(said.last, '5 olan soru numarası 9 olarak değiştirildi. Lütfen sonraki soruyu okuyun.');
    expect(flow.session.answers.containsKey(5), isFalse);
    expect(flow.session.answers[9]!.spoken, startsWith('Soru 9, '));
    expect(flow.session.expected, 10);
    heard.addAll([('altı', null, 'done'), ('yedi', null, 'done')]);
    await run(flow.renumber, ['no']);
    expect(said, contains(confirmRenumber(6, 7, overwrite: true)));
    expect(said.last, sayRenumberCancelled);
    heard.add(('yirmi', null, 'done'));
    await run(flow.renumber, []);
    expect(said.last, 'Soru 20 kayıtlı değil.');
    heard.addAll([('', null, 'nospeech'), ('hmm', null, 'done')]);
    await run(flow.renumber, []);
    expect(said.last, sayEditGivenUp);
    // Numarayla silme
    heard.add(('dokuz tamam', null, 'word'));
    await run(flow.deleteNumber, ['yes']);
    expect(said, contains(sayAskDeleteNumber));
    expect(said.last, 'Soru 9 kaydı silindi. Lütfen sonraki soruyu okuyun.');
    expect(flow.session.answers.containsKey(9), isFalse);
    expect(flow.session.expected, 8);
    // Okurken "soruyu iptal et": soru gönderilmez
    final sent = bodies.length;
    heard.add(('soru sekiz yanlış okudum soruyu iptal et', null, 'cancelled'));
    await dictate();
    expect(said.last, sayQuestionCancelled);
    expect(bodies.length, sent);
    expect(examCommandOf('Numarayı düzelt'), ExamCommand.renumber);
    expect(examCommandOf('soru sil'), ExamCommand.deleteNumber);
    expect(examCommandOf('son soruyu sil'), ExamCommand.deleteLast);

    // Son soruyu sil: onay sorulur; hayır -> silinmez; evet -> silinir ve sıradaki numara o olur; cevap gelmezse silinmez
    await run(flow.deleteLast, ['no']);
    expect(said, contains(confirmDeleteLast(7)));
    expect(said.last, sayDeleteCancelled);
    expect(flow.session.answers.containsKey(7), isTrue);
    await run(flow.deleteLast, ['yes']);
    expect(said.last, 'Soru 7 kaydı silindi. Soruyu yeniden okuyabilirsiniz.');
    expect(flow.session.answers.containsKey(7), isFalse);
    expect(flow.session.expected, 7);
    expect(await tester.runAsync(() => File('${dir!.path}/${flow.session.folder}/cevaplar.txt').readAsString()), isNot(contains('Soru 7')));
    await run(flow.deleteLast, [null, null, null]);
    expect(said, contains(confirmDeleteLastAgain(6)));
    expect(flow.session.answers.containsKey(6), isTrue);
    flow.dispose();
    final empty = ExamFlow(s, root: () async => dir);
    empty.session.clear();
    final emptySaid = <String>[];
    empty.onSay = emptySaid.add;
    await tester.runAsync(() => empty.deleteLast());
    expect(emptySaid.last, sayNothingToDeleteLast);
    await tester.runAsync(() => empty.sayHeard());
    expect(emptySaid.last, sayNothingHeard);
    empty.dispose();
  });

  test('Sınav sesli komutları: Windows ile aynı söylenişler', () {
    expect(examCommandOf('Soru oku'), ExamCommand.dictate);
    expect(examCommandOf('soruyu okuyacağım'), ExamCommand.dictate);
    expect(examCommandOf('Ne duydun?'), ExamCommand.heard);
    expect(examCommandOf('son soruyu sil'), ExamCommand.deleteLast);
    expect(examCommandOf('son cevabı oku'), ExamCommand.last);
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
    // Okuma komutları ve sorulan soruya cevaplar
    expect(examCommandOf('Cevapları tekrarla'), ExamCommand.review);
    expect(examCommandOf('son cevabı tekrarla'), ExamCommand.last);
    expect(examCommandOf('Cevapsız soruları söyle.'), ExamCommand.missing);
    expect(examCommandOf('Bölümü tamamla'), ExamCommand.endSection);
    expect(examCommandOf('Testi bitir'), ExamCommand.end);
    expect(examCommandOf('bitir'), ExamCommand.finish);
    expect(examCommandOf('Tekrar oku'), ExamCommand.repeat);
    expect(examCommandOf('tekrar'), ExamCommand.again);
    expect(examCommandOf('Bir daha söyle'), ExamCommand.sayAgain);
    expect(examCommandOf('Evet.'), ExamCommand.yes);
    expect(examCommandOf('Hayır'), ExamCommand.no);
    expect(examCommandOf('devam'), ExamCommand.goOn);
    expect(examCommandOf('Yardım'), ExamCommand.help);
    expect(examCommandOf('Otomatik başlat'), ExamCommand.auto);
    expect(examCommandOf('otomatik taramayı başlat'), ExamCommand.auto);
    expect(examCommandOf('Sınavı başlat'), ExamCommand.auto);
    expect(examCommandOf('Yirmi birinci sorunun cevabını tekrarla'), ExamCommand.answer);
    expect(examAnswerNumber('Yirmi birinci sorunun cevabını tekrarla'), 21);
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
