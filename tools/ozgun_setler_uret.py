#!/usr/bin/env python3
"""Özgün soru setleri (hiçbiri çıkmış sınav sorusu değildir): Eğitim bölümünün programla gelen havuzuna eklenir.

* ALES Sayısal: tools/ornek_bankasi.py kalıplarından üretilir; doğru cevap kodla hesaplanır, çeldiriciler sayıya yakın değerlerdir.
* Elle yazılan setler (ALES Sözel, YDS, YÖKDİL Sosyal): tools/ozgun_*.py dosyalarındaki SORULAR listelerinden alınır.

(Kullanıcının kendi gönderdiği dosyalardan hazırlanan setler ayrı dosyadadır: tools/kisisel_setler_yaz.py -> kisisel_sorular.jsonl.)
Çıktı: assets/quiz/sorular.jsonl ve (verilirse) Windows programının sk/data/sorular.jsonl dosyası. Ders adı "(özgün)" ile biten
eski satırlar silinip yeniden yazılır; öteki satırlara dokunulmaz.
Kullanım: python3 tools/ozgun_setler_uret.py [Windows klasörü]"""
import glob
import importlib.util
import json
import random
import re
import sys
from fractions import Fraction
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MARK = "(özgün)"


def load(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def number(text):
    """"50", "3/4", "2,5", "49π" -> (Fraction, birim) ; çözülemezse None."""
    t = text.strip().replace("−", "-")
    m = re.fullmatch(r"(-?\d+)\s*/\s*(\d+)(π?)", t)
    if m and int(m.group(2)):
        return Fraction(int(m.group(1)), int(m.group(2))), m.group(3)
    m = re.fullmatch(r"(-?\d+(?:,\d+)?)(π?)", t)
    if m:
        return Fraction(m.group(1).replace(",", ".")), m.group(2)
    if t == "π":
        return Fraction(1), "π"
    return None


def show(value, unit):
    if value.denominator == 1:
        body = str(value.numerator)
    elif value.denominator in (2, 4, 5, 10, 20, 25, 50, 100) and unit == "" and abs(value) < 1000 and "/" not in unit:
        body = ("%.2f" % float(value)).rstrip("0").rstrip(".").replace(".", ",") if value.denominator in (2, 4, 5, 10, 20) else "%d/%d" % (value.numerator, value.denominator)
    else:
        body = "%d/%d" % (value.numerator, value.denominator)
    if unit == "π":
        return "π" if body == "1" else body + "π"
    return body


def options_for(answer, rng, as_fraction):
    """Doğru cevap + dört çeldirici, küçükten büyüğe. Dönüş: (şıklar, doğru harf) ya da None."""
    parsed = number(answer)
    if parsed is None:
        return None
    value, unit = parsed
    pool = set()
    if value.denominator == 1:
        v = value.numerator
        step = 1 if abs(v) < 30 else (5 if abs(v) < 200 else 10)
        for d in (-4, -3, -2, -1, 1, 2, 3, 4):
            pool.add(Fraction(v + d * step))
        pool.update({Fraction(v * 2), Fraction(v + 10), Fraction(v - 10)})
        if v % 2 == 0:
            pool.add(Fraction(v // 2))
        if v >= 0:
            pool = {p for p in pool if p >= 0}
    else:
        n, d = value.numerator, value.denominator
        for a, b in ((n + 1, d), (n - 1, d), (n, d + 1), (n, d - 1), (d, n), (n + 1, d + 1), (n + 2, d), (2 * n, d + n), (n, d + 2), (n, 2 * d),
                     (n + 1, d + 2), (n - 1, d + 1), (n + 2, d + 1), (n, d + 3)):
            if b > 0 and a != 0:
                pool.add(Fraction(a, b))
        if value > 0:
            pool = {p for p in pool if p > 0}
        if 0 < value < 1:
            pool = {p for p in pool if 0 < p < 1}       # olasılık / oran: çeldiriciler de 0 ile 1 arasında
    pool.discard(value)
    lower, higher = sorted(p for p in pool if p < value), sorted(p for p in pool if p > value)
    # Doğru şıkkın yeri önce seçilir (A–E eşit olasılıkla); o kadar küçük, kalanı kadar büyük çeldirici alınır
    places = [k for k in range(5) if k <= len(lower) and 4 - k <= len(higher)]
    if not places:
        return None
    place = rng.choice(places)
    chosen = sorted(rng.sample(lower, place) + rng.sample(higher, 4 - place) + [value])

    def text(x):
        if as_fraction and x.denominator != 1:
            return ("%d/%d" % (x.numerator, x.denominator)) + unit
        return show(x, unit)
    texts = [text(x) for x in chosen]
    if len(set(texts)) < 5:
        return None
    return texts, "ABCDE"[chosen.index(value)]


def ales_sayisal(per_template=80, seed=7):
    ob = load(ROOT / "tools" / "ornek_bankasi.py", "ornek_bankasi")
    ob.items.clear()
    for name in ("gen_math", "gen_percent", "gen_rates", "gen_counting", "gen_number", "gen_operation", "gen_geometry"):
        getattr(ob, name)(per_template)
    rng = random.Random(seed)
    out, seen = [], set()
    for it in ob.items:
        question = it["soru"].strip()
        if question in seen or "\nA)" in question:
            continue
        m = re.search(r"SONUÇ:\s*(.+)$", it["cozum"].strip())
        if not m:
            continue
        answer = m.group(1).strip()
        made = options_for(answer, rng, "/" in answer)
        if made is None:
            continue
        seen.add(question)
        out.append((question, made[0], made[1]))
    rng.shuffle(out)
    return out


def lines_for(course, questions):
    out = []
    for i, (stem, options, answer) in enumerate(questions, 1):
        text = "%d. %s\n%s" % (i, stem, "\n".join("%s) %s" % (l, o) for l, o in zip("ABCDE", options)))
        out.append(json.dumps({"course": course, "sinav": "", "answer": answer, "text": text}, ensure_ascii=False))
    return out


def main():
    sets = {"ALES Sayısal " + MARK: ales_sayisal()}
    mix = random.Random(11)
    # Elle yazılan çözümlü örnekler (tools/ek_ornekler_N.py) Eğitim bölümünde de soru olur. İngilizce sette yalnız sosyal bilimler konulu
    # partiler (2 ve sonrası) yer alır; 1. partideki genel konulu İngilizce sorular yalnız örnek bankasındadır.
    for path in sorted(glob.glob(str(ROOT / "tools" / "ek_ornekler_[0-9]*.py"))):
        mod, first = load(path, Path(path).stem), Path(path).stem.endswith("_1")
        for e in mod.E:
            if e["tur"].startswith("en"):
                if first:
                    continue
                course = "YDS - YÖKDİL Sosyal Bilimler"
            elif e["tur"].startswith("tr"):
                course = "ALES Sözel"
            else:
                course = "Türk Dili ve Edebiyatı"
            lines = e["soru"].split("\n")
            start = next(i for i, l in enumerate(lines) if l.startswith("A) "))
            options = [l[3:] for l in lines[start:start + 5]]
            answer = re.search(r"(Cevap|Answer): ([A-E])\) ", e["cozum"]).group(2)
            # Şıkların sırası karıştırılır (doğru cevap hep aynı harfte durmasın); "I, II, III…" gibi sıralı şıklara dokunulmaz
            if sum(1 for o in options if re.fullmatch(r"[IVX]+", o)) < 4:
                correct = options["ABCDE".index(answer)]
                mix.shuffle(options)
                answer = "ABCDE"[options.index(correct)]
            sets.setdefault(course + " " + MARK, []).append(("\n".join(lines[:start]), options, answer))
    fresh = []
    for course, questions in sets.items():
        for stem, options, answer in questions:
            assert len(options) == 5 and answer in "ABCDE" and len(set(options)) == 5, (course, stem)
        fresh += lines_for(course, questions)
        print("%s: %d soru" % (course, len(questions)))
    targets = [ROOT / "assets" / "quiz" / "sorular.jsonl"] + [Path(p) / "sk" / "data" / "sorular.jsonl" for p in sys.argv[1:]]
    for target in targets:
        kept = [l for l in target.read_text(encoding="utf-8").splitlines() if l.strip() and not json.loads(l)["course"].endswith(MARK)]
        target.write_text("\n".join(kept + fresh) + "\n", encoding="utf-8")
        print("%s: %d satır (%d özgün)" % (target, len(kept) + len(fresh), len(fresh)))


if __name__ == "__main__":
    main()
