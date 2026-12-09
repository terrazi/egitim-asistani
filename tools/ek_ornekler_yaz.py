#!/usr/bin/env python3
"""Özgün çözümlü örnek partilerini (tools/ek_ornekler_N.py içindeki E listeleri) birleştirip assets/ornekler/ek_ornekler.jsonl dosyasına yazar.
Her sorunun beş şıkkı ve çözümün sonunda doğru şık olmalıdır; aynı soru iki kez yazılamaz."""
import glob
import importlib.util
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def parts():
    out = []
    for path in sorted(glob.glob(str(ROOT / "tools" / "ek_ornekler_[0-9]*.py"))):
        spec = importlib.util.spec_from_file_location(Path(path).stem, path)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        out += mod.E
    return out


def main():
    items, seen = parts(), set()
    for e in items:
        assert "\nA) " in e["soru"] and "\nE) " in e["soru"], e["soru"][:60]
        m = re.search(r"(Cevap|Answer): ([A-E])\) (.+)$", e["cozum"])
        assert m and "\n%s) %s" % (m.group(2), m.group(3)) in e["soru"], e["soru"][:60]
        assert e["soru"] not in seen, e["soru"][:60]
        seen.add(e["soru"])
    with open(ROOT / "assets" / "ornekler" / "ek_ornekler.jsonl", "w", encoding="utf-8") as f:
        for e in items:
            f.write(json.dumps(e, ensure_ascii=False) + "\n")
    count = {}
    for e in items:
        count[e["tur"]] = count.get(e["tur"], 0) + 1
    print(len(items), dict(sorted(count.items())))


if __name__ == "__main__":
    main()
