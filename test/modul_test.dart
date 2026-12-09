import 'dart:io';

import 'package:egitim_asistani/app_services.dart';
import 'package:egitim_asistani/core/exam_timer.dart';
import 'package:egitim_asistani/rag/cloud_engines.dart';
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
    final s = await services(tester, const {});
    await tester.pumpWidget(MaterialApp(home: ModuleHome(services: s)));
    await settle(tester);
    expect(find.text('Eğitim Asistanım'), findsOneWidget);
    expect(find.text('Sınav'), findsOneWidget);
    expect(find.text('Eğitim'), findsOneWidget);
    expect(find.byType(MainShell), findsNothing, reason: 'modül seçilmeden hiçbir bölüm açılmaz');

    await tester.tap(find.text('Sınav'));
    await settle(tester);
    expect(find.text('Soru Çöz'), findsWidgets);
    expect(find.text('Modüller'), findsOneWidget);
    expect(find.text('Öğrenme'), findsNothing, reason: 'Sınav modülünde Eğitim bölümleri yoktur');
    expect(MainShell.openExams, 1);

    await tester.tap(find.text('Modüller'));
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
    final s = await services(tester, const {'cloudEnabled': true});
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
    // Dördüncü model yuvasına kimlik yazıp Sınav için işaretlemek reddedilir.
    final fourth = cfg.withModel(AiFirm.claude, 3, const AiModel(firm: AiFirm.claude, id: 'claude-x', sinav: true));
    expect(fourth, isNull);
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
