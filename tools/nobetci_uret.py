# -*- coding: utf-8 -*-
"""Nöbetçi (anında tespit, kamera kontrol aralığı), çekim akışı ve Gemini sesi isteği için özdeşlik sınaması: Windows'taki sk/watch.py,
sk/say.py, sk/protocol.py ve sk/gemini.py ne diyorsa telefondaki karşılıkları da aynısını demelidir.
Kullanım: python3 tools/nobetci_uret.py <Windows klasörü> > test/nobetci_test.dart"""
import json
import random
import sys

sys.path.insert(0, sys.argv[1])
import sk.gemini as GM      # noqa: E402
import sk.protocol as P     # noqa: E402
import sk.say as S          # noqa: E402
import sk.watch as W        # noqa: E402


def d(v):
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, tuple):
        return "(%s)" % ", ".join(d(x) for x in v)
    return json.dumps(v, ensure_ascii=False).replace("$", "\\$")


out = []


def eq(dart, value):
    out.append("    expect(%s, %s);" % (dart, d(value)))


for dart, py in (("sayNetworkLost", "NETWORK_LOST"), ("sayRecovered", "RECOVERED"), ("sayRecoveredShort", "RECOVERED_SHORT"),
                 ("sayCameraStillDown", "CAMERA_STILL_DOWN")):
    eq(dart, getattr(S, py))
for m in (1, 5, 12, 60):
    eq("cameraWatching(%d)" % m, S.camera_watching(m))
for sec in (0, 1, 45, 59, 60, 61, 120, 432, 3599, 3600, 7322):
    eq("cameraBack(%d)" % sec, S.camera_back(sec))
for q, o in [(q, o) for q in (1, 2) for o in (0, 1, 2, 3, 7)]:
    eq("lookcamStreamChoice(%s, %d)" % (d(q == 1), o), P.stream_choice(q, o))
eq("geminiVoiceBody('Soru 1, A şıkkı')", GM.voice_body("Soru 1, A şıkkı"))
eq("geminiVoiceModels", list(GM.VOICE_MODELS))
eq("lastShotSide", S.LAST_SHOT_SIDE)
for clock, size, frames, video in (("12:30:05", 87_040, 1, False), ("08:01:02", 2048, 14, True), ("23:59:59", 1023, 2, False),
                                   ("00:00:00", 5_242_880, 1, True), ("10:10:10", 0, 0, False)):
    out.append("    expect(lastShotLine(%s, %d, frames: %d, video: %s), %s);" % (d(clock), size, frames, d(video),
                                                                                   d(S.last_shot_info(clock, size, frames, video))))
consts = out
out = []

# ---- internet nöbetçisi: rastgele yoklama dizileri, her adımın cümlesi ve sonraki yoklama zamanı
rng = random.Random(11)
for case in range(40):
    w = W.NetWatch()
    t = 0.0
    steps = []
    for _ in range(rng.randint(3, 25)):
        t += rng.choice((0.5, 1, 2, 2, 5, 5, 9))
        online = rng.random() < 0.55
        phrase = w.update(online, t)
        steps.append((online, t, phrase, w.next_at))
    lines = ["      final w = NetWatch();"]
    for online, tt, phrase, nxt in steps:
        lines.append("      expect(w.update(%s, %r), %s);" % (d(online), tt, d(phrase)))
        lines.append("      expect(w.nextAt, %r);" % nxt)
    out.append("    {\n%s\n    }" % "\n".join(lines))
net = out
out = []

# ---- kamera nöbetçisi
for case in range(40):
    w = W.CameraWatch()
    t = 0.0
    minutes = rng.choice((1, 2, 5, 0, 61))
    lines = ["      final w = CameraWatch();"]
    for _ in range(rng.randint(5, 40)):
        t += rng.choice((1, 5, 10, 30, 60, 120))
        live = rng.random() < 0.35
        phrase = w.update(live, t, minutes)
        lines.append("      expect(w.update(%s, %r, %d), %s);" % (d(live), t, minutes, d(phrase)))
    out.append("    {\n%s\n    }" % "\n".join(lines))
camera = out

print("// ÜRETİLMİŞ DOSYA: tools/nobetci_uret.py <Windows klasörü> > test/nobetci_test.dart")
print("// Beklenen değerleri Windows programı (sk/watch.py, sk/say.py, sk/protocol.py, sk/gemini.py) üretir; elle değiştirmeyin.")
print("import 'package:egitim_asistani/camera/lookcam_camera_source.dart';")
print("import 'package:egitim_asistani/rag/cloud_engines.dart';")
print("import 'dart:typed_data';")
print("import 'package:egitim_asistani/sinav/exam_frames.dart';")
print("import 'package:egitim_asistani/sinav/exam_say.dart';")
print("import 'package:image/image.dart' as im;")
print("import 'package:egitim_asistani/sinav/exam_watch.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print()
print("void main() {")
for title, block in (("cümleler, çekim akışı ve Gemini sesi isteği Windows ile aynı", consts), ("internet nöbetçisi Windows ile aynı", net),
                     ("kamera nöbetçisi Windows ile aynı", camera)):
    print("  test(%s, () {" % d(title))
    print("\n".join(block))
    print("  });")
print(r'''
  test('son fotoğraf: küçük resmin uzun kenarı 480 piksel, bozuk JPEG null', () {
    final big = im.Image(width: 1920, height: 1080);
    final jpeg = Uint8List.fromList(im.encodeJpg(big, quality: 90));
    final t = thumbnailJpeg(jpeg, side: lastShotSide)!;
    final back = im.decodeImage(t)!;
    expect(back.width, 480);
    expect(back.height, 270);
    final tall = thumbnailJpeg(Uint8List.fromList(im.encodeJpg(im.Image(width: 600, height: 1200))), side: lastShotSide)!;
    expect(im.decodeImage(tall)!.height, 480);
    final small = thumbnailJpeg(Uint8List.fromList(im.encodeJpg(im.Image(width: 300, height: 200))), side: lastShotSide)!;
    expect(im.decodeImage(small)!.width, 300);
    expect(thumbnailJpeg(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('tek firma sırası: yavaş model sona, en son cevap veren öne', () {
    const a = AiModel(firm: AiFirm.gemini, id: 'm1', name: 'Bir', sinav: true, rank: 1);
    const b = AiModel(firm: AiFirm.gemini, id: 'm2', name: 'İki', sinav: true, rank: 2);
    const c = AiModel(firm: AiFirm.gemini, id: 'm3', name: 'Üç', sinav: true, rank: 3);
    List<String> names(List<AiModel> l) => [for (final m in l) m.name];
    expect(names(sinavChainOrder([a, b, c], {}, 0, '')), ['Bir', 'İki', 'Üç']);
    expect(names(sinavChainOrder([a, b, c], {}, 0, 'Üç|m3')), ['Üç', 'Bir', 'İki']);
    expect(names(sinavChainOrder([a, b, c], {'gemini|m3': 100}, 0, 'Üç|m3')), ['Bir', 'İki', 'Üç']);
    expect(names(sinavChainOrder([a, b, c], {'gemini|m1': 100}, 50, '')), ['İki', 'Üç', 'Bir']);
    expect(names(sinavChainOrder([a, b, c], {'gemini|m1': 100}, 150, '')), ['Bir', 'İki', 'Üç']);
    expect(names(sinavChainOrder([a], {'gemini|m1': 100}, 0, '')), ['Bir']);
    expect(sinavOrderTag(a), 'Bir|m1');
  });

  test('Gemini sesi: geçersiz anahtar atlanır, kota dolan model sonrakine geçer, hepsi başarısızsa 5 dakika denenmez', () async {
    final calls = <String>[];
    var clock = 0.0;
    Future<HttpReply> post(Uri uri, Map<String, String> headers, String body, Duration timeout) async {
      final key = headers['x-goog-api-key']!;
      final model = uri.pathSegments.last.split(':').first;
      calls.add('$model $key');
      if (key == 'bozuk') return (status: 403, body: '{}');
      if (model == geminiVoiceModels.first && key == 'k2') return (status: 429, body: '{}');
      return (
        status: 200,
        body: '{"candidates":[{"content":{"parts":[{"inlineData":{"mimeType":"audio/L16;rate=24000","data":"AQABAAEA"}}]}}]}',
      );
    }

    final v = GeminiVoice(post: post, clock: () => clock);
    final audio = await v.speakPcm('Soru 1', ['bozuk', 'k2', 'k2']);
    expect(audio!.$1, [1, 0, 1, 0, 1, 0]);
    expect(audio.$2, 24000);
    expect(calls, ['${geminiVoiceModels[0]} bozuk', '${geminiVoiceModels[0]} k2', '${geminiVoiceModels[1]} k2']);
    final v2 = GeminiVoice(post: post, clock: () => clock);
    expect(await v2.speakPcm('x', ['bozuk']), isNull);
    expect(v2.disabledUntil, 300);
    calls.clear();
    expect(await v2.speakPcm('x', ['k2']), isNull, reason: 'bekleme süresinde denenmez');
    expect(calls, isEmpty);
    clock = 301;
    expect(await v2.speakPcm('x', ['k2']), isNotNull);
  });
}''')
