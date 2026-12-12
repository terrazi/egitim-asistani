#!/usr/bin/env python3
"""Qwen3.5 2B'yi programın açıklamalı sorularıyla LoRA yöntemiyle eğitir (işlemcide).

GitHub'ın makinelerinde ekran kartı yok; eğitim veriyi parçalara bölüp aynı anda
birçok makinede yürür. Her turda parçaların öğrendikleri ortalanır (FedAvg), bir
sonraki tur bu ortalamadan başlar. Son turdan sonra ortalama değişiklik modelin
ağırlıklarına eklenir ve modelin özgün dosya düzeniyle kaydedilir (GGUF'a çevrilir).

  egit       : bir parçayı eğitir           → parca-<i>.safetensors
  birlestir  : parçaları ortalar (SVD ile r kertesine indirir) → baslangic.safetensors
  son        : parçaları ortalar, modele ekler → birlesik/ (Hugging Face düzeni)
"""
from __future__ import annotations

import argparse
import json
import math
import os
import random
import re
import resource
import shutil
import sys
import time
from pathlib import Path

MODEL = "Qwen/Qwen3.5-2B"
TARGET = r"model\.layers\.\d+\.(self_attn|linear_attn|mlp)\.(q_proj|k_proj|v_proj|o_proj|gate_proj|up_proj|down_proj|in_proj_qkv|in_proj_z|out_proj)$"


def rss_gb() -> float:
    return resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / 1024 / 1024


def model_path() -> str:
    from huggingface_hub import snapshot_download

    return snapshot_download(MODEL, allow_patterns=["*.json", "*.safetensors", "*.jinja", "*.txt", "*.model"])


def lora_modules(model):
    from peft.tuners.lora import LoraLayer

    for name, mod in model.named_modules():
        if isinstance(mod, LoraLayer) and "default" in mod.lora_A:
            yield name.replace("base_model.model.", "", 1), mod


# ---------------------------------------------------------------- veri

def examples(path: str, shard: int, shards: int, rnd: int, seed: int = 2026) -> list[dict]:
    rows = [json.loads(l) for l in open(path, encoding="utf-8")]
    by_q: dict[int, dict[bool, dict]] = {}
    for r in rows:
        by_q.setdefault(r["no"], {})[r["compact"]] = r
    nos = sorted(by_q)
    rnd_gen = random.Random(seed)
    rnd_gen.shuffle(nos)
    out = []
    for k, no in enumerate(nos):
        # Her turda parçalar kayar: bir soru 2. turda başka makinede, öteki istem biçimiyle görülür.
        if (k + rnd - 1) % shards != shard:
            continue
        variants = by_q[no]
        # 2B modelde uygulama varsayılan olarak hızlı çözümü (kısa istem) kullanır: soruların
        # üçte ikisi kısa, üçte biri tam istemle (konu notu ve çözümlü örnekle); 2. turda yer değişir.
        want_compact = (k + rnd) % 3 != 0
        r = variants.get(want_compact) or variants.get(not want_compact)
        out.append(r)
    random.Random(seed + rnd * 100 + shard).shuffle(out)
    return out


def encode(tok, r: dict):
    prompt = tok.apply_chat_template(
        [{"role": "system", "content": r["system"]}, {"role": "user", "content": r["user"]}],
        tokenize=False, add_generation_prompt=True, enable_thinking=False)
    p = tok(prompt, add_special_tokens=False)["input_ids"]
    a = tok(r["assistant"] + "<|im_end|>", add_special_tokens=False)["input_ids"]
    return p, a


# ---------------------------------------------------------------- eğitim

def cmd_egit(a) -> None:
    import torch
    from peft import LoraConfig, get_peft_model
    from safetensors.torch import load_file, save_file
    from transformers import AutoModelForCausalLM, AutoTokenizer

    torch.manual_seed(1234 + a.parca)
    torch.set_num_threads(os.cpu_count() or 4)
    t_start = time.time()
    path = model_path()
    tok = AutoTokenizer.from_pretrained(path)
    model = AutoModelForCausalLM.from_pretrained(path, dtype=torch.bfloat16)
    # LoRA yalnız üst katmanlarda: geri yayılım alt katmanlara inmez (işlemcide ~1,6 kat hızlı)
    n_layers = model.config.num_hidden_layers
    first = int(n_layers * a.ilk_katman)
    layers = "|".join(str(i) for i in range(first, n_layers))
    target = TARGET.replace(r"model\.layers\.\d+\.", rf"model\.layers\.({layers})\.")
    print(f"LoRA katmanları: {first}–{n_layers - 1} ({n_layers} katmandan)", flush=True)
    cfg = LoraConfig(r=a.r, lora_alpha=a.r, lora_dropout=0.0, target_modules=target, task_type="CAUSAL_LM")
    model = get_peft_model(model, cfg)
    if a.baslangic:
        init = load_file(a.baslangic)
        n = 0
        for name, mod in lora_modules(model):
            A, B = init[f"{name}.A"], init[f"{name}.B"]
            mod.lora_A["default"].weight.data.copy_(A.to(mod.lora_A["default"].weight.dtype))
            mod.lora_B["default"].weight.data.copy_((B / mod.scaling["default"]).to(mod.lora_B["default"].weight.dtype))
            n += 1
        print(f"başlangıç: {n} katman önceki turun ortalamasından", flush=True)
    inner = model.base_model.model
    checkpointing = None

    def set_checkpointing(on: bool) -> None:
        # Uzun istemde ara sonuçlar belleğe sığmaz: yeniden hesaplanır (daha yavaş); kısa istemde saklanır.
        nonlocal checkpointing
        if on == checkpointing:
            return
        if on:
            inner.gradient_checkpointing_enable(gradient_checkpointing_kwargs={"use_reentrant": False})
        else:
            inner.gradient_checkpointing_disable()
        checkpointing = on

    model.train()
    params = [p for p in model.parameters() if p.requires_grad]
    print(f"eğitilen parametre: {sum(p.numel() for p in params) / 1e6:.1f} milyon; RSS {rss_gb():.1f} GB", flush=True)
    opt = torch.optim.AdamW(params, lr=a.lr, betas=(0.9, 0.99), weight_decay=0.0)

    data = examples(a.veri, a.parca, a.parca_sayisi, a.tur)
    print(f"tur {a.tur}, parça {a.parca + 1}/{a.parca_sayisi}: {len(data)} soru", flush=True)
    budget = a.sure_saat * 3600
    steps = math.ceil(len(data) / a.biriktir)
    seen = tokens = 0
    loss_sum, loss_n = 0.0, 0
    log = []
    step = 0
    opt.zero_grad()
    acc_tokens = 0
    acc_loss = 0.0
    t_train = time.time()
    for i, r in enumerate(data):
        if time.time() - t_start > budget:
            print(f"süre doldu: {i}/{len(data)} soru görüldü", flush=True)
            break
        p, ans = encode(tok, r)
        ids = torch.tensor([p + ans])
        set_checkpointing(ids.shape[1] > a.checkpoint_ustu)
        n_ans = len(ans)
        out = model(input_ids=ids, logits_to_keep=n_ans + 1)
        logits = out.logits[0, :-1].float()  # son konum cevabın sonrasını tahmin eder
        target = ids[0, len(p):]
        loss = torch.nn.functional.cross_entropy(logits, target, reduction="sum")
        (loss / n_ans / a.biriktir).backward()  # her soru eşit ağırlıkta
        acc_tokens += n_ans
        acc_loss += loss.item()
        seen += 1
        tokens += len(p) + n_ans
        if seen % a.biriktir == 0 or i == len(data) - 1:
            step += 1
            warm = min(1.0, step / 5)
            for g in opt.param_groups:
                g["lr"] = a.lr * warm
            torch.nn.utils.clip_grad_norm_(params, 1.0)
            opt.step()
            opt.zero_grad()
            l = acc_loss / max(1, acc_tokens)
            loss_sum += acc_loss
            loss_n += acc_tokens
            el = time.time() - t_train
            log.append({"adim": step, "kayip": round(l, 4), "token_sn": round(tokens / el, 1)})
            print(f"adım {step}/{steps}: kayıp {l:.3f}, {tokens / el:.1f} token/sn, RSS {rss_gb():.1f} GB", flush=True)
            acc_tokens, acc_loss = 0, 0.0

    out_dir = Path(a.cikti)
    out_dir.mkdir(parents=True, exist_ok=True)
    tensors = {}
    for name, mod in lora_modules(model):
        A = mod.lora_A["default"].weight.detach().float().contiguous()
        B = (mod.lora_B["default"].weight.detach().float() * mod.scaling["default"]).contiguous()
        tensors[f"{name}.A"] = A
        tensors[f"{name}.B"] = B
    save_file(tensors, str(out_dir / f"parca-{a.parca}.safetensors"))
    rep = {"tur": a.tur, "parca": a.parca, "soru": seen, "toplam_soru": len(data), "token": tokens,
           "ortalama_kayip": round(loss_sum / max(1, loss_n), 4), "sure_dk": round((time.time() - t_start) / 60, 1),
           "adimlar": log}
    (out_dir / f"parca-{a.parca}.json").write_text(json.dumps(rep, ensure_ascii=False, indent=1))
    print(json.dumps({k: v for k, v in rep.items() if k != "adimlar"}, ensure_ascii=False))


# ---------------------------------------------------------------- ortalama

def mean_factors(files: list[Path]):
    """Her katman için parçaların değişikliklerinin ortalaması: ΔW = (1/N) Σ B_i A_i = B_cat A_cat."""
    from safetensors.torch import load_file

    parts = [load_file(str(f)) for f in files]
    names = sorted({k[:-2] for k in parts[0] if k.endswith(".A")})
    n = len(parts)
    for name in names:
        A_cat = __import__("torch").cat([p[f"{name}.A"] for p in parts], dim=0)
        B_cat = __import__("torch").cat([p[f"{name}.B"] for p in parts], dim=1) / n
        yield name, A_cat, B_cat


def cmd_birlestir(a) -> None:
    import torch
    from safetensors.torch import save_file

    files = sorted(Path(a.girdi).glob("parca-*.safetensors"))
    if not files:
        sys.exit("parça yok")
    out = {}
    kept = []
    for name, A_cat, B_cat in mean_factors(files):
        # ΔW = B_cat A_cat; QR ile küçültüp SVD: en büyük r bileşen tutulur
        Qb, Rb = torch.linalg.qr(B_cat)
        Qa, Ra = torch.linalg.qr(A_cat.T)
        U, S, Vh = torch.linalg.svd(Rb @ Ra.T)
        r = min(a.r, S.numel())
        root = S[:r].sqrt()
        out[f"{name}.B"] = (Qb @ U[:, :r] * root).contiguous()
        out[f"{name}.A"] = (root[:, None] * Vh[:r] @ Qa.T).contiguous()
        kept.append(float((S[:r] ** 2).sum() / (S ** 2).sum().clamp_min(1e-20)))
    save_file(out, a.cikti)
    print(f"{len(files)} parça ortalandı; {len(kept)} katman; r={a.r} ile tutulan enerji ort. %{100 * sum(kept) / len(kept):.1f}")


def cmd_son(a) -> None:
    """Ortalama değişiklik, modelin özgün safetensors dosyalarındaki ağırlıklara eklenir (değişen katmanlar fp32)."""
    import torch
    from safetensors import safe_open
    from safetensors.torch import save_file

    files = sorted(Path(a.girdi).glob("parca-*.safetensors"))
    deltas = {}
    for name, A_cat, B_cat in mean_factors(files):
        key = re.sub(r"^model\.", "", name)  # layers.N.mlp.down_proj
        deltas[key] = (B_cat, A_cat)
    src = Path(model_path())
    dst = Path(a.cikti)
    if dst.exists():
        shutil.rmtree(dst)
    dst.mkdir(parents=True)
    used = set()
    stats = []
    for f in sorted(src.glob("*.safetensors")):
        out = {}
        with safe_open(str(f), framework="pt") as sf:
            meta = sf.metadata()
            for k in sf.keys():
                t = sf.get_tensor(k)
                m = re.search(r"(?:^|\.)(layers\.\d+\..+)\.weight$", k)
                if m and not any(x in k for x in ("visual", "mtp")) and m.group(1) in deltas:
                    if m.group(1) in used:
                        sys.exit(f"HATA: {m.group(1)} iki kez eşleşti ({k})")
                    B, A = deltas[m.group(1)]
                    d = (B @ A).to(torch.float32)
                    w = t.to(torch.float32)
                    stats.append(float(d.norm() / w.norm().clamp_min(1e-12)))
                    t = w + d
                    used.add(m.group(1))
                out[k] = t.contiguous()
        save_file(out, str(dst / f.name), metadata=meta)
    missing = set(deltas) - used
    if missing:
        sys.exit(f"HATA: modelde bulunamayan katmanlar: {sorted(missing)[:5]} …")
    for f in src.iterdir():
        if f.suffix != ".safetensors" and f.is_file():
            if f.name.endswith(".index.json"):
                idx = json.loads(f.read_text())
                (dst / f.name).write_text(json.dumps(idx))
            else:
                shutil.copy(f, dst / f.name)
    print(f"{len(files)} parçanın ortalaması {len(used)} katmana eklendi; göreli değişiklik ort. {sum(stats) / len(stats):.5f}, en çok {max(stats):.5f}")


def main() -> None:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    e = sub.add_parser("egit")
    e.add_argument("--veri", required=True)
    e.add_argument("--tur", type=int, default=1)
    e.add_argument("--parca", type=int, required=True)
    e.add_argument("--parca-sayisi", type=int, required=True)
    e.add_argument("--baslangic", default="")
    e.add_argument("--cikti", required=True)
    e.add_argument("--r", type=int, default=32)
    e.add_argument("--lr", type=float, default=3e-4)
    e.add_argument("--biriktir", type=int, default=4)
    e.add_argument("--sure-saat", type=float, default=4.6)
    e.add_argument("--checkpoint-ustu", type=int, default=0,
                   help="bundan uzun dizilerde ara sonuçlar yeniden hesaplanır (saklamak 14 GB'ı aşıyor, hız kazandırmıyor)")
    e.add_argument("--ilk-katman", type=float, default=0.5, help="LoRA'nın başladığı katman (oran)")
    b = sub.add_parser("birlestir")
    b.add_argument("--girdi", required=True)
    b.add_argument("--cikti", required=True)
    b.add_argument("--r", type=int, default=32)
    s = sub.add_parser("son")
    s.add_argument("--girdi", required=True)
    s.add_argument("--cikti", required=True)
    a = ap.parse_args()
    {"egit": cmd_egit, "birlestir": cmd_birlestir, "son": cmd_son}[a.cmd](a)


if __name__ == "__main__":
    main()
