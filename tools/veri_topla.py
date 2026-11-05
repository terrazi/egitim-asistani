#!/usr/bin/env python3
"""Kütüphane kaynaklarını bulut sunucusunda toplar (GitHub Actions).

  python3 tools/veri_topla.py meb-kesif      # aokul.gov.tr'deki kitap PDF bağlantılarını bulur
  python3 tools/veri_topla.py meb-indir      # bulunan PDF'leri indirir, paketleyip yükler
  python3 tools/veri_topla.py vikipedi-indir # Türkçe Vikipedi dökümünü indirip yükler

Sonuçlar depodaki gizli "veri-kaynaklari" sürümüne (release) dosya olarak
konur; işleme çalışma ortamında yapılır.
"""
import concurrent.futures as cf
import html
import json
import os
import re
import subprocess
import sys
import tarfile
import threading
import time
import urllib.parse
import urllib.request
from pathlib import Path

RELEASE = "veri-kaynaklari"
UA = "Mozilla/5.0 (X11; Linux x86_64) egitim-asistani-veri/1.0"
OUT = Path("veri")
OUT.mkdir(exist_ok=True)


def summary(text: str) -> None:
    print(text)
    p = os.environ.get("GITHUB_STEP_SUMMARY")
    if p:
        with open(p, "a", encoding="utf-8") as f:
            f.write(text + "\n")


def fetch(url: str, timeout: int = 60) -> bytes:
    last = None
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return r.read()
        except Exception as e:  # noqa: BLE001
            last = e
            time.sleep(2 * (attempt + 1))
    raise RuntimeError(f"{url}: {last}")


def head_size(url: str) -> int:
    try:
        req = urllib.request.Request(url, method="HEAD", headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=30) as r:
            return int(r.headers.get("Content-Length") or 0)
    except Exception:  # noqa: BLE001
        return -1


def ensure_release() -> None:
    r = subprocess.run(["gh", "release", "view", RELEASE], capture_output=True)
    if r.returncode != 0:
        subprocess.run(
            ["gh", "release", "create", RELEASE, "--prerelease", "--title", "Kütüphane kaynak verileri",
             "--notes", "Kişisel kullanım için toplanan kaynak veriler (MEB kitapları, Vikipedi dökümü). Paylaşılmaz."],
            check=True,
        )


def upload(paths: list[Path]) -> None:
    ensure_release()
    for p in paths:
        subprocess.run(["gh", "release", "upload", RELEASE, str(p), "--clobber"], check=True)
        summary(f"- yüklendi: `{p.name}` ({p.stat().st_size / 1e6:.0f} MB)")


# ---------------------------------------------------------------- MEB

MEB_ROOTS = [
    "http://aokul.gov.tr/",
    *[f"http://aokul.gov.tr/Kitaplar/Kitaplar.aspx?type={t}" for t in range(0, 8)],
]
LINK = re.compile(r"""(?:href|src)\s*=\s*["']([^"'#]+)["']""", re.I)
ANCHOR = re.compile(r"""<a\b[^>]*href\s*=\s*["']([^"'#]+)["'][^>]*>(.*?)</a>""", re.I | re.S)


def meb_kesif() -> None:
    seen: set[str] = set()
    pdfs: dict[str, dict] = {}
    queue = [(u, 0) for u in MEB_ROOTS]
    samples = []
    while queue and len(seen) < 400:
        url, depth = queue.pop(0)
        if url in seen:
            continue
        seen.add(url)
        try:
            body = fetch(url).decode("utf-8", "replace")
        except Exception as e:  # noqa: BLE001
            print("HATA", url, e)
            continue
        if len(samples) < 4 and "Kitap" in url:
            samples.append((url, body[:6000]))
        for href, label in ANCHOR.findall(body):
            full = urllib.parse.urljoin(url, html.unescape(href.strip()))
            text = re.sub(r"<[^>]+>", " ", label)
            text = re.sub(r"\s+", " ", html.unescape(text)).strip()
            if full.lower().split("?")[0].endswith(".pdf"):
                pdfs.setdefault(full, {"url": full, "text": text, "from": url})
        for href in LINK.findall(body):
            full = urllib.parse.urljoin(url, html.unescape(href.strip()))
            host = urllib.parse.urlparse(full).netloc.lower()
            low = full.lower()
            if full.lower().split("?")[0].endswith(".pdf"):
                pdfs.setdefault(full, {"url": full, "text": "", "from": url})
            elif "aokul.gov.tr" in host and depth < 3 and ("kitap" in low) and not low.endswith((".css", ".js", ".png", ".jpg", ".gif", ".ico")):
                queue.append((full, depth + 1))
    items = sorted(pdfs.values(), key=lambda x: x["url"])
    with cf.ThreadPoolExecutor(16) as ex:
        for item, size in zip(items, ex.map(lambda i: head_size(i["url"]), items)):
            item["size"] = size
    (OUT / "meb-baglantilar.json").write_text(json.dumps(items, ensure_ascii=False, indent=1), encoding="utf-8")
    total = sum(max(0, i["size"]) for i in items)
    summary(f"## MEB keşif\n\n- gezilen sayfa: {len(seen)}\n- PDF: {len(items)}, toplam ~{total / 1e9:.2f} GB\n")
    for i in items[:400]:
        summary(f"- {i['size'] / 1e6:.1f} MB · {i['text'][:80]} · {i['url']}")
    for u, b in samples:
        print("\n=== ÖRNEK SAYFA", u, "===\n", b)
    upload([OUT / "meb-baglantilar.json"])


def meb_indir() -> None:
    subprocess.run(["gh", "release", "download", RELEASE, "-p", "meb-baglantilar.json", "-D", str(OUT), "--clobber"], check=True)
    items = json.loads((OUT / "meb-baglantilar.json").read_text(encoding="utf-8"))
    d = OUT / "meb"
    d.mkdir(exist_ok=True)

    def get(i_item):
        i, item = i_item
        name = f"{i:04d}_" + re.sub(r"[^A-Za-z0-9._-]+", "_", urllib.parse.unquote(item["url"].rsplit("/", 1)[-1]))[-80:]
        p = d / name
        if not p.exists():
            p.write_bytes(fetch(item["url"], timeout=300))
        return name, p.stat().st_size

    ok, bad = [], []
    with cf.ThreadPoolExecutor(8) as ex:
        futs = {ex.submit(get, (i, it)): it for i, it in enumerate(items)}
        for f in cf.as_completed(futs):
            try:
                ok.append(f.result())
            except Exception as e:  # noqa: BLE001
                bad.append((futs[f]["url"], str(e)))
    (d / "liste.json").write_text(json.dumps(items, ensure_ascii=False, indent=1), encoding="utf-8")
    summary(f"## MEB indirme\n\n- indirilen: {len(ok)}, hata: {len(bad)}, toplam {sum(s for _, s in ok) / 1e9:.2f} GB")
    for u, e in bad[:50]:
        summary(f"- HATA {u}: {e}")
    # 1,9 GB'lık parçalara böl (sürüm dosyası sınırı 2 GB)
    parts, cur, cur_size, n = [], None, 0, 0
    for f in sorted(d.iterdir()):
        sz = f.stat().st_size
        if cur is None or cur_size + sz > 1_900_000_000:
            if cur is not None:
                cur.close()
            n += 1
            path = OUT / f"meb-kitaplar-{n:02d}.tar"
            parts.append(path)
            cur = tarfile.open(path, "w")
            cur_size = 0
        cur.add(f, arcname=f"meb/{f.name}")
        cur_size += sz
    if cur is not None:
        cur.close()
    upload(parts)


def meb_sayfa() -> None:
    """Kitap listesi sayfalarının HTML'ini olduğu gibi saklar (ayrıştırıcı geliştirmek için)."""
    paths = []
    for t in (1, 2):
        p = OUT / f"meb-type{t}.html"
        p.write_bytes(fetch(f"http://aokul.gov.tr/Kitaplar/Kitaplar.aspx?type={t}"))
        paths.append(p)
        summary(f"- type={t}: {p.stat().st_size} bayt")
    upload(paths)


_LANG = re.compile(r"almanca|fransızca|fransizca|ingilizce|İngilizce|yabancı dil|arapça|rusça|ispanyolca|italyanca", re.I)


def parse_meb(h: str, base: str = "http://aokul.gov.tr/Kitaplar/") -> list[dict]:
    """Kitap sayfasındaki (ders başlığı, PDF bağlantısı) çiftleri, sayfadaki sırayla."""
    ev = []
    for m in re.finditer(r'<h3 class="baslik"><a href="">([^<]+)</a></h3>', h):
        ev.append((m.start(), "baslik", html.unescape(m.group(1)).strip()))
    for m in re.finditer(r"""<a href=['"]([^'"]+\.pdf)['"]""", h, re.I):
        ev.append((m.start(), "pdf", html.unescape(m.group(1)).strip()))
    ev.sort()
    out, title = [], None
    for _, kind, v in ev:
        if kind == "baslik":
            title = re.sub(r"\s+PDF$", "", v).strip()
        else:
            out.append({"baslik": title or "", "url": urllib.parse.urljoin(base, v)})
    return out


def _quote(url: str) -> str:
    p = urllib.parse.urlsplit(url)
    return urllib.parse.urlunsplit((p.scheme, p.netloc, urllib.parse.quote(p.path), p.query, p.fragment))


def meb_kur() -> None:
    """MEB kitaplarını indirir, telefondaki PDF motoruyla (PDFium) okur ve
    kütüphane veritabanını burada kurar; yalnızca sonuç yüklenir."""
    sys.path.insert(0, str(Path(__file__).parent))
    import kutuphane_hazirla as kh  # noqa: PLC0415

    books: dict[str, dict] = {}
    for t, level in ((1, "Açık Öğretim Ortaokulu"), (2, "Açık Öğretim Lisesi")):
        for it in parse_meb(fetch(f"http://aokul.gov.tr/Kitaplar/Kitaplar.aspx?type={t}").decode("utf-8", "replace")):
            if _LANG.search(it["baslik"]) or _LANG.search(it["url"]):
                continue
            key = urllib.parse.unquote(it["url"].rsplit("/", 1)[-1]).lower()
            b = books.setdefault(key, {"url": it["url"], "titles": [], "level": level})
            short = re.sub(r"\s*\(.*?\)", "", it["baslik"]).strip()
            if short and short not in b["titles"]:
                b["titles"].append(short)
    items = list(books.values())
    summary(f"## MEB kitapları\n\n- {len(items)} benzersiz kitap (yabancı dil kitapları hariç)")
    out = OUT / "meb"
    out.mkdir(parents=True, exist_ok=True)
    builder = kh.Builder(out / "kutuphane.sqlite")
    report = []
    pdf_lock = threading.Lock()

    def work(i_item):
        i, item = i_item
        title = " / ".join(item["titles"][:2]) or item["url"].rsplit("/", 1)[-1]
        title = f"{title} ({item['level']})"
        p = OUT / f"gecici_{i}.pdf"
        try:
            p.write_bytes(fetch(_quote(item["url"]), timeout=900))
            with pdf_lock:  # PDFium iş parçacığı güvenli değil: indirme paralel, okuma sırayla
                pages = kh.pdf_pages(str(p))
        finally:
            if p.exists():
                p.unlink()
        chunks, info = kh.book_chunks(pages, title)
        return title, item["url"], chunks, info, len(pages)

    with cf.ThreadPoolExecutor(4) as ex:
        futs = {ex.submit(work, (i, it)): it for i, it in enumerate(items)}
        for f in cf.as_completed(futs):
            try:
                title, url, chunks, info, npages = f.result()
            except Exception as e:  # noqa: BLE001
                report.append(f"HATA | {futs[f]['url']} | {e}")
                continue
            if chunks is None:
                report.append(f"ATLANDI | {title} | {info}")
                continue
            builder.add_document(title, "meb:" + url.rsplit("/", 1)[-1], chunks, pages=npages)
            report.append(f"TAMAM | {title} | {info}")
            print(report[-1], flush=True)
    builder.finish()
    kh.meb_manifest(out, time.strftime("%Y-%m-%d"), builder.doc_id, builder.chunk_id)
    (out / "rapor.txt").write_text("\n".join(sorted(report)), encoding="utf-8")
    ok = sum(1 for r in report if r.startswith("TAMAM"))
    summary(f"- kurulan: {ok}, atlanan/hata: {len(report) - ok}, veritabanı {(out / 'kutuphane.sqlite').stat().st_size / 1e6:.0f} MB\n")
    for r in sorted(report):
        summary(f"- {r}")
    for n in ("kutuphane.sqlite", "kutuphane.json", "rapor.txt"):
        (out / n).rename(OUT / f"meb-{n}")
    upload([OUT / "meb-kutuphane.sqlite", OUT / "meb-kutuphane.json", OUT / "meb-rapor.txt"])


SINAV_SAYFALARI = [
    "https://osym.gov.tr/2025ales1-temel-soru-kitapcigi-ve-cevap-anahtari-yayimlandi",
    "https://osym.gov.tr/2025ales2-temel-soru-kitapcigi-ve-cevap-anahtari-yayimlandi",
    "https://osym.gov.tr/2025ales3-temel-soru-kitapcigi-ve-cevap-anahtari-yayimlandi",
    "https://osym.gov.tr/2025yds1-temel-soru-kitapciklari-ve-cevap-anahtarlari-yayimlandi",
    "https://osym.gov.tr/2025ydsingilizce-temel-soru-kitapcigi-ve-cevap-anahtari-yayimlandi",
    "https://osym.gov.tr/2024yokdil1-sinavi-temel-soru-kitapciklari-ve-cevap-anahtarlari-yayimlandi",
]


def sinav_indir() -> None:
    """ÖSYM'nin yayımladığı çıkmış soru kitapçıkları ve cevap anahtarları
    (yalnızca doğruluk ölçmek için; kişisel kullanım)."""
    d = OUT / "sinav"
    d.mkdir(exist_ok=True)
    found = []
    paths_html: list[Path] = []
    for page in SINAV_SAYFALARI:
        try:
            body = fetch(page).decode("utf-8", "replace")
        except Exception as e:  # noqa: BLE001
            summary(f"- HATA {page}: {e}")
            continue
        exam = page.rsplit("/", 1)[-1].split("-")[0]
        hp = d / f"sinav-sayfa-{exam}.html"
        hp.write_text(body, encoding="utf-8")
        paths_html.append(hp)
        for href, label in ANCHOR.findall(body):
            url = urllib.parse.urljoin(page, html.unescape(href.strip()))
            if not url.lower().split("?")[0].endswith(".pdf") or "yasakli" in url.lower():
                continue
            text = re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", label))).strip()
            found.append((exam, text, url))
    paths = []
    for i, (exam, text, url) in enumerate(found):
        name = f"sinav-{exam}-{i:02d}-" + re.sub(r"[^A-Za-z0-9._-]+", "_", urllib.parse.unquote(url.rsplit("/", 1)[-1]))[-60:]
        p = d / name
        try:
            p.write_bytes(fetch(_quote(url), timeout=300))
        except Exception as e:  # noqa: BLE001
            summary(f"- HATA {url}: {e}")
            continue
        paths.append(p)
        summary(f"- {exam} · {text} · `{name}` ({p.stat().st_size / 1e6:.1f} MB)")
    (d / "sinav-liste.json").write_text(
        json.dumps([{"sinav": e, "baslik": t, "url": u} for e, t, u in found], ensure_ascii=False, indent=1), encoding="utf-8"
    )
    upload(paths + paths_html + [d / "sinav-liste.json"])


def sozluk_indir() -> None:
    """Türkçe Vikisözlük'teki (kaikki.org çıkarımı) İngilizce maddeleri: kelime,
    tür, Türkçe anlamlar. Lisans: CC BY-SA (Vikisözlük katkıcıları)."""
    import gzip

    url = "https://kaikki.org/trwiktionary/raw-wiktextract-data.jsonl.gz"
    raw = OUT / "trwiktionary.jsonl.gz"
    subprocess.run(["curl", "-sSL", "--retry", "5", "-A", UA, "-o", str(raw), url], check=True)
    summary(f"## Vikisözlük\n\n- indirilen: {raw.stat().st_size / 1e6:.0f} MB")
    out = OUT / "sozluk-tr-en.jsonl"
    n = 0
    langs: dict[str, int] = {}
    with gzip.open(raw, "rt", encoding="utf-8") as src, open(out, "w", encoding="utf-8") as dst:
        for line in src:
            try:
                e = json.loads(line)
            except Exception:  # noqa: BLE001
                continue
            code = e.get("lang_code") or ""
            langs[code] = langs.get(code, 0) + 1
            if code != "en":
                continue
            glosses = [g for s_ in e.get("senses", []) for g in s_.get("glosses", [])]
            if not glosses:
                continue
            dst.write(json.dumps({"word": e.get("word"), "pos": e.get("pos"), "tr": glosses[:6]}, ensure_ascii=False) + "\n")
            n += 1
    top = sorted(langs.items(), key=lambda x: -x[1])[:8]
    summary(f"- İngilizce madde: {n}\n- diller: {top}")
    upload([out])


# ---------------------------------------------------------------- Vikipedi

def vikipedi_indir() -> None:
    url = "https://dumps.wikimedia.org/trwiki/latest/trwiki-latest-pages-articles.xml.bz2"
    p = OUT / "trwiki-latest-pages-articles.xml.bz2"
    subprocess.run(["curl", "-sSL", "--retry", "5", "-A", UA, "-o", str(p), url], check=True)
    size = p.stat().st_size
    summary(f"## Vikipedi dökümü\n\n- {size / 1e9:.2f} GB")
    if size > 1_950_000_000:
        subprocess.run(["split", "-b", "1900M", "-d", "-a", "2", str(p), str(p) + ".part"], check=True)
        p.unlink()
        upload(sorted(OUT.glob("trwiki-latest-pages-articles.xml.bz2.part*")))
    else:
        upload([p])


if __name__ == "__main__":
    {"meb-kesif": meb_kesif, "meb-sayfa": meb_sayfa, "meb-kur": meb_kur, "sinav-indir": sinav_indir, "sozluk-indir": sozluk_indir, "meb-indir": meb_indir, "vikipedi-indir": vikipedi_indir}[sys.argv[1]]()
