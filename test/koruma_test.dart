import 'dart:io';

import 'package:egitim_asistani/app_services.dart';
import 'package:egitim_asistani/core/system_channel.dart';
import 'package:egitim_asistani/ui/app_guard.dart';
import 'package:egitim_asistani/ui/module_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Koruma (eski Sesli Kontrol gibi): "Programı kapat" yuvarlak kırmızı düğmeyi açar, program ancak ona 3 saniye basılı tutulunca
/// kapanır; ekran kilidi yuvarlak düğmeye 3 saniye basılı tutulunca açılır; program kestirme çalıştırmak ya da günlüğü yapıştırmak
/// için bilerek ayrılınca "kapanınca yeniden aç" otomasyonu onu geri açmaz, öne gelince bayrak yeniden kurulur.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <String>[];

  setUp(() {
    calls.clear();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('egitim/system'), (call) async {
      calls.add(call.method);
      return null;
    });
    messenger.setMockMethodCallHandler(const MethodChannel('com.llfbandit.record/messages'), (call) async => null);
  });

  Future<AppServices> services(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'cloudEnabled': false});
    final s = await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('ea_koruma_test');
      return AppServices.createAt(dir.path, libraryRoot: '${dir.path}/kutuphaneler');
    });
    return s!;
  }

  /// Program öne gelir (bayrak yalnız öndeyken kalkar).
  Future<void> resume(WidgetTester tester) async {
    for (final st in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(st);
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }

  Future<void> app(WidgetTester tester, AppServices s) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    await tester.pumpWidget(MaterialApp(
      builder: (c, child) => AppGuardLayer(services: s, child: child!),
      home: ModuleHome(services: s),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await resume(tester);
  }

  testWidgets('Programı kapat: yuvarlak düğmeye 3 saniye basılı tutulunca kapanır; yarıda bırakılırsa ve Vazgeç ile kapanmaz',
      (tester) async {
    final s = await services(tester);
    await app(tester, s);
    expect(s.settings.reopenAllowed, isTrue, reason: 'açık program bilerek kapatılmadıkça yeniden açılabilir');

    await tester.tap(find.byKey(const Key('b-quit')));
    await tester.pump(const Duration(milliseconds: 300));
    final hold = find.byKey(const Key('hold-close'));
    expect(hold, findsOneWidget);
    expect(find.text('Kapatmak için yuvarlak düğmeye basılı tutun.'), findsOneWidget);
    expect(calls, isNot(contains('exitApp')), reason: 'dokunmak kapatmaz');

    // 1,5 saniye basıp bırakmak kapatmaz; bu sırada geri sayılır
    var g = await tester.startGesture(tester.getCenter(hold));
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Kapanıyor… 2'), findsOneWidget, reason: '1,5 saniye basılıyken 2 saniye kaldı');
    await g.up();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls, isNot(contains('exitApp')));
    expect(find.textContaining('Kapanıyor…'), findsNothing, reason: 'bırakınca halka geri döner');

    // Vazgeç: pencere kapanır, program açık kalır
    await tester.tap(find.text('Vazgeç'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(hold, findsNothing);
    expect(calls, isNot(contains('exitApp')));

    // 3 saniye basılı tutmak kapatır; bilerek kapatıldığı için yeniden açılmaz
    await tester.tap(find.byKey(const Key('b-quit')));
    await tester.pump(const Duration(milliseconds: 300));
    g = await tester.startGesture(tester.getCenter(find.byKey(const Key('hold-close'))));
    for (var i = 0; i < 32; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(calls, contains('exitApp'));
    expect(s.settings.reopenAllowed, isFalse);
    expect(s.settings.reopenBlock, contains('Programı kapat'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Ekranı kilitle: dokunuşlar kapanır; yuvarlak düğmeye 3 saniye basılı tutunca açılır', (tester) async {
    final s = await services(tester);
    await app(tester, s);
    await tester.tap(find.byKey(const Key('b-lock')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(AppGuard.locked.value, isTrue);
    final unlock = find.byKey(const Key('hold-unlock'));
    expect(unlock, findsOneWidget);
    expect(find.text('Ekran kilitli'), findsOneWidget);

    var g = await tester.startGesture(tester.getCenter(unlock));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(AppGuard.locked.value, isTrue, reason: '3 saniyeden kısa basmak açmaz');

    g = await tester.startGesture(tester.getCenter(unlock));
    for (var i = 0; i < 32; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(AppGuard.locked.value, isFalse);
    expect(unlock, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('kestirme ya da günlük yapıştırma için ayrılınca yeniden açılmaz; öne gelince yeniden açılabilir', (tester) async {
    final s = await services(tester);
    await app(tester, s);
    expect(s.settings.reopenAllowed, isTrue);
    expect(SystemChannel.beforeLeave, isNotNull);
    await tester.runAsync(() async => SystemChannel.beforeLeave!());
    expect(s.settings.reopenAllowed, isFalse, reason: 'kestirmeye geçerken otomasyon programı geri açmasın');
    expect(s.settings.reopenBlock, contains('kestirme'));
    await resume(tester);
    expect(s.settings.reopenAllowed, isTrue, reason: 'program öne gelince bayrak yeniden kurulur');
    expect(s.settings.reopenBlock, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('iPhone programı arka planda başlatınca (otomasyonun sorusu için) bilerek kapatma bayrağı kalkmaz', (tester) async {
    final s = await services(tester);
    await s.settings.setReopenAllowed(false, reason: '"Programı kapat" ile bilerek kapatıldı');
    for (final st in const [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(st);
    }
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.reset());
    await tester.pumpWidget(MaterialApp(
      builder: (c, child) => AppGuardLayer(services: s, child: child!),
      home: ModuleHome(services: s),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    expect(s.settings.reopenAllowed, isFalse, reason: 'program önde değil: otomasyon yine Hayır almalı');
    expect(s.settings.reopenBlock, contains('Programı kapat'));
    for (final st in const [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(st);
    }
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    expect(s.settings.reopenAllowed, isTrue, reason: 'kullanıcı programı açınca yeniden açılabilir');
    await tester.pumpWidget(const SizedBox());
  });
}
