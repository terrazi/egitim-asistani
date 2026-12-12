# Qwen3.5 2B'yi programın açıklamalı sorularıyla Modal'da (ekran kartında) LoRA ile eğitir.
# GitHub iş akışı çalıştırır ([egitim-gpu]); Modal anahtarı depo gizli değerlerindedir
# (MODAL_TOKEN_ID, MODAL_TOKEN_SECRET). Elle:
#     modal run tools/egitim/egit_modal.py --veri egitim.jsonl --cikti gpu
# Çıktı: gpu/parca-0.safetensors (LoRA: A ve ölçekli B; son.sh bunu modele ekler) ve gpu/parca-0.json.
#
# İşlemcideki parçalı eğitimden (egit.py) farkı: bütün sorular tek makinede, sırayla, iki tur;
# LoRA bütün katmanlarda; öğrenme oranı kosinüsle azalır.
from __future__ import annotations

import json
import time
from pathlib import Path

import modal

MODEL = "Qwen/Qwen3.5-2B"
GPU = "A100-40GB"
TARGET = r"model\.layers\.\d+\.(self_attn|linear_attn|mlp)\.(q_proj|k_proj|v_proj|o_proj|gate_proj|up_proj|down_proj|in_proj_qkv|in_proj_z|out_proj)$"

app = modal.App("egitim-asistanim-egitim")
hf_cache = modal.Volume.from_name("egitim-hf-cache", create_if_missing=True)
image = (
    modal.Image.debian_slim(python_version="3.12")
    .pip_install("torch", "transformers", "peft", "accelerate", "safetensors", "huggingface_hub", "jinja2",
                 "flash-linear-attention")
    .env({"HF_HOME": "/hf"})
)


@app.function(image=image, gpu=GPU, timeout=4 * 60 * 60, volumes={"/hf": hf_cache})
def egit(veri: bytes, turlar: int = 2, r: int = 32, lr: float = 2e-4, biriktir: int = 16) -> tuple[bytes, str]:
    import io
    import math
    import random

    import torch
    from peft import LoraConfig, get_peft_model
    from peft.tuners.lora import LoraLayer
    from safetensors.torch import save
    from transformers import AutoModelForCausalLM, AutoTokenizer

    t0 = time.time()
    torch.manual_seed(1234)
    rows = [json.loads(l) for l in io.StringIO(veri.decode("utf-8")) if l.strip()]
    by_q: dict[int, dict[bool, dict]] = {}
    for x in rows:
        by_q.setdefault(x["no"], {})[x["compact"]] = x

    tok = AutoTokenizer.from_pretrained(MODEL)
    model = AutoModelForCausalLM.from_pretrained(MODEL, dtype=torch.bfloat16).cuda()
    hf_cache.commit()
    model = get_peft_model(model, LoraConfig(r=r, lora_alpha=r, lora_dropout=0.0, target_modules=TARGET, task_type="CAUSAL_LM"))
    model.base_model.model.gradient_checkpointing_enable(gradient_checkpointing_kwargs={"use_reentrant": False})
    model.train()
    params = [p for p in model.parameters() if p.requires_grad]
    opt = torch.optim.AdamW(params, lr=lr, betas=(0.9, 0.99), weight_decay=0.0)

    def encode(x):
        prompt = tok.apply_chat_template([{"role": "system", "content": x["system"]}, {"role": "user", "content": x["user"]}],
                                         tokenize=False, add_generation_prompt=True, enable_thinking=False)
        p = tok(prompt, add_special_tokens=False)["input_ids"]
        a = tok(x["assistant"] + "<|im_end|>", add_special_tokens=False)["input_ids"]
        return p, a

    nos = sorted(by_q)
    plan = []
    for tur in range(1, turlar + 1):
        order = nos[:]
        random.Random(2026 + tur).shuffle(order)
        for k, no in enumerate(order):
            # 2B'de uygulama varsayılan olarak kısa istemi (hızlı çözüm) kullanır: üçte ikisi kısa, üçte biri tam istem
            want = (k + tur) % 3 != 0
            v = by_q[no]
            plan.append(v.get(want) or v.get(not want))
    total_steps = math.ceil(len(plan) / biriktir)
    warm = 30
    log, step, acc_l, acc_n, tokens = [], 0, 0.0, 0, 0
    loss_sum, loss_n = 0.0, 0
    for i, x in enumerate(plan):
        p, a = encode(x)
        ids = torch.tensor([p + a], device="cuda")
        out = model(input_ids=ids, logits_to_keep=len(a) + 1)
        logits = out.logits[0, :-1].float()
        loss = torch.nn.functional.cross_entropy(logits, ids[0, len(p):], reduction="sum")
        (loss / len(a) / biriktir).backward()
        acc_l += loss.item()
        acc_n += len(a)
        tokens += len(p) + len(a)
        if (i + 1) % biriktir == 0 or i == len(plan) - 1:
            step += 1
            f = step / warm if step < warm else 0.5 * (1 + math.cos(math.pi * (step - warm) / max(1, total_steps - warm)))
            for g in opt.param_groups:
                g["lr"] = lr * max(f, 0.05)
            torch.nn.utils.clip_grad_norm_(params, 1.0)
            opt.step()
            opt.zero_grad(set_to_none=True)
            loss_sum += acc_l
            loss_n += acc_n
            el = time.time() - t0
            log.append({"adim": step, "kayip": round(acc_l / max(1, acc_n), 4), "token_sn": round(tokens / el, 1)})
            if step % 20 == 0 or step == total_steps:
                print(f"adım {step}/{total_steps}: kayıp {acc_l / max(1, acc_n):.3f}, {tokens / el:.0f} token/sn", flush=True)
            acc_l, acc_n = 0.0, 0

    tensors = {}
    for name, mod in model.named_modules():
        if isinstance(mod, LoraLayer) and "default" in mod.lora_A:
            n = name.replace("base_model.model.", "", 1)
            tensors[f"{n}.A"] = mod.lora_A["default"].weight.detach().float().cpu().contiguous()
            tensors[f"{n}.B"] = (mod.lora_B["default"].weight.detach().float() * mod.scaling["default"]).cpu().contiguous()
    rep = {"tur": turlar, "parca": 0, "soru": len(plan), "toplam_soru": len(plan), "token": tokens,
           "ortalama_kayip": round(loss_sum / max(1, loss_n), 4), "sure_dk": round((time.time() - t0) / 60, 1),
           "ekran_karti": GPU, "adimlar": log}
    return save(tensors), json.dumps(rep, ensure_ascii=False)


@app.local_entrypoint()
def main(veri: str = "egitim.jsonl", cikti: str = "gpu", turlar: int = 2):
    data = Path(veri).read_bytes()
    blob, rep = egit.remote(data, turlar=turlar)
    out = Path(cikti)
    out.mkdir(parents=True, exist_ok=True)
    (out / "parca-0.safetensors").write_bytes(blob)
    (out / "parca-0.json").write_text(rep, encoding="utf-8")
    r = json.loads(rep)
    print(f"Bitti: {r['soru']} örnek, ortalama kayıp {r['ortalama_kayip']}, {r['sure_dk']} dk ({r['ekran_karti']})")
