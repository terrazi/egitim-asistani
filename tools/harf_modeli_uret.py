# -*- coding: utf-8 -*-
"""Yazı tanımanın okuduğu metnin "düzgünlüğü" için harf üçlüsü modeli (kareler arası oylamada aynı satırın en iyi okunuşunu seçmek
için): soru bankasındaki yazılardan (assets/quiz/sorular.jsonl; kişisel sorular hariç) P(üçüncü harf | ilk iki harf) log10 değerleri.
Çıktı tools/egitim/harf3.json; aynı dosya telefonda assets/ocr/harf3.json, Windows'ta sk/harf3.json olarak kullanılır.
Kullanım: python3 tools/harf_modeli_uret.py"""
import json
import math
import os
import sys
from collections import Counter

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "egitim"))
import local_exam as LE  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    tri, bi = Counter(), Counter()
    for line in open(os.path.join(ROOT, "assets", "quiz", "sorular.jsonl"), encoding="utf-8"):
        if not line.strip():
            continue
        t = " " + LE.qnorm(json.loads(line).get("text", "")) + " "
        for i in range(len(t) - 2):
            tri[t[i:i + 3]] += 1
            bi[t[i:i + 2]] += 1
    table = {}
    for k, c in tri.items():
        if c >= 2:
            table[k] = round(math.log10(c / bi[k[:2]]), 3)
    out = {"taban": -4.0, "u": dict(sorted(table.items()))}
    path = os.path.join(ROOT, "tools", "egitim", "harf3.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
    print(len(table), os.path.getsize(path))


if __name__ == "__main__":
    main()
