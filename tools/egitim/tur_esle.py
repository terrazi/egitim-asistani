#!/usr/bin/env python3
"""Hazır modeldeki (unsloth Qwen3.5-2B-Q4_0) katman sayı biçimlerini llama-quantize'a
aktarır: eğitilen model de aynı biçimlerle sıkıştırılır (ör. bazı katmanlar Q8_0/Q5_K
kalır). Böylece karşılaştırmada fark yalnız eğitimden gelir.

Kullanım: python3 tur_esle.py hazir.gguf turler.txt   → llama-quantize --tensor-type-file turler.txt
Ekrana --token-embedding-type / --output-tensor-type seçeneklerini yazar.
"""
from __future__ import annotations

import re
import sys

from gguf import GGUFReader

SKIP = {"F32", "Q4_0"}


def main() -> None:
    r = GGUFReader(sys.argv[1])
    lines, extra = [], []
    for t in r.tensors:
        kind = t.tensor_type.name
        if kind in SKIP:
            continue
        if t.name == "token_embd.weight":
            extra += ["--token-embedding-type", kind.lower()]
        elif t.name == "output.weight":
            extra += ["--output-tensor-type", kind.lower()]
        else:
            lines.append(f"^{re.escape(t.name)}$={kind.lower()}")
    with open(sys.argv[2], "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print(" ".join(extra))
    print(f"{len(lines)} katman özel biçimle", file=sys.stderr)


if __name__ == "__main__":
    main()
