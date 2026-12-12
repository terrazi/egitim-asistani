#!/usr/bin/env python3
"""Eğitilen GGUF ile programın kullandığı hazır GGUF'u karşılaştırır: mimari,
ayar anahtarları ve katman adları/boyutları aynı olmalı (telefondaki llama.cpp
eski dosyayı açabiliyorsa yenisini de açar). Fark varsa hata verir.

Kullanım: python3 gguf_karsilastir.py hazir.gguf egitimli.gguf [rapor.md]
"""
from __future__ import annotations

import sys

from gguf import GGUFReader


def info(path: str):
    r = GGUFReader(path)
    keys = {}
    for f in r.fields.values():
        if f.name.startswith(("tokenizer.ggml.tokens", "tokenizer.ggml.merges", "tokenizer.ggml.token_type", "tokenizer.ggml.scores")):
            keys[f.name] = "(liste)"
            continue
        try:
            v = f.contents()
        except Exception:  # noqa: BLE001
            v = "?"
        if f.name != "tokenizer.chat_template" and isinstance(v, (list, str)) and len(str(v)) >= 120:
            v = str(v)[:120]
        keys[f.name] = v
    tensors = {t.name: (tuple(int(x) for x in t.shape), t.tensor_type.name) for t in r.tensors}
    return keys, tensors


def main() -> None:
    a, b = sys.argv[1], sys.argv[2]
    ka, ta = info(a)
    kb, tb = info(b)
    lines = ["### GGUF karşılaştırması (hazır model ↔ eğitilen model)"]
    arch_a, arch_b = ka.get("general.architecture"), kb.get("general.architecture")
    lines.append(f"- mimari: {arch_a} ↔ {arch_b}")
    errors = []
    if arch_a != arch_b:
        errors.append("mimari farklı")
    model_keys_a = {k for k in ka if k.startswith(f"{arch_a}.")}
    model_keys_b = {k for k in kb if k.startswith(f"{arch_b}.")}
    if model_keys_a - model_keys_b:
        errors.append(f"eğitilende olmayan ayarlar: {sorted(model_keys_a - model_keys_b)}")
    if model_keys_b - model_keys_a:
        lines.append(f"- yalnızca eğitilende olan ayarlar (zararsız olabilir): {sorted(model_keys_b - model_keys_a)}")
    for k in sorted(model_keys_a & model_keys_b):
        if str(ka[k]) != str(kb[k]):
            errors.append(f"ayar farklı: {k} = {ka[k]} ↔ {kb[k]}")
    if set(ta) != set(tb):
        errors.append(f"katman adları farklı: yalnız hazırda {sorted(set(ta) - set(tb))[:8]}, yalnız eğitilende {sorted(set(tb) - set(ta))[:8]}")
    shape_diff = [n for n in set(ta) & set(tb) if ta[n][0] != tb[n][0]]
    if shape_diff:
        errors.append(f"boyutu farklı katmanlar: {shape_diff[:8]}")
    type_diff = sorted({(ta[n][1], tb[n][1]) for n in set(ta) & set(tb) if ta[n][1] != tb[n][1]})
    lines.append(f"- katman sayısı: {len(ta)} ↔ {len(tb)}; sayı biçimi farkları: {type_diff or 'yok'}")
    lines.append(f"- sohbet şablonu aynı: {ka.get('tokenizer.chat_template') == kb.get('tokenizer.chat_template')}")
    if errors:
        lines.append("- **SORUN:** " + "; ".join(errors))
    else:
        lines.append("- uyumlu: mimari, ayarlar, katman adları ve boyutları aynı")
    text = "\n".join(lines)
    print(text)
    if len(sys.argv) > 3:
        open(sys.argv[3], "a", encoding="utf-8").write(text + "\n\n")
    if errors:
        sys.exit(1)


if __name__ == "__main__":
    main()
