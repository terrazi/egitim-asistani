#!/usr/bin/env python3
"""Uygulamanın tüm yapay zeka modellerini TEK bir paket dosyasında toplar.

Paket (egitim-asistani-modeller.tar) içinde:
  * Konuşma tanıma : OpenAI Whisper (sherpa-onnx int8)          — MIT
  * Seslendirme    : Piper Türkçe ses + Türkçe espeak-ng verisi  — CC0 / GPL-3 (espeak)
                     Piper İngilizce ses (LJ Speech)            — kamu malı veri seti
  * Dil modeli     : Qwen3.5 (GGUF, llama.cpp; "egitimli": programın sorularıyla eğitilmiş 2B) — Apache-2.0
  * Anlam araması  : EmbeddingGemma-300M (GGUF)                   — Gemma lisansı

Uygulama bu paketi telefonda bir kez içe aktarır; sonra internet gerekmez.
Paket 1,9 GiB'tan büyükse parçalara bölünür (.tar.001, .tar.002 ...);
uygulamada parçaların hepsi birlikte seçilir.

Kullanım (proje kök klasöründe):
    python3 tools/model_paketi_hazirla.py --whisper base --ses fahrettin \
        --yapay-zeka dengeli --anlam evet --cikti cikti
"""
from __future__ import annotations

import argparse
import io
import json
import sys
import tarfile
import time
import urllib.request
from pathlib import Path

GH = "https://github.com/k2-fsa/sherpa-onnx/releases/download"
HF = "https://huggingface.co"
GH_REPO = "https://github.com/terrazi/egitim-asistani"


def llm_url(repo: str, fname: str) -> str:
    """Hugging Face deposu ya da tam adres (GitHub sürümü)."""
    return f"{repo}/{fname}" if repo.startswith("https://") else f"{HF}/{repo}/resolve/main/{fname}"

VOICES = {
    "fahrettin": "CC0",
    "fettah": "CC0",
    "dfki": "CC BY-NC-SA 4.0 (ticari olmayan kullanım)",
}
WHISPER_SIZES = ("tiny", "base", "small")
# İngilizce cümleleri okuyan ses: (sherpa-onnx adı, lisans)
EN_VOICES = {
    "ljspeech": ("vits-piper-en_US-ljspeech-medium", "en_US-ljspeech-medium", "LJ Speech (kamu malı)"),
}

# Dil modelleri: (Hugging Face deposu, dosya, görünen ad, lisans)
LLMS = {
    "hafif": ("unsloth/Qwen3.5-0.8B-GGUF", "Qwen3.5-0.8B-Q4_K_M.gguf", "Qwen3.5 0.8B", "Apache-2.0"),
    "dengeli": ("unsloth/Qwen3.5-2B-GGUF", "Qwen3.5-2B-Q4_0.gguf", "Qwen3.5 2B", "Apache-2.0"),
    # 8 GB ve üstü RAM'li telefonlar: soru çözmede daha isabetli, ~2,6 GB.
    "guclu": ("unsloth/Qwen3.5-4B-GGUF", "Qwen3.5-4B-Q4_0.gguf", "Qwen3.5 4B", "Apache-2.0"),
    # Programın 4.672 açıklamalı sorusuyla eğitilmiş 2B (tools/egitim/egit_modal.py: Modal'da A100, 2 tur, LoRA;
    # önem matrisli Q4_0). Samsung ve iPhone'a aynı paket. Eğitimde görülmemiş 116 deneme sorusunda 69 → 88 doğru.
    "egitimli": (f"{GH_REPO}/releases/download/egitimli-model", "Qwen3.5-2B-egitimli-son-Q4_0.gguf", "Qwen3.5 2B (eğitimli)",
                 "Apache-2.0"),
    # Eğitim zincirinin küçük denemesi (yalnız ölçüm için)
    "egitimli-deneme": (f"{GH_REPO}/releases/download/egitimli-model", "Qwen3.5-2B-egitimli-deneme-Q4_0.gguf",
                        "Qwen3.5 2B (eğitim denemesi)", "Apache-2.0"),
}
EMBED = ("ggml-org/embeddinggemma-300M-GGUF", "embeddinggemma-300M-Q8_0.gguf", "EmbeddingGemma 300M",
         "Gemma Kullanım Şartları")

PACK_VERSION = 2
# GitHub sürüm dosyası sınırı 2 GiB; payla böl (test için PAKET_PARCA_MB ile değiştirilebilir)
PART_LIMIT = int(__import__("os").environ.get("PAKET_PARCA_MB", "1900")) * 1024 * 1024

ROOT = Path(__file__).resolve().parent.parent
TMP = ROOT / ".model_indirme"


def download(url: str, dest: Path) -> Path:
    if dest.exists() and dest.stat().st_size > 0:
        print(f"  önbellekte: {dest.name}")
        return dest
    part = dest.with_name(dest.name + ".part")
    for attempt in range(1, 6):
        try:
            print(f"  indiriliyor ({attempt}. deneme): {url}")
            req = urllib.request.Request(url, headers={"User-Agent": "egitim-asistani-build"})
            with urllib.request.urlopen(req, timeout=120) as resp, open(part, "wb") as f:
                total = int(resp.headers.get("Content-Length") or 0)
                done, last = 0, time.time()
                while True:
                    chunk = resp.read(1 << 20)
                    if not chunk:
                        break
                    f.write(chunk)
                    done += len(chunk)
                    if time.time() - last > 10:
                        print(f"    {100 * done / total:.0f}%" if total else f"    {done >> 20} MB")
                        last = time.time()
            if total and part.stat().st_size != total:
                raise IOError(f"eksik indirme: {part.stat().st_size}/{total}")
            part.rename(dest)
            return dest
        except Exception as e:  # noqa: BLE001
            print(f"  hata: {e}")
            time.sleep(10 * attempt)
    sys.exit(f"HATA: indirilemedi: {url}")


class PackWriter:
    """Tar dosyasını yazar; sınır aşılınca bir sonraki parçaya geçer.
    Parçalar arka arkaya eklendiğinde geçerli tek bir tar olur."""

    def __init__(self, base: Path):
        self.base = base
        self.parts: list[Path] = []
        self._pipe = _SplitFile(base, PART_LIMIT, self.parts)
        # "w|": akış kipi; dosyada geri sarma (tell/seek) gerekmez.
        self.tar = tarfile.open(fileobj=self._pipe, mode="w|", format=tarfile.USTAR_FORMAT)

    def add_bytes(self, name: str, data: bytes) -> None:
        info = tarfile.TarInfo(name)
        info.size = len(data)
        info.mode = 0o644
        info.mtime = int(time.time())
        self.tar.addfile(info, io.BytesIO(data))

    def add_file(self, name: str, path: Path) -> None:
        info = tarfile.TarInfo(name)
        info.size = path.stat().st_size
        info.mode = 0o644
        info.mtime = int(time.time())
        with open(path, "rb") as f:
            self.tar.addfile(info, f)

    def add_stream(self, name: str, size: int, fileobj) -> None:
        info = tarfile.TarInfo(name)
        info.size = size
        info.mode = 0o644
        info.mtime = int(time.time())
        self.tar.addfile(info, fileobj)

    def add_dir(self, name: str) -> None:
        info = tarfile.TarInfo(name)
        info.type = tarfile.DIRTYPE
        info.mode = 0o755
        info.mtime = int(time.time())
        self.tar.addfile(info)

    def close(self) -> list[Path]:
        self.tar.close()
        self._pipe.close()
        if len(self.parts) == 1:  # tek parça: adı .tar kalsın
            self.parts[0].rename(self.base)
            self.parts[0] = self.base
        return self.parts


class _SplitFile(io.RawIOBase):
    def __init__(self, base: Path, limit: int, parts: list[Path]):
        self.base, self.limit, self.parts = base, limit, parts
        self.f = None
        self.size = 0
        self._next()

    def _next(self) -> None:
        if self.f:
            self.f.close()
        p = self.base.with_name(f"{self.base.name}.{len(self.parts) + 1:03d}")
        self.parts.append(p)
        self.f = open(p, "wb")
        self.size = 0

    def writable(self) -> bool:
        return True

    def write(self, b) -> int:
        data = memoryview(b)
        written = 0
        while len(data):
            room = self.limit - self.size
            if room == 0:
                self._next()
                room = self.limit
            n = min(room, len(data))
            self.f.write(data[:n])
            self.size += n
            written += n
            data = data[n:]
        return written

    def close(self) -> None:
        if self.f:
            self.f.close()
            self.f = None
        super().close()


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--whisper", default="base", choices=WHISPER_SIZES)
    ap.add_argument("--ses", default="fahrettin", choices=sorted(VOICES))
    ap.add_argument("--ingilizce-ses", default="ljspeech", choices=sorted(EN_VOICES) + ["yok"])
    ap.add_argument("--yapay-zeka", default="dengeli", choices=["hafif", "dengeli", "guclu", "egitimli", "yok"])
    ap.add_argument("--anlam", default="evet", choices=["evet", "hayir"])
    ap.add_argument("--cikti", default="cikti")
    ap.add_argument("--ad", default="", help="paket adına ek: 'samsung' → egitim-asistani-modeller-samsung.tar")
    args = ap.parse_args()
    pack_name = "egitim-asistani-modeller" + (f"-{args.ad}" if args.ad else "") + ".tar"

    TMP.mkdir(parents=True, exist_ok=True)
    out_dir = (ROOT / args.cikti).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    for old in out_dir.glob(pack_name + "*"):
        old.unlink()

    files: list[dict] = []  # manifest'teki dosya listesi
    entries: list[tuple] = []  # (pakettaki ad, kaynak) — manifest'ten sonra yazılır

    # ------------------------------------------------------------ seslendirme
    voice = args.ses
    tts_name = f"vits-piper-tr_TR-{voice}-medium"
    print(f"Seslendirme: {tts_name}")
    tts_arc = download(f"{GH}/tts-models/{tts_name}.tar.bz2", TMP / f"{tts_name}.tar.bz2")
    sample_rate, espeak_voice = 22050, "tr"
    espeak_entries: list[tuple[str, bytes | None]] = []
    with tarfile.open(tts_arc, "r:bz2") as t:
        for m in t:
            rel = m.name.split("/", 1)[1] if "/" in m.name else ""
            if not rel:
                continue
            if rel == f"tr_TR-{voice}-medium.onnx" and m.isfile():
                p = TMP / f"{voice}.onnx"
                p.write_bytes(t.extractfile(m).read())
                entries.append(("tts.onnx", p))
            elif rel == "tokens.txt" and m.isfile():
                p = TMP / f"{voice}-tokens.txt"
                p.write_bytes(t.extractfile(m).read())
                entries.append(("tts-tokens.txt", p))
            elif rel == f"tr_TR-{voice}-medium.onnx.json" and m.isfile():
                cfg = json.loads(t.extractfile(m).read().decode("utf-8"))
                sample_rate = int(cfg.get("audio", {}).get("sample_rate", 22050))
                espeak_voice = cfg.get("espeak", {}).get("voice", "tr")
            elif rel.startswith("espeak-ng-data/"):
                base = rel.rsplit("/", 1)[-1]
                if m.isdir():
                    espeak_entries.append((rel.rstrip("/"), None))
                elif m.isfile():
                    if base.endswith("_dict") and base not in ("tr_dict", "en_dict"):
                        continue  # yalnızca Türkçe ve İngilizce sesletim sözlükleri
                    espeak_entries.append((rel, t.extractfile(m).read()))
    if len([e for e in espeak_entries if e[1] is not None]) < 10:
        sys.exit("HATA: espeak-ng-data bulunamadı")

    # İngilizce ses (YDS/YÖKDİL cümleleri, sözlük tanımları)
    tts_en = None
    if args.ingilizce_ses != "yok":
        en_arc_name, en_base, en_lic = EN_VOICES[args.ingilizce_ses]
        print(f"İngilizce seslendirme: {en_arc_name}")
        en_arc = download(f"{GH}/tts-models/{en_arc_name}.tar.bz2", TMP / f"{en_arc_name}.tar.bz2")
        en_rate, en_espeak = 22050, "en-us"
        with tarfile.open(en_arc, "r:bz2") as t:
            for m in t:
                rel = m.name.split("/", 1)[1] if "/" in m.name else ""
                if rel == f"{en_base}.onnx" and m.isfile():
                    p = TMP / f"{en_base}.onnx"
                    p.write_bytes(t.extractfile(m).read())
                    entries.append(("tts-en.onnx", p))
                elif rel == "tokens.txt" and m.isfile():
                    p = TMP / f"{en_base}-tokens.txt"
                    p.write_bytes(t.extractfile(m).read())
                    entries.append(("tts-en-tokens.txt", p))
                elif rel == f"{en_base}.onnx.json" and m.isfile():
                    cfg = json.loads(t.extractfile(m).read().decode("utf-8"))
                    en_rate = int(cfg.get("audio", {}).get("sample_rate", 22050))
                    en_espeak = cfg.get("espeak", {}).get("voice", "en-us")
        if not any(e[0] == "tts-en.onnx" for e in entries) or not any(e[0] == "tts-en-tokens.txt" for e in entries):
            sys.exit("HATA: İngilizce ses dosyaları eksik")
        if not any(rel.endswith("/en_dict") for rel, d in espeak_entries if d is not None):
            sys.exit("HATA: İngilizce sesletim sözlüğü (en_dict) bulunamadı")
        tts_en = {"engine": "piper-vits", "voice": args.ingilizce_ses, "license": en_lic, "espeakVoice": en_espeak,
                  "sampleRate": en_rate, "model": "tts-en.onnx", "tokens": "tts-en-tokens.txt"}

    # ------------------------------------------------------------ konuşma tanıma
    size = args.whisper
    asr_name = f"sherpa-onnx-whisper-{size}"
    print(f"Konuşma tanıma: {asr_name}")
    asr_arc = download(f"{GH}/asr-models/{asr_name}.tar.bz2", TMP / f"{asr_name}.tar.bz2")
    wanted = {
        f"{asr_name}/{size}-encoder.int8.onnx": "asr-encoder.onnx",
        f"{asr_name}/{size}-decoder.int8.onnx": "asr-decoder.onnx",
        f"{asr_name}/{size}-tokens.txt": "asr-tokens.txt",
    }
    with tarfile.open(asr_arc, "r:bz2") as t:
        for m in t:
            if m.name in wanted and m.isfile():
                p = TMP / f"{size}-{wanted[m.name]}"
                with t.extractfile(m) as src, open(p, "wb") as dst:
                    while True:
                        b = src.read(1 << 20)
                        if not b:
                            break
                        dst.write(b)
                entries.append((wanted[m.name], p))
    if not all(any(e[0] == v for e in entries) for v in wanted.values()):
        sys.exit("HATA: Whisper dosyaları eksik")

    # ------------------------------------------------------------ dil modeli
    llm_info = None
    if args.yapay_zeka != "yok":
        repo, fname, label, lic = LLMS[args.yapay_zeka]
        print(f"Dil modeli: {label}")
        p = download(llm_url(repo, fname), TMP / fname)
        entries.append(("llm.gguf", p))
        llm_info = {"name": label, "file": "llm.gguf", "source": repo if repo.startswith("https://") else f"{HF}/{repo}",
                    "license": lic,
                    "contextSize": 4096}

    # ------------------------------------------------------------ anlam modeli
    embed_info = None
    if args.anlam == "evet":
        repo, fname, label, lic = EMBED
        print(f"Anlam modeli: {label}")
        p = download(f"{HF}/{repo}/resolve/main/{fname}", TMP / fname)
        entries.append(("embed.gguf", p))
        embed_info = {"name": label, "file": "embed.gguf", "source": f"{HF}/{repo}", "license": lic,
                      "dims": 256}

    labels = {
        "tts.onnx": "Türkçe ses", "tts-tokens.txt": "Ses sözlüğü",
        "tts-en.onnx": "İngilizce ses", "tts-en-tokens.txt": "İngilizce ses sözlüğü",
        "asr-encoder.onnx": "Konuşma tanıma 1/2", "asr-decoder.onnx": "Konuşma tanıma 2/2",
        "asr-tokens.txt": "Konuşma sözlüğü", "llm.gguf": "Yapay zeka dil modeli",
        "embed.gguf": "Anlam arama modeli",
    }
    for name, path in entries:
        files.append({"name": name, "bytes": path.stat().st_size, "label": labels[name]})
    espeak_bytes = sum(len(d) for _, d in espeak_entries if d is not None)
    files.append({"name": "espeak-ng-data/", "bytes": espeak_bytes, "label": "Sesletim verisi"})

    manifest = {
        "packVersion": PACK_VERSION,
        "created": time.strftime("%Y-%m-%d %H:%M"),
        "tts": {"engine": "piper-vits", "voice": voice, "license": VOICES[voice], "espeakVoice": espeak_voice,
                "sampleRate": sample_rate},
        "ttsEn": tts_en,
        "asr": {"engine": "whisper", "size": size, "language": "tr", "license": "MIT"},
        "llm": llm_info,
        "embed": embed_info,
        "files": files,
    }

    # ------------------------------------------------------------ paketi yaz
    base = out_dir / pack_name
    w = PackWriter(base)
    w.add_bytes("manifest.json", json.dumps(manifest, ensure_ascii=False, indent=2).encode("utf-8"))
    w.add_dir("espeak-ng-data")
    for rel, data in espeak_entries:
        if data is None:
            w.add_dir(rel)
        else:
            w.add_bytes(rel, data)
    for name, path in entries:
        print(f"  pakete ekleniyor: {name}")
        w.add_file(name, path)
    parts = w.close()

    total = sum(f["bytes"] for f in files)
    print("\nModel paketi hazır:")
    for f in files:
        print(f"  {f['name']:<22} {f['bytes'] / 1048576:9.1f} MB  {f['label']}")
    print(f"  {'TOPLAM':<22} {total / 1048576:9.1f} MB")
    for p in parts:
        print(f"  -> {p.relative_to(ROOT)} ({p.stat().st_size / 1048576:.1f} MB)")


if __name__ == "__main__":
    main()
