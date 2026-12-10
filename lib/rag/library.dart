import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path_provider/path_provider.dart';

import '../core/system_channel.dart';
import '../core/tar_extract.dart';
import 'index_store.dart';

/// Hazır bilgi kütüphanesi (Türkçe Vikipedi, MEB açık öğretim kitapları):
/// önceden dizinlenmiş, salt okunur arama veritabanı. Kullanıcının kendi
/// kitaplarında bulunamayan bilgi buradan, kaynağı gösterilerek cevaplanır.
///
/// Klasör düzeni: `<uygulama>/kutuphaneler/<id>/kutuphane.json` ve
/// `kutuphane.sqlite` (ana dizinle aynı şema; anlam vektörü yok).
class Library {
  Library._(this.dir, this.manifest, this.store);

  final String dir;
  final Map<String, dynamic> manifest;
  final IndexStore store;

  String get id => '${manifest['id']}';

  /// "Türkçe Vikipedi"
  String get name => '${manifest['ad'] ?? id}';

  /// Kaynak satırında görünen kısa ad: "Vikipedi", "MEB".
  String get short => '${manifest['kisa'] ?? name}';

  /// Küçük sayı önce aranır (MEB 2, Vikipedi 3).
  int get priority => (manifest['oncelik'] as num?)?.toInt() ?? 9;
  String get license => '${manifest['lisans'] ?? ''}';
  String get date => '${manifest['tarih'] ?? ''}';
  String get description => '${manifest['aciklama'] ?? ''}';
  int get documents => (manifest['belge'] as num?)?.toInt() ?? 0;
  int get bytes => (manifest['bayt'] as num?)?.toInt() ?? 0;

  /// Genel aramaya katılır mı? Sözlük yalnızca "… ne demek" sorularında ve
  /// İngilizce kelime sorularında kullanılır.
  bool get generalSearch => manifest['genel_arama'] != false;

  void dispose() => store.dispose();

  /// Uygulamanın gizli destek klasöründe (iPhone'da Dosyalar'da görünmez).
  static Future<String> defaultRoot() async => '${(await getApplicationSupportDirectory()).path}/kutuphaneler';

  /// [rootPath] altındaki kurulu kütüphaneler, öncelik sırasıyla.
  static Future<List<Library>> loadAll(String rootPath) async {
    final root = Directory(rootPath);
    if (!await root.exists()) return [];
    final out = <Library>[];
    await for (final e in root.list()) {
      if (e is! Directory || e.path.endsWith('/_gelen')) continue;
      final lib = _open(e.path);
      if (lib != null) out.add(lib);
    }
    out.sort((a, b) => a.priority.compareTo(b.priority));
    return out;
  }

  static Library? _open(String dir) {
    try {
      final m = jsonDecode(File('$dir/kutuphane.json').readAsStringSync()) as Map<String, dynamic>;
      final db = '$dir/${m['dosya'] ?? 'kutuphane.sqlite'}';
      if (!File(db).existsSync()) return null;
      final store = IndexStore.open(db, label: '${m['kisa'] ?? m['ad'] ?? m['id']}');
      return Library._(dir, m, store);
    } catch (_) {
      return null;
    }
  }

  /// Kütüphaneyi siler.
  static Future<void> remove(Library lib) async {
    lib.dispose();
    final d = Directory(lib.dir);
    if (await d.exists()) await d.delete(recursive: true);
  }
}

/// Kütüphane paketi kurulumunun sonucu.
class LibraryImportResult {
  const LibraryImportResult({required this.libraries, required this.seedIndex});

  /// Kurulan / güncellenen kütüphanelerin adları.
  final List<String> libraries;

  /// Pakette hazır öğrenilmiş kitaplar varsa dizin dosyasının yolu
  /// (ana dizine eklenip silinmeli).
  final String? seedIndex;
}

/// Kütüphane paketini (tar, birden çok parça olabilir) açar:
///
///   manifest.json                 {"tur": "kutuphane", ...}
///   `<id>`/kutuphane.json + .sqlite  her kütüphane
///   hazir-kitaplar/indeks.sqlite   hazır öğrenilmiş kitaplar (isteğe bağlı)
class LibraryPack {
  static Future<LibraryImportResult> importParts(List<PickedFile> parts, String root) async {
    final staging = '$root/_gelen';
    final st = Directory(staging);
    if (await st.exists()) await st.delete(recursive: true);
    await st.create(recursive: true);
    // Paket kendi boyutu kadar yer ister; yetmiyorsa açmaya başlamadan söyle.
    final total = parts.fold<int>(0, (a, p) => a + (p.size > 0 ? p.size : 0));
    var freeMb = 0;
    try {
      freeMb = await SystemChannel.freeStorageMb();
    } catch (_) {}
    final needMb = (total >> 20) + 200;
    if (freeMb > 0 && total > 0 && freeMb < needMb) {
      await st.delete(recursive: true);
      throw StateError('Telefonda yeterli boş yer yok: paket için ${(needMb / 1024).toStringAsFixed(1)} GB, '
          'boş ${(freeMb / 1024).toStringAsFixed(1)} GB.');
    }
    if (Platform.isAndroid) {
      // Parçalar ad sırasıyla (.001, .002 …) tek akış olarak açılır; dosya seçici seçim sırasıyla verebilir
      final ordered = [...parts]..sort((a, b) => a.name.compareTo(b.name));
      await SystemChannel.importModelPack([for (final p in ordered) p.uri], staging);
    } else {
      final paths = [for (final p in parts) p.uri.startsWith('file://') ? Uri.parse(p.uri).toFilePath() : p.uri]
        ..sort();
      final port = ReceivePort();
      final sub = port.listen((m) {
        if (m is List && m.length == 2) SystemChannel.reportPackProgress(m[0] as int, m[1] as int);
      });
      final send = port.sendPort;
      try {
        await Isolate.run(() => extractTarFiles(paths, staging, onProgress: (d, t) => send.send([d, t])));
      } finally {
        await sub.cancel();
        port.close();
      }
    }
    return install(staging, root);
  }

  /// Açılmış paketi doğrular ve yerine taşır (testlerde doğrudan çağrılır).
  static Future<LibraryImportResult> install(String staging, String root) async {
    final mf = File('$staging/manifest.json');
    if (!await mf.exists()) throw StateError('Seçilen dosya bir kütüphane paketi değil.');
    final manifest = jsonDecode(await mf.readAsString()) as Map<String, dynamic>;
    if (manifest['tur'] != 'kutuphane') {
      throw StateError(manifest['packVersion'] != null
          ? 'Bu bir model paketi. Model paketi Ayarlar > Model paketi bölümünden kurulur.'
          : 'Seçilen dosya bir kütüphane paketi değil.');
    }
    for (final f in (manifest['files'] as List? ?? const [])) {
      if (f is! Map) continue;
      final file = File('$staging/${f['name']}');
      if (!await file.exists() || await file.length() != (f['bytes'] as num).toInt()) {
        throw StateError('Paketteki bazı dosyalar eksik. Paket birden çok parçaysa parçaların hepsini birlikte seç.');
      }
    }
    final names = <String>[];
    String? seed;
    await for (final e in Directory(staging).list()) {
      if (e is! Directory) continue;
      final name = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (name == 'hazir-kitaplar') {
        final idx = File('${e.path}/indeks.sqlite');
        if (await idx.exists()) {
          final kept = '$root/hazir-kitaplar.sqlite';
          await idx.rename(kept);
          seed = kept;
        }
        continue;
      }
      final lj = File('${e.path}/kutuphane.json');
      if (!await lj.exists()) continue;
      final m = jsonDecode(await lj.readAsString()) as Map<String, dynamic>;
      final target = Directory('$root/${m['id']}');
      if (await target.exists()) await target.delete(recursive: true);
      await e.rename(target.path);
      names.add('${m['ad'] ?? m['id']}');
    }
    await Directory(staging).delete(recursive: true);
    return LibraryImportResult(libraries: names, seedIndex: seed);
  }
}
