#!/usr/bin/env python3
"""Kullanıcının kendi gönderdiği soru dosyalarından hazırlanan setleri (Açıköğretim çıkmış sınavları, ÖSYM'nin yayımladığı YDS soruları)
programla gelen AYRI bir dosyaya yazar: assets/quiz/kisisel_sorular.jsonl ve Windows'ta sk/data/kisisel_sorular.jsonl.

Bu sorular üçüncü kişilere aittir; yalnız kullanıcının kendi kopyası içindir. Program başkasına verilecekse bu dosya silinir
(program dosya yokken de çalışır; özgün setler sorular.jsonl içindedir).

Girdi: <havuz.jsonl> (work/ders_hazirla.py çıktısı), <txt klasörü>/YDS*.txt, ALES*.txt (kullanıcının gönderdiği kitapçıklar) ve programın eski gömülü soruları (sorular.jsonl içindeki,
ders adı "(özgün)" ile bitmeyen satırlar: önce onlar alınır ki ilerleme kayıtları korunsun). Mükerrerler ayıklanır.
Kullanım: python3 tools/kisisel_setler_yaz.py <Windows klasörü> <havuz.jsonl> <txt klasörü>"""
import glob
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
win, pool_path, txt_dir = sys.argv[1], sys.argv[2], sys.argv[3]
sys.path.insert(0, win)
import sk.qimport as Q  # noqa: E402

builtin = ROOT / "assets" / "quiz" / "sorular.jsonl"
personal = ROOT / "assets" / "quiz" / "kisisel_sorular.jsonl"
lines = [json.loads(l) for l in builtin.read_text(encoding="utf-8").splitlines() if l.strip()]
own = [r for r in lines if r["course"].endswith("(özgün)")]
old = [r for r in lines if not r["course"].endswith("(özgün)")]
if personal.exists():       # yeniden çalıştırma: eski gömülü sorular artık kişisel dosyadadır ("sinav" alanı dolu olanlar)
    old += [r for r in (json.loads(l) for l in personal.read_text(encoding="utf-8").splitlines() if l.strip()) if r.get("sinav")]
seen, out = Q.Seen(), []
for r in old + Q.read_user(pool_path):
    if seen.add(Q.question_key(r["text"], r["answer"])):
        out.append({"course": r["course"], "sinav": r.get("sinav", ""), "answer": r["answer"], "text": r["text"]})
for path in sorted(glob.glob(os.path.join(txt_dir, "YDS*.txt")) + glob.glob(os.path.join(txt_dir, "ALES*.txt"))):
    course = Path(path).stem
    questions, _ = Q.import_pdf(open(path, "rb").read())
    for q in questions:
        r = Q.to_record(q, course)
        if q["answer"] and seen.add(Q.question_key(r["text"], r["answer"])):
            out.append({"course": course, "sinav": "", "answer": r["answer"], "text": r["text"]})
text = "\n".join(json.dumps(r, ensure_ascii=False) for r in out) + "\n"
builtin.write_text("\n".join(json.dumps(r, ensure_ascii=False) for r in own) + "\n", encoding="utf-8")
personal.write_text(text, encoding="utf-8")
Path(win, "sk", "data", "sorular.jsonl").write_text(builtin.read_text(encoding="utf-8"), encoding="utf-8")
Path(win, "sk", "data", "kisisel_sorular.jsonl").write_text(text, encoding="utf-8")
count = {}
for r in out:
    count[r["course"]] = count.get(r["course"], 0) + 1
print("özgün (sorular.jsonl): %d | kişisel (kisisel_sorular.jsonl): %d" % (len(own), len(out)))
for course, n in sorted(count.items()):
    print("  %s: %d" % (course, n))
