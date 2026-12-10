# -*- coding: utf-8 -*-
"""Cevapsız taramayı yeniden gönderme, kadraj (neden anonsu, kadraj kontrolü, sesle konumlandırma), kamera pili ve kamerayla ortak paragrafın
özdeşlik sınamasını üretir: Windows programı ne diyorsa ve hangi hükmü veriyorsa telefon da AYNISINI yapmalıdır.
Kullanım: python3 tools/kadraj_sinama_uret.py <Windows klasörü> > test/kadraj_test.dart"""
import itertools
import json
import os
import random
import struct
import sys
import tempfile

os.environ.setdefault("SK_HOME", tempfile.mkdtemp(prefix="ea_kadraj_uret_"))
sys.path.insert(0, sys.argv[1])
import sk.say as S                     # noqa: E402
import sk.app as APP                   # noqa: E402
import sk.spotter as SP                # noqa: E402
import sk.cambattery as CB             # noqa: E402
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
for dart, py in (("pendingSendAttempts", "PENDING_SEND_ATTEMPTS"), ("sayCameraPendingSending", "CAMERA_PENDING_SENDING"),
                 ("sayCameraPendingDone", "CAMERA_PENDING_DONE"), ("sayCameraPendingParked", "CAMERA_PENDING_PARKED"),
                 ("sayNothingPending", "NOTHING_PENDING"), ("sayAutoResending", "AUTO_RESENDING"), ("resendCommands", "RESEND_COMMANDS"),
                 ("cutText", "CUT_TEXT"), ("troubleLooks", "TROUBLE_LOOKS"), ("troubleLimit", "TROUBLE_LIMIT"),
                 ("FramingTiming.troubleEvery", "TROUBLE_EVERY"), ("FramingTiming.positionSeconds", "POSITION_SECONDS"),
                 ("sayViewGood", "VIEW_GOOD"), ("sayViewTextOnly", "VIEW_TEXT_ONLY"), ("sayViewNoText", "VIEW_NO_TEXT"),
                 ("sayViewNoOcr", "VIEW_NO_OCR"), ("sayViewNoFrames", "VIEW_NO_FRAMES"), ("sayViewBlurry", "VIEW_BLURRY"),
                 ("viewMinChars", "VIEW_MIN_CHARS"), ("viewBlurrySharpness", "BLURRY_SHARPNESS"),
                 ("sayCameraReady", "CAMERA_READY"), ("sayCameraReadyPassage", "CAMERA_READY_PASSAGE"), ("sayFramingStatus", "FRAMING_STATUS"),
                 ("sayFramingStatusPassage", "FRAMING_STATUS_PASSAGE"), ("sayShooting", "SHOOTING"), ("sayShootingForced", "SHOOTING_FORCED"),
                 ("sayCameraLost", "CAMERA_LOST"), ("framingCommands", "FRAMING_COMMANDS"), ("passagePages", "PASSAGE_PAGES"),
                 ("sayPassageTakenCamera", "PASSAGE_TAKEN_CAMERA"), ("passageCaptureCommands", "PASSAGE_CAPTURE_COMMANDS"),
                 ("sayCameraBatteryUnknown", "CAMERA_BATTERY_UNKNOWN")):
    eq(dart, getattr(S, py))
for dart, py in (("frameEdge", "EDGE"), ("frameEdgeShare", "EDGE_SHARE"), ("frameMinEdgeLines", "MIN_EDGE_LINES"),
                 ("frameEdgeLineLetters", "EDGE_LINE_LETTERS"), ("frameSmallSpan", "SMALL_SPAN"), ("frameSmallLines", "SMALL_LINES"),
                 ("frameMinText", "MIN_TEXT")):
    eq(dart, getattr(SP, py))
for dart, py in (("batteryHeaderOffset", "HEADER_OFFSET"), ("batteryChargingCode", "CHARGING_CODE"), ("batteryStableFrames", "STABLE_FRAMES"),
                 ("batteryMaxAge", "MAX_AGE")):
    eq(dart, getattr(CB, py))
consts = take()

# ---- cümleler
for n in (1, 2, 7):
    eq("scanSaved(%d)" % n, S.scan_saved(n))
    eq("pendingSending(%d)" % n, S.pending_sending(n))
    eq("pendingLeft(%d)" % n, S.pending_left(n))
    eq("autoGapResend(%d)" % (n * 5), S.auto_gap_resend(n * 5))
    eq("passageCaptureStarted(%d)" % (n * 3), S.passage_capture_started(n * 3))
for numbers in ([4], [4, 5], [1, 2, 3, 9]):
    eq("passagePagesForCapture(3, %s)" % d(numbers), S.passage_pages_for_capture(3, numbers))
    eq("withPassagePages('Soru metni', %s)" % d(numbers), S.with_passage_pages("Soru metni", numbers))
for a, b in itertools.product((False, True), (False, True)):
    eq("cameraGuidance(%s, already: %s)" % (d(a), d(b)), S.camera_guidance(a, b))
for level in ("charging", 0, 1, 2, 3, 4):
    eq("cameraBatteryShort(%s)" % d(level), S.camera_battery_short(level))
    eq("cameraBatteryPhrase(%s)" % d(level), S.camera_battery_phrase(level))
    eq("reportCameraBattery(%s)" % d(level), S.report_camera_battery(level))
eq("reportCameraBattery(null)", S.report_camera_battery(None))
for level in (-1, 0, 1):
    eq("cameraBatteryLow(%d)" % level, S.camera_battery_low(level))
for pending, guidance, battery in itertools.product((0, 2), (False, True), (None, "charging", 1)):
    eq("reportCamera('Wi-Fi kamera', live: true, highQuality: true, seriesGuidance: false, scanSeconds: 60, captureSeconds: 10, preview: true, "
       "pending: %d, guidance: %s, battery: %s)" % (pending, d(guidance), d(battery)),
       S.report_camera("Wi-Fi kamera", True, True, False, 60, 10, True, pending, guidance, battery))
sentences = take()

# ---- neden ve kadraj kontrolü kuralları
ISSUES = (None, "damaged", "motion", "focus", "too_close", "glare", "no_text", "small", "cut_left", "cut_right", "overflow",
          "tilt_rising", "tilt_falling", "bilinmeyen")
CUTS = (None, "options_below", "head_above", "between")
for issue, cut, quiet in itertools.product(ISSUES, CUTS, (True, False)):
    got = S.sight_trouble({"issue": issue, "cut": cut}, quiet_no_text=quiet)
    call = "sightTrouble(%s, %s, quietNoText: %s)" % (d(issue), d(cut), d(quiet))
    out.append("    expect(%s, %s);" % (call, "isNull" if got is None else "(%s, %s)" % (d(got[0]), d(got[1]))))
for looks, said, since in itertools.product((0, 2, 3, 9), (0, 2, 3), (None, 0.0, 19.9, 20.0, 60.0)):
    eq("shouldSayTrouble(%d, %d%s)" % (looks, said, "" if since is None else ", %s" % since), S.should_say_trouble(looks, said, since))
eq("viewVerdict(false, seen: false)", S.view_verdict(False, None))
eq("viewVerdict(true, seen: false)", S.view_verdict(True, None))
for chars, question, sharp, framing, corr in itertools.product((0, 24, 25, 100), (False, True), (None, 30.0, 60.0, 400.0),
                                                              (None, "Tek sayfa görünüyor, tam sığıyor."), (False, True)):
    sight = {"chars": chars, "numbers": {3} if question else set(), "looks": False}
    eq("viewVerdict(true, seen: true, chars: %d, question: %s, sharpness: %s, framing: %s, correction: %s)"
       % (chars, d(question), d(sharp), d(framing), d(corr)), S.view_verdict(True, sight, sharp, framing, corr))
rules = take()

# ---- kadraj sorunu: aynı satırlar iki tarafta aynı hükmü verir
random.seed(20261210)
WORDS = ["Aşağıdakilerden", "hangisi", "doğrudur", "1.", "A)", "B)", "Birinci", "seçenek", "23", "İkinci", "şık", "C)", "ve", "paragraf", "metni"]


def make_lines():
    count = random.choice([0, 1, 2, 3, 4, 5, 8])
    kind = random.choice(["normal", "left", "right", "both", "narrow", "mixed"])
    lines = []
    for i in range(count):
        text = " ".join(random.choice(WORDS) for _ in range(random.choice([1, 1, 2, 4, 6])))
        left = round(random.uniform(0.05, 0.3), 3)
        right = round(random.uniform(0.6, 0.95), 3)
        if kind in ("left", "both") or (kind == "mixed" and random.random() < 0.5):
            left = round(random.choice([0.0, 0.01, 0.02, 0.021]), 3)
        if kind in ("right", "both") or (kind == "mixed" and random.random() < 0.5):
            right = round(random.choice([1.0, 0.99, 0.98, 0.979]), 3)
        if kind == "narrow":
            left = round(random.uniform(0.35, 0.45), 3)
            right = round(left + random.uniform(0.05, 0.36), 3)
        lines.append((text, round(0.1 + i * 0.08, 3), round((left + right) / 2.0, 4), left, right))
    return lines


frame_cases = []
seen_results = set()
for _ in range(400):
    lines = make_lines()
    result = SP.frame_issue(lines)
    assert SP.sight(lines)["issue"] == result
    frame_cases.append((lines, result))
    seen_results.add(result)
assert seen_results == {None, "no_text", "cut_left", "cut_right", "overflow", "small"}, seen_results
frame_cases = frame_cases[:160]


# ---- kamera pili: başlıktan okuma, süzme, düşük şarj
def header(value):
    h = bytearray(83)
    struct.pack_into("<f", h, CB.HEADER_OFFSET, value)
    return list(h)


for code in (-1, 0, 1, 2, 3, 4, 5, 6, 98, 99, 100):
    eq("decodeBatteryCode(%d)" % code, CB.decode_code(code))
for value in (0.0, 1.0, 2.5, 3.0, 4.99, 5.0, 5.9, 6.0, 99.0, 99.9, 999.0, 1000.0, -1.0):
    eq("decodeBattery(Uint8List.fromList(%s))" % d(header(value)), CB.decode(bytes(header(value))))
eq("decodeBattery(Uint8List(20))", CB.decode(bytes(20)))
battery_values = [4.0] * 8 + [4.0, 1.0] + [2.0] * 8 + [99.0] * 7 + [3.0] + [99.0] * 9 + [1.0] * 8 + [1.0] * 3
monitor, feeds = CB.Monitor(), []
for i, value in enumerate(battery_values):
    feeds.append((value, monitor.feed(bytes(header(value)), float(i))))
last = float(len(battery_values) - 1)
current_now, current_old = monitor.current(last), monitor.current(last + CB.MAX_AGE + 1)
watcher, watch = CB.LowWatcher(), []
for level in (4, 3, 2, 1, 1, 0, 0, 1, "charging", 1, 2, 0, None, 0, 1):
    watch.append((level, watcher.update(level)))
battery = take()


# ---- komut tablosu
def command_of(text):
    for name, trig in APP.COMMANDS.items():
        if occurrences(text, trig) > 0:
            return name
    return None


named = []
for table in (S.PASSAGE_CAPTURE_COMMANDS, S.PASSAGE_CANCEL_COMMANDS, S.RESEND_COMMANDS, S.FRAMING_COMMANDS, {"report:camera_battery": S.REPORT_COMMANDS["report:camera_battery"]}):
    for name, phrases in table.items():
        for phrase in phrases.split(","):
            phrase = phrase.strip()
            assert command_of(phrase) == name, (phrase, name, command_of(phrase))
            named.append((phrase, name))
keep = [("toplu çekimde konumlandırmayı aç", "set:series_guidance:1"), ("konumlandırma desteğini kapat", "set:series_guidance:0"),
        ("kamera durumu", "report:camera"), ("pil durumu", "report:battery")]
for phrase, name in keep:
    assert command_of(phrase) == name, (phrase, name, command_of(phrase))
others = ["soruyu çek", "soru oku", "pdf gönder", "taramayı başlat", "yeniden oku", "tekrar oku"]
for phrase in others:
    name = command_of(phrase)
    assert name in ("capture", "dictate", "pdf", "scan", "repeat"), (phrase, name)

print("// ÜRETİLMİŞ DOSYA: tools/kadraj_sinama_uret.py <Windows klasörü> > test/kadraj_test.dart")
print("// Beklenen değerleri Windows programı (sk/say.py, sk/spotter.py, sk/cambattery.py, sk/app.py) üretir; elle değiştirmeyin.")
print("import 'dart:convert';")
print("import 'dart:io';")
print("import 'dart:typed_data';")
print()
print("import 'package:egitim_asistani/app_services.dart';")
print("import 'package:egitim_asistani/camera/lookcam_battery.dart';")
print("import 'package:egitim_asistani/rag/cloud_engines.dart';")
print("import 'package:egitim_asistani/sinav/exam_commands.dart';")
print("import 'package:egitim_asistani/sinav/exam_flow.dart';")
print("import 'package:egitim_asistani/sinav/exam_frames.dart';")
print("import 'package:egitim_asistani/sinav/exam_prompts.dart';")
print("import 'package:egitim_asistani/sinav/exam_say.dart';")
print("import 'package:egitim_asistani/sinav/exam_session.dart';")
print("import 'package:egitim_asistani/sinav/guidance.dart' as gd;")
print("import 'package:egitim_asistani/sinav/question_spotter.dart';")
print("import 'package:flutter/services.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print("import 'package:image/image.dart' as img;")
print("import 'package:shared_preferences/shared_preferences.dart';")
print()
print("void main() {")
print("  TestWidgetsFlutterBinding.ensureInitialized();")
print()
for title, lines in (("sabitler ve komut tabloları Windows programıyla aynı", consts), ("cümleler aynı", sentences),
                     ("neden ve kadraj kontrolü kuralları aynı", rules), ("kamera pili: kodlar ve başlıktan okuma aynı", battery)):
    print("  test('%s', () {" % title)
    print("\n".join(lines))
    print("  });")
    print()
print("  test('kadraj sorunu: aynı satırlar telefonda da aynı hükmü verir', () {")
print("    const cases = <(List<(String, double, double, double, double)>, String?)>[")
for lines, result in frame_cases:
    print("      ([%s], %s)," % (", ".join("(%s, %s, %s, %s, %s)" % (d(t), top, mid, left, right) for t, top, mid, left, right in lines), d(result)))
print("    ];")
print("    for (final (lines, want) in cases) {")
print("      final spot = [for (final (text, top, mid, left, right) in lines) SpotLine(text, top, mid, left, right)];")
print("      expect(frameIssue(spot), want, reason: '$lines');")
print("      expect(questionSight(spot).issue, want, reason: '$lines');")
print("    }")
print("  });")
print()
print("  test('kamera pili: süzme ve düşük şarj uyarısı aynı', () {")
print("    Uint8List header(double value) {")
print("      final h = Uint8List(83);")
print("      ByteData.sublistView(h).setFloat32(batteryHeaderOffset, value, Endian.little);")
print("      return h;")
print("    }")
print()
print("    final monitor = BatteryMonitor();")
print("    const feeds = <(double, Object?)>[%s];" % ", ".join("(%s, %s)" % (v, d(r)) for v, r in feeds))
print("    for (var i = 0; i < feeds.length; i++) {")
print("      expect(monitor.feed(header(feeds[i].$1), i.toDouble()), feeds[i].$2, reason: 'kare $i');")
print("    }")
print("    expect(monitor.current(%s), %s);" % (last, d(current_now)))
print("    expect(monitor.current(%s), %s);" % (last + CB.MAX_AGE + 1, d(current_old)))
print("    monitor.reset();")
print("    expect(monitor.current(%s), isNull);" % last)
print("    final watcher = LowBatteryWatcher();")
print("    const levels = <(Object?, int?)>[%s];" % ", ".join("(%s, %s)" % (d(l), d(r)) for l, r in watch))
print("    for (final (level, want) in levels) {")
print("      expect(watcher.update(level), want, reason: '$level');")
print("    }")
print("  });")
print()
print("  test('yeni komutlar: Windows tablosundaki her söyleniş telefonda da aynı komuta gider', () {")
print("    const cases = <(String, String)>[")
for phrase, name in named + keep:
    print("      (%s, %s)," % (d(phrase), d(name)))
print("    ];")
print("    for (final (phrase, name) in cases) {")
print("      expect(examNamedCommand(phrase), name, reason: phrase);")
print("      expect(examCommandOf(phrase), ExamCommand.named, reason: phrase);")
print("    }")
print("    for (final phrase in const %s) {" % d(others))
print("      expect(examNamedCommand(phrase), isNull, reason: phrase);")
print("      expect(examCommandOf(phrase), isNotNull, reason: phrase);")
print("    }")
print("  });")
print()
print(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "kadraj_akis_sinamasi.dart.txt"), encoding="utf-8").read().rstrip())
print("}")
