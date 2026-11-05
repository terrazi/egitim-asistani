import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:egitim_asistani/rag/embedder.dart';
import 'package:egitim_asistani/rag/index_store.dart';
import 'package:egitim_asistani/rag/library.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _book(IndexStore s, String title, List<String> pages) async {
  final e = HashingEmbedder();
  final id = s.addDocument(title, 'hazir/$title.pdf');
  final items = <({int page, String heading, String text, Float32List vector})>[];
  for (final (i, t) in pages.indexed) {
    items.add((page: i + 1, heading: '', text: t, vector: await e.embedDocument(title: title, text: t)));
  }
  s.addChunks(id, items);
  s.setDocumentStatus(id, 'ready', pages: pages.length);
}

void _json(String path, Object value) {
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(jsonEncode(value));
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('kutuphane_paketi'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('kütüphane paketi kurulur; hazır öğrenilmiş kitaplar kavramlarıyla ana dizine eklenir', () async {
    final root = '${tmp.path}/kutuphaneler';
    final staging = '$root/_gelen';

    // Paket içeriği: hazır kitaplar + MEB + sözlük
    Directory('$staging/hazir-kitaplar').createSync(recursive: true);
    final seed = IndexStore.open('$staging/hazir-kitaplar/indeks.sqlite');
    await _book(seed, 'Kimya 9', [
      'Atom, bir elementin özelliklerini taşıyan en küçük yapı taşıdır.',
      'Elektron, atom çekirdeğinin çevresinde bulunan eksi yüklü taneciktir.',
    ]);
    seed.setConcepts(1, [
      (term: 'atom', definition: 'Bir elementin özelliklerini taşıyan en küçük yapı taşı', page: 1, kind: 'tanim'),
      (term: 'elektron', definition: 'Çekirdeğin çevresindeki eksi yüklü tanecik', page: 2, kind: 'tanim'),
    ]);
    seed.setMeta('embedder', 'embeddinggemma-256');
    seed.dispose();

    Directory('$staging/meb').createSync(recursive: true);
    final meb = IndexStore.open('$staging/meb/kutuphane.sqlite', label: 'MEB');
    await _book(meb, 'Biyoloji 9', ['Fotosentez kloroplastlarda gerçekleşir.']);
    meb.dispose();
    _json('$staging/meb/kutuphane.json',
        {'tur': 'kutuphane', 'id': 'meb', 'ad': 'MEB Açık Öğretim Kitapları', 'kisa': 'MEB', 'oncelik': 2});

    Directory('$staging/sozluk').createSync(recursive: true);
    final dict = IndexStore.open('$staging/sozluk/kutuphane.sqlite', label: 'Sözlük');
    await _book(dict, 'meticulous', ['meticulous: Türkçe: (sıfat) titiz. İngilizce: (sıfat) marked by precise care.']);
    dict.dispose();
    _json('$staging/sozluk/kutuphane.json', {
      'tur': 'kutuphane', 'id': 'sozluk', 'ad': 'İngilizce–Türkçe Sözlük', 'kisa': 'Sözlük', 'oncelik': 5,
      'genel_arama': false,
    });

    final files = [
      for (final n in [
        'meb/kutuphane.json', 'meb/kutuphane.sqlite', 'sozluk/kutuphane.json', 'sozluk/kutuphane.sqlite',
        'hazir-kitaplar/indeks.sqlite',
      ])
        {'name': n, 'bytes': File('$staging/$n').lengthSync()},
    ];
    _json('$staging/manifest.json', {'tur': 'kutuphane', 'surum': 1, 'files': files});

    // Kurulum
    final r = await LibraryPack.install(staging, root);
    expect(r.libraries, containsAll(['MEB Açık Öğretim Kitapları', 'İngilizce–Türkçe Sözlük']));
    expect(r.seedIndex, '$root/hazir-kitaplar.sqlite');
    expect(Directory(staging).existsSync(), isFalse);

    final libs = await Library.loadAll(root);
    expect(libs.map((l) => l.id), ['meb', 'sozluk']); // öncelik sırası
    expect(libs.first.generalSearch, isTrue);
    expect(libs.last.generalSearch, isFalse);
    expect(libs.last.store.lookupTitle('Meticulous').single.text, contains('titiz'));

    // Kullanıcının kendi kitabı varken hazır kitaplar eklenir (kimlikler kayar).
    final main = IndexStore.open('${tmp.path}/indeks.sqlite');
    await _book(main, 'Benim notlarım', ['Hücre zarı seçici geçirgendir.', 'Mitoz bölünme iki hücre oluşturur.']);
    main.setConcepts(1, [(term: 'mitoz', definition: 'İki hücre oluşturan bölünme', page: 2, kind: 'tanim')]);

    expect(main.mergeFrom(r.seedIndex!), 1);
    final docs = main.listDocuments();
    expect(docs.map((d) => d.title), containsAll(['Benim notlarım', 'Kimya 9']));
    final kimya = docs.firstWhere((d) => d.title == 'Kimya 9');
    expect(main.chunksOfDocument(kimya.id), hasLength(2));
    expect(main.conceptCount(docId: kimya.id), 2);
    expect(main.conceptCount(), 3);

    // Aranabilir: kelime araması ve kavram bulma yeni kimliklerle çalışır.
    final hits = main.getChunks(main.keywordSearch('elektron').map((h) => h.id));
    expect(hits.single.docTitle, 'Kimya 9');
    expect(main.findConceptsIn('elektron nedir').map((c) => c.term), contains('elektron'));
    expect(main.getChunks(main.keywordSearch('hücre zarı').map((h) => h.id)).first.docTitle, 'Benim notlarım');
    expect(main.vectorSearch(await HashingEmbedder().embedQuery('elektron eksi yüklü')).length, 4);

    // Aynı paket ikinci kez eklenirse kitaplar çoğalmaz.
    expect(main.mergeFrom(r.seedIndex!), 0);
    main.dispose();
  });

  test('model paketi kütüphane olarak seçilirse anlaşılır hata verir', () async {
    final staging = '${tmp.path}/_gelen';
    _json('$staging/manifest.json', {'packVersion': 2, 'files': []});
    expect(
      () => LibraryPack.install(staging, tmp.path),
      throwsA(isA<StateError>().having((e) => e.message, 'mesaj', contains('model paketi'))),
    );
  });

  test('eksik parçalı paket kurulmaz', () async {
    final staging = '${tmp.path}/_gelen';
    _json('$staging/manifest.json', {
      'tur': 'kutuphane',
      'files': [
        {'name': 'meb/kutuphane.sqlite', 'bytes': 1000},
      ],
    });
    expect(
      () => LibraryPack.install(staging, tmp.path),
      throwsA(isA<StateError>().having((e) => e.message, 'mesaj', contains('parçaların hepsini'))),
    );
  });
}
