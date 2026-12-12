import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'system_channel.dart';

/// Programın günlüğü ve kapanma kayıtları: telefonda program kendiliğinden kapanırsa nedenini bulmak için.
///
/// - Her debugPrint satırı zamanıyla `gunluk.txt`'ye yazılır (yarım saniyede bir diske; dosya 400 KB'ı geçince eski yarısı atılır).
///   Program kapanınca son satırlar kapanmadan hemen önce ne yapıldığını gösterir.
/// - Yakalanmamış hatalar da yazılır.
/// - Android'in kaydettiği kapanma nedenleri (bellek yetmedi, çöktü, kullanıcı kapattı…) açılışta okunur ve günlüğe eklenir.
/// Hepsi Ayarlar > "Kapanma kayıtları ve günlük" bölümünde görünür ve kopyalanabilir.
class AppLog {
  AppLog._();

  static File? _file;
  static DebugPrintCallback? _originalPrint;
  static final List<String> _buffer = [];
  static Timer? _timer;
  static String _last = '';
  static int _repeat = 0;

  /// Günlük dosyasının yolu (yoksa null).
  static String? get path => _file?.path;

  static const int _maxBytes = 400 * 1024;

  /// Açılışta (main) çağrılır: [dir] belgeler klasörü.
  static void init(String dir) {
    if (_file != null) return;
    final f = File('$dir/gunluk.txt');
    _file = f;
    try {
      if (f.existsSync() && f.lengthSync() > _maxBytes) {
        final text = f.readAsStringSync();
        f.writeAsStringSync(text.substring(text.length ~/ 2));
      }
    } catch (_) {}
    final original = debugPrint;
    _originalPrint = original;
    debugPrint = (String? message, {int? wrapWidth}) {
      original(message, wrapWidth: wrapWidth);
      if (message != null) add(message);
    };
    final flutterError = FlutterError.onError;
    FlutterError.onError = (details) {
      add('HATA (ekran): ${details.exceptionAsString()}\n${details.stack ?? ''}'.trim());
      flutterError?.call(details);
    };
    final platformError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      add('HATA (yakalanmadı): $error\n$stack');
      return platformError?.call(error, stack) ?? false;
    };
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) => flush());
    add('==== Program açıldı (${Platform.operatingSystem} ${Platform.operatingSystemVersion})');
  }

  /// Satır ekler (art arda aynı satır tek satıra indirilir).
  static void add(String message) {
    if (_file == null) return;
    final text = message.length > 2000 ? '${message.substring(0, 2000)}…' : message;
    if (text == _last) {
      _repeat++;
      return;
    }
    if (_repeat > 0) _buffer.add('   (önceki satır $_repeat kez daha)');
    _repeat = 0;
    _last = text;
    _buffer.add('${_stamp(DateTime.now())} $text');
    if (_buffer.length > 400) _buffer.removeRange(0, _buffer.length - 400);
  }

  /// Bekleyen satırları diske yazar.
  static void flush() {
    final f = _file;
    if (f == null || _buffer.isEmpty) return;
    final lines = '${_buffer.join('\n')}\n';
    _buffer.clear();
    try {
      f.writeAsStringSync(lines, mode: FileMode.append, flush: true);
      if (f.lengthSync() > _maxBytes) {
        final text = f.readAsStringSync();
        f.writeAsStringSync(text.substring(text.length ~/ 2));
      }
    } catch (_) {}
  }

  /// Günlüğün son [lines] satırı.
  static String tail([int lines = 120]) {
    flush();
    try {
      final all = _file?.readAsLinesSync() ?? const <String>[];
      return all.skip(all.length > lines ? all.length - lines : 0).join('\n');
    } catch (_) {
      return '';
    }
  }

  static String _stamp(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.day)}.${two(t.month)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  /// Android'in kapanma neden kodunun Türkçe adı.
  static String reasonName(int reason) => switch (reason) {
        1 => 'program kendisi kapandı',
        2 => 'Android sinyalle kapattı',
        3 => 'BELLEK YETMEDİ (Android kapattı)',
        4 => 'ÇÖKTÜ (Java/Kotlin hatası)',
        5 => 'ÇÖKTÜ (yerel kod: model, ses ya da kamera kütüphanesi)',
        6 => 'DONDU, yanıt vermedi (ANR)',
        7 => 'açılışta başlatılamadı',
        8 => 'izin değişti',
        9 => 'aşırı kaynak kullanımı',
        10 => 'kullanıcı kapattı (son uygulamalardan kaydırma ya da durdurma)',
        11 => 'kullanıcı kısıtladı',
        12 => 'bağımlı süreç kapandı',
        13 => 'diğer',
        14 => 'dondurulmuştu',
        15 => 'paket durumu değişti',
        16 => 'paket güncellendi',
        _ => 'bilinmiyor ($reason)',
      };

  /// Programı kim açtı (Android; iPhone'da null): "ana ekrandan, elle (com.sec.android.app.launcher)" gibi.
  static Future<String?> launchSource() async {
    final m = await SystemChannel.launchInfo();
    if (m.isEmpty) return null;
    return describeLaunch(referrer: '${m['referrer'] ?? ''}', fromHistory: m['fromHistory'] == true, own: kPackageHint);
  }

  /// Paket adı bilinmeyen açanlar ayırt edilsin diye her zaman yazılır.
  static String describeLaunch({required String referrer, required bool fromHistory, String own = ''}) {
    final r = referrer.trim();
    final String who;
    if (fromHistory) {
      who = 'son uygulamalardan, elle';
    } else if (r == 'com.samsung.android.app.routines' || r.contains('routine')) {
      who = 'Samsung Modlar ve Rutinler, otomatik';
    } else if (r.contains('launcher') || r.endsWith('.home') || r == 'com.miui.home') {
      who = 'ana ekrandan, elle';
    } else if (r == 'com.android.systemui') {
      who = 'bildirimden ya da sistem çubuğundan, elle';
    } else if (r == 'android' || r.isEmpty) {
      who = 'açan bilinmiyor (sistem)';
    } else if (own.isNotEmpty && r.startsWith(own)) {
      who = 'programın kendisi';
    } else {
      who = 'başka bir uygulama';
    }
    return '$who${r.isEmpty ? '' : ' ($r)'}';
  }

  /// Programın kendi paket adının başı (tam, Sınav ve Eğitim sürümleri aynı önekle başlar).
  static const kPackageHint = 'com.ornek.egitim_asistani';

  /// Android'in son kapanma kayıtları, okunur metin olarak (en yenisi üstte).
  static Future<List<String>> exitReasons() async {
    try {
      final list = await SystemChannel.exitReasons();
      return [
        for (final e in list)
          '${_stamp(DateTime.fromMillisecondsSinceEpoch((e['time'] as num?)?.toInt() ?? 0))}  '
              '${reasonName((e['reason'] as num?)?.toInt() ?? 0)}'
              '${(e['rssKb'] as num? ?? 0) > 0 ? ' · bellek ${((e['rssKb'] as num) / 1024).round()} MB' : ''}'
              '${(e['description'] as String? ?? '').isNotEmpty ? ' · ${e['description']}' : ''}',
      ];
    } catch (e) {
      return ['Kapanma kayıtları okunamadı: $e'];
    }
  }

  /// Ayarlar'daki "Kopyala" için: kapanma nedenleri + cihaz bilgisi + günlüğün son satırları.
  static Future<String> report({String device = '', int lines = 150}) async {
    final exits = await exitReasons();
    final b = StringBuffer('EĞİTİM ASİSTANIM — KAPANMA KAYITLARI VE GÜNLÜK\n');
    if (device.isNotEmpty) b.writeln('Cihaz: $device');
    b.writeln('\nSon kapanmalar (Android):');
    b.writeln(exits.isEmpty ? '  (kayıt yok ya da bu telefonda okunamıyor)' : exits.map((e) => '  $e').join('\n'));
    b.writeln('\nGünlüğün son satırları:');
    b.writeln(tail(lines));
    return b.toString();
  }

  /// Sınama için: günlüğü kapatır.
  @visibleForTesting
  static void reset() {
    final p = _originalPrint;
    if (p != null) debugPrint = p;
    _originalPrint = null;
    _timer?.cancel();
    _timer = null;
    _file = null;
    _buffer.clear();
    _last = '';
    _repeat = 0;
  }
}
