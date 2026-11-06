#!/usr/bin/env python3
"""Kaggle eğitimi için soru-çözüm verisi (telifsiz; sayısal ve mantıkta programla doğrulanmış).

Örnek bankasının üreteçleri (tools/ornek_bankasi.py) farklı tohumlarla çok sayıda
çalıştırılır; her soruya şıklar eklenir. Hedef cevap (modelin yazması gereken
satırlar) Dart tarafında, uygulamadaki biçim kurallarıyla oluşturulur
(deneme/egitim_istem_test.dart), böylece eğitim örneği uygulamadaki istemle birebir olur.

Ölçüm setlerine (deneme/sinav*) çok benzeyen sorular atılır; ölçüm şişmesin.

    python3 tools/egitim_verisi.py --sayisal 3000 --mantik 900 --cikti egitim/sorular.jsonl

Çıktı (JSONL): tur, soru (şıklı), cevap (harf), sonuc, gerekceler {harf: gerekçe},
bilinmeyen / denklem / istenen (sayısalda), dusunce (modelin kısa düşüncesi).
"""
from __future__ import annotations

import argparse
import json
import random
import re
import sys
from collections import Counter
from fractions import Fraction as F
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ornek_bankasi as ob  # noqa: E402

LETTERS = "ABCDE"
MATH_GENS = [ob.gen_math, ob.gen_percent, ob.gen_rates, ob.gen_counting, ob.gen_number, ob.gen_operation, ob.gen_geometry]


# ------------------------------------------------------------ şıklar
def _num(disp: str):
    """Görünen sonuç → (tür, değer): 'int' | 'frac' | 'dec'."""
    if re.fullmatch(r"-?\d+", disp):
        return "int", F(int(disp))
    if re.fullmatch(r"-?\d+/\d+", disp):
        return "frac", F(disp)
    if re.fullmatch(r"-?\d+,\d+", disp):
        return "dec", F(disp.replace(",", "."))
    if re.fullmatch(r"\d+π", disp):
        return "pi", F(int(disp[:-1]))
    return None, None


def _show(kind: str, v: F) -> str:
    if kind == "int":
        return str(int(v))
    if kind == "pi":
        return f"{int(v)}π"
    if kind == "frac":
        return str(v.numerator) if v.denominator == 1 else f"{v.numerator}/{v.denominator}"
    s = f"{float(v):.2f}".rstrip("0").rstrip(".")
    return s.replace(".", ",")


def math_options(disp: str):
    kind, v = _num(disp)
    if kind is None:
        return None
    if kind in ("int", "pi"):
        n = int(v)
        step = max(1, round(abs(n) * random.choice([0.1, 0.15, 0.2, 0.25])))
        cands = [n + step, n - step, n + 2 * step, n - 2 * step, n * 2, n + 3 * step, (n // 2 if n > 3 else n + 4 * step)]
        cands = [F(c) for c in cands]
    elif kind == "frac":
        d = v.denominator
        cands = [v + F(1, d), v - F(1, d), v * 2, v / 2, F(v.numerator + 1, d + 1), v + F(2, d), 1 - v if 0 < v < 1 else v + 1]
    else:
        cands = [v * F(4, 5), v * F(5, 4), v + 1, v - 1, v * F(3, 2), v * F(2, 3), v + 2]
    out, seen = [], {_show(kind, v)}
    for c in cands:
        if (v > 0 and c <= 0) or abs(float(c) - float(v)) <= 0.011 * max(1.0, abs(float(v))):
            continue
        s = _show(kind, c)
        if s in seen:
            continue
        seen.add(s)
        out.append(s)
    if len(out) < 4:
        return None
    opts = random.sample(out, 4) + [disp]
    # Sınavlardaki gibi küçükten büyüğe sıralı şıklar
    opts.sort(key=lambda s: float(_num(s)[1]))
    return opts


def with_options(text: str, opts: list[str]) -> str:
    return text.rstrip() + "\n" + "\n".join(f"{LETTERS[i]}) {o}" for i, o in enumerate(opts))


# ------------------------------------------------------------ sayısal
def math_record(it: dict):
    m = re.search(r"BİLİNMEYEN: x = (.+)\nDENKLEM: (.+)\nİSTENEN: (.+)\nSONUÇ: (.+)", it["cozum"])
    if not m:
        return None
    bil, den, ist, disp = (g.strip() for g in m.groups())
    opts = math_options(disp)
    if not opts:
        return None
    letter = LETTERS[opts.index(disp)]
    think = (f"Bilinmeyen: x = {bil}. Soruyu tek denkleme çeviriyorum: {den}. "
             f"Sorulan değer x cinsinden {ist}. Hesaplayınca {disp} çıkıyor; şıklarda {letter}) {disp} var.")
    return {"tur": it["tur"], "alan": "matematik", "soru": with_options(it["soru"], opts), "cevap": letter, "sonuc": disp,
            "bilinmeyen": bil, "denklem": den, "istenen": ist, "gerekceler": {}, "dusunce": think}


# ------------------------------------------------------------ sözel mantık
def logic_record(it: dict):
    cz = it["cozum"]
    m = re.search(r"tek (yerleşim|eşleşme): (.+?)\. Cevap: (.+?)\.\)", cz)
    if not m:
        return None
    kind, table, answer = m.group(1), m.group(2), m.group(3).strip()
    conds = [c.strip() for c in re.findall(r"^KOŞUL: (.+)$", cz, re.M)]
    asked = re.search(r"^SORU: (.+)$", cz, re.M).group(1).strip()
    people = [p.strip() for p in re.search(r"^KİŞİLER: (.+)$", cz, re.M).group(1).split(",")]
    values = re.search(r"^DEĞERLER: (.+)$", cz, re.M).group(1).strip()
    if kind == "yerleşim":
        pos = {}
        for part in table.split(","):
            k, name = part.strip().split(" ", 1)
            pos[name.strip()] = int(k)
        if re.fullmatch(r"\d+", asked):  # "k. sırada kim?" → şıklar kişiler
            opts = list(people)
            random.shuffle(opts)

            def why(o):
                return (f"Tek yerleşimde {o} {asked}. sırada; bu kesin." if o == answer
                        else f"Tek yerleşimde {o} {pos[o]}. sırada, {asked}. sırada değil.")
        else:  # "X kaçıncı sırada?" → şıklar sıra numaraları
            n = len(people)
            opts = [str(k) for k in range(1, n + 1)]

            def why(o):
                return (f"Tek yerleşimde {asked} {o}. sırada; bu kesin." if o == answer
                        else f"{asked} {o}. sırada olursa koşullardan biri bozulur.")
    else:  # eşleştirme
        opts = [v.strip() for v in values.split(",")]
        random.shuffle(opts)

        def why(o):
            return (f"Tek eşleşmede {asked} {o} ile; bu kesin." if o == answer
                    else f"{asked} {o} ile eşleşirse koşullardan biri bozulur.")
    if answer not in opts:
        return None
    letter = LETTERS[opts.index(answer)]
    reasons = {LETTERS[i]: why(o)[:140] for i, o in enumerate(opts)}
    think = (f"Koşulları yazıyorum: {'; '.join(conds)}. Bütün olasılıkları deneyince tek {kind} kalıyor: {table}. "
             f"Buna göre cevap {answer}.")
    return {"tur": "logic", "alan": "mantik", "soru": with_options(it["soru"], opts), "cevap": letter, "sonuc": answer,
            "gerekceler": reasons, "dusunce": think}


# ------------------------------------------------------------ İngilizce ve Türkçe (elle yazılmış, tekrar için)
NEG = re.compile(r"\b(NOT|EXCEPT|LEAST)\b|değildir|yoktur|çıkarılamaz|söylenemez|değinilmemiştir")


def curated_record(it: dict):
    if NEG.search(it["soru"]) or re.search(r"^\s*(I|II|III)\.\s", it["soru"], re.M):
        return None
    opts = re.findall(r"^([A-E])\) (.+)$", it["soru"], re.M)
    if len(opts) < 2:
        return None
    m = re.search(r"(?:Answer|Cevap): ([A-E])\)", it["cozum"])
    if not m:
        return None
    letter = m.group(1)
    english = it["tur"].startswith("en")
    expl = re.sub(r"^(Thinking|Düşünme):\s*", "", it["cozum"]).split("Answer:")[0].split("Cevap:")[0]
    expl = re.sub(r"\s+", " ", expl).replace("|", "/").strip()
    reasons = {}
    for lab, _ in opts:
        if lab == letter:
            r = expl if len(expl) <= 140 else expl[:137].rsplit(" ", 1)[0] + "..."
        else:
            r = ("does not give the meaning or structure the sentence needs" if english
                 else "parçadaki yargıyı karşılamıyor ya da parçada dayanağı yok")
        reasons[lab] = r if len(r) >= 16 else (r + " — fits the context" if english else r + " — bağlama uyuyor")
    return {"tur": it["tur"], "alan": "ingilizce" if english else "paragraf", "soru": it["soru"], "cevap": letter,
            "sonuc": "", "gerekceler": reasons, "dusunce": ""}


# ------------------------------------------------------------
def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sayisal", type=int, default=3000)
    ap.add_argument("--mantik", type=int, default=900)
    ap.add_argument("--tohum", type=int, default=2026)
    ap.add_argument("--cikti", default="egitim/sorular.jsonl")
    ap.add_argument("--ek", nargs="*", default=[], help="uygulamadan dışa aktarılan eğitim verisi (egitim-verisi-*.jsonl)")
    args = ap.parse_args()
    random.seed(args.tohum)

    tests = []
    for f in sorted((ob.ROOT / "deneme").glob("sinav*/sorular.jsonl")):
        for line in f.read_text(encoding="utf-8").splitlines():
            if line.strip():
                tests.append(ob.stems(json.loads(line)["soru"].split("\nA)")[0]))

    def near_test(text: str) -> bool:
        s = ob.stems(text.split("\nA)")[0])
        return max((len(s & t) / len(s | t) for t in tests if s | t), default=0) >= 0.45

    seen: set[str] = set()
    out: list[dict] = []
    dropped = Counter()

    def take(rec):
        if rec is None:
            dropped["biçim"] += 1
            return False
        key = rec["soru"].split("\nA)")[0]
        if key in seen:
            dropped["tekrar"] += 1
            return False
        if near_test(rec["soru"]):
            dropped["ölçüme benzer"] += 1
            return False
        seen.add(key)
        out.append(rec)
        return True

    # Sayısal: her turda bütün üreteçler, çok sayıda rastgele sayıyla.
    n_math = 0
    rounds = 0
    while n_math < args.sayisal and rounds < 400:
        rounds += 1
        ob.items.clear()
        for g in MATH_GENS:
            try:
                g(12)
            except (AssertionError, ZeroDivisionError, ValueError):
                pass
        if rounds == 1:
            ob.gen_formulas()
        for it in ob.items:
            if n_math < args.sayisal and take(math_record(it)):
                n_math += 1
    # Sözel mantık: sıralama, kurallı sıralama (yan yana, aralarında k kişi, ise) ve eşleştirme.
    n_logic = 0
    rounds = 0
    while n_logic < args.mantik and rounds < 200:
        rounds += 1
        ob.items.clear()
        ob.gen_logic(20)
        ob.gen_logic_rules(20)
        ob.gen_matching(10)
        for it in ob.items:
            if n_logic < args.mantik and take(logic_record(it)):
                n_logic += 1
    # Elle yazılmış İngilizce ve Türkçe örnekler (biçimi unutmasın diye).
    ob.items.clear()
    ob.english_and_turkish()
    n_cur = sum(take(curated_record(it)) for it in list(ob.items))

    # Uygulamadan dışa aktarılan öğrenilenler: onaylanan/düzeltilen çözümler, çevrimiçi model ile
    # aynı bulunan cevaplar, Hata defteri. Yalnızca harfli (şıklı) sorular kullanılır.
    n_user = 0
    for path in args.ek:
        for line in Path(path).read_text(encoding="utf-8").splitlines():
            try:
                d = json.loads(line)
            except ValueError:
                continue
            soru, cevap = str(d.get("soru", "")), str(d.get("cevap", "")).strip().upper()
            opts = dict(re.findall(r"^([A-E])\) (.+)$", soru, re.M))
            if cevap not in opts or len(opts) < 2:
                continue
            why = re.sub(r"\s+", " ", str(d.get("gerekce", "")).replace("|", "/")).strip()
            reasons = {}
            for lab in opts:
                r = (why[:137] + "...") if lab == cevap and len(why) > 140 else (why if lab == cevap else "")
                if len(r) < 16:
                    r = "doğru cevap bu seçenek" + (": " + r if r else "") if lab == cevap else "soruda istenen cevap bu seçenek değil"
                reasons[lab] = r[:140]
            rec = {"tur": d.get("tur") or "kullanici", "alan": "?", "soru": soru, "cevap": cevap, "sonuc": opts[cevap][:60],
                   "gerekceler": reasons, "dusunce": why}
            if take(rec):
                n_user += 1
    if n_user:
        print(f"Uygulamadan gelen öğrenilenler: {n_user}")

    random.shuffle(out)
    path = Path(args.cikti)
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as fh:
        for rec in out:
            fh.write(json.dumps(rec, ensure_ascii=False) + "\n")
    print(f"{len(out)} soru → {path}  (sayısal {n_math}, mantık {n_logic}, İngilizce/Türkçe {n_cur}); atılan: {dict(dropped)}")
    print(Counter(r["tur"] for r in out).most_common())


if __name__ == "__main__":
    main()
