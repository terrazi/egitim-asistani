#!/usr/bin/env python3
"""Eğitim verisinin token uzunlukları (Qwen3.5 sohbet şablonuyla, düşünmesiz).

Kullanım: python3 tools/egitim/uzunluk.py egitim.jsonl [rapor.md]
"""
from __future__ import annotations

import json
import statistics
import sys
from collections import defaultdict


def main() -> None:
    from transformers import AutoTokenizer

    tok = AutoTokenizer.from_pretrained("Qwen/Qwen3.5-2B")
    rows = [json.loads(l) for l in open(sys.argv[1], encoding="utf-8")]
    by = defaultdict(list)
    total = defaultdict(int)
    for r in rows:
        prompt = tok.apply_chat_template(
            [{"role": "system", "content": r["system"]}, {"role": "user", "content": r["user"]}],
            tokenize=False, add_generation_prompt=True, enable_thinking=False)
        p = len(tok(prompt, add_special_tokens=False)["input_ids"])
        a = len(tok(r["assistant"] + "<|im_end|>", add_special_tokens=False)["input_ids"])
        key = ("kısa " if r["compact"] else "tam ") + r["domain"]
        by[key].append((p, a))
        total["kısa" if r["compact"] else "tam"] += p + a
    out = ["| istem türü | örnek | istem token (ort/en çok) | cevap token (ort/en çok) |", "|---|---|---|---|"]
    for k in sorted(by):
        ps, as_ = [x[0] for x in by[k]], [x[1] for x in by[k]]
        out.append(f"| {k} | {len(ps)} | {statistics.mean(ps):.0f} / {max(ps)} | {statistics.mean(as_):.0f} / {max(as_)} |")
    out.append("")
    out.append(f"Toplam token: tam istemlerle {total['tam']:,}, kısa istemlerle {total['kısa']:,}")
    print(prompt[-600:])
    text = "\n".join(out)
    print(text)
    if len(sys.argv) > 2:
        open(sys.argv[2], "a", encoding="utf-8").write(text + "\n")


if __name__ == "__main__":
    main()
