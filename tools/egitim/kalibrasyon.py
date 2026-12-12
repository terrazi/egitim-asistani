#!/usr/bin/env python3
"""llama-imatrix için ayar metni: programın soruları ve açıklamalı çözümleri, uygulamanın
istem biçimine yakın biçimde (sistem + SORU + seçenekler + cevap satırları). Sıkıştırmada
(Q4_0) bu metinde önemli çıkan ağırlıklar daha özenle saklanır.

Kullanım: python3 kalibrasyon.py kalibrasyon.txt
"""
import json
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SYS_TR = ("Sen dikkatli bir Türkçe öğretmenisin. Paragraf ve cümle sorularını yalnızca verilen metne ve Türkçenin anlam "
          "kurallarına göre çözersin.")
SYS_EN = "You are an expert English teacher who prepares students for the YDS and YÖKDİL exams (C1-C2 level)."
SYS_MATH = "Sen dikkatli bir matematik öğretmenisin. Soruyu adım adım çözer, her işlemi kontrol edersin."

rows = [json.loads(l) for l in (ROOT / "assets/ornekler/havuz_cozumleri.jsonl").read_text(encoding="utf-8").splitlines() if l.strip()]
random.Random(7).shuffle(rows)
out = []
for r in rows[:700]:
    c = r["cozum"]
    system = SYS_EN if c.startswith("Thinking") else SYS_MATH if c.startswith("BİLİNMEYEN") else SYS_TR
    out.append(f"<|im_start|>system\n{system}<|im_end|>\n<|im_start|>user\nSORU:\n{r['soru']}\n\nHer seçeneği tek tek "
               f"değerlendir; son satıra CEVAP: harf yaz.<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n{c}<|im_end|>\n")
Path(sys.argv[1]).write_text("\n".join(out), encoding="utf-8")
print(f"{len(out)} örnek, {sum(len(x) for x in out):,} karakter")
