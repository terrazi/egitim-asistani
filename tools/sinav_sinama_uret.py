# -*- coding: utf-8 -*-
"""Windows programının (Python) sınav kurallarını çalıştırıp sonuçlarını Dart sınamasına yazar: telefon kodu
aynı girdilere AYNI sonucu vermelidir (üç sürümde özdeş davranış).
Kullanım: python3 tools/sinav_sinama_uret.py <EgitimAsistanim_Windows klasörü> > test/sinav_esdeger_test.dart"""
import json, sys
sys.path.insert(0, sys.argv[1])
import sk.answers as A

def d(v):
    if v is None: return "null"
    if isinstance(v, bool): return "true" if v else "false"
    if isinstance(v, (int, float)): return repr(v)
    return json.dumps(v, ensure_ascii=False).replace("$", "\\$")

LINES = [
    "Soru 10, Ceyhan, -39", "Soru 4 - Denizli - 39", "Soru 4-Denizli-39", "Soru 9, Bursa, -x + 3", "Soru 3, -5", "Soru 3-5",
    "Soru 7, B, +, +, −", "Soru 12, E, – Örgütsel Davranış", "5. soru: Adana, Yönetim", "Soru 6, Edirne, Planlama", "Soru 8, Ankara",
    "**Soru 2**, C şıkkı, 1/2", "Soru no: 14, d, x", "3) A, Tazminat", "Soru 11, Erzurum.", "Bursa, Kâr", "SORU YOK", "Soru 21, A şıkkı, -1/3",
    "Soru 5, A, Yönetim || Aşağıdakilerden hangisi yönetimin || Planlama", "Soru 15 Ceyhan -39", "Soru 16, C,-39", "Soru 17, D, √2",
    "Soru 18, B, (x+1)", "Soru 19, A, a/b", "Soru 20, E, - ab", "soru 22 , b , metin , devam", "Soru 23; C; Hasar", "Soru 24: D: Prim",
]
print("// BU DOSYA ÜRETİLMİŞTİR (tools/sinav_sinama_uret.py); elle değiştirmeyin.")
print("// Beklenen değerler Windows programının (Python) aynı girdilere verdiği sonuçlardır.")
print("import 'package:egitim_asistani/sinav/exam_answers.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print()
print("void main() {")
print("  test('cevap satırları Windows programıyla aynı ayrıştırılır', () {")
for line in LINES:
    it = A.parse(line)
    print("    {")
    print("      final a = parseAnswer(%s);" % d(line))
    print("      expect([a.number, a.option, a.text, a.spoken, a.trace], [%s, %s, %s, %s, %s], reason: %s);" % (
        d(it["number"]), d(it["option"]), d(it["text"]), d(it["spoken"]), d(it["trace"]), d(line)))
    print("    }")
print("  });")
print()
MULTI = "Düşünüyorum...\n=== CEVAPLAR ===\nSoru 1, A, Bir\nSoru 2, B, İki\nSoru 1, C, Tekrar\nSORU YOK\n\nSoru 3, Denizli, Üç || kök || şık"
rows = A.parse_lines(MULTI.split("=== CEVAPLAR ===")[1])
print("  test('çok satırlı cevap: düşünme kısmı atılır, aynı numaranın ilki kalır', () {")
print("    final rows = parseAnswerLines(answersPart(%s));" % d(MULTI))
print("    expect([for (final r in rows) r.spoken], %s);" % d([r["spoken"] for r in rows]).replace('"', '"'))
print("    expect(isNoQuestion(%s), %s);" % (d("Görüntüde\nSoru yok."), d(A.is_no_question("Görüntüde\nSoru yok."))))
print("  });")
print()
PAIRS = [
    ("Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet"),
    ("Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "Asagidakilerden hangisi sigortanin temel ilkelerinden || Azami iyi niyet"),
    ("Aşağıdakilerden hangisi sigortanın temel ilkelerinden || Azami iyi niyet", "Reasüransın temel amacı aşağıdakilerden hangisidir || Riski paylaşmak"),
    ("Aşağıdakilerden hangisi doğrudur || Yalnız I", "Aşağıdakilerden hangisi doğrudur || I ve II"),
    ("Aşağıdakilerden hangisi doğrudur", "Aşağıdakilerden hangisi yanlıştır"),
    ("abc", "Aşağıdakilerden hangisi"), ("Bankaların pasif işlemleri arasında", "Bankaların pasif işlemleri arasında yer alan kalemler hangileridir || A"),
    ("x + 3 = 7 ise x kaçtır || 2", "x + 3 = 9 ise x kaçtır || 4"),
]
print("  test('soru izi karşılaştırması Windows programıyla aynı', () {")
for a, b in PAIRS:
    print("    expect(compareTraces(%s, %s), %s);" % (d(a), d(b), d(A.compare(a, b))))
for t in ["Çığ ŞÖ-Ü İIı 12 âî!", "Kâr payı: %5,5"]:
    print("    expect(normalized(%s), %s);" % (d(t), d(A.normalized(t))))
for a, b in [("abcdefgh", "abcdxfgh"), ("ab", "ab"), ("ab", "abc"), ("sigortaninilkeleri", "sigortailkeleri")]:
    r = A.likeness(a, b)
    print("    { final r = likeness(%s, %s); expect(r.$1, closeTo(%r, 1e-9)); expect(r.$2, closeTo(%r, 1e-9)); }" % (d(a), d(b), r[0], r[1]))
print("  });")
print()
T1, T2, T3 = PAIRS[0][0], PAIRS[2][1], "Enflasyonun tanımı aşağıdakilerden hangisidir || Fiyatlar genel düzeyinin"
SCEN = [
    (T1, "A şıkkı x", []),
    (T1, "B şıkkı y", [{"other": 0, "trace": T1, "answer": "A şıkkı x"}]),
    (T2, "B şıkkı y", [{"other": 0, "trace": T1, "answer": "A şıkkı x"}]),
    (T2, "C şıkkı z", [{"other": 0, "trace": T1, "answer": "A şıkkı x"}, {"other": 1, "trace": T2, "answer": "B şıkkı y"}]),
    (T3, "C şıkkı z", [{"other": 0, "trace": T1, "answer": "A şıkkı x"}, {"other": 1, "trace": T2, "answer": "B şıkkı y"}]),
    ("", "C şıkkı z", [{"other": 0, "trace": T1, "answer": "A şıkkı x"}]),
    (T3, "D şıkkı", [{"other": 0, "trace": T1, "answer": "A"}, {"other": 1, "trace": T2, "answer": "B"}, {"other": 2, "trace": "Faiz nedir sorusu || Bir", "answer": "C"},
                     {"other": 3, "trace": "Kur riski nedir sorusu || İki", "answer": "E"}]),
    (T2, "B şıkkı y", [{"other": 1, "trace": T2, "answer": "A şıkkı q"}]),
]
print("  test('aynı numaralı sorunun yeri (Başka Bölüm) Windows programıyla aynı', () {")
for trace, answer, known in SCEN:
    slot, rep = A.place(trace, answer, known)
    ks = ", ".join("KnownAnswer(%d, %s, %s)" % (k["other"], d(k["trace"]), d(k["answer"])) for k in known)
    print("    expect(placeAnswer(%s, %s, [%s]), (%d, %s));" % (d(trace), d(answer), ks, slot, d(rep)))
print("  });")
print()
print("  test('kullanıcı mesajları Windows programıyla kelimesi kelimesine aynı', () {")
labels = ["0,0–0,5 sn", "0,5–1,0 sn (bulanık kare)", "1,0–1,5 sn"]
print("    expect(pageText(7, 3, %s, extra: 'Kısa yaz'), %s);" % (d(labels).replace('"', "'"), d(A.page_text(7, 3, labels, "Kısa yaz"))))
print("    expect(pageText(1, 2, const []), %s);" % d(A.page_text(1, 2, [])))
print("    expect(captureText(4, 9), %s);" % d(A.capture_text(4, 9)))
print("    expect(captureText(1, 3, extra: ' Kısa yaz ', passage: 'Paragraf notu'), %s);" % d(A.capture_text(1, 3, " Kısa yaz ", "Paragraf notu")))
print("    expect(captureText(4, 9, video: true), %s);" % d(A.capture_text(4, 9, video=True)))
print("    expect(captureText(2, 5, extra: 'Not', passage: 'Paragraf', video: true), %s);" % d(A.capture_text(2, 5, "Not", "Paragraf", video=True)))
print("    expect(docText(5, name: 'deneme.pdf', extra: 'not', pages: (3, 4, 10)), %s);" % d(A.doc_text(5, "deneme.pdf", "not", (3, 4, 10))))
print("    expect(docText(null), %s);" % d(A.doc_text(None)))
print("  });")
print("}")
