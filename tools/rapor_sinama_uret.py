# -*- coding: utf-8 -*-
"""Sesli raporların ve sesle ayarın özdeşlik sınamasını üretir: Windows programındaki sk/say.py ne diyorsa ve komut tablosu bir sözü hangi
komuta götürüyorsa telefon da AYNISINI yapmalıdır. Kullanım: python3 tools/rapor_sinama_uret.py <Windows klasörü> > test/rapor_test.dart"""
import itertools
import json
import os
import sys
import tempfile

os.environ.setdefault("SK_HOME", tempfile.mkdtemp(prefix="ea_rapor_uret_"))
sys.path.insert(0, sys.argv[1])
import sk.say as S
import sk.shortcuts as SC                     # noqa: E402
import sk.app as APP                   # noqa: E402
from sk.voice import occurrences       # noqa: E402


def d(v):
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    return json.dumps(v, ensure_ascii=False).replace("$", "\\$")


out = []


def eq(dart, value):
    out.append("    expect(%s, %s);" % (dart, d(value)))


def take():
    global out
    lines, out = out, []
    return lines


# ---- sabitler ve tablolar
for dart, py in (("lowMemoryMb", "LOW_MEMORY_MB"), ("lowDiskMb", "LOW_DISK_MB"), ("lowVolume", "LOW_VOLUME"), ("minVolume", "MIN_VOLUME"),
                 ("volumeStep", "VOLUME_STEP"), ("sayVolumeAlreadyMax", "VOLUME_ALREADY_MAX"), ("sayCameraSettingBusy", "CAMERA_SETTING_BUSY"),
                 ("sayHelpText", "HELP")):
    eq(dart, getattr(S, py))
eq("reportKinds", list(S.REPORT_KINDS))
eq("reportCommands", S.REPORT_COMMANDS)
eq("settingCommands", S.SETTING_COMMANDS)
eq("volumeCommandPhrases()", S.volume_command_phrases())
eq("videoSecondsPhrases()", S.video_seconds_phrases())
eq("trialCommands", S.TRIAL_COMMANDS)
for dart, py in (("sayTrialNotReady", "TRIAL_NOT_READY"), ("sayTrialBusy", "TRIAL_BUSY"), ("sayTrialFailed", "TRIAL_FAILED")):
    eq(dart, getattr(S, py))
consts = take()

# ---- cümleler
for mb in (-5, 0, 1, 412, 999, 1000, 1024, 1280, 1792, 1946, 2048, 51200, 10240, 1536, 1075, 1076):
    eq("megabytes(%d)" % mb, S.megabytes(mb))
ENGINES = [[], [("Gemini", True)], [("Gemini", False)], [("Gemini", True), ("Claude", False), ("ChatGPT", True)]]
for network, reachable, engines, phone in itertools.product((False, True), (False, True), ENGINES, (False, True)):
    eq("reportInternet(%s, %s, engines: [%s], phone: %s)" % (d(network), d(reachable), ", ".join("(%s, %s)" % (d(n), d(o)) for n, o in engines), d(phone)),
       S.report_internet(network, reachable, engines, phone))
for ok, names in itertools.product((True, False, None), ([], ["AirPods"], ["Hoparlör", "HDMI"])):
    eq("reportHeadphones(%s, %s)" % (d(ok), d(names)), S.report_headphones(ok, names))
for ok, names in itertools.product((True, False), ([], ["Kulaklık"], ["USB Mikrofon", "Dahili"])):
    eq("reportMicrophone(%s, %s)" % (d(ok), d(names)), S.report_microphone(ok, names))
for percent, ok in itertools.product((20, 29, 30, 50, 100), (True, False, None)):
    eq("reportSound(%d, %s)" % (percent, d(ok)), S.report_sound(percent, ok))
for percent, charging, low, phone in itertools.product((None, 0, 15, 20, 21, 64, 100), (False, True), (False, True), (False, True)):
    eq("reportBattery(%s, charging: %s, lowPower: %s, phone: %s)" % (d(percent), d(charging), d(low), d(phone)),
       S.report_battery(percent, charging, low, phone))
eq("reportBattery(null, hasBattery: false)", S.report_battery(None, has_battery=False))
eq("reportBattery(50, phone: true, hasBattery: false)", S.report_battery(50, phone=True, has_battery=False))
for level, phone in itertools.product((None, 0, 1, 2, 3), (False, True)):
    eq("reportThermal(%s, phone: %s)" % (d(level), d(phone)), S.report_thermal(level, phone))
for a, f, k in itertools.product((None, 100, 249, 250, 4096), (None, 180, 1500), (None, 150, 199, 200, 51200)):
    eq("reportMemory(availableMb: %s, footprintMb: %s, freeDiskMb: %s)" % (d(a), d(f), d(k)), S.report_memory(a, f, k))
for source, live, high, guide, preview in itertools.product(("Wi-Fi kamera", "telefon kamerası"), (False, True), (False, True), (False, True), (False, True)):
    eq("reportCamera(%s, live: %s, highQuality: %s, seriesGuidance: %s, scanSeconds: 60, captureSeconds: 10, preview: %s)"
       % (d(source), d(live), d(high), d(guide), d(preview)), S.report_camera(source, live, high, guide, 60, 10, preview))
eq("reportGeneral(['A.', '', 'B.'])", S.report_general(["A.", "", "B."]))
for p in (20, 35, 100):
    eq("volumeAlreadyMin(%d)" % p, S.volume_already_min(p))
    eq("volumeSame(%d)" % p, S.volume_same(p))
    for action in ("up", "down", "set"):
        eq("volumeChanged(%d, %s)" % (p, d(action)), S.volume_changed(p, action))
        eq("volumeChanged(%d, %s, floored: 20)" % (p, d(action)), S.volume_changed(p, action, 20))
for before, action in itertools.product((20, 25, 30, 50, 95, 100), ("up", "down", 0, 5, 20, 50, 70, 100, 150)):
    target, text = S.volume_target(before, action)
    out.append("    expect(volumeTarget(%d, %s), (%d, %s));" % (before, d(action), target, d(text)))
for a, b in itertools.product((False, True), (False, True)):
    eq("cameraQuality(%s, already: %s)" % (d(a), d(b)), S.camera_quality(a, b))
    eq("cameraSeriesGuidance(%s, already: %s)" % (d(a), d(b)), S.camera_series_guidance(a, b))
    eq("cameraPreview(%s, already: %s)" % (d(a), d(b)), S.camera_preview(a, b))
sentences = take()


# ---- komut tablosu: Windows'un her söylenişi telefonda da aynı komuta gider
def command_of(text):
    for name, trig in APP.COMMANDS.items():
        if occurrences(text, trig) > 0:
            return name
    return None


named = []
for table in (S.SETTING_COMMANDS, S.volume_command_phrases(), S.REPORT_COMMANDS, S.video_seconds_phrases(), S.TRIAL_COMMANDS, SC.COMMANDS):
    for name, phrases in table.items():
        for phrase in phrases.split(","):
            phrase = phrase.strip()
            assert command_of(phrase) == name, (phrase, name, command_of(phrase))
            named.append((phrase, name))
others = ["durum", "durum nedir", "taramayı başlat", "tekrar oku", "durdur", "son cevabı tekrarla", "ne duydun", "yardım", "soru oku", "testi bitir"]
for phrase in others:
    name = command_of(phrase)
    assert name and not name.startswith(("report:", "volume:", "set:")), (phrase, name)
not_commands = ["aşağıdakilerden hangisi belleğin görevidir", "ısı nedir", "sesi duyan canlılar hangileridir sorusunun cevabı için kaynak aranır"]
for phrase in not_commands:
    assert command_of(phrase) is None, (phrase, command_of(phrase))

print("// ÜRETİLMİŞ DOSYA: tools/rapor_sinama_uret.py <Windows klasörü> > test/rapor_test.dart")
print("// Beklenen değerleri Windows programı (sk/say.py, sk/app.py) üretir; elle değiştirmeyin.")
print("import 'dart:io';")
print()
print("import 'package:egitim_asistani/app_services.dart';")
print("import 'package:egitim_asistani/audio/tts_service.dart';")
print("import 'package:egitim_asistani/camera/camera_source.dart';")
print("import 'package:egitim_asistani/sinav/exam_commands.dart';")
print("import 'package:egitim_asistani/sinav/exam_flow.dart';")
print("import 'package:egitim_asistani/sinav/exam_say.dart';")
print("import 'package:egitim_asistani/sinav/exam_system.dart';")
print("import 'package:flutter/services.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print("import 'package:shared_preferences/shared_preferences.dart';")
print()
print(r'''class _System extends ExamSystem {
  (bool, bool, List<(String, bool)>) net = (true, true, [('Gemini', true)]);
  (bool, List<String>) mic = (true, ['USB Mikrofon']);
  (bool?, List<String>) out = (true, ['Bluetooth Kulaklık']);
  BatteryInfo? power = (percent: 64, charging: false, lowPower: false, hasBattery: true);
  int? heat = 0;
  (int?, int?, int?) mem = (4096, 180, 51200);
  bool live = true;

  @override
  Future<(bool, bool, List<(String, bool)>)> internet() async => net;
  @override
  Future<(bool, List<String>)> microphone() async => mic;
  @override
  Future<(bool?, List<String>)> outputs() async => out;
  @override
  Future<BatteryInfo?> battery() async => power;
  @override
  Future<int?> thermal() async => heat;
  @override
  Future<(int?, int?, int?)> memory() async => mem;
  @override
  bool get cameraLive => live;
}

class _Broken extends _System {
  @override
  Future<BatteryInfo?> battery() async => throw StateError('okunamadı');
}
''')
print("void main() {")
print("  TestWidgetsFlutterBinding.ensureInitialized();")
print()
for title, lines in (("rapor sabitleri ve komut tabloları Windows programıyla aynı", consts), ("rapor ve ayar cümleleri aynı", sentences)):
    print("  test('%s', () {" % title)
    print("\n".join(lines))
    print("  });")
    print()
print("  test('rapor ve ayar komutları: Windows tablosundaki her söyleniş telefonda da aynı komuta gider', () {")
print("    const cases = <(String, String)>[")
for phrase, name in named:
    print("      (%s, %s)," % (d(phrase), d(name)))
print("    ];")
print("    for (final (phrase, name) in cases) {")
print("      expect(examNamedCommand(phrase), name, reason: phrase);")
print("      expect(examCommandOf(phrase), ExamCommand.named, reason: phrase);")
print("    }")
print("    for (final phrase in const %s) {" % d(others))
print("      expect(examNamedCommand(phrase), isNull, reason: phrase);")
print("      expect(examCommandOf(phrase), isNot(ExamCommand.named), reason: phrase);")
print("      expect(examCommandOf(phrase), isNotNull, reason: phrase);")
print("    }")
print("    for (final phrase in const %s) {" % d(not_commands))
print("      expect(examCommandOf(phrase), isNull, reason: phrase);")
print("    }")
print("    expect(examNamedCommand('Şarj durumu.'), 'report:battery');")
print("    expect(examNamedCommand('lütfen sesi biraz kıs'), isNull, reason: 'söyleniş sözcük sözcük geçmeli');")
print("    expect(examNamedCommand('lütfen sesi kıs'), 'volume:down');")
print("  });")
print()
print(r'''  test('cihaz durumu çözümü: pil, ısı ve ses çıkışları', () {
    expect(batteryOf(const {}), isNull);
    expect(batteryOf(const {'battery': 77, 'charging': true, 'lowPower': false}),
        (percent: 77, charging: true, lowPower: false, hasBattery: true));
    expect(batteryOf(const {'battery': -1, 'charging': false, 'lowPower': true})!.percent, isNull);
    expect(thermalOf(const {'thermal': 2}), 2);
    expect(thermalOf(const {'thermal': -1}), isNull);
    expect(thermalOf(const {}), isNull);
    final (none, noNames) = outputsOf(const {});
    expect(none, isNull);
    expect(noNames, isEmpty);
    final (buds, budNames) = outputsOf(const {
      'outputs': [
        {'name': 'Telefon hoparlörü', 'type': 'speaker'},
        {'name': 'Galaxy Buds', 'type': 'bluetooth'},
      ],
    });
    expect(buds, isTrue);
    expect(budNames, ['Galaxy Buds']);
    final (speaker, speakerNames) = outputsOf(const {
      'outputs': [
        {'name': 'Telefon hoparlörü', 'type': 'speaker'},
      ],
    });
    expect(speaker, isFalse);
    expect(speakerNames, ['Telefon hoparlörü']);
    final (empty, emptyNames) = outputsOf(const {'outputs': <Object>[]});
    expect(empty, isNull);
    expect(emptyNames, isEmpty);
    expect(enginesFor('gemini'), [('Gemini', 'generativelanguage.googleapis.com')]);
    expect(enginesFor('multi').map((e) => e.$1), ['Gemini', 'Claude', 'ChatGPT']);
    expect(enginesFor('modal'), isEmpty);
    expect(cameraSourceName(CameraKind.lookcam), 'Wi-Fi kamera');
    expect(cameraSourceName(CameraKind.dahili), 'telefon kamerası');
  });

  test('konuşma sesi: 16 bit ses yüzdeye göre kısılır', () {
    final pcm = Uint8List.fromList([0x10, 0x27, 0xf0, 0xd8]); // 10000, -10000
    expect(scalePcm16(pcm, 100), pcm);
    expect(scalePcm16(pcm, 50), [0x88, 0x13, 0x78, 0xec]); // 5000, -5000
    expect(scalePcm16(Uint8List(0), 50), isEmpty);
  });

  testWidgets('raporlar, ses seviyesi ve sesle kamera ayarı akışta söylenir', (tester) async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in const ['egitim/system', 'com.llfbandit.record/messages']) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async => null);
    }
    SharedPreferences.setMockInitialValues({'cloudEnabled': false});
    final s = (await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('ea_rapor_test');
      return AppServices.createAt(dir.path, libraryRoot: '${dir.path}/kutuphaneler');
    }))!;
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ea_rapor'));
    final flow = ExamFlow(s, root: () async => dir);
    final said = <String>[];
    flow.onSay = said.add;
    final system = _System();
    flow.system = system;
    Future<void> run(Future<bool> Function() command) async => expect(await tester.runAsync(command), isTrue);

    await run(() => flow.report('internet'));
    expect(said.last, 'İnternet var. Gemini sunucusuna ulaşılıyor.');
    system.net = (true, false, const []);
    await run(() => flow.report('internet'));
    expect(said.last, 'Ağa bağlısınız ama internete ulaşılamıyor.');
    await run(() => flow.report('battery'));
    expect(said.last, 'Telefonun şarjı yüzde 64.');
    await run(() => flow.report('thermal'));
    expect(said.last, 'Telefonun ısısı normal.');
    await run(() => flow.report('memory'));
    expect(said.last, 'Kalan bellek yaklaşık 4 gigabayt. Bellek yeterli. Program 180 megabayt kullanıyor. Boş depolama 50 gigabayt.');
    await run(() => flow.report('microphone'));
    expect(said.last, 'Mikrofon bağlı: USB Mikrofon. Sizi duyuyorum.');
    await run(() => flow.report('headphones'));
    expect(said.last, 'Kulaklık bağlı: Bluetooth Kulaklık.');
    await run(() => flow.report('sound'));
    expect(said.last, 'Ses seviyesi yüzde 100. Ses kulaklığa gidiyor.');
    await run(() => flow.report('camera'));
    expect(said.last, startsWith('Kaynak: telefon kamerası. Kamera bağlı. Görüntü kalitesi yüksek.'));
    expect(said.last, contains('Canlı önizleme açık.'));
    await run(() => flow.report('general'));
    expect(said.last, startsWith('Genel rapor. Ağa bağlısınız ama internete ulaşılamıyor. Kulaklık bağlı: Bluetooth Kulaklık. Mikrofon bağlı'));
    expect(said.last, contains('Telefonun şarjı yüzde 64.'));
    expect(said.last, endsWith('Boş depolama 50 gigabayt.'));
    expect(await tester.runAsync(() => flow.report('hava')), isFalse);
    expect(flow.phase, ExamPhase.idle);

    // Bilgi okunamazsa söylenir
    flow.system = _Broken();
    await run(() => flow.report('battery'));
    expect(said.last, 'Telefonun şarj durumu okunamıyor.');
    flow.system = null;
    await run(() => flow.report('memory'));
    expect(said.last, 'Bellek bilgisi okunamadı.');
    await run(() => flow.report('internet'));
    expect(said.last, 'İnternet yok. Telefon hiçbir ağa bağlı değil.');
    flow.system = system;

    // Ses seviyesi
    await run(() => flow.named('volume:up'));
    expect(said.last, sayVolumeAlreadyMax);
    await run(() => flow.named('volume:down'));
    expect(said.last, 'Ses kısıldı. Ses seviyesi yüzde 90.');
    expect(s.settings.speechVolume, 90);
    await run(() => flow.named('volume:50'));
    expect(said.last, 'Ses seviyesi yüzde 50 yapıldı.');
    expect(s.settings.speechVolume, 50);
    await run(() => flow.changeVolume(5));
    expect(said.last, 'Ses en az yüzde 20 olabilir. Ses seviyesi yüzde 20 yapıldı.');
    await run(() => flow.named('volume:down'));
    expect(said.last, 'Ses zaten en düşük sınırda, yüzde 20. Daha fazla kısılmaz.');
    await run(() => flow.named('volume:up'));
    expect(s.settings.speechVolume, 30);

    // Sesle kamera ayarı
    await run(() => flow.named('set:quality:0'));
    expect(said.last, 'Görüntü kalitesi düşük yapıldı.');
    expect(s.settings.camera.highQuality, isFalse);
    await run(() => flow.named('set:quality:0'));
    expect(said.last, 'Görüntü kalitesi zaten düşük.');
    await run(() => flow.named('set:quality:1'));
    expect(s.settings.camera.highQuality, isTrue);
    await run(() => flow.named('set:preview:0'));
    expect(said.last, startsWith('Canlı önizleme kapatıldı.'));
    expect(s.settings.examPreviewOff, isTrue);
    await run(() => flow.named('set:preview:1'));
    expect(said.last, 'Canlı önizleme açıldı.');
    expect(s.settings.examPreviewOff, isFalse);
    await run(() => flow.named('set:series_guidance:1'));
    expect(said.last, startsWith('Toplu çekimde sesli konumlandırma açıldı.'));
    expect(s.settings.examSeriesGuidance, isTrue);
    await run(() => flow.named('set:series_guidance:1'));
    expect(said.last, 'Toplu çekimde sesli konumlandırma zaten açık.');
    expect(await tester.runAsync(() => flow.named('set:renk:1')), isFalse);
    expect(await tester.runAsync(() => flow.named('bilinmeyen')), isFalse);
    flow.dispose();
  });
}''')
