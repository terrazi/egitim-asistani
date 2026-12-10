# -*- coding: utf-8 -*-
"""Kestirmeler (eski iPhone: ShortcutRunner, PresetShortcut, RecoveryTypes, repairLoop, returnToInternet) için özdeşlik sınaması:
Windows'taki sk/shortcuts.py ne diyorsa telefondaki lib/sinav/shortcuts.dart da aynısını demelidir.
Kullanım: python3 tools/kestirme_uret.py <Windows klasörü> > test/kestirme_test.dart"""
import itertools
import json
import sys

sys.path.insert(0, sys.argv[1])
import sk.shortcuts as SC   # noqa: E402


def d(v):
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, tuple):
        return "(%s)" % ", ".join(d(x) for x in v)
    if isinstance(v, list):
        return "[%s]" % ", ".join(d(x) for x in v)
    if isinstance(v, dict):
        return "{%s}" % ", ".join("%s: %s" % (d(k), d(x)) for k, x in v.items())
    return json.dumps(v, ensure_ascii=False).replace("$", "\\$")


out = []


def eq(dart, value):
    out.append("    expect(%s, %s);" % (dart, d(value)))


eq("shortcutPresets", SC.PRESETS)
eq("shortcutOrder", list(SC.ORDER))
eq("shortcutTitles", SC.TITLES)
eq("shortcutCommands", SC.COMMANDS)
for dart, py in (("cameraRepairs", "CAMERA_REPAIRS"), ("cameraResetAfter", "CAMERA_RESET_AFTER"), ("internetTries", "INTERNET_TRIES"),
                 ("internetWait", "INTERNET_WAIT"), ("stayInternetCheck", "STAY_INTERNET_CHECK"), ("networkResetWait", "NETWORK_RESET_WAIT"),
                 ("shortcutTimeout", "TIMEOUT"), ("sayCameraRepairing", "CAMERA_REPAIRING"), ("sayCameraResetting", "CAMERA_RESETTING"),
                 ("sayCameraResetDone", "CAMERA_RESET_DONE"), ("sayNetworkRepairing", "NETWORK_REPAIRING"), ("sayNetworkResetting", "NETWORK_RESETTING"),
                 ("sayHardwareRepairing", "HARDWARE_REPAIRING"), ("sayGapCameraSwitch", "GAP_CAMERA_SWITCH"),
                 ("sayGapInternetSwitch", "GAP_INTERNET_SWITCH"), ("sayShortcutNotConfigured", "NOT_CONFIGURED"),
                 ("sayShortcutUnsupported", "UNSUPPORTED"), ("sayComputerUnsupported", "COMPUTER_UNSUPPORTED"),
                 ("shortcutSuccessUrl", "SUCCESS_URL"), ("shortcutCancelUrl", "CANCEL_URL"), ("shortcutErrorUrl", "ERROR_URL")):
    eq(dart, getattr(SC, py))
for name in list(SC.PRESETS.values()) + ["  Kamera  ", "", "   ", "Çğıöşü ÇĞİÖŞÜ & ? # /", "A~b.c-d_e", "Emoji 😀"]:
    eq("shortcutRunUrl(%s)" % d(name), SC.run_url(name))
for url in ("egitimasistanim://kestirme/ok", "egitimasistanim://kestirme/iptal", "egitimasistanim://kestirme/hata",
            "egitimasistanim://kestirme/hata?errorMessage=%E2%80%9CX%E2%80%9D%20kestirmesi%20bulunamad%C4%B1",
            "egitimasistanim://kestirme/hata?x=1&errorMessage=Olmad%C4%B1", "egitimasistanim://kestirme/ok/",
            "seslikontrol://kestirme/ok", "egitimasistanim://basla", "egitimasistanim://kestirme/baska", "", "çöp"):
    eq("shortcutCallback(%s)" % d(url), SC.callback(url))
for msg in ("“Kamera” kestirmesi bulunamadı", "The shortcut could not be found", "The shortcut couldn’t be found", "İptal", "",
            "Çalma Hedefi aygıt bulunamadığı için iş ayarlanamadı", "ÇALMA HEDEFİ"):
    eq("shortcutMissing(%s)" % d(msg), SC.is_missing(msg))
    eq("shortcutTransient(%s)" % d(msg), SC.is_transient(msg))
for kind, msg in (("ok", ""), ("iptal", ""), ("hata", ""), ("hata", "yok"), ("zaman", ""), ("yok", ""), ("desteklenmiyor", ""), ("garip", "")):
    eq("shortcutOutcomeText(%s, %s)" % (d(kind), d(msg)), SC.outcome_text(kind, msg))
for step in list(SC.ORDER) + ["baska"]:
    for kind in ("ok", "yok", "desteklenmiyor", "iptal", "zaman", "hata"):
        eq("shortcutRan(%s, %s)" % (d(step), d(kind)), SC.ran(step, kind))
names = ["Kameraya Geç", "", " Onar "]
for attempt, stay, camera, repair, reset, missing, done in itertools.product(range(0, 5), (True, False), names[:2], names, names, (False, True), (False, True)):
    out.append("    expect(cameraAttempt(%d, %s, %s, %s, %s, repairMissing: %s, resetDone: %s), %s);"
               % (attempt, d(stay), d(camera), d(repair), d(reset), d(missing), d(done),
                  d(SC.camera_attempt(attempt, stay, camera, repair, reset, missing, done))))
for reason in ("network", "hardware", "recognition", "x"):
    for force in (False, True):
        out.append("    expect(recoverySteps(%s, force: %s), %s);" % (d(reason), d(force), d(SC.recovery_steps(reason, force))))
for stay, online, internet, cellular in itertools.product((True, False), (True, False), ("Hücresel Veri", " ", ""), ("Hücresel aç", "")):
    eq("internetAfterCapture(%s, %s, %s, %s)" % (d(stay), d(online), d(internet), d(cellular)), SC.internet_after_capture(stay, online, internet, cellular))

eq("headsetSteps", list(SC.HEADSET_STEPS))
eq("sayHeadsetBack", SC.HEADSET_BACK)
import random  # noqa: E402
rng = random.Random(5)
for case in range(12):
    w = SC.HeadsetWatch()
    t, seq = 0.0, []
    for _ in range(rng.randint(5, 40)):
        t = round(t + rng.choice([0.5, 1.0, 1.0, 2.0, 5.0]), 1)
        has = rng.random() < (0.7 if case % 2 else 0.4)
        seq.append((has, t, w.update(has, t)))
    out.append("    {")
    out.append("      final w = HeadsetWatch();")
    for has, t, res in seq:
        out.append("      expect(w.update(%s, %r), %s);" % (d(has), t, d(res)))
    out.append("    }")
print("// ÜRETİLMİŞ DOSYA: tools/kestirme_uret.py <Windows klasörü> > test/kestirme_test.dart")
print("// Beklenen değerleri Windows programı (sk/shortcuts.py) üretir; elle değiştirmeyin.")
print("import 'package:egitim_asistani/sinav/shortcuts.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print()
print("void main() {")
print("  test(%s, () {" % d("kestirme kuralları (adres, geri dönüş, onarım sırası, internete dönüş) Windows ile aynı"))
print("\n".join(out))
print("  });")
print(r'''
  test('kestirme çalıştırıcı: geçici ret bir kez yeniden denenir, ad boşsa çalışmaz', () async {
    final opened = <String>[];
    final answers = ['hata:Çalma Hedefi aygıt bulunamadı', 'ok'];
    final r = ShortcutRunner((url) async {
      opened.add(url);
      return answers.removeAt(0);
    }, retryDelay: Duration.zero);
    expect(await r.run('Bluetooth'), ('ok', ''));
    expect(opened, hasLength(2));
    expect(await r.run('  '), ('yok', ''));
    final r2 = ShortcutRunner((url) async => 'hata:“X” kestirmesi bulunamadı', retryDelay: Duration.zero);
    expect(await r2.run('X'), ('hata', '“X” kestirmesi bulunamadı'));
    final r3 = ShortcutRunner((url) async => 'desteklenmiyor');
    expect(await r3.run('X'), ('desteklenmiyor', ''));
  });''')
print("}")
