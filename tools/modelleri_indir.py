#!/usr/bin/env python3
"""Gerçek model denemesi için yalnızca dil modelini ve anlam modelini indirir.

    python3 tools/modelleri_indir.py --yapay-zeka dengeli --hedef .modeller
    → .modeller/llm.gguf, .modeller/embed.gguf
"""
import argparse
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import model_paketi_hazirla as m  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("--yapay-zeka", default="dengeli", choices=sorted(m.LLMS))
ap.add_argument("--hedef", default=".modeller")
args = ap.parse_args()

hedef = Path(args.hedef).resolve()
hedef.mkdir(parents=True, exist_ok=True)
m.TMP.mkdir(parents=True, exist_ok=True)

repo, fname, label, _ = m.LLMS[args.yapay_zeka]
llm = m.download(f"{m.HF}/{repo}/resolve/main/{fname}", m.TMP / fname)
repo, fname, _, _ = m.EMBED
emb = m.download(f"{m.HF}/{repo}/resolve/main/{fname}", m.TMP / fname)
for src, name in ((llm, "llm.gguf"), (emb, "embed.gguf")):
    dst = hedef / name
    if dst.exists():
        dst.unlink()
    try:
        dst.symlink_to(src)
    except OSError:
        shutil.copyfile(src, dst)
(hedef / "ad.txt").write_text(label, encoding="utf-8")
print(f"Hazır: {hedef} ({label})")
