# -*- coding: utf-8 -*-
"""Yazı tanıma düzeltmesi için sözlük: soru bankasındaki (assets/quiz/sorular.jsonl; kişisel sorular hariç) sözcük biçimleri ve
sayıları (en az 2 kez geçenler). Çıktı tools/egitim/sozcukler.json; telefonda assets/ocr/sozcukler.json, Windows'ta
sk/sozcukler.json olarak aynısı kullanılır. Kullanım: python3 tools/sozcuk_uret.py"""
import json
import os
import sys
from collections import Counter

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "egitim"))
import local_exam as LE  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    c = Counter()
    for line in open(os.path.join(ROOT, "assets", "quiz", "sorular.jsonl"), encoding="utf-8"):
        if line.strip():
            for m in LE._TOKEN.finditer(json.loads(line).get("text", "")):
                w = m.group(0)
                if not any("0" <= ch <= "9" for ch in w):
                    c[LE.low(w)] += 1
    vocab = {w: n for w, n in sorted(c.items()) if n >= 2 and len(w) >= 2}
    path = os.path.join(ROOT, "tools", "egitim", "sozcukler.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(vocab, f, ensure_ascii=False, separators=(",", ":"))
    print(len(vocab), os.path.getsize(path))


if __name__ == "__main__":
    main()
