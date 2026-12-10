# -*- coding: utf-8 -*-
"""Yerel yapay zekanın güven ölçümü ("Yalnız emin olduklarını cevapla", "Yerel yapay zekayı sına") için özdeşlik sınaması:
Windows'taki sk/sure.py ne diyorsa telefondaki lib/rag/sure_vote.dart da aynısını demelidir.
Kullanım: python3 tools/emin_uret.py <Windows klasörü> > test/emin_test.dart"""
import json
import random
import sys

sys.path.insert(0, sys.argv[1])
import sk.sure as S     # noqa: E402


def d(v):
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, tuple):
        return "(%s)" % ", ".join(d(x) for x in v)
    if isinstance(v, list):
        return "[%s]" % ", ".join(d(x) for x in v)
    return json.dumps(v, ensure_ascii=False).replace("$", "\\$")


out = []


def eq(dart, value):
    out.append("    expect(%s, %s);" % (dart, d(value)))


for c in S.CHOICES:
    eq("sureChoiceLabel(%s)" % d(c), S.choice_label(c))
eq("sureChoices", list(S.CHOICES))
eq("sureDefault", S.DEFAULT)
for n in (2, 3, 4, 5):
    for runs in (1, 3, 5, 6):
        eq("voteOrders(%d, %d)" % (n, runs), S.vote_orders(n, runs))
eq("permutedText(' Hangisi? ', ['bir', 'iki ', 'üç', 'dört', 'beş'], [2, 3, 4, 0, 1])",
   S.permuted_text(" Hangisi? ", ["bir", "iki ", "üç", "dört", "beş"], [2, 3, 4, 0, 1]))
for order in ([0, 1, 2, 3, 4], [2, 3, 4, 0, 1], [4, 3, 2, 1, 0], [1, 2, 3, 0]):
    for letter in ("A", "B", "C", "D", "E", "F", None):
        eq("mapBack(%s, %s)" % (d(order), d(letter)), S.map_back(order, letter))
rng = random.Random(11)
for _ in range(60):
    letters = [rng.choice(["A", "B", "C", "D", "E", None, "B"]) for _ in range(rng.randint(1, 5))]
    v = S.tally(letters)
    out.append("    { final v = tally(%s); expect((v.top, v.agree, v.runs), %s); expect(sureNote(v), %s); expect(sureConfirmed(v), %s);"
               " expect(v.sure(3), %s); expect(v.sure(4), %s); }"
               % (d(letters), d((v[0], v[1], v[2])), d(S.sure_note(v)), d(S.sure_confirmed(v)), d(S.sure(v, 3)), d(S.sure(v, 4))))
for case in range(25):
    rows = []
    skill = rng.random()
    for _ in range(rng.randint(0, 40)):
        key = rng.choice("ABCDE")
        letters = [key if rng.random() < skill else rng.choice("ABCDE") for _ in range(5 if rng.random() < 0.9 else 3)]
        rows.append((letters, key))
    sc = S.scores(rows)
    rows_dart = "[%s]" % ", ".join("(%s, %s)" % (d(l), d(k)) for l, k in rows)
    out.append("    {")
    out.append("      final sc = sureScores(%s);" % rows_dart)
    out.append("      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], %s);"
               % ("[%s]" % ", ".join("(%s, %d, %d, %d)" % (d(c), t, a, k) for c, t, a, k in sc)))
    out.append("      expect([for (final s in sc) sureScoreLine(s)], %s);" % d([S.score_line(r) for r in sc]))
    out.append("      expect(recommendSure(sc), %s);" % d(S.recommend(sc)))
    out.append("    }")
for total, correct, sec in ((50, 31, 12.4), (0, 0, 0.0), (40, 27, 7.5), (7, 7, 30.49)):
    eq("plainScoreLine(%d, %d, %r)" % (total, correct, sec), S.plain_score_line(total, correct, sec))

print("// ÜRETİLMİŞ DOSYA: tools/emin_uret.py <Windows klasörü> > test/emin_test.dart")
print("// Beklenen değerleri Windows programı (sk/sure.py) üretir; elle değiştirmeyin.")
print("import 'package:egitim_asistani/rag/sure_vote.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print()
print("void main() {")
print("  test(%s, () {" % d("güven ölçümü (şık kaydırma, sayım, eşik önerisi) Windows ile aynı"))
print("\n".join(out))
print("  });")
print("}")
