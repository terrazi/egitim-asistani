# -*- coding: utf-8 -*-
"""Açıköğretim PDF düzeni ve mükerrer anahtarı için özdeşlik sınaması üretir: Windows programındaki kurallar (sk/qimport.py) telefondaki
karşılıklarıyla (lib/rag/question_import.dart) AYNI sonucu vermelidir. Sayfalar uydurmadır (gerçek sınav sorusu içermez).
Kullanım: python3 tools/aof_sinama_uret.py <Windows klasörü> > test/aof_duzeni_test.dart"""
import json, sys
sys.path.insert(0, sys.argv[1])
import sk.qimport as Q

def d(v):
    return json.dumps(v, ensure_ascii=False).replace("$", "\\$")

HEAD = "Anadolu Üniversitesi Açıköğretim Sistemi\n2026 - 2027 Öğretim Yılı\nGüz Dönemi Ara Sınavı\n"
BANK = {1: ("Gazelin ilk beytine ne ad verilir?", ["Makta", "Matla", "Taç beyit", "Mahlas", "Redif"]),
        2: ("Aşağıdaki beyitte hangi\nsanat vardır?", ["Teşbih", "Tezat", "Telmih", "Tevriye", "Kinaye"]),
        3: ("Su Kasidesi kimin eseridir?", ["Baki", "Nedim", "Fuzuli", "Nabi", "Nefi"]),
        4: ("I. Hece ölçüsü\nII. Aruz ölçüsü\nYukarıdakilerden hangileri divan şiirinde kullanılır?", ["Yalnız I", "Yalnız II", "I ve II", "Hiçbiri", "I VE II"])}

def body(no, which):
    stem, options = BANK[which]
    return stem + "\n%d.\n" % no + "".join("%s\n%s)\n" % (o, l) for o, l in zip(options, "ABCDE"))

def exam(group, order, key_lines, keep_last=False, junk=""):
    bodies = [body(no, which) for no, which in enumerate(order, 1)]
    first = HEAD + "DİVAN EDEBİYATI %s\n" % group + "".join(bodies[:2]) + "2026-2027 GÜZ ARA - %s\n1" % group
    rest = "".join(bodies[2:])
    if not keep_last:
        rest = rest.rsplit("E)\n", 1)[0]
    second = HEAD + junk + rest + "DİVAN EDEBİYATI\n%s Grubu Cevap Anahtarı\n%s\n2026-2027 GÜZ ARA - %s\n2" % (group, key_lines, group)
    return [first, second]

def flip(page):
    out, hold = [], []
    for line in page.split("\n"):
        if Q._T_NUMBER.match(line) or Q._T_OPTION.match(line):
            out += [line] + hold
            hold = []
        elif line in HEAD or line.startswith("DİVAN") or "Cevap Anahtarı" in line or line.startswith("2026-2027") or line in ("1 2 3", "B A C", "1", "2"):
            out += hold + [line]
            hold = []
        else:
            hold.append(line)
    return "\n".join(out + hold)

CASES = {
    "iki grup, numara ve harf sonda": exam("A", [1, 2, 3], "1 2 3\nB A C") + exam("B", [3, 1, 2], "1 2 3\nC B A"),
    "numara ve harf önde": [flip(p) for p in exam("A", [1, 2, 3], "1 2 3\nB A C", keep_last=True)],
    "anahtar bölünmüş, iptal edilen soru, araya giren satırlar": exam("C", [1, 2, 3, 4], "1 2 3 4\nB İ\nAnadolu Üniversitesi Açıköğretim Sistemi\nC\n3\nE"),
    "köke karışan sayfa başı satırları": exam("D", [2, 3, 1, 4], "1 2 3 4\nA C B C", keep_last=True,
                                                junk="2026-2027 GÜZ ARA - D\nBu soru iptal edilmiştir.\nA\nDönem Sonu Sınavı2025 - 2026 Güz Dönemi\nA\n"),
    "olağan düzen (bu düzen değil)": ["1. Soru kökü nedir?\nA) bir\nB) iki\nC) üç\nD) dört\nE) beş\nCevap: B"],
}
out = []
for name, pages in CASES.items():
    out.append("    // " + name)
    out.append("    expect(trailingLayout(%s), %s);" % (d(pages), d(Q.trailing_layout(pages))))
    got = [[q["no"], q["stem"], q["options"], q["answer"]] for q in Q.parse_trailing(pages)] if Q.trailing_layout(pages) else []
    if got:
        out.append("    expect(rows(parseTrailing(%s)), %s);" % (d(pages), d(got)))
KEYS = [("7. SU KASİDESİ  kimin eseridir\nA) Nedim\nB) Fuzûlî.", "B"), ("3. Su Kasidesi kimin eseridir?\nA) Fuzuli\nB) Baki", "A"),
        ("3. Su Kasidesi kimin eseridir?\nA) Fuzuli\nB) Baki", "b"), ("12) Çok satırlı\nkök: I. ve II.\nA) I ve II\nB) Yalnız I", "A"),
        ("Numarasız kök?\nA) x\nB) y", "E"), ("", "")]
for text, answer in KEYS:
    out.append("    expect(questionKey(%s, %s), %s);" % (d(text), d(answer), d(Q.question_key(text, answer))))
print("// BU DOSYA ÜRETİLMİŞTİR (tools/aof_sinama_uret.py); elle değiştirmeyin.")
print("import 'package:egitim_asistani/rag/question_import.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print()
print("List<List<Object>> rows(List<ImportedQuestion> qs) => [for (final q in qs) [q.no, q.stem, q.options, q.answer]];")
print()
print("void main() {")
print("  test('Açıköğretim PDF düzeni ve mükerrer anahtarı: Windows ile aynı sonuç (%d denetim)', () {" % len(out))
print("\n".join(out))
print("  });")
print("}")
