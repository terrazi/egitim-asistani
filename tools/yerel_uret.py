# -*- coding: utf-8 -*-
"""Yerel yapay zekanın kuralları için özdeşlik sınaması: Windows'taki sk/local_ai.py ne diyorsa telefondaki lib/rag/local_mode.dart da
aynısını demelidir. Kullanım: python3 tools/yerel_uret.py <Windows klasörü> > test/yerel_test.dart"""
import json
import random
import sys

sys.path.insert(0, sys.argv[1])
import sk.local_ai as L     # noqa: E402


def d(v):
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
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


for dart, py in (("localName", "LOCAL_NAME"), ("localDefaultMode", "DEFAULT_MODE"), ("localNoteNoText", "NOTE_NO_TEXT"),
                 ("localNoteFallback", "NOTE_FALLBACK"), ("localNoteFirst", "NOTE_FIRST"), ("localNoteFirstSame", "NOTE_FIRST_SAME"),
                 ("localNoteFirstChanged", "NOTE_FIRST_CHANGED"), ("localNoteFailed", "NOTE_LOCAL_FAILED"), ("localExamSystem", "EXAM_SYSTEM"),
                 ("localNoteOnlyUnsupported", "NOTE_ONLY_UNSUPPORTED"), ("localNoteNoCloud", "NOTE_NO_CLOUD"),
                 ("localReserve", "LOCAL_RESERVE")):
    eq(dart, getattr(L, py))
eq("localModes", list(L.MODES))
eq("localModeLabels", L.MODE_LABELS)
for mode in ("off", "first", "last", "fallback", "only", "xx", ""):
    for ready in (True, False):
        eq("effectiveLocalMode(%s, %s)" % (d(mode), d(ready)), L.effective_mode(mode, ready))
    eq("localTutorPosition(%s)" % d(mode), L.tutor_position(mode))
for text, expected, extra in ((" metin ", 5, "kısa"), ("a\nb", None, ""), ("x", 0, "  "), ("Soru 3 ...", 12, "Türkçe cevapla")):
    eq("localExamPrompt(%s, %s, %s)" % (d(text), d(expected), d(extra)), L.exam_prompt(text, expected, extra))
SAMPLES = ["<think>uzun</think>\n**Soru 12:** B\n13) c\nSoru 12, D\nAçıklama: çünkü...\nQuestion 14 - (E)\n", "B", "Cevap: (d).", "SORU YOK",
           "Soru yok.\nSoru 2, A", "12 Bu soruda", "Soru 5: Ankara", "1-A\n2-b\n3 - C\n4.D\n5) E)", "  soru 7 , b  ", "**Soru 9**: C",
           "Yanıt: E", "answer: a", "Soru 3, F", "Soru 1, A\n\nSoru 1, B", "Soru 101, B\nSoru 1000, A", "Doğru cevap B şıkkıdır.",
           "SORU YOK\nSoru 4, C", "Soru 6 (B)", "Soru 8 – D", "", "<think>Soru 1, A</think>Soru 1, C"]
for raw in SAMPLES:
    for expected in (None, 7):
        eq("cleanLocalAnswers(%s, %s)" % (d(raw), d(expected)), L.clean_answers(raw, expected))
for o in ("A şıkkı", "(b)", "Doğru", "e) metin", "Ankara", "  c ", "", "Aşağı", "ışık", "Yanlış", "D şıkkı — gerekçe"):
    eq("optionKey(%s)" % d(o), L.option_key(o))
same, diffs = L.compare([(1, "A şıkkı"), (2, "B şıkkı"), (3, "Doğru")], [(1, "A"), (2, "C"), (3, "doğru")])
eq("compareAnswers(%s, %s).$1" % (d([(1, "A şıkkı"), (2, "B şıkkı"), (3, "Doğru")]), d([(1, "A"), (2, "C"), (3, "doğru")])), same)
eq("compareAnswers(%s, %s).$2" % (d([(1, "A şıkkı"), (2, "B şıkkı"), (3, "Doğru")]), d([(1, "A"), (2, "C"), (3, "doğru")])), diffs)
rng = random.Random(4)
for _ in range(30):
    cloud = [(rng.choice([None, 1, 2, 3, 4, 5]), rng.choice("ABCDEabcde")) for _ in range(rng.randint(0, 5))]
    local = [(rng.choice([None, 1, 2, 3, 4, 5, 6]), rng.choice("ABCDE")) for _ in range(rng.randint(0, 5))]
    same, diffs = L.compare(cloud, local)
    out.append("    { final (same, diffs) = compareAnswers(%s, %s); expect(same, %s); expect(diffs, %s); expect(localDifferenceNote(same, diffs), %s);"
               " expect(localDifferenceSpoken(diffs), %s); }"
               % (d(cloud), d(local), d(same), d(diffs), d(L.difference_note(same, diffs)), d(L.difference_spoken(diffs))))
eq("localDifferenceSpoken(%s)" % d([(i, "A", "B") for i in range(1, 7)]), L.difference_spoken([(i, "A", "B") for i in range(1, 7)]))
eq("localDifferenceNote(0, %s)" % d([(i, "A", "B") for i in range(1, 8)]), L.difference_note(0, [(i, "A", "B") for i in range(1, 8)]))
words = ["1. İki artı iki?", "A) 3", "B) 4", "1. iki  artı iki?", "IŞIK", "ışık", "  ", "C) beş", "Soru 2", "D) altı"]
for _ in range(12):
    frames = []
    for _ in range(rng.randint(0, 3)):
        frames.append([(rng.choice(words), round(rng.random(), 3), round(rng.choice([0.1, 0.104, 0.105, 0.2, 0.5, rng.random()]), 3),
                        0.9, 0.95) for _ in range(rng.randint(0, 5))])
    eq("ocrJoin(%s)" % d(frames), L.ocr_join(frames))
eq("ocrJoin(%s, limit: 12)" % d([[("abcdefgh", 0.1, 0.1, 1.0, 1.0), ("ijklmnop", 0.1, 0.2, 1.0, 1.0), ("qrs", 0.1, 0.3, 1.0, 1.0)]]),
   L.ocr_join([[("abcdefgh", 0.1, 0.1, 1.0, 1.0), ("ijklmnop", 0.1, 0.2, 1.0, 1.0), ("qrs", 0.1, 0.3, 1.0, 1.0)]], limit=12))

# uzun soru yazısı: bağlama göre parçalar, cevapların birleşmesi, sığmama hatası
for ctx in (2048, 4096, 8192, 600, 500, 0):
    eq("localBudget(%d)" % ctx, L.local_budget(ctx))
qtext = "\n".join("%d. Soru %d metni %s\nA) bir\nB) iki\nC) üç" % (n, n, "uzun söz " * rng.randint(5, 60)) for n in range(1, 9))
cases = [(qtext, 3096), (qtext, 1000), (qtext, 900), (qtext, 99999), ("  kısa  ", 3096), ("   ", 3096), ("", 10),
         ("x" * 50 + " " + "y" * 3000 + " " + "z" * 4000, 1000), ("ön söz\nSORU 1) a\nsoru 2. b\n 3 . c\n4 d\n12) e", 12),
         ("satır bir iki üç dört beş altı yedi sekiz dokuz on", 10), ("abc def\n\n\n1. q\n" + "w " * 30, 20)]
for _ in range(10):
    parts = []
    for _ in range(rng.randint(1, 30)):
        parts.append(rng.choice(["%d. soru" % rng.randint(1, 120), "A) seçenek", "metin " * rng.randint(1, 30), "", "Soru %d)" % rng.randint(1, 9),
                                 "x" * rng.randint(1, 80)]))
    cases.append(("\n".join(parts), rng.randint(20, 300)))
for text, budget in cases:
    eq("localChunks(%s, %d)" % (d(text), budget), L.local_chunks(text, budget))
for parts in (["Soru 1, A\nSoru 2, B", "SORU YOK", "Soru 2, C\nSoru 3, D"], ["SORU YOK", ""], ["", ""], [], ["  Soru 4, E  \nsoru 5, a"],
              ["Soru 10, B\nSoru 9, C", "Soru 10, A"]):
    eq("mergeLocalAnswers(%s)" % d(parts), L.merge_answers(parts))
for m in ("Generation failed (Exception: Tokenization failed or prompt too long)", "HTTP 400 the request exceeds the available context size",
          "bağlantı yok", "", "TOO LONG"):
    eq("localTooLong(%s)" % d(m), L.too_long(m))

print("// ÜRETİLMİŞ DOSYA: tools/yerel_uret.py <Windows klasörü> > test/yerel_test.dart")
print("// Beklenen değerleri Windows programı (sk/local_ai.py) üretir; elle değiştirmeyin.")
print("import 'package:egitim_asistani/rag/local_mode.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print()
print("void main() {")
print("  test(%s, () {" % d("yerel yapay zekanın kuralları (yer, istem, cevap temizleme, karşılaştırma, yazı birleştirme) Windows ile aynı"))
print("\n".join(out))
print("  });")
print("}")
