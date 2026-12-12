#!/usr/bin/env python3
"""Eğitimde kullanılan sohbet şablonu (Qwen/Qwen3.5-2B) ile uygulamadaki hazır GGUF'un
(unsloth) şablonu aynı istemi mi üretiyor? Sistem + kullanıcı iletisi, düşünmesiz ve
düşünmeli üretim başlangıcı için iki şablonla da metin üretilir ve karşılaştırılır.

Kullanım: python3 sablon_karsilastir.py hazir.gguf
"""
from __future__ import annotations

import difflib
import sys

import jinja2
from gguf import GGUFReader
from transformers import AutoTokenizer


def gguf_template(path: str) -> str:
    r = GGUFReader(path)
    return r.fields["tokenizer.chat_template"].contents()


def main() -> None:
    tok = AutoTokenizer.from_pretrained("Qwen/Qwen3.5-2B")
    official = tok.chat_template
    unsloth = gguf_template(sys.argv[1])
    print(f"şablon uzunluğu: resmi {len(official)}, hazır GGUF {len(unsloth)}")
    if official == unsloth:
        print("ŞABLONLAR AYNI")
        return
    for line in list(difflib.unified_diff(official.splitlines(), unsloth.splitlines(), "resmi", "gguf", lineterm=""))[:80]:
        print(line)
    env = jinja2.Environment(trim_blocks=True, lstrip_blocks=True)
    msgs = [{"role": "system", "content": "SİSTEM"}, {"role": "user", "content": "SORU"}]
    for think in (False, True):
        outs = []
        for t in (official, unsloth):
            outs.append(env.from_string(t).render(messages=msgs, add_generation_prompt=True, enable_thinking=think,
                                                  bos_token="", eos_token="<|im_end|>"))
        print(f"--- enable_thinking={think}: {'AYNI' if outs[0] == outs[1] else 'FARKLI'}")
        print(repr(outs[0][-160:]))
        print(repr(outs[1][-160:]))


if __name__ == "__main__":
    main()
