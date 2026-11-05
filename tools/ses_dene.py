#!/usr/bin/env python3
"""Seslendirme denetimi: paketteki Türkçe ve İngilizce Piper sesleriyle
cümleler okutulur, çıkan ses Whisper (base) ile geri yazıya çevrilir ve
kelime isabeti ölçülür. Ayrıca Whisper'ın dil ayarı (tr / en / otomatik)
denenir. CI'da çalışır (veri: ses).
"""
from __future__ import annotations

import re
import sys
import tarfile
import time
import urllib.request
from pathlib import Path

import sherpa_onnx as so

GH = "https://github.com/k2-fsa/sherpa-onnx/releases/download"
TMP = Path(".ses_indirme")

TR = [
    "Fotosentez, yeşil bitkilerin güneş ışığını kullanarak besin ürettiği süreçtir.",
    "Doğru cevap B seçeneğidir.",
    "precipitate kelimesinin Türkçe anlamı: çökelti.",
]
EN = [
    "The decision was precipitated by a series of unexpected events.",
    "Which of the following is the closest in meaning to the sentence?",
    "Despite the heavy rain, the match continued until the very end.",
]


def fetch(name: str, kind: str) -> Path:
    TMP.mkdir(exist_ok=True)
    arc = TMP / f"{name}.tar.bz2"
    if not arc.exists():
        urllib.request.urlretrieve(f"{GH}/{kind}/{name}.tar.bz2", arc)
    out = TMP / name
    if not out.exists():
        with tarfile.open(arc, "r:bz2") as t:
            t.extractall(TMP, filter="data")
    return out


def tts(d: Path, base: str) -> so.OfflineTts:
    return so.OfflineTts(so.OfflineTtsConfig(model=so.OfflineTtsModelConfig(
        vits=so.OfflineTtsVitsModelConfig(model=str(d / f"{base}.onnx"), tokens=str(d / "tokens.txt"),
                                          data_dir=str(d / "espeak-ng-data")),
        num_threads=2)))


def asr(d: Path, lang: str) -> so.OfflineRecognizer:
    return so.OfflineRecognizer.from_whisper(encoder=str(d / "base-encoder.int8.onnx"),
                                             decoder=str(d / "base-decoder.int8.onnx"),
                                             tokens=str(d / "base-tokens.txt"), language=lang, task="transcribe",
                                             num_threads=2)


def phonemes(text: str, voice: str) -> list[list[int]]:
    """Uygulamadaki gibi: piper-phonemize (espeak-ng) → cümle başına kod noktaları."""
    from piper_phonemize import phonemize_espeak
    return [[ord(p) for p in sent] for sent in phonemize_espeak(text, voice) if sent]


def generate(engine: so.OfflineTts, text: str, voice: str):
    """sherpa-onnx 2.x: Piper sesine sesletim kod noktaları verilir (telefondaki
    generateWithConfig(phonemeCodepoints: …) çağrısının aynısı)."""
    cps = phonemes(text, voice)
    cls = getattr(so, "GenerationConfig", None) or getattr(so, "OfflineTtsGenerationConfig", None)
    if cls is None:
        sys.exit("GenerationConfig yok: " + ", ".join(n for n in dir(so) if "Config" in n))
    gc = cls()
    fields = [n for n in dir(gc) if not n.startswith("_")]
    for name, value in (("sid", 0), ("speed", 1.0), ("silence_scale", 0.2)):
        if name in fields:
            setattr(gc, name, value)
    ph = [n for n in fields if "phoneme" in n]
    if not ph:
        sys.exit("GenerationConfig alanları: " + ", ".join(fields))
    setattr(gc, ph[0], cps)
    errors = []
    for call in (lambda: engine.generate("", gc), lambda: engine.generate(text="", config=gc),
                 lambda: engine.generate_with_config("", gc)):
        try:
            return call()
        except Exception as e:  # noqa: BLE001
            errors.append(str(e)[:200])
    sys.exit("generate çağrılamadı: " + " / ".join(errors) + " · yöntemler: " +
             ", ".join(n for n in dir(engine) if not n.startswith("_")))


def words(s: str) -> list[str]:
    return re.findall(r"\w+", s.lower().replace("İ", "i").replace("I", "ı"))


def score(ref: str, hyp: str) -> float:
    r, h = words(ref), set(words(hyp))
    return sum(w in h for w in r) / max(1, len(r))


def main() -> None:
    tr_dir = fetch("vits-piper-tr_TR-fahrettin-medium", "tts-models")
    en_dir = fetch("vits-piper-en_US-ljspeech-medium", "tts-models")
    w_dir = fetch("sherpa-onnx-whisper-base", "asr-models")
    voices = {"tr": tts(tr_dir, "tr_TR-fahrettin-medium"), "en": tts(en_dir, "en_US-ljspeech-medium")}
    espeak = {"tr": "tr", "en": "en-us"}
    recs = {lang: asr(w_dir, lang) for lang in ("tr", "en", "")}

    rows, fails = [], 0
    for lang, sents in (("tr", TR), ("en", EN)):
        for s in sents:
            t0 = time.time()
            a = generate(voices[lang], s, espeak[lang])
            synth = time.time() - t0
            if not len(a.samples):
                sys.exit(f"Ses üretilemedi: {s}")
            secs = len(a.samples) / a.sample_rate
            for rl, rec in recs.items():
                st = rec.create_stream()
                pad = [0.0] * int(a.sample_rate * 0.3)
                st.accept_waveform(a.sample_rate, pad + list(a.samples) + pad * 3)
                rec.decode_stream(st)
                hyp = st.result.text.strip()
                sc = score(s, hyp)
                if rl in (lang, "") and sc < 0.6:
                    fails += 1
                rows.append((lang, rl or "oto", f"{sc:.0%}", f"{secs:.1f}s/{synth:.1f}s", s, hyp))
    print("| ses | whisper dili | isabet | süre/üretim | cümle | duyulan |")
    print("|---|---|---|---|---|---|")
    for r in rows:
        print("| " + " | ".join(r) + " |")
    print(f"\nBaşarısız (ses dili ya da otomatik, isabet < %60): {fails}")
    sys.exit(1 if fails > 2 else 0)


if __name__ == "__main__":
    main()
