import 'dart:io';
import 'dart:ui' as ui;

import 'package:egitim_asistani/app_services.dart';
import 'package:egitim_asistani/ui/app_guard.dart';
import 'package:egitim_asistani/ui/app_theme.dart';
import 'package:egitim_asistani/ui/engines_screen.dart';
import 'package:egitim_asistani/ui/main_shell.dart';
import 'package:egitim_asistani/ui/module_home.dart';
import 'package:egitim_asistani/ui/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ana ekranlar, Ayarlar ve yapay zeka ekranı dar telefonda (iPhone 12 mini: 375 × 812 nokta): bütün kartlar açılır, taşan satır (sarı-siyah şerit) aranır ve
/// sayfa sayfa ekran görüntüsü alınır (ekran_goruntuleri/; derleme sunucusu sürüme "ekran-goruntuleri.zip" olarak ekler).
/// Yazı büyüklüğü 1,0 ve 1,3 (telefonda büyük yazı) denenir. Taşma bulunursa yeri yazdırılır ve sınama başarısız olur.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in const ['egitim/system', 'com.llfbandit.record/messages', 'plugins.flutter.io/camera']) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async => null);
    }
  });

  /// Gerçek yazı tipi (Roboto) ve simgeler: Flutter'ın kendi dosyalarından; yoksa sınamanın kare yazı tipiyle sürer.
  Future<void> loadFonts() async {
    final roots = <String>[
      if (Platform.environment['FLUTTER_ROOT'] != null) '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
      '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts',
    ];
    final dir = roots.map(Directory.new).where((d) => d.existsSync()).firstOrNull;
    if (dir == null) {
      debugPrint('EKRAN: yazı tipi klasörü bulunamadı: $roots');
      return;
    }
    Future<ByteData> bytes(String name) async => ByteData.sublistView(File('${dir.path}/$name').readAsBytesSync());
    final roboto = FontLoader('Roboto');
    for (final f in const ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Light.ttf']) {
      if (File('${dir.path}/$f').existsSync()) roboto.addFont(bytes(f));
    }
    await roboto.load();
    if (File('${dir.path}/MaterialIcons-Regular.otf').existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(bytes('MaterialIcons-Regular.otf'))).load();
    }
  }

  Future<AppServices> services(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'cloudEnabled': true});
    final s = await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('ea_ekran');
      return AppServices.createAt(dir.path, libraryRoot: '${dir.path}/kutuphaneler');
    });
    return s!;
  }

  Future<void> frames(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> shoot(WidgetTester tester, GlobalKey key, String name) async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final out = Directory('ekran_goruntuleri')..createSync(recursive: true);
      await File('${out.path}/$name.png').writeAsBytes(data!.buffer.asUint8List());
    });
  }

  /// Ekranı yukarıdan aşağı sayfa sayfa çeker.
  Future<int> shootPages(WidgetTester tester, GlobalKey key, String name) async {
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable).first);
    final pos = scrollable.position;
    pos.jumpTo(0);
    await frames(tester, 2);
    var page = 1;
    while (true) {
      await shoot(tester, key, '${name}_${page.toString().padLeft(2, '0')}');
      if (pos.pixels >= pos.maxScrollExtent - 1 || page >= 80) break;
      pos.jumpTo((pos.pixels + 680).clamp(0, pos.maxScrollExtent).toDouble());
      await frames(tester, 2);
      page++;
    }
    return page;
  }

  /// Bütün açılır başlıkları (ExpansionTile) açar (her birine bir kez dokunur).
  Future<void> expandTiles(WidgetTester tester) async {
    final tapped = <Element>{};
    for (var n = 0; n < 200; n++) {
      final tiles = find.byType(ExpansionTile, skipOffstage: false);
      Finder? next;
      for (var i = 0; i < tiles.evaluate().length; i++) {
        if (tapped.add(tiles.at(i).evaluate().first)) {
          next = tiles.at(i);
          break;
        }
      }
      if (next == null) return;
      final header = find.descendant(of: next, matching: find.byType(ListTile)).first;
      await tester.ensureVisible(header);
      await tester.pump();
      await tester.tap(header, warnIfMissed: false);
      await frames(tester);
    }
  }

  /// Ayarlar'ın katlanır bölümleri (biri açılınca öteki kapanır): her biri sırayla açılır ve açıkken sayfa sayfa çekilir.
  Future<int> shootFolds(WidgetTester tester, GlobalKey key, String name) async {
    bool isFold(Widget w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('fold-');
    final scrollable = find.byType(Scrollable).first;
    final pos = tester.state<ScrollableState>(scrollable).position;
    // bütün bölümlerin adları (liste yavaş kurulur: baştan sona kaydırarak toplanır)
    final titles = <String>[];
    pos.jumpTo(0);
    await frames(tester, 2);
    while (true) {
      for (final e in find.byWidgetPredicate(isFold, skipOffstage: false).evaluate()) {
        final t = (e.widget.key! as ValueKey<String>).value.substring(5);
        if (!titles.contains(t)) titles.add(t);
      }
      if (pos.pixels >= pos.maxScrollExtent - 1) break;
      pos.jumpTo((pos.pixels + 500).clamp(0, pos.maxScrollExtent).toDouble());
      await frames(tester, 2);
    }
    var pages = 0;
    for (final title in titles) {
      final header = find.byKey(ValueKey('fold-$title'));
      pos.jumpTo(0);
      await frames(tester, 2);
      await tester.scrollUntilVisible(header, 300, scrollable: scrollable);
      await tester.tap(header, warnIfMissed: false);
      await frames(tester);
      final card = find.byKey(ValueKey('foldcard-$title'), skipOffstage: false);
      final view = tester.getRect(scrollable);
      pos.jumpTo((pos.pixels + tester.getRect(card).top - view.top - 8).clamp(0, pos.maxScrollExtent).toDouble());
      await frames(tester, 2);
      final safe = title.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
      for (var page = 1; page <= 14; page++) {
        await shoot(tester, key, '${name}_${safe}_$page');
        pages++;
        if (tester.getRect(card).bottom <= view.bottom || pos.pixels >= pos.maxScrollExtent - 1) break;
        pos.jumpTo((pos.pixels + 680).clamp(0, pos.maxScrollExtent).toDouble());
        await frames(tester, 2);
      }
    }
    return pages;
  }

  // iPhone 12 mini (375 nokta) normal ve büyük yazıyla; daha dar Samsung ekranı (360) büyük yazıyla
  for (final (width, scale) in const [(375.0, 1.0), (375.0, 1.3), (360.0, 1.3)]) {
    for (final screen in const ['ana', 'sinav', 'egitim', 'ayarlar', 'yapay_zeka', 'koruma']) {
      testWidgets('dar ekranda ($screen, ${width.toInt()} genişlik, yazı ${scale}x) taşan satır yok; ekran görüntüleri',
          (tester) async {
        await tester.runAsync(loadFonts);
        tester.view.physicalSize = Size(width * 2, 1624);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.reset());
        final overflows = <String>[];
        final original = FlutterError.onError;
        FlutterError.onError = (details) {
          final text = details.toString();
          if (text.contains('overflowed')) {
            final where = text.split('\n').where((l) => l.contains('.dart:') || l.contains('overflowed')).take(3).join(' | ');
            if (!overflows.contains(where)) overflows.add(where);
            return;
          }
          original?.call(details);
        };
        try {
          final s = await services(tester);
          final key = GlobalKey();
          final theme = AppTheme.light();
          final Widget home = switch (screen) {
            'ana' || 'koruma' => ModuleHome(services: s),
            'sinav' => MainShell(services: s, mode: ShellMode.sinav),
            'egitim' => MainShell(services: s, mode: ShellMode.egitim),
            'ayarlar' => SettingsScreen(services: s),
            _ => EnginesScreen(services: s),
          };
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
              builder: (c, child) =>
                  MediaQuery(
                      data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
                      child: screen == 'koruma' ? AppGuardLayer(services: s, child: child!) : child!),
              home: home,
            ),
          ));
          await frames(tester, 8);
          final tag = '${screen}_${scale == 1.0 ? '100' : '130'}${width < 375 ? '_${width.toInt()}' : ''}';
          var pages = 0;
          if (screen == 'koruma') {
            // "Programı kapat" penceresi (1,5 saniye basılıyken: halka yarı dolu, geri sayım) ve kilit ekranı
            await tester.ensureVisible(find.byKey(const Key('b-quit')));
            await frames(tester, 2);
            await tester.tap(find.byKey(const Key('b-quit')));
            await frames(tester, 3);
            await shoot(tester, key, '${tag}_kapat');
            final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('hold-close'))));
            await frames(tester, 13);
            await shoot(tester, key, '${tag}_kapat_basili');
            await g.up();
            await frames(tester, 3);
            await tester.tap(find.text('Vazgeç'));
            await frames(tester, 3);
            await tester.tap(find.byKey(const Key('b-lock')));
            await frames(tester, 3);
            await shoot(tester, key, '${tag}_kilit');
            final u = await tester.startGesture(tester.getCenter(find.byKey(const Key('hold-unlock'))));
            await frames(tester, 13);
            await shoot(tester, key, '${tag}_kilit_basili');
            await frames(tester, 16);
            await u.up();
            await frames(tester, 2);
            expect(AppGuard.locked.value, isFalse);
            pages = 4;
          } else if (screen == 'ayarlar') {
            pages = await shootPages(tester, key, '${tag}_kapali');
            pages += await shootFolds(tester, key, tag);
          } else {
            if (screen == 'yapay_zeka') await expandTiles(tester);
            pages = await shootPages(tester, key, tag);
          }
          debugPrint('EKRAN: $screen ${width.toInt()} yazı $scale: $pages sayfa, ${overflows.length} taşma');
          for (final o in overflows) {
            debugPrint('TAŞMA ($screen, ${width.toInt()}, $scale): $o');
          }
          await tester.pumpWidget(const SizedBox());
          await frames(tester, 2);
        } finally {
          FlutterError.onError = original;
        }
        expect(overflows, isEmpty);
      });
    }
  }
}
