import 'dart:io';

import 'package:egitim_asistani/app_services.dart';
import 'package:egitim_asistani/core/edition.dart';
import 'package:egitim_asistani/sinav/shortcuts.dart';
import 'package:egitim_asistani/ui/egitim_home.dart';
import 'package:egitim_asistani/ui/exam_screen.dart';
import 'package:egitim_asistani/ui/learn_screen.dart';
import 'package:egitim_asistani/ui/main_shell.dart';
import 'package:egitim_asistani/ui/module_home.dart';
import 'package:egitim_asistani/ui/settings_screen.dart';
import 'package:egitim_asistani/ui/shell_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Program sürümleri: tam (Sınav ve Eğitim), yalnız Sınav, yalnız Eğitim. Derleme sunucusu bu dosyayı üç sürümle de çalıştırır:
/// `flutter test --dart-define=SURUM=sinav test/surum_test.dart` (verilmezse tam).
/// Ölçü, birleştirmeden önceki ayrı programlardır: Sınav sürümünde eski Sesli Kontrol'ün, Eğitim sürümünde eski Eğitim Asistanı'nın
/// (Asistan, Kitaplarım, Bilgi Bankası, Ayarlar) bütün ekranları bulunur.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in const ['egitim/system', 'com.llfbandit.record/messages']) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async => null);
    }
  });

  Future<AppServices> services(WidgetTester tester, Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues({'cloudEnabled': false, ...prefs});
    final s = await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('ea_surum_test');
      return AppServices.createAt(dir.path, libraryRoot: '${dir.path}/kutuphaneler');
    });
    return s!;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  /// Ana ekrandaki satırların (öteki ekranlar) adları.
  List<String> links(WidgetTester tester) => [
        for (final r in tester.widgetList<IosRow>(find.byWidgetPredicate(
            (w) => w is IosRow && w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('link-'))))
          r.title,
      ];

  test('sürüm sabitleri tutarlı', () {
    expect(['tam', 'sinav', 'egitim'], contains(kEdition));
    expect(kSinav || kEgitim, isTrue, reason: 'her sürümde en az bir bölüm vardır');
    expect(kSingleModule, kEdition != 'tam');
    expect(kAppName, kEdition == 'tam' ? 'Eğitim Asistanım' : (kSinav ? 'Eğitim Asistanım (Sınav Modülü)' : 'Eğitim Asistanım (Eğitim Modülü)'));
    expect(kShortName, kEdition == 'tam' ? 'Eğitim Asistanım' : (kSinav ? 'Sınav Modülü' : 'Eğitim Modülü'));
    // Tam ve yalnız Sınav sürümü aynı iPhone'da yan yana durabilsin: kestirme dönüş adresleri ayrı
    expect(shortcutScheme, kEdition == 'sinav' ? 'egitimasistanimsinav' : 'egitimasistanim');
    expect(shortcutCallback('$shortcutScheme://kestirme/ok'), ('ok', ''));
  });

  testWidgets('ana ekran: yalnız sürümdeki bölümler; tek bölümlü sürümde o bölüm kendiliğinden açılır', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    final s = await services(tester, const {});
    await tester.pumpWidget(MaterialApp(home: ModuleHome(services: s)));
    await settle(tester);
    if (!kSingleModule) {
      expect(find.text('Eğitim Asistanım'), findsOneWidget);
      expect(find.byType(MainShell), findsNothing, reason: 'tam sürümde bölüm seçilmeden hiçbir bölüm açılmaz');
      await tester.pumpWidget(const SizedBox());
      return;
    }
    expect(find.byType(MainShell), findsOneWidget, reason: 'tek bölümlü sürüm doğrudan o bölümü açar');
    expect(find.byType(NavigationBar), findsNothing, reason: 'Sesli Kontrol düzeni: alt menü yok');
    expect(find.byKey(const Key('nav-ayarlar')), findsOneWidget, reason: 'ana ekranda sağ üstte Ayarlar');
    final scroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.byKey(const Key('b-quit')), 400, scrollable: scroll);
    final labels = links(tester);
    if (kSinav) {
      // Eski Sesli Kontrol: Sınav ekranı ana ekrandır; Soru Çöz ana ekranın altındaki satırdan açılır
      expect(find.byType(ExamScreen), findsOneWidget);
      expect(labels, ['Soru Çöz']);
      expect(find.byType(LearnScreen), findsNothing);
    } else {
      // Eski Eğitim Asistanı'nın bölümleri: Asistan, Kitaplarım, Bilgi Bankası (+ birleştirmede eklenen Öğrenme)
      expect(find.byType(EgitimHome), findsOneWidget);
      expect(labels, ['Asistan', 'Öğrenme', 'Kitaplarım', 'Bilgi Bankası']);
      expect(find.text('Sınav'), findsNothing);
    }
    // tek bölümlü sürümde bölüm seçimine dönülmez; koruma düğmeleri ana ekranda
    expect(find.byKey(const Key('b-lock')), findsOneWidget);
    expect(find.text(kSinav ? 'Eğitim' : 'Sınav'), findsNothing, reason: 'öteki bölüm yoktur');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('yalnız Eğitim sürümünde zamanlayıcı Sınav açamaz (Sınav yok)', (tester) async {
    final now = DateTime.now();
    final s = await services(tester, {'examTimerEnabled': true, 'examTimerMinutes': now.hour * 60 + now.minute});
    await tester.pumpWidget(MaterialApp(home: ModuleHome(services: s)));
    await settle(tester);
    if (kSinav) {
      expect(find.byType(ExamScreen), findsOneWidget, reason: 'Sınav olan sürümde zamanlayıcı Sınav\'ı açar');
    } else {
      expect(find.text('Soru Çöz'), findsNothing);
      expect(find.byType(ExamScreen), findsNothing);
      expect(s.settings.examTimerFired, isNot(contains('${now.year}')), reason: 'zamanlayıcı hiç çalışmaz');
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Ayarlar: öteki bölümün ayarları yok, ortak ayarlar her sürümde var', (tester) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    final s = await services(tester, const {});
    await tester.pumpWidget(MaterialApp(home: SettingsScreen(services: s)));
    await settle(tester);
    // Ortak: yapay zeka, ses, model paketi, koruma, kapanma kayıtları, hakkında
    for (final t in ['Yapay zeka', 'Ses', 'Model paketi', 'Koruma', 'Kapanma kayıtları ve günlük', 'Hakkında']) {
      expect(find.text(t), findsOneWidget, reason: '$t her sürümde var');
    }
    expect(find.text('Sınav'), kSinav ? findsOneWidget : findsNothing);
    expect(find.text('Soru Çöz'), kSinav ? findsNothing : findsOneWidget, reason: 'yalnız Eğitim: soru sorma biçimi ve kamera');
    expect(find.text('Eski kayıtları sil'), kSinav ? findsOneWidget : findsNothing);
    expect(find.text('Eğitim'), kEgitim ? findsOneWidget : findsNothing);
    expect(find.text('Kütüphaneler'), kEgitim ? findsNothing : findsOneWidget, reason: 'yalnız Sınav: Soru Çöz\'ün kütüphaneleri');
    // Soru sorma biçimi ve kamera eski Eğitim Asistanı'nda da vardı: her sürümde kalır
    await tester.tap(find.text(kSinav ? 'Sınav' : 'Soru Çöz'));
    await settle(tester);
    expect(find.text('Soru sorma biçimi'), findsWidgets);
    expect(find.text('Kamera'), findsWidgets);
    expect(find.text('Kestirmeler (iPhone)'), kSinav ? findsOneWidget : findsNothing);
    expect(find.text('Zamanlayıcı'), kSinav ? findsOneWidget : findsNothing);
    expect(find.text('Tarama (Sınav ana ekranı)'), kSinav ? findsOneWidget : findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
