/// Kullanıcının biriktirdikleri: çözülen soru geçmişi, öğrenilenler (eğitim verisi),
/// yedekleme ve geri yükleme. Hepsi uygulamanın kendi klasöründe, telefonda kalır.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'tar_extract.dart';

class HistoryEntry {
  HistoryEntry({required this.time, required this.question, required this.answer, this.letter, this.source = ''});
  final DateTime time;
  final String question;
  final String answer;
  final String? letter;

  /// 'telefon', 'çevrimiçi', 'kitap', 'internet'…
  final String source;

  Map<String, Object?> toJson() =>
      {'zaman': time.toIso8601String(), 'soru': question, 'cevap': answer, 'harf': letter, 'kaynak': source};

  static HistoryEntry? fromJson(Map<String, Object?> m) {
    final q = m['soru'] as String?;
    if (q == null) return null;
    return HistoryEntry(
      time: DateTime.tryParse(m['zaman'] as String? ?? '') ?? DateTime.now(),
      question: q,
      answer: m['cevap'] as String? ?? '',
      letter: m['harf'] as String?,
      source: m['kaynak'] as String? ?? '',
    );
  }
}

class UserData {
  UserData(this.dir);
  final String dir;

  File get _history => File('$dir/gecmis.jsonl');
  File get _learned => File('$dir/ogrenilenler.jsonl');

  // ------------------------------------------------------------ geçmiş

  void addHistory(HistoryEntry e) {
    try {
      _history.writeAsStringSync('${jsonEncode(e.toJson())}\n', mode: FileMode.append, flush: true);
    } catch (_) {}
  }

  /// En yeni önce; [query] verilirse soru ya da cevapta geçenler.
  List<HistoryEntry> history({String query = '', int limit = 500}) {
    if (!_history.existsSync()) return const [];
    final q = query.trim().toLowerCase();
    final out = <HistoryEntry>[];
    for (final line in _history.readAsLinesSync().reversed) {
      if (line.trim().isEmpty) continue;
      try {
        final e = HistoryEntry.fromJson((jsonDecode(line) as Map).cast<String, Object?>());
        if (e == null) continue;
        if (q.isNotEmpty && !e.question.toLowerCase().contains(q) && !e.answer.toLowerCase().contains(q)) continue;
        out.add(e);
        if (out.length >= limit) break;
      } catch (_) {}
    }
    return out;
  }

  void clearHistory() {
    try {
      if (_history.existsSync()) _history.deleteSync();
    } catch (_) {}
  }

  // ------------------------------------------------------------ öğrenilenler (eğitim verisi)

  /// Doğruluğu güvenilir bir çözüm: kullanıcı onayladı / düzeltti, cevap anahtarıyla
  /// doğrulandı ya da çevrimiçi model ile telefondaki model aynı cevabı buldu.
  void addLearned({
    required String question,
    required String answer,
    String reason = '',
    required String source, // 'kullanici' | 'anahtar' | 'cevrimici' | 'internet'
    List<String> links = const [],
  }) {
    try {
      _learned.writeAsStringSync(
          '${jsonEncode({
                'zaman': DateTime.now().toIso8601String(),
                'soru': question,
                'cevap': answer,
                'gerekce': reason,
                'kaynak': source,
                if (links.isNotEmpty) 'baglantilar': links,
              })}\n',
          mode: FileMode.append,
          flush: true);
    } catch (_) {}
  }

  int get learnedCount => _learned.existsSync() ? _learned.readAsLinesSync().where((l) => l.trim().isNotEmpty).length : 0;

  /// Kaggle eğitim defterine verilecek dosya: öğrenilenler + Hata defteri (JSONL).
  File exportTraining({required List<Map<String, Object?>> mistakes, required bool includeOnline}) {
    final out = File('$dir/egitim-verisi-${_stamp()}.jsonl');
    final sink = StringBuffer();
    if (_learned.existsSync()) {
      for (final line in _learned.readAsLinesSync()) {
        if (line.trim().isEmpty) continue;
        if (!includeOnline && line.contains('"kaynak":"cevrimici"')) continue;
        sink.writeln(line);
      }
    }
    for (final m in mistakes) {
      sink.writeln(jsonEncode({...m, 'kaynak': 'hata-defteri'}));
    }
    out.writeAsStringSync(sink.toString());
    return out;
  }

  // ------------------------------------------------------------ yedek

  static String _stamp() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}';
  }

  /// Yedek dosyası (tar): bilgi bankası (tutarlı kopya), geçmiş, öğrenilenler, ayarlar.
  File writeBackup({required String indexCopyPath, required Map<String, Object?> settings}) {
    final files = <String, Uint8List>{
      'indeks.sqlite': File(indexCopyPath).readAsBytesSync(),
      'ayarlar.json': Uint8List.fromList(utf8.encode(jsonEncode(settings))),
      if (_history.existsSync()) 'gecmis.jsonl': _history.readAsBytesSync(),
      if (_learned.existsSync()) 'ogrenilenler.jsonl': _learned.readAsBytesSync(),
    };
    final out = File('$dir/egitim-asistani-yedek-${_stamp()}.tar');
    out.writeAsBytesSync(writeTar(files));
    return out;
  }

  /// Yedeği açar; bilgi bankası bir sonraki açılışta yerine konur (uygulama yeniden başlatılmalı).
  /// Dönen ayarlar hemen uygulanabilir.
  Map<String, Object?>? restoreBackup(String tarPath) {
    final tmp = Directory('$dir/geri-yukle')..createSync(recursive: true);
    extractTarFiles([tarPath], tmp.path);
    final idx = File('${tmp.path}/indeks.sqlite');
    if (!idx.existsSync()) throw const FormatException('Bu dosya bir Eğitim Asistanı yedeği değil.');
    idx.copySync('$dir/indeks.sqlite.geri');
    for (final name in const ['gecmis.jsonl', 'ogrenilenler.jsonl']) {
      final f = File('${tmp.path}/$name');
      if (f.existsSync()) f.copySync('$dir/$name');
    }
    Map<String, Object?>? settings;
    final s = File('${tmp.path}/ayarlar.json');
    if (s.existsSync()) settings = (jsonDecode(s.readAsStringSync()) as Map).cast<String, Object?>();
    tmp.deleteSync(recursive: true);
    return settings;
  }

  /// Açılışta (dizin açılmadan önce) bekleyen geri yüklemeyi yerine koyar.
  static void applyPendingRestore(String dir) {
    final pending = File('$dir/indeks.sqlite.geri');
    if (!pending.existsSync()) return;
    for (final ext in const ['', '-wal', '-shm']) {
      final f = File('$dir/indeks.sqlite$ext');
      if (f.existsSync()) f.deleteSync();
    }
    pending.renameSync('$dir/indeks.sqlite');
  }
}

/// Yedeği ayrı iş parçacığında hazırlar (ekran donmaz). Ayrı fonksiyon: Isolate.run'a
/// giden kapanış yalnızca verilen değerleri taşısın.
Future<String> writeBackupInIsolate(String dir, String indexCopyPath, Map<String, Object?> settings) =>
    Isolate.run(() => UserData(dir).writeBackup(indexCopyPath: indexCopyPath, settings: settings).path);

/// Yedeği ayrı iş parçacığında açar; dönen ayarlar hemen uygulanabilir.
Future<Map<String, Object?>?> restoreBackupInIsolate(String dir, String tarPath) =>
    Isolate.run(() => UserData(dir).restoreBackup(tarPath));

/// Basit USTAR yazıcı (yalnızca düz dosyalar).
Uint8List writeTar(Map<String, Uint8List> files) {
  final out = BytesBuilder();
  for (final e in files.entries) {
    final h = Uint8List(512);
    final name = utf8.encode(e.key);
    h.setRange(0, name.length > 100 ? 100 : name.length, name);
    void octal(int at, int len, int v) {
      final s = utf8.encode(v.toRadixString(8).padLeft(len - 1, '0'));
      h.setRange(at, at + s.length, s);
    }

    octal(100, 8, 420); // 0644
    octal(108, 8, 0);
    octal(116, 8, 0);
    octal(124, 12, e.value.length);
    octal(136, 12, DateTime.now().millisecondsSinceEpoch ~/ 1000);
    h[156] = 0x30; // '0' düz dosya
    h.setRange(257, 263, utf8.encode('ustar\u0000'));
    h.setRange(263, 265, utf8.encode('00'));
    for (var i = 148; i < 156; i++) {
      h[i] = 0x20;
    }
    final sum = h.fold<int>(0, (a, b) => a + b);
    final cs = utf8.encode('${sum.toRadixString(8).padLeft(6, '0')}\u0000 ');
    h.setRange(148, 156, cs);
    out.add(h);
    out.add(e.value);
    final pad = (512 - e.value.length % 512) % 512;
    if (pad > 0) out.add(Uint8List(pad));
  }
  out.add(Uint8List(1024));
  return out.toBytes();
}
