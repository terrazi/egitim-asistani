import 'dart:io';

/// Büyük bir model belleğe yüklenirken telefonun belleği yetmezse işletim
/// sistemi uygulamayı haber vermeden kapatır (iOS'ta "jetsam", Android'de
/// bellek yöneticisi). Uygulama içinden yakalanamaz; her soruda yeniden
/// çökmesin diye yükleme öncesi bir işaret dosyası yazılır, yükleme bitince
/// silinir. Uygulama yeniden açıldığında işaret hâlâ duruyorsa önceki yükleme
/// sırasında kapanılmıştır: sayaç artar ve uygulama daha hafif ayarla (veya
/// o model olmadan) açılır.
class LoadGuard {
  LoadGuard(this.dir);

  /// İşaretlerin tutulduğu klasör (uygulamanın belgeler klasörü).
  final String dir;

  File _marker(String name) => File('$dir/.yukleniyor_$name');
  File _counter(String name) => File('$dir/.kapanma_$name');

  /// Uygulama açılışında çağrılır: yarım kalmış yükleme işaretlerini
  /// kapanma sayacına çevirir.
  void collect(List<String> names) {
    for (final n in names) {
      final m = _marker(n);
      try {
        if (!m.existsSync()) continue;
        m.deleteSync();
        _write(n, crashes(n) + 1);
      } catch (_) {}
    }
  }

  /// [name] modeli yüklenirken uygulama art arda kaç kez kapandı.
  int crashes(String name) {
    try {
      final f = _counter(name);
      if (!f.existsSync()) return 0;
      return int.tryParse(f.readAsStringSync().trim()) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Sayaç sıfırlanır (kullanıcı "yeniden dene" dedi ya da yükleme başardı).
  void reset(String name) {
    try {
      final f = _counter(name);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  /// Uygulama arka plana geçince: o sırada süren yükleme yarıda kesilirse
  /// (işletim sistemi arka plandaki uygulamayı kapatabilir) bu bellek
  /// yetmezliği sayılmasın.
  void clearMarkers(List<String> names) {
    for (final n in names) {
      try {
        final m = _marker(n);
        if (m.existsSync()) m.deleteSync();
      } catch (_) {}
    }
  }

  /// [load] işlemini işaretle sarar.
  Future<T> run<T>(String name, Future<T> Function() load) async {
    begin(name);
    var ok = false;
    try {
      final r = await load();
      ok = true;
      return r;
    } finally {
      end(name, ok: ok);
    }
  }

  /// İzlenen işin başı: işaret yazılır (iş bitmeden program kapanırsa bir sonraki açılışta sayılır).
  void begin(String name) {
    try {
      _marker(name).writeAsStringSync('${DateTime.now().toIso8601String()}\n', flush: true);
    } catch (_) {}
  }

  /// İzlenen işin sonu: işaret silinir; iş başardıysa kapanma sayacı sıfırlanır.
  void end(String name, {bool ok = true}) {
    if (ok) reset(name);
    try {
      final m = _marker(name);
      if (m.existsSync()) m.deleteSync();
    } catch (_) {}
  }

  void _write(String name, int n) {
    try {
      _counter(name).writeAsStringSync('$n', flush: true);
    } catch (_) {}
  }
}
