// Arayüzün ekran görüntülerini üretir (GitHub'da "Ekran görüntüleri" iş akışı):
//   flutter test --update-goldens deneme/ekran_goruntuleri_test.dart
// Çıktı: deneme/goldens/*.png
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:egitim_asistani/app_services.dart';
import 'package:egitim_asistani/rag/embedder.dart';
import 'package:egitim_asistani/rag/exam_domain.dart';
import 'package:egitim_asistani/rag/exam_methods.dart';
import 'package:egitim_asistani/rag/index_store.dart';
import 'package:egitim_asistani/rag/llm_engine.dart';
import 'package:egitim_asistani/rag/mistakes.dart';
import 'package:egitim_asistani/rag/question_parser.dart';
import 'package:egitim_asistani/rag/solver.dart';
import 'package:egitim_asistani/ui/app_theme.dart';
import 'package:egitim_asistani/ui/main_shell.dart';
import 'package:egitim_asistani/ui/mistakes_screen.dart';
import 'package:egitim_asistani/ui/reader_screen.dart';
import 'package:egitim_asistani/ui/setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLlm implements LlmEngine {
  _FakeLlm(this.reply);
  final String reply;
  @override
  String get name => 'Qwen3.5 4B';
  @override
  Future<void> warmUp() async {}
  @override
  Stream<String> chat(List<ChatTurn> turns,
      {int maxTokens = 256,
      double temperature = 0.3,
      int thinkBudget = 0,
      void Function(String thought)? onThinking,
      String? grammar}) async* {
    for (final w in reply.split(' ')) {
      yield '$w ';
    }
  }

  @override
  void cancel() {}
  @override
  Future<void> release() async {}
}

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> load(String f) async => ByteData.view((await File('$dir/$f').readAsBytes()).buffer);
  final roboto = FontLoader('Roboto');
  for (final f in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Light.ttf', 'Roboto-Black.ttf']) {
    if (File('$dir/$f').existsSync()) roboto.addFont(load(f));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')..addFont(load('MaterialIcons-Regular.otf'));
  await icons.load();
}

const _xvi = '''XVI. YÜZYIL TÜRK EDEBİYATI
Fuzulî, hayatı boyunca Bağdat ve Kerbela çevresinde yaşamış büyük bir divan şairidir. Leyla vü Mecnun mesnevisi ile tanınır.
Bakî, İstanbul'da bir müezzin çocuğu olarak dünyaya gelmiş ve Kanunî'nin en gözde şairi olmuştur.
Lamiî Çelebi, Camî'nin eserlerini Türkçeye çevirdiği için Camî-i Rûm diye tanınır.''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppServices s;

  setUpAll(() async {
    await _fonts();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('com.llfbandit.record/messages'),
        (c) async => c.method == 'listInputDevices' ? <Object>[] : (c.method == 'hasPermission' ? true : null));
    m.setMockMethodCallHandler(const MethodChannel('egitim/system'), (c) async {
      return switch (c.method) {
        'totalRamMb' => 8192,
        'freeStorageMb' => 41000,
        'cpuCores' => 10,
        'thermalLoad' => 0.2,
        'listOutputs' => <Object>[],
        _ => null,
      };
    });
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({'conversationMode': true});
    final root = Directory.systemTemp.createTempSync('ekran').path;
    // Örnek hazır kütüphane (Vikipedi): uygulamanın okuduğu şemayla küçük bir dizin.
    final libDir = Directory('$root/kutuphaneler/vikipedi')..createSync(recursive: true);
    final lib = IndexStore.open('${libDir.path}/kutuphane.sqlite');
    for (final (title, text) in [
      ('Yunus Emre', 'Yunus Emre (1238-1320), Anadolu\'da yaşamış Türk halk ozanı ve mutasavvıftır. '
          'Şiirlerinde sade bir Türkçe kullanmış, ilahi aşkı ve insan sevgisini işlemiştir. Divan ve Risaletü\'n-Nushiyye adlı eserleri vardır.'),
      ('Ankara', 'Ankara, Türkiye\'nin başkenti ve en kalabalık ikinci şehridir.'),
    ]) {
      final id = lib.addDocument(title, 'vikipedi:1');
      lib.addChunks(id, [(page: 1, heading: title, text: text, vector: Float32List(0))]);
      lib.setDocumentStatus(id, 'ready', pages: 1);
    }
    lib.dispose();
    File('${libDir.path}/kutuphane.json').writeAsStringSync(jsonEncode({
      'tur': 'kutuphane', 'id': 'vikipedi', 'ad': 'Türkçe Vikipedi', 'kisa': 'Vikipedi', 'oncelik': 3,
      'aciklama': 'Genel kültür ansiklopedisi (maddelerin giriş ve ilk bölümleri)',
      'lisans': 'İçerik: tr.wikipedia.org katkıcıları · CC BY-SA 4.0', 'tarih': '2026-11-01',
      'belge': 412530, 'bayt': 1610612736, 'dosya': 'kutuphane.sqlite',
    }));
    // Örnek sözlük kütüphanesi (genel aramaya karışmaz, "X ne demek" sorularında kullanılır).
    final dictDir = Directory('$root/kutuphaneler/sozluk')..createSync(recursive: true);
    final dict = IndexStore.open('${dictDir.path}/kutuphane.sqlite');
    const entry = 'meticulous: Türkçe: (sıfat) titiz; çok dikkatli, ayrıntılara özen gösteren. '
        'İngilizce: (sıfat) marked by precise accordance with details. Eş anlamlılar: careful, scrupulous, punctilious.';
    final did = dict.addDocument('meticulous', 'sozluk:1');
    dict.addChunks(did, [(page: 0, heading: 'meticulous', text: entry, vector: Float32List(0))]);
    dict.setDocumentStatus(did, 'ready', pages: 1);
    dict.dispose();
    File('${dictDir.path}/kutuphane.json').writeAsStringSync(jsonEncode({
      'tur': 'kutuphane', 'id': 'sozluk', 'ad': 'İngilizce–Türkçe Sözlük', 'kisa': 'Sözlük', 'oncelik': 5,
      'genel_arama': false, 'aciklama': 'Vikisözlük çevirileri ve WordNet tanımları',
      'lisans': 'Vikisözlük CC BY-SA 4.0 · WordNet', 'tarih': '2026-11-05', 'belge': 235144, 'bayt': 71086080,
      'dosya': 'kutuphane.sqlite',
    }));
    s = await AppServices.createAt(root);
    await s.loadLibraries();

    final emb = HashingEmbedder();
    for (final (title, pages) in [
      ('XVI. Yüzyıl Türk Edebiyatı', 183),
      ('II. Abdülhamit Dönemi Türk Edebiyatı', 191),
      ('Çağdaş Türk Yazı Dilleri I', 206),
    ]) {
      final id = s.index.addDocument(title, '/kitap.pdf');
      s.index.addChunks(id, [
        (page: 12, heading: 'Giriş', text: _xvi, vector: await emb.embedDocument(title: 'Giriş', text: _xvi)),
      ]);
      s.index.setConcepts(id, [
        (term: 'Fuzulî', definition: 'Fuzulî, Bağdat ve Kerbela çevresinde yaşamış divan şairidir.', page: 72, kind: 'tanim'),
        (term: 'Bakî', definition: 'Bakî, Kanunî devrinin sultanü\'ş-şuarası olan divan şairidir.', page: 72, kind: 'tanim'),
        (term: 'Camî-i Rûm', definition: 'Lamiî Çelebi\'nin Camî çevirileri nedeniyle aldığı unvandır.', page: 112, kind: 'tanim'),
      ]);
      s.index.setDocumentStatus(id, 'ready', pages: pages);
      s.index.setMeta('kavram_$id', '3');
    }
    s.index.setMeta('embedder', emb.id);
  });

  Future<void> shot(WidgetTester tester, String name,
      {int tab = 0, bool dark = false, Future<void> Function()? act, Widget? home}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: home ?? MainShell(services: s, initialIndex: tab),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    if (act != null) await act();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('asistan karşılama', (t) => shot(t, '1_asistan'));
  testWidgets('kitaplar', (t) => shot(t, '3_kitaplarim', tab: 1));
  testWidgets('bilgi bankası', (t) => shot(t, '4_bilgi_bankasi', tab: 2));
  testWidgets('ayarlar', (t) => shot(t, '5_ayarlar', tab: 3));
  testWidgets('kitaplar gece', (t) => shot(t, '6_kitaplarim_gece', tab: 1, dark: true));
  testWidgets('soru çözümü', (t) async {
    s.solver.llm = _FakeLlm('A) Bakî: YANLIŞ - Bakî İstanbul\'da doğmuş, Kanunî\'nin şairidir.\n'
        'B) Fuzulî: DOĞRU - Bağdat ve Kerbela çevresinde yaşamış, Leyla vü Mecnun\'u yazmıştır.\n'
        'C) Lamiî Çelebi: YANLIŞ - Bursalıdır, Camî-i Rûm diye tanınır.\n'
        'D) Hayalî: YANLIŞ - Leyla vü Mecnun mesnevisi ona ait değildir.\nCEVAP: B');
    await shot(t, '2_asistan_cozum', act: () async {
      await t.enterText(find.byType(TextField).first,
          'Hayatı boyunca Bağdat ve Kerbela çevresinde yaşayan, Leyla vü Mecnun mesnevisiyle tanınan şair hangisidir?\n'
          'A) Bakî\nB) Fuzulî\nC) Lamiî Çelebi\nD) Hayalî');
      await t.testTextInput.receiveAction(TextInputAction.send);
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump(const Duration(milliseconds: 300));
      await t.drag(find.byType(ListView).first, const Offset(0, 3000));
      await t.pump(const Duration(milliseconds: 500));
    });
  });
  testWidgets('kitaptan cevap', (t) async {
    s.solver.llm = null;
    await shot(t, '7_asistan_cevap', act: () async {
      await t.enterText(find.byType(TextField).first, 'Fuzulî nerede yaşamıştır?');
      await t.testTextInput.receiveAction(TextInputAction.send);
      for (var i = 0; i < 15; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump(const Duration(milliseconds: 300));
    });
  });
  testWidgets('kütüphaneden cevap', (t) async {
    await shot(t, '9_kutuphane_cevap', act: () async {
      await t.enterText(find.byType(TextField).first, 'Yunus Emre kimdir?');
      await t.testTextInput.receiveAction(TextInputAction.send);
      for (var i = 0; i < 15; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump(const Duration(milliseconds: 300));
    });
  });
  testWidgets('sözlükten cevap', (t) async {
    await shot(t, '11_sozluk_cevap', act: () async {
      await t.enterText(find.byType(TextField).first, 'meticulous ne demek?');
      await t.testTextInput.receiveAction(TextInputAction.send);
      for (var i = 0; i < 15; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump(const Duration(milliseconds: 300));
    });
  });
  testWidgets('ayarlar kütüphaneler', (t) => shot(t, '10_ayarlar_kutuphaneler', tab: 3, act: () async {
        await t.scrollUntilVisible(find.text('Kütüphane paketi kur'), 400, scrollable: find.byType(Scrollable).first);
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('hata defteri', (t) async {
    final notes = s.index.notesDocumentId();
    if (s.index.chunksOfDocument(notes).where((c) => c.heading.startsWith('Düzeltme ·')).isEmpty) {
      for (final (q, letter, why, wrong) in [
        (
          'The road was blocked by heavy snow; ----, the drivers had to take a longer route.\nA) nevertheless\nB) for example\n'
              'C) consequently\nD) similarly\nE) in contrast',
          'C',
          'Yol kapandığı için sürücüler uzun yoldan gitmek zorunda kaldı: ikinci cümle birincinin sonucudur, zıtlık yoktur.',
          'A',
        ),
        (
          'Ardışık üç çift sayının toplamı 78\'dir. Bu sayıların en büyüğü kaçtır?\nA) 24\nB) 28\nC) 26\nD) 30\nE) 32',
          'B',
          'x = en küçük sayı. Denklem: x + (x + 2) + (x + 4) = 78. İstenen: x + 4 = 28.',
          'A',
        ),
      ]) {
        final p = parseQuestion(q);
        final text = QuestionSolver.noteFor(p, letter, explanation: why);
        s.index.addChunks(notes, [
          (page: 1, heading: mistakeHeading(examType(p, detectDomain(p)), wrong), text: text,
              vector: await HashingEmbedder().embedDocument(title: 'Düzeltme', text: text)),
        ]);
      }
    }
    await shot(t, '12_hata_defteri', home: MistakesScreen(services: s));
  });
  testWidgets('kurulum', (t) => shot(t, '0_kurulum', home: SetupScreen(services: s, forceReinstall: true)));
  testWidgets('okuyucu', (t) {
    final doc = s.index.listDocuments().firstWhere((d) => d.path != IndexStore.notesPath);
    return shot(t, '8_okuyucu', home: ReaderScreen(services: s, document: doc));
  });
}
