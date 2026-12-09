# -*- coding: utf-8 -*-
"""LookCam protokolü için eşdeğerlik sınaması üretir: Windows programının (Python) ürettiği baytlar ve kararlar
telefon kodunda (Dart) AYNI çıkmalıdır. Kullanım: python3 tools/lookcam_sinama_uret.py <Windows klasörü> > test/lookcam_esdeger_test.dart"""
import json, random, struct, sys
sys.path.insert(0, sys.argv[1])
import sk.protocol as P
import sk.camera as C

def b(data): return "[" + ", ".join(str(x) for x in data) + "]"
def s(v): return json.dumps(v, ensure_ascii=False).replace("$", "\\$")

print("// BU DOSYA ÜRETİLMİŞTİR (tools/lookcam_sinama_uret.py); elle değiştirmeyin.")
print("import 'dart:typed_data';")
print()
print("import 'package:egitim_asistani/camera/lookcam_protocol.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print()
print("void main() {")
print("  test('paketler Windows programıyla bayt bayt aynı', () {")
print("    expect(ppppPacket(tLanSearch), %s);" % b(P.packet(P.T_LAN_SEARCH)))
print("    expect(ppppPacket(tPunch, [1, 2, 3]), %s);" % b(P.packet(P.T_PUNCH, bytes([1, 2, 3]))))
NOW, TZ = 1796800000, 3
for text in ['{"cmd":"GetDevInfo"}', P.Commands.login("123456"), P.Commands.open_video(1, "şifre", 1, 42)]:
    print("    expect(mykjEncode(%s, %d, now: %d), %s);" % (s(text), TZ, NOW, b(P.mykj_encode(text, TZ, NOW))))
import time as _t
real = _t.time; _t.time = lambda: NOW
print("    expect(drwCommand(chCmd, 258, %s, %d, now: %d), %s);" % (s(P.Commands.device_info()), TZ, NOW, b(P.drw_command(P.CH_CMD, 258, P.Commands.device_info(), TZ))))
_t.time = real
print("    expect(drwAcknowledge(chVideo, 4660), %s);" % b(P.drw_acknowledge(P.CH_VIDEO, 4660)))
print("    expect(drwSetup(), %s);" % b(P.drw_setup()))
print("    expect(LookcamCommands.login('123456'), %s);" % s(P.Commands.login("123456")))
print("    expect(LookcamCommands.appoint('p', 3, now: %d), %s);" % (NOW, s(P.Commands.appoint("p", 3, NOW))))
print("    expect(LookcamCommands.deviceInfo(), %s);" % s(P.Commands.device_info()))
print("    expect(LookcamCommands.openVideo(2, 'p\"q', 2, 7), %s);" % s(P.Commands.open_video(2, 'p"q', 2, 7)))
print("  });")
print()
print("  test('kamera kimliği (UID) Windows programıyla aynı çözülür', () {")
for text in ["GHBB-526029-XJPDT", "G526029XJPDT", "ghbb-000123-abcde", "X123456QWERT", "B654321ZZ"]:
    u = P.CameraUID.parse(text)
    print("    {")
    print("      final u = CameraUid.parse(%s)!;" % s(text))
    print("      expect(u.display, %s);" % s(u.display()))
    print("      expect(u.devicePayload, %s);" % b(u.device_payload()))
    print("      expect(u.p2pRequestPayload(54321, localIp: '192.168.100.37'), %s);" % b(u.p2p_request_payload(54321, "192.168.100.37")))
    print("      expect(u.p2pRequestPayload(80), %s);" % b(u.p2p_request_payload(80)))
    print("    }")
for text in ["", "ABC", "Z123456ABCDE", "GHBB-12-AB-CD", "GHBB-XX-ABCDE", "G12345XABCDE"]:
    print("    expect(CameraUid.parse(%s), %s);" % (s(text), "isNull" if P.CameraUID.parse(text) is None else "isNotNull"))
print("  });")
print()
env1, env2 = P.mykj_encode('{"cmd":"LoginDev","result":0}', TZ, NOW), P.mykj_encode('{"cmd":"GetDevInfo","ad":"çğ"}', TZ, NOW)
blob = b"\x00\x01" + env1 + b"\x09" + env2 + env1[:20]
out, rest = P.mykj_extract(blob)
print("  test('zarflardan JSON çıkarma aynı', () {")
print("    final r = mykjExtract(%s);" % b(blob))
print("    expect(r.$1, %s);" % s(out).replace('"', '"'))
print("    expect(r.$2, %s);" % b(rest))
print("  });")
print()
rng = random.Random(7)
order = list(range(65530, 65536)) + list(range(0, 40))
seq = order[:]
for i in range(0, len(seq) - 3, 5):
    seq[i + 1], seq[i + 3] = seq[i + 3], seq[i + 1]
seq = [x for x in seq if x not in (7, 8, 21)] + [3, 39]
asm = C.DrwAssembler()
print("  test('akış birleştirme (sıralama, tekrar, kayıp) aynı', () {")
print("    final a = DrwAssembler();")
print("    (Uint8List, bool) r;")
now = 100.0
for idx in seq:
    body = bytes([idx & 0xFF, (idx >> 8) & 0xFF, 0xEE])
    now += 0.05
    data, gap = asm.push(idx, body, now)
    print("    r = a.push(%d, %s, %r); expect(r.$1, %s); expect(r.$2, %s);" % (idx, b(body), now, b(data), "true" if gap else "false"))
print("    expect([a.duplicates, a.lost, a.expected], [%d, %d, %d]);" % (asm.duplicates, asm.lost, asm.expected))
print("  });")
print()
def frame(payload, tag):
    head = bytearray(83); head[0:4] = b"\x01\xaf\xaf\xaf"; head[10] = tag
    struct.pack_into("<I", head, 79, len(payload))
    return bytes(head) + payload + P.ENV_TRAILER
f1, f2, f3 = frame(bytes(range(50)), 1), frame(bytes([9] * 300), 2), frame(bytes([5, 6, 7]), 3)
broken = bytearray(frame(bytes([1] * 40), 4)); broken[-1] = 0
stream = b"\x77\x88" + f1 + f2[:100]
chunks = [(stream, False), (f2[100:] + bytes(broken) + f3[:10], False), (f3[10:], False), (f1[:30], True), (f1 + f3, True)]
par = C.VideoFrameParser()
print("  test('kare ayırma (başlık, uzunluk, bozuk kare, boşluk) aynı', () {")
print("    final p = VideoFrameParser();")
print("    List<LookcamFrame> f;")
for data, gap in chunks:
    frames = par.append(data, gap)
    print("    f = p.append(%s, gapBefore: %s);" % (b(data), "true" if gap else "false"))
    print("    expect([for (final x in f) [x.header[10], x.payload.length, x.lossBefore]], %s);" % (
        "[" + ", ".join("[%d, %d, %s]" % (fr.header[10], len(fr.payload), "true" if fr.loss_before else "false") for fr in frames) + "]"))
print("    expect([p.framesParsed, p.resyncs], [%d, %d]);" % (par.frames_parsed, par.resyncs))
print("  });")
print("}")
