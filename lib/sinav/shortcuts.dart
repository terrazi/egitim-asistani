/// Kestirmeler (eski iPhone Sesli Kontrol: ShortcutRunner.swift, RecoveryTypes.swift, AppSettings.PresetShortcut, repairLoop,
/// returnToInternet). Windows'taki karşılığı sk/shortcuts.py; özdeşlik sınaması tools/kestirme_uret.py → test/kestirme_test.dart.
///
/// iPhone'da program Kestirmeler uygulamasındaki kestirmeleri adıyla çalıştırır (x-callback-url): kamera Wi-Fi bağlantısını onarma,
/// hücresel veriyi açma, Bluetooth'u yenileme, bağlantıları sıfırlama (uçak modu aç/kapa), çıkışı kulaklığa alma. Samsung'da kamera
/// Wi-Fi'ye bağlıyken internet hücreselden gelir (program ağı kendisi ayarlar): kestirme gerekmez.
library;

import '../core/edition.dart' show kEdition;

/// Kestirmeler'in dönüş adresi: her sürümün kendi adresi vardır (tam ve yalnız Sınav sürümü aynı iPhone'da yan yana durabilir;
/// tools/surum_yamala.py Info.plist'e aynısını yazar).
const String shortcutScheme = kEdition == 'sinav' ? 'egitimasistanimsinav' : 'egitimasistanim';
const String shortcutSuccessUrl = '$shortcutScheme://kestirme/ok';
const String shortcutCancelUrl = '$shortcutScheme://kestirme/iptal';
const String shortcutErrorUrl = '$shortcutScheme://kestirme/hata';

/// Geri dönüş gelmezse beklenecek en uzun süre (sn).
const int shortcutTimeout = 30;

/// Hazır kestirme adları (eski PresetShortcut). Kullanıcı Ayarlar'dan silip başka ad yazabilir; boş bırakılan adım kapalıdır.
const Map<String, String> shortcutPresets = {
  'camera': 'Kameraya Geç',
  'internet': 'Hücresel Veri',
  'wifi': 'Kamera Bağlantısını Onar',
  'cellular': 'Hücresel Veri',
  'bluetooth': 'Bluetooth',
  'reset': 'Sistemi Sıfırla',
  'output': 'Kulaklık Düzeltme',
};
const List<String> shortcutOrder = ['camera', 'internet', 'wifi', 'cellular', 'bluetooth', 'reset', 'output'];
const Map<String, String> shortcutTitles = {
  'camera': 'Kameraya geçiş',
  'internet': 'İnternete dönüş',
  'wifi': 'Kamera Wi-Fi bağlantısı',
  'cellular': 'Hücresel veri',
  'bluetooth': 'Bluetooth yenileme',
  'reset': 'Sistem sıfırlama',
  'output': 'Kulaklık düzeltme',
};

const int cameraRepairs = 4; // ilk deneme + 4 onarım = 5 deneme
const int cameraResetAfter = 2; // iki onarım sonuçsuzsa bağlantılar sıfırlanır (bir turda bir kez)
const int internetTries = 2;
const int internetWait = 30;
const int stayInternetCheck = 6;
const int networkResetWait = 20;

const String sayCameraRepairing = 'Kameraya bağlanılamadı. Bağlantı onarılıyor.';
const String sayCameraResetting = 'Kameraya hâlâ bağlanılamadı. Telefonun bağlantıları sıfırlanıyor, lütfen bekleyin.';
const String sayCameraResetDone = 'Bağlantılar sıfırlandı. Kameraya yeniden bağlanılıyor.';
const String sayNetworkRepairing = 'İnternet bağlantısı yok. Bağlantı onarılıyor.';
const String sayNetworkResetting = 'İnternet hâlâ yok. Telefonun bağlantıları sıfırlanıyor, lütfen bekleyin.';
const String sayHardwareRepairing = 'Kulaklık ya da mikrofon sorunu var. Onarılıyor.';
const String sayGapCameraSwitch = 'Kameraya geçiliyor, lütfen bekleyin.';
const String sayGapInternetSwitch = 'İnternete dönülüyor, lütfen bekleyin.';
const String sayShortcutNotConfigured = 'Bu kestirmenin adı yazılmamış. Ayarlardan yazın.';
const String sayShortcutUnsupported = "Kestirmeler yalnız iPhone'da çalışır.";
const String sayComputerUnsupported = 'Bu bilgisayarda kestirme yok; bu iş yalnız iPhone\'da yapılır.';

/// Sesli komutlar: kestirmeyi elle çalıştırma.
const Map<String, String> shortcutCommands = {
  'shortcut:wifi': 'kamera bağlantısını onar, kamera bağlantısını düzelt, kamerayı yeniden bağla',
  'shortcut:cellular': 'hücresel veriyi aç, interneti onar, interneti düzelt',
  'shortcut:bluetooth': "bluetooth'u yenile, bluetoothu yenile, bluetooth'u düzelt",
  'shortcut:reset': 'bağlantıları sıfırla, sistemi sıfırla',
  'shortcut:output': 'kulaklığı düzelt, sesi kulaklığa al',
};

/// Elle çalıştırılan kestirmenin sonucu, söylenecek biçimde.
String shortcutRan(String step, String kind) {
  final title = shortcutTitles[step] ?? 'Kestirme';
  switch (kind) {
    case 'ok':
      return '$title kestirmesi çalıştı.';
    case 'yok':
      return sayShortcutNotConfigured;
    case 'desteklenmiyor':
      return sayShortcutUnsupported;
    case 'iptal':
      return '$title kestirmesi iptal edildi.';
    case 'zaman':
      return '$title kestirmesi açıldı ama geri dönüş gelmedi.';
  }
  return '$title kestirmesi çalışmadı.';
}

const Map<String, String> _outcomeTexts = {
  'ok': '✓ Kestirme çalıştı ve uygulamaya döndü.',
  'iptal': 'Kestirme iptal edildi.',
  'zaman': "Kestirme açıldı ama geri dönüş gelmedi (adı doğru mu, Kestirmeler'de var mı?).",
  'yok': 'Önce kestirmenin adını yazın.',
  'desteklenmiyor': sayShortcutUnsupported,
};

/// Ayarlar'daki "Kestirmeyi dene" sonucu. kind: ok / iptal / hata / zaman / yok / desteklenmiyor.
String shortcutOutcomeText(String kind, [String message = '']) {
  if (kind == 'hata') return '✗ Kestirme çalışmadı${message.isEmpty ? '.' : ': $message'}';
  return _outcomeTexts[kind] ?? _outcomeTexts['zaman']!;
}

const String _unreserved = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';

/// RFC 3986: yalnız ayrılmamış karakterler kaçışsız kalır; Türkçe harfler UTF-8 olarak yüzde-kodlanır.
String _encode(String text) {
  final out = StringBuffer();
  for (final unit in _utf8(text)) {
    final ch = String.fromCharCode(unit);
    if (unit < 128 && _unreserved.contains(ch)) {
      out.write(ch);
    } else {
      out.write('%${unit.toRadixString(16).toUpperCase().padLeft(2, '0')}');
    }
  }
  return out.toString();
}

List<int> _utf8(String s) {
  final out = <int>[];
  for (final r in s.runes) {
    if (r < 0x80) {
      out.add(r);
    } else if (r < 0x800) {
      out..add(0xC0 | (r >> 6))..add(0x80 | (r & 0x3F));
    } else if (r < 0x10000) {
      out..add(0xE0 | (r >> 12))..add(0x80 | ((r >> 6) & 0x3F))..add(0x80 | (r & 0x3F));
    } else {
      out
        ..add(0xF0 | (r >> 18))
        ..add(0x80 | ((r >> 12) & 0x3F))
        ..add(0x80 | ((r >> 6) & 0x3F))
        ..add(0x80 | (r & 0x3F));
    }
  }
  return out;
}

/// shortcuts://x-callback-url/run-shortcut?name=…&x-success=…&x-cancel=…&x-error=… (ad boşsa null).
String? shortcutRunUrl(String? name) {
  final n = (name ?? '').trim();
  if (n.isEmpty) return null;
  return 'shortcuts://x-callback-url/run-shortcut?name=${_encode(n)}&x-success=${_encode(shortcutSuccessUrl)}'
      '&x-cancel=${_encode(shortcutCancelUrl)}&x-error=${_encode(shortcutErrorUrl)}';
}

/// egitimasistanim://kestirme/ok | /iptal | /hata?errorMessage=… → (tür, ileti); başka adres null.
(String, String)? shortcutCallback(String? url) {
  Uri u;
  try {
    u = Uri.parse(url ?? '');
  } catch (_) {
    return null;
  }
  if (u.scheme != shortcutScheme || u.host != 'kestirme') return null;
  final segs = u.pathSegments.where((x) => x.isNotEmpty).toList();
  final last = segs.isEmpty ? '' : segs.last;
  if (last == 'ok') return ('ok', '');
  if (last == 'iptal') return ('iptal', '');
  if (last == 'hata') {
    var message = '';
    try {
      message = u.queryParametersAll['errorMessage']?.first ?? '';
    } catch (_) {}
    return ('hata', message);
  }
  return null;
}

/// Kestirme telefonda yok mu ("… kestirmesi bulunamadı", "could not be found").
bool shortcutMissing(String message) {
  final t = message.toLowerCase();
  return t.contains('kestirmesi bulunamad') || t.contains('could not be found') || t.contains('couldn’t be found');
}

/// Kestirmeler'in ses yolu değişirken verdiği geçici ret: bir kez daha denenir.
bool shortcutTransient(String message) => message.toLowerCase().contains('çalma hedefi');

/// Kameraya bağlanma denemesinde çalışacak kestirme (eski repairLoop). Dönüş: (ad, sıfırlama mı); ad boşsa kestirme çalışmaz.
(String, bool) cameraAttempt(int attempt, bool stay, String camera, String repair, String reset,
    {bool repairMissing = false, bool resetDone = false, int resetAfter = cameraResetAfter}) {
  final c = camera.trim(), r = repair.trim(), z = reset.trim();
  if (attempt <= 0) return (stay ? '' : c, false);
  var name = (r.isEmpty || repairMissing) ? c : r;
  final doReset = attempt == resetAfter && !resetDone && z.isNotEmpty;
  if (doReset && (!stay || r.isEmpty || repairMissing)) name = c;
  return (name, doReset);
}

/// Onarımda sırayla denenecek adımlar (eski RecoveryReason.steps).
List<String> recoverySteps(String reason, {bool force = false}) {
  if (reason == 'network') return const ['cellular', 'reset'];
  if (reason == 'hardware') return force ? const ['reset'] : const ['bluetooth', 'reset'];
  return const [];
}

/// Çekimden sonra internete dönüş kestirmesi (eski returnToInternet).
String internetAfterCapture(bool stay, bool online, String internet, String cellular) {
  final i = internet.trim(), c = cellular.trim();
  if (stay) {
    if (online) return '';
    return c.isNotEmpty ? c : i;
  }
  return i;
}

/// Kestirme çalıştırıcı: [open] yerel kanaldan kestirmeyi açıp sonucu döndürür ("ok", "iptal", "hata:<ileti>", "zaman",
/// "desteklenmiyor"). Geçici ret bir kez yeniden denenir.
class ShortcutRunner {
  ShortcutRunner(this.open, {this.retryDelay = const Duration(seconds: 2)});

  final Future<String> Function(String url) open;
  final Duration retryDelay;

  /// Ad boşsa ('yok', ''). Dönüş: (tür, ileti).
  Future<(String, String)> run(String name) async {
    final url = shortcutRunUrl(name);
    if (url == null) return ('yok', '');
    for (var attempt = 0; attempt < 2; attempt++) {
      final raw = await open(url);
      final kind = raw.startsWith('hata') ? 'hata' : raw;
      final message = raw.startsWith('hata:') ? raw.substring(5) : '';
      if (kind == 'hata' && shortcutTransient(message) && attempt == 0) {
        await Future<void>.delayed(retryDelay);
        continue;
      }
      return (kind, message);
    }
    return ('hata', '');
  }
}

/// Kulaklık yolu (eski "Anında tespit" ses yolu nabzı): kulaklık yoldan çıkınca 1 sn sonra çıkış kestirmesi, düzelmezse Bluetooth
/// yenileme, o da olmazsa bağlantı sıfırlama. Her adım bir kez; kulaklık dönünce sıfırlanır. Hiç kulaklık görülmediyse bir şey yapılmaz.
const List<(double, String)> headsetSteps = [(1.0, 'output'), (6.0, 'bluetooth'), (16.0, 'reset')];
const String sayHeadsetBack = 'Kulaklık yeniden bağlandı.';

class HeadsetWatch {
  bool had = false;
  double? lostSince;
  int step = 0;

  /// Dönüş: ('run', adım) / ('back', cümle) / null.
  (String, String)? update(bool hasHeadset, double now) {
    if (hasHeadset) {
      final wasLost = lostSince != null && step > 0;
      had = true;
      lostSince = null;
      step = 0;
      return wasLost ? ('back', sayHeadsetBack) : null;
    }
    if (!had) return null;
    lostSince ??= now;
    if (step < headsetSteps.length && now - lostSince! >= headsetSteps[step].$1) {
      final s = headsetSteps[step].$2;
      step++;
      return ('run', s);
    }
    return null;
  }
}
