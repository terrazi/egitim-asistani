#!/usr/bin/env python3
"""Eğitim hızı ölçümü: Qwen3.5 2B'ye LoRA ile birkaç adım eğitim yapar,
saniyede işlenen token sayısını ve bellek kullanımını yazar.

Kullanım: python3 tools/egitim/hiz_olc.py --model Qwen/Qwen3.5-2B --kip fp32|bf16 --uzunluk 512 --adim 4
"""
from __future__ import annotations

import argparse
import os
import resource
import sys
import time
import traceback


def rss_gb() -> float:
    return resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / 1024 / 1024


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", default="Qwen/Qwen3.5-2B")
    ap.add_argument("--kip", default="fp32", choices=["fp32", "bf16"])
    ap.add_argument("--uzunluk", type=int, default=512)
    ap.add_argument("--adim", type=int, default=4)
    ap.add_argument("--rapor", default="hiz-raporu.md")
    a = ap.parse_args()

    import torch
    import transformers
    from huggingface_hub import snapshot_download
    from peft import LoraConfig, get_peft_model

    torch.set_num_threads(os.cpu_count() or 4)
    lines = [f"### {os.uname().machine} · {a.kip} · {a.uzunluk} token",
             f"- torch {torch.__version__}, transformers {transformers.__version__}, iş parçacığı {torch.get_num_threads()}"]
    path = snapshot_download(a.model, allow_patterns=["*.json", "*.safetensors", "*.jinja", "*.txt", "*.model"])
    dtype = torch.float32 if a.kip == "fp32" else torch.bfloat16
    t0 = time.time()
    model = None
    for cls_name in ("AutoModelForCausalLM", "AutoModelForImageTextToText"):
        try:
            cls = getattr(transformers, cls_name)
            model = cls.from_pretrained(path, dtype=dtype)
            lines.append(f"- yüklenen sınıf: {cls_name} → {type(model).__name__} ({time.time() - t0:.0f} sn, RSS {rss_gb():.1f} GB)")
            break
        except Exception as e:  # noqa: BLE001
            lines.append(f"- {cls_name} olmadı: {type(e).__name__}: {str(e)[:300]}")
    if model is None:
        lines.append("- Qwen3_5 sınıfları: " + ", ".join(n for n in dir(transformers) if "Qwen3_5" in n or "Qwen3Next" in n))
        open(a.rapor, "a").write("\n".join(lines) + "\n\n")
        print("\n".join(lines))
        sys.exit(1)

    names = sorted({n.rsplit(".", 1)[-1] for n, m in model.named_modules() if isinstance(m, torch.nn.Linear)})
    lines.append(f"- doğrusal katman adları: {', '.join(names)}")
    nparams = sum(p.numel() for p in model.parameters())
    lines.append(f"- parametre: {nparams / 1e9:.2f} milyar")
    # Yalnız dil modeli katmanları (görme kısmı ve çıkış katmanı hariç)
    targets = r".*(?<!visual)\.layers\.\d+\..*\.(q_proj|k_proj|v_proj|o_proj|gate_proj|up_proj|down_proj|in_proj_qkvz|in_proj_ba|in_proj_qkv|in_proj_z|in_proj_a|in_proj_b|out_proj)$"
    cfg = LoraConfig(r=16, lora_alpha=32, lora_dropout=0.0, target_modules=targets, task_type="CAUSAL_LM")
    model = get_peft_model(model, cfg)
    trainable = sum(p.numel() for p in model.parameters() if p.requires_grad)
    lines.append(f"- eğitilen LoRA parametresi: {trainable / 1e6:.1f} milyon")
    model.gradient_checkpointing_enable(gradient_checkpointing_kwargs={"use_reentrant": False})
    model.enable_input_require_grads()
    model.train()
    opt = torch.optim.AdamW([p for p in model.parameters() if p.requires_grad], lr=1e-4)
    ids = torch.randint(1000, 30000, (1, a.uzunluk))
    times = []
    try:
        for step in range(a.adim):
            t = time.time()
            out = model(input_ids=ids, labels=ids)
            out.loss.backward()
            opt.step()
            opt.zero_grad()
            times.append(time.time() - t)
            print(f"adım {step}: {times[-1]:.1f} sn, kayıp {out.loss.item():.3f}, RSS {rss_gb():.1f} GB", flush=True)
    except Exception:  # noqa: BLE001
        lines.append("- HATA:\n```\n" + traceback.format_exc()[-2500:] + "\n```")
    if len(times) >= 2:
        steady = sum(times[1:]) / len(times[1:])
        lines.append(f"- adım süresi: ilk {times[0]:.1f} sn, sonra ortalama {steady:.1f} sn → **{a.uzunluk / steady:.1f} token/sn**")
        lines.append(f"- 2 milyon token için tahmini süre: {2e6 / (a.uzunluk / steady) / 3600:.1f} saat")
    lines.append(f"- en yüksek bellek (RSS): {rss_gb():.1f} GB")
    open(a.rapor, "a").write("\n".join(lines) + "\n\n")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
