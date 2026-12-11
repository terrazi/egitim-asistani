import 'dart:io';
import 'dart:ui' as ui;

import 'package:egitim_asistani/app_services.dart';
import 'package:egitim_asistani/ui/app_theme.dart';
import 'package:egitim_asistani/ui/engines_screen.dart';
import 'package:egitim_asistani/ui/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ayarlar ekranı dar telefonda (iPhone 12 mini: 375 × 812 nokta): bütün kartlar açılır, taşan satır (sarı-siyah şerit) aranır ve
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

  /// Bütün katlanır kartları ve açılır başlıkları açar (her birine bir kez dokunur).
  Future<void> expandAll(WidgetTester tester) async {
    final tapped = <Element>{};
    Future<bool> tapOne() async {
      // Ayarlar'ın katlanır kartları: kapalıyken "aşağı ok" simgesi, açılınca "yukarı ok"
      final folds = find.byIcon(Icons.expand_more, skipOffstage: false);
      final foldCount = folds.evaluate().length;
      for (var i = 0; i < foldCount; i++) {
        final icon = folds.at(i);
        if (find.ancestor(of: icon, matching: find.byType(ExpansionTile)).evaluate().isNotEmpty) continue;
        final e = icon.evaluate().first;
        if (!tapped.add(e)) continue;
        await tester.ensureVisible(icon);
        await tester.pump();
        await tester.tap(icon, warnIfMissed: false);
        await frames(tester);
        return true;
      }
      final tiles = find.byType(ExpansionTile, skipOffstage: false);
      final tileCount = tiles.evaluate().length;
      for (var i = 0; i < tileCount; i++) {
        final e = tiles.at(i).evaluate().first;
        if (!tapped.add(e)) continue;
        final header = find.descendant(of: tiles.at(i), matching: find.byType(ListTile)).first;
        await tester.ensureVisible(header);
        await tester.pump();
        await tester.tap(header, warnIfMissed: false);
        await frames(tester);
        return true;
      }
      return false;
    }

    for (var n = 0; n < 300; n++) {
      if (!await tapOne()) return;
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

  for (final scale in const [1.0, 1.3]) {
    for (final screen in const ['ayarlar', 'yapay_zeka']) {
      testWidgets('dar ekranda ($screen, yazı ${scale}x) taşan satır yok; ekran görüntüleri', (tester) async {
        await tester.runAsync(loadFonts);
        tester.view.physicalSize = const Size(750, 1624);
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
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
              builder: (c, child) =>
                  MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
              home: screen == 'ayarlar' ? SettingsScreen(services: s) : EnginesScreen(services: s),
            ),
          ));
          await frames(tester, 8);
          await expandAll(tester);
          final pages = await shootPages(tester, key, '${screen}_${scale == 1.0 ? '100' : '130'}');
          debugPrint('EKRAN: $screen yazı $scale: $pages sayfa, ${overflows.length} taşma');
          for (final o in overflows) {
            debugPrint('TAŞMA ($screen, $scale): $o');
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
