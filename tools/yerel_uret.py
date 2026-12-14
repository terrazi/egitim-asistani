# -*- coding: utf-8 -*-
"""Yerel yapay zekanın kuralları için özdeşlik sınaması: Windows'taki sk/local_ai.py ne diyorsa telefondaki lib/rag/local_mode.dart da
aynısını demelidir. Kullanım: python3 tools/yerel_uret.py <Windows klasörü> > test/yerel_test.dart"""
import json
import random
import sys

sys.path.insert(0, sys.argv[1])
import sk.local_ai as L     # noqa: E402
import sk.local_exam as LE  # noqa: E402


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

# iki sütunlu karede okuma sırası (önce sol sütun, sonra sağ; iki sütuna yayılan satır bölge sınırı)
cols = [("Sol 1", 0.05, 0.10, 0.45, 0.13), ("Sağ 1", 0.55, 0.10, 0.95, 0.13), ("Sol 2", 0.05, 0.15, 0.45, 0.18),
        ("Sağ 2", 0.55, 0.15, 0.95, 0.18), ("Sol 3", 0.05, 0.20, 0.40, 0.23), ("Sağ 3", 0.55, 0.20, 0.90, 0.23),
        ("BAŞLIK BOYUNCA", 0.05, 0.30, 0.95, 0.33), ("Sol 4", 0.05, 0.40, 0.45, 0.43), ("Sağ 4", 0.55, 0.40, 0.95, 0.43)]
one = [("Uzun satır bir", 0.05, 0.1, 0.95, 0.13), ("A) 4", 0.05, 0.15, 0.2, 0.18), ("B) 6", 0.05, 0.2, 0.2, 0.23),
       ("C) 7", 0.05, 0.25, 0.2, 0.28), ("Uzun iki", 0.05, 0.3, 0.9, 0.33), ("D) 9", 0.05, 0.35, 0.2, 0.38)]
eq("ocrJoin(%s)" % d([cols]), L.ocr_join([cols]))
eq("ocrJoin(%s)" % d([one]), L.ocr_join([one]))
eq("ocrJoin(%s)" % d([cols, one]), L.ocr_join([cols, one]))
for _ in range(14):
    frame = []
    for _ in range(rng.randint(0, 14)):
        x0 = round(rng.choice([0.02, 0.05, 0.1, 0.5, 0.52, 0.55, rng.random()]), 3)
        x1 = round(min(1.0, x0 + rng.choice([0.1, 0.3, 0.4, 0.45, 0.9, rng.random()])), 3)
        y0 = round(rng.random(), 3)
        frame.append((rng.choice(words + ["sağ %d" % rng.randint(1, 9), "sol %d" % rng.randint(1, 9)]), x0, y0, x1, round(y0 + 0.03, 3)))
    eq("ocrJoin(%s)" % d([frame]), L.ocr_join([frame]))

# yazıyı sorulara bölme (ortak parça, aralık satırı, yan yana şıklar, örtüşen kareler)
for line in ("1. - 3. soruları aşağıdaki parçaya göre cevaplayınız.", "1-3. sorular", "4 ve 5. soruyu", "Questions 31-34 refer to the passage.",
             "Answer questions 31 - 34 according to the text", "6'ncı ve 7'nci soruları", "1990-2000 yılları arasında",
             "1. Bu parçada asıl anlatılmak istenen nedir?", "3-20. sorular", "", "5 - 4. sorular",
             "1 ile 3 arasındaki soruları bu metne göre cevaplayınız", "1 ve 3 arası soruları bu metne göre cevaplayınız",
             "1-3 numaralı soruları", "5. ve 8. sorular arasını", "Answer questions 31 through 34", "For questions 4-6, refer to the text",
             "12. Bu parçada 3-4 kişinin sorusu", "Bu parçada 3-4 kişinin sorusu var", "Aşağıdaki parçaya göre 11.-14. soruları cevaplayınız",
             "(1-3. sorular)", "1990-2000 yılları arasında soru"):
    eq("groupRange(%s)" % d(line), LE.group_range(line))
sys.path.insert(0, __import__("os").path.dirname(__import__("os").path.abspath(__file__)))
from yerel_ornekleri import ORNEKLER, KARELER, KARE_TAKIMLARI  # noqa: E402
texts = list(ORNEKLER.values())
for frames in ([KARELER["tam"]], [KARELER["sol"]], [KARELER["sag"]], [KARELER["ust"]], [KARELER["sol"], KARELER["sag"]],
               [KARELER["egik_0"]], [KARELER["egik_1"]], [KARELER["egik_11"]], [KARELER["ust"], KARELER["tam"]]):
    joined = L.ocr_join(frames)
    eq("ocrJoin(%s)" % d(frames), joined)
    texts.append(joined)
# iki sayfa yan yana (dört sütun; sol sayfanın başlığı iki sütununa yayılır), satırlar yukarıdan aşağı karışık sırada
spread = [("SOL SAYFA BAŞLIĞI", 0.03, 0.02, 0.47, 0.035)]
for row in range(12):
    for col, x in enumerate((0.03, 0.27, 0.53, 0.77)):
        spread.append(("s%d satır %d %s" % (col + 1, row + 1, "abcdefghij"[row % 10] * (3 + row % 4)), x, round(0.05 + row * 0.07, 3),
                       x + 0.2, round(0.07 + row * 0.07, 3)))
for fs in ([spread], [spread[::-1]], [sorted(spread, key=lambda l: (l[2], -l[1]))]):
    eq("ocrJoin(%s)" % d(fs), L.ocr_join(fs))
# kareler arası oylama: aynı görüşün bozulmuş ikinci/üçüncü okunuşları (harf karışması, eksik satır)
LE._LM = None
for t in ("Bu parçada asıl anlatılmak istenen aşağıdakilerden hangisidir?", "Bu parçad asıl anlatılrnak istenen aşağıdakiIerden hangisidir?",
          "sloga | DOE >4 Sas", "According to the passage, which is true?", "Accordinq to the passaqe, whlch is true?", "", "ab", "12,5 TL"):
    eq("textQuality(%s)" % d(t), LE.text_quality(t))
    eq("qnorm(%s)" % d(t), LE.qnorm(t))
LE._VOCAB = None
for t in ("Bu parçad asıl anlatılrnak istenen aşağıdakiIerden hangisidir?", "Accordinq to the passaqe, whlch of the fol1owing is true?",
          "Ali ile Veli okula gitti.", "TÜRKİYE ve ABD", "Göçmenlerin kimliklerini koruma çabası", "12345 ve 3x", "İstanbuI'da",
          "hangisidır", "Iştah", "kitap1ar", ""):
    eq("fixLine(%s)" % d(t), LE.fix_line(t))
for w in ("anlatılrnak", "whlch", "Accordinq", "abcd", "ABCD", "1234", "fol1owing", "Hangisidır"):
    eq("fixWord(%s)" % d(w), LE.fix_word(w))
vrng = random.Random(7)


def bozuk(frame, k):
    out = []
    for (t, a, b, c, e) in frame:
        r = vrng.random()
        if r < 0.12:
            continue
        if r < 0.45:
            for x, y in (("l", "1"), ("m", "rn"), ("ı", "i"), ("a", "ä"), ("e", "c"), ("ş", "s")):
                if x in t and vrng.random() < 0.5:
                    t = t.replace(x, y, 1)
        out.append((t, a, b, c, e))
    return out


for frames in list(KARE_TAKIMLARI.values()):
    frames = [[tuple(l) for l in f] for f in frames]
    same = [frames[0]] + [bozuk(frames[0], k) for k in range(2)]
    for fs in (same, same[::-1], frames + [bozuk(f, 1) for f in frames]):
        joined = L.ocr_join(fs, per_frame=True)
        eq("ocrJoin(%s, perFrame: true)" % d(fs), joined)
        texts.append(joined)
for frames in KARE_TAKIMLARI.values():
    frames = [[tuple(l) for l in f] for f in frames]
    for fs in (frames, frames[::-1], frames[:1]):
        joined = L.ocr_join(fs)
        eq("ocrJoin(%s)" % d(fs), joined)
    texts.append(L.ocr_join(frames))
pieces = ["1. - 3. soruları aşağıdaki parçaya göre cevaplayınız.", "Uzun bir parça metni " * 8, "12. Bu parçaya göre hangisi doğrudur?",
          "A) bir", "B) iki", "C) üç", "D) dört", "E) beş", "A) x B) y", "C) z D) w E) v", "7. Kök? A) a B) b C) c", "ikinci satır",
          "Hangisi?", "19. yüzyılda", "Questions 4-5 refer to the text.", "4. According to the passage ----.", "(A) parantezli", "b) küçük",
          "Cc) bozuk C", "©) 7", "©7", "8) bozuk B", "0) bozuk D", "€) bozuk E", "A4", "A] köşeli", "B} süslü", "Hangisidir?",
          "1 ile 3 arasındaki soruları bu metne göre cevaplayınız", "ABD'nin başkenti hangisidir?", "Ö) d",
          "SE A) meticulous B) sporadic", "6) negligent D) superficial", "i E) reluctant", "7 B) was destroyed", "_ A) Sözlük",
          "'B) Şiir", "GC) would not have", "A) 44 B) 40 c) 48 p) 36 E) 52", "Cc) 89 D) 97", "£) Türkmen", "&) 83", "C, 48", "C5",
          "E 32", "8.3", "8. the level of income", "A6", "MI B) Il", "Answer guestions 38-41 according", "to the passage below.",
          "göre cevaplayınız.", "passage below,", "38. - 39. soruları", "aşağıdaki parçaya göre cevaplayınız.",
          "Göç uzun bir parçadır ve çok satır sürer " * 6, "an aşağıdakilerin hangisi çıkarılabilir?", "kurallarına bağlı değildir.",
          "The passage mainly discusses ----.", "The Athenians preferred selection by lot ----.", "46) The idea of commerce held that"]
# noktasız soru numaraları ("30" satırı, "30 Aşağıdaki", "Soru 30", "30:", "30-"); tablo sayıları ve küçük harfle süren
# satırlar numara sayılmaz; noktalı numaralarla sıra tutmayan noktasız numara okunamamış sayılır
_kok = "Aşağıdaki cümlelerin hangisinde yazım yanlışı vardır?\nA) bir\nB) iki\nC) üç\nD) dört\nE) beş"
texts += ["30\n" + _kok, "30 " + _kok, "Soru 30\n" + _kok, "30: " + _kok, "30- " + _kok, "30\n" + _kok + "\n31\n" + _kok,
          "30\n" + _kok + "\n31. " + _kok, "5\n" + _kok + "\n31. " + _kok, "30. " + _kok + "\n97\nDiğer sayfaya geçiniz.",
          "Tabloya göre hangisi doğrudur?\n12\n15\n18\nA) 12\nB) 15\nC) 18\nD) 21\nE) 24",
          "Bir babanın yaşı oğlunun yaşının 4 katıdır.\n6\nyıl sonra 3 katı olacaktır. Babanın yaşı kaçtır?\nA) 12\nB) 15\nC) 18\nD) 21\nE) 24",
          "5 - 3 = x ise\nx kaçtır?\nA) 1\nB) 2\nC) 3\nD) 4\nE) 5", "30 - The passage mainly focuses on ---.\nA) a\nB) b\nC) c\nD) d\nE) e",
          "30-32. soruları aşağıdaki parçaya göre cevaplayınız.\nUzun bir parça metni burada yer alıyor ve devam ediyor.\n"
          "35 Parçada asıl anlatılmak istenen nedir?\nA) a\nB) b\nC) c\nD) d\nE) e",
          "“30” \n" + _kok, "30\n“Aşağıdaki” cümlelerden hangisi?\nA) a\nB) b\nC) c\nD) d\nE) e"]
# karelerden birinde numara kadraj dışında: soru "sıradaki soru" diye ikinci kez çıkmaz, aynı sorunun oylamasına katılır;
# sıradaki soru yazıdaki sırayla tutmuyorsa (eski sınavdan kalmış) yazıdaki sıra geçerlidir
_F = "\f"
texts += ["30. " + _kok + _F + _kok + _F + "30. " + _kok,
          "29. Önceki soru nedir?\nA) a\nB) b\nC) c\nD) d\nE) e\n30. " + _kok + _F + _kok,
          "30. " + _kok + _F + "31. Başka bir soru burada yer alıyor mu?\nA) x\nB) y\nC) z\nD) t\nE) w",
          _kok + _F + _kok, _kok + "\n31. Başka bir soru burada yer alıyor mu?\nA) x\nB) y\nC) z\nD) t\nE) w",
          _kok + "\n7. Başka bir soru burada yer alıyor mu?\nA) x\nB) y\nC) z\nD) t\nE) w"]
for _ in range(40):
    texts.append("\n".join(rng.choice(pieces) for _ in range(rng.randint(1, 25))))
for i, t in enumerate(texts):
    for expected in (None, 5):
        out.append("    expect(splitExam(%s, %s).map((q) => [q.$1, q.$2, q.$3, [for (final o in q.$4) [o.$1, o.$2]]]).toList(), %s);"
                   % (d(t), d(expected), d([[n, p, st, [[l, o] for l, o in opts]] for n, p, st, opts in LE.split_exam(t, expected)])))
    eq("splitQuestions(%s).map((q) => q.$2).toList()" % d(t), [b for _, b, _ in LE.split_questions(t)])

# önceden verilmiş ortak paragrafın başı (sorunun kare yazısının önüne eklenir)
for nums, ptext in (([3, 4, 5], ""), ([5, 3], "Uzun parça yazısı. İkinci cümle."), ([7], "Tek soruya parça."), ([], ""), ([1, 20], "x"),
                    ([2, 2, 3], "  boşluklu  ")):
    eq("localPassageHead(%s, %s)" % (d(nums), d(ptext)), LE.passage_head(nums, ptext))
    eq("splitExam(localPassageHead(%s, %s) + '\\n4. Bu parçaya göre hangisi doğrudur?\\nA) a B) b C) c D) d E) e').map((q) => q.$2).toList()"
       % (d(nums), d(ptext)), [q[1] for q in LE.split_exam(LE.passage_head(nums, ptext) + "\n4. Bu parçaya göre hangisi doğrudur?\nA) a B) b C) c D) d E) e")])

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
print("import 'dart:io';")
print()
print("import 'package:egitim_asistani/rag/local_mode.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print()
print("void main() {")
print("  test(%s, () {" % d("yerel yapay zekanın kuralları (yer, istem, cevap temizleme, karşılaştırma, yazı birleştirme) Windows ile aynı"))
print("    setQualityTable(File('tools/egitim/harf3.json').readAsStringSync());")
print("    setVocabulary(File('tools/egitim/sozcukler.json').readAsStringSync());")
print("\n".join(out))
print("  });")
print("}")
