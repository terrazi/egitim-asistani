#!/usr/bin/env python3
"""Hazır bilgi kütüphanelerini (Türkçe Vikipedi, MEB açık öğretim kitapları)
uygulamanın okuyabildiği arama veritabanına ve kütüphane paketine çevirir.

  # Vikipedi (WikiExtractor --json çıktısından)
  python3 tools/kutuphane_hazirla.py vikipedi --girdi out/ --cikti yapim/vikipedi --tarih 2026-11-01

  # MEB kitapları (PDF klasörü + liste.json)
  python3 tools/kutuphane_hazirla.py meb --girdi meb/ --cikti yapim/meb

  # Paket (tar, 1,9 GB'lık parçalar): kütüphaneler + isteğe bağlı hazır öğrenilmiş kitaplar
  python3 tools/kutuphane_hazirla.py paketle --kutuphane yapim/vikipedi --kutuphane yapim/meb \\
      [--hazir indeks.sqlite] --cikti egitim-asistani-kutuphane.tar

  # Katlama denetimi için örnekler (test/katlama_ornekleri.json)
  python3 tools/kutuphane_hazirla.py katlama-ornekleri --girdi out/ --cikti test/katlama_ornekleri.json

Veritabanı şeması uygulamadaki IndexStore ile aynıdır; tek fark, yer
kazanmak için FTS tablosunun metni saklamamasıdır (content='').
Arama katlaması (tr_fold) lib/core/turkish_text.dart'taki trFold ile
birebir aynıdır; test/katlama_test.dart bunu denetler.
"""
import argparse
import glob
import json
import os
import re
import sqlite3
import sys
import tarfile
import time
from pathlib import Path

# ------------------------------------------------------------------ katlama

_INVISIBLE = re.compile("[\x00-\x08\x0e-\x1f­​-‍⁠﻿￾￿]")
_PRIVATE_USE = re.compile("[-]")
_FOLD = str.maketrans({"ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ş": "s", "ü": "u", "â": "a", "î": "i", "û": "u", "é": "e"})
_NONWORD = re.compile("[^a-z0-9]+")


def tr_clean_invisible(s: str) -> str:
    return _PRIVATE_USE.sub(" ", _INVISIBLE.sub("", s))


def tr_lower(s: str) -> str:
    return s.replace("I", "ı").replace("İ", "i").lower()


def tr_fold(s: str) -> str:
    return _NONWORD.sub(" ", tr_lower(tr_clean_invisible(s)).translate(_FOLD)).strip()


# ------------------------------------------------------------------ veritabanı

SCHEMA = [
    """CREATE TABLE documents(
         id INTEGER PRIMARY KEY,
         title TEXT NOT NULL,
         path TEXT NOT NULL,
         pages INTEGER NOT NULL DEFAULT 0,
         status TEXT NOT NULL DEFAULT 'processing',
         created_at INTEGER NOT NULL)""",
    """CREATE TABLE chunks(
         id INTEGER PRIMARY KEY,
         doc_id INTEGER NOT NULL,
         page INTEGER NOT NULL,
         heading TEXT NOT NULL,
         text TEXT NOT NULL,
         embedding BLOB)""",
    "CREATE INDEX idx_chunks_doc ON chunks(doc_id)",
    "CREATE VIRTUAL TABLE chunks_fts USING fts5(folded, tokenize = 'unicode61', content = '')",
    "CREATE VIRTUAL TABLE chunks_vocab USING fts5vocab('chunks_fts', 'row')",
    "CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT)",
    """CREATE TABLE concepts(
        id INTEGER PRIMARY KEY,
        doc_id INTEGER NOT NULL,
        term TEXT NOT NULL,
        term_folded TEXT NOT NULL,
        definition TEXT NOT NULL,
        page INTEGER NOT NULL,
        kind TEXT NOT NULL)""",
    "CREATE INDEX idx_concepts_doc ON concepts(doc_id)",
    "CREATE VIRTUAL TABLE concepts_fts USING fts5(term_folded, def_folded, tokenize = 'unicode61')",
]


class Builder:
    def __init__(self, path: Path):
        if path.exists():
            path.unlink()
        self.db = sqlite3.connect(str(path))
        self.db.execute("PRAGMA journal_mode=OFF")
        self.db.execute("PRAGMA synchronous=OFF")
        for sql in SCHEMA:
            self.db.execute(sql)
        self.doc_id = 0
        self.chunk_id = 0
        self.now = int(time.time() * 1000)

    def add_document(self, title: str, path: str, chunks: list[tuple[int, str, str]], pages: int = 1) -> None:
        """chunks: (sayfa, başlık, metin)"""
        if not chunks:
            return
        self.doc_id += 1
        self.db.execute(
            "INSERT INTO documents(id, title, path, pages, status, created_at) VALUES (?, ?, ?, ?, 'ready', ?)",
            (self.doc_id, title, path, pages, self.now),
        )
        for page, heading, text in chunks:
            self.chunk_id += 1
            self.db.execute(
                "INSERT INTO chunks(id, doc_id, page, heading, text, embedding) VALUES (?, ?, ?, ?, ?, NULL)",
                (self.chunk_id, self.doc_id, page, heading, text),
            )
            self.db.execute("INSERT INTO chunks_fts(rowid, folded) VALUES (?, ?)", (self.chunk_id, tr_fold(f"{heading} {text}")))

    def finish(self) -> None:
        # Sözlükte kelimenin kendisiyle hızlı arama (büyük/küçük harf duyarsız).
        self.db.execute("CREATE INDEX IF NOT EXISTS idx_documents_title ON documents(title COLLATE NOCASE)")
        self.db.commit()
        self.db.execute("INSERT INTO chunks_fts(chunks_fts) VALUES ('optimize')")
        self.db.commit()
        self.db.execute("VACUUM")
        self.db.close()


def write_manifest(out: Path, **fields) -> None:
    db = out / "kutuphane.sqlite"
    fields["bayt"] = db.stat().st_size
    fields["dosya"] = "kutuphane.sqlite"
    (out / "kutuphane.json").write_text(json.dumps(fields, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps(fields, ensure_ascii=False))


def chunk_paragraphs(paragraphs: list[str], target_words: int = 150, max_words: int = 230) -> list[str]:
    out, cur, n = [], [], 0
    for p in paragraphs:
        w = len(p.split())
        if cur and n + w > max_words:
            out.append(" ".join(cur))
            cur, n = [], 0
        if w > max_words:  # çok uzun paragrafı cümle sınırlarından böl
            sentences = re.split(r"(?<=[.!?])\s+", p)
            for s in sentences:
                sw = len(s.split())
                if cur and n + sw > max_words:
                    out.append(" ".join(cur))
                    cur, n = [], 0
                cur.append(s)
                n += sw
            continue
        cur.append(p)
        n += w
        if n >= target_words:
            out.append(" ".join(cur))
            cur, n = [], 0
    if cur:
        out.append(" ".join(cur))
    return out


# ------------------------------------------------------------------ Vikipedi

_DISAMBIG = re.compile(r"anlam ayrımı|şunlara atıfta bulunabilir|şu anlamlara gelebilir|aşağıdakilerden birini", re.I)


def vikipedi(args) -> None:
    out = Path(args.cikti)
    out.mkdir(parents=True, exist_ok=True)
    b = Builder(out / "kutuphane.sqlite")
    kept = skipped = 0
    max_chars = args.azami
    files = [f for g in args.girdi for f in sorted(glob.glob(os.path.join(g, "*", "wiki_*")))]
    for fi, f in enumerate(files):
        with open(f, encoding="utf-8") as fh:
            for line in fh:
                a = json.loads(line)
                title, text = a["title"].strip(), a["text"].strip()
                if len(text) < args.en_az or _DISAMBIG.search(title) or _DISAMBIG.search(text[:300]):
                    skipped += 1
                    continue
                paras = [p.strip() for p in text.split("\n") if len(p.strip()) > 1]
                # Uzun maddelerde giriş ve ilk bölümler (en bilgilendirici kısım).
                acc, total = [], 0
                for p in paras:
                    if total + len(p) > max_chars and acc:
                        break
                    acc.append(p)
                    total += len(p)
                chunks = chunk_paragraphs(acc)
                b.add_document(title, f"vikipedi:{a['id']}", [(1, title, c) for c in chunks])
                kept += 1
        if fi % 10 == 0:
            print(f"{fi + 1}/{len(files)} dosya, {kept} madde, {b.chunk_id} parça", flush=True)
    b.db.execute("INSERT INTO meta(key, value) VALUES ('kutuphane', 'vikipedi')")
    b.finish()
    write_manifest(
        out,
        tur="kutuphane",
        id="vikipedi",
        ad="Türkçe Vikipedi",
        kisa="Vikipedi",
        oncelik=3,
        aciklama="Genel kültür ansiklopedisi (maddelerin giriş ve ilk bölümleri)",
        lisans="İçerik: tr.wikipedia.org katkıcıları · CC BY-SA 4.0",
        tarih=args.tarih,
        belge=kept,
        parca=b.chunk_id,
    )
    print(f"atlanan: {skipped}")


# ------------------------------------------------------------------ MEB

def pdf_pages(path: str) -> list[str]:
    """Telefondaki okuyucuyla aynı motor (PDFium). Heceleme işaretleri (U+0002 /
    U+FFFE) tr_clean_invisible ile temizlenir; iki yol aynı metni verir."""
    import pypdfium2 as pdfium

    pdf = pdfium.PdfDocument(path)
    pages = []
    for i in range(len(pdf)):
        page = pdf[i]
        tp = page.get_textpage()
        pages.append(tp.get_text_range())
        tp.close()
        page.close()
    pdf.close()
    return pages


def book_chunks(pages: list[str], title: str) -> tuple[list[tuple[int, str, str]] | None, str]:
    """Kitabın parçaları ve kısa rapor; okunamayan (taranmış / bozuk yazı tipli) kitapta None."""
    empty = sum(1 for p in pages if len(p.strip()) < 30)
    tr = sum(len(re.findall("[ğışçöüĞİŞÇÖÜ]", p)) for p in pages)
    letters = sum(len(re.findall(r"[A-Za-zğışçöüĞİŞÇÖÜ]", p)) for p in pages) or 1
    info = f"sayfa={len(pages)} boş={empty} türkçe_oranı={tr / letters:.3f}"
    # Yazı tipi kodlaması bozuk PDF'lerde Türkçe harf oranı çok düşük olur.
    if (letters > 5000 and tr / letters < 0.01) or empty > len(pages) * 0.5:
        return None, info
    chunks = []
    for i, p in enumerate(pages):
        for c in page_chunks(p):
            chunks.append((i + 1, title, c))
    return chunks, f"{info} parça={len(chunks)}"


_HYPHEN_BREAK = re.compile(r"(\w)-\s*\n\s*(\w)")


def page_chunks(text: str) -> list[str]:
    text = _HYPHEN_BREAK.sub(r"\1\2", tr_clean_invisible(text))
    lines = [re.sub(r"\s+", " ", l).strip() for l in text.split("\n")]
    paras, cur = [], []
    for l in lines:
        if not l:
            if cur:
                paras.append(" ".join(cur))
                cur = []
            continue
        cur.append(l)
    if cur:
        paras.append(" ".join(cur))
    return [c for c in chunk_paragraphs(paras, target_words=140, max_words=200) if len(c) > 40]


def meb(args) -> None:
    out = Path(args.cikti)
    out.mkdir(parents=True, exist_ok=True)
    listing = {}
    lp = Path(args.girdi) / "liste.json"
    if lp.exists():
        for i, item in enumerate(json.loads(lp.read_text(encoding="utf-8"))):
            listing[i] = item
    b = Builder(out / "kutuphane.sqlite")
    report = []
    pdfs = sorted(glob.glob(os.path.join(args.girdi, "*.pdf")))
    for f in pdfs:
        name = Path(f).name
        m = re.match(r"(\d{4})_", name)
        item = listing.get(int(m.group(1))) if m else None
        title = (item or {}).get("text") or Path(f).stem
        title = re.sub(r"\s+", " ", title).strip() or Path(f).stem
        try:
            pages = pdf_pages(f)
        except Exception as e:  # noqa: BLE001
            report.append((name, "HATA", str(e)))
            continue
        chunks, info = book_chunks(pages, title)
        if chunks is None:
            report.append((name, "ATLANDI", info))
            continue
        b.add_document(title, f"meb:{name}", chunks, pages=len(pages))
        report.append((name, "TAMAM", f"{title} · {info}"))
        print(report[-1], flush=True)
    b.finish()
    meb_manifest(out, args.tarih, b.doc_id, b.chunk_id)
    (out / "rapor.txt").write_text("\n".join(" | ".join(r) for r in report), encoding="utf-8")


def meb_manifest(out: Path, tarih: str, books: int, chunks: int) -> None:
    write_manifest(
        out,
        tur="kutuphane",
        id="meb",
        ad="MEB Açık Öğretim Kitapları",
        kisa="MEB",
        oncelik=2,
        aciklama="Açık Öğretim Lisesi ve Açık Öğretim Ortaokulu ders kitapları",
        lisans="Millî Eğitim Bakanlığı · yalnızca kişisel kullanım",
        tarih=tarih,
        belge=books,
        parca=chunks,
    )


# ------------------------------------------------------------------ İngilizce–Türkçe sözlük

_POS_TR = {"n": "isim", "v": "fiil", "a": "sıfat", "s": "sıfat", "r": "zarf",
           "noun": "isim", "verb": "fiil", "adj": "sıfat", "adv": "zarf", "phrase": "deyim", "prep": "edat",
           "conj": "bağlaç", "pron": "zamir", "intj": "ünlem", "particle": "edat", "name": "özel ad"}


def _wordnet(wn_dir: Path) -> dict[str, dict[str, list[tuple[str, list[str]]]]]:
    """lemma → tür → [(İngilizce tanım, eş anlamlılar)], kullanım sıklığı sırasıyla."""
    synsets: dict[tuple[str, str], tuple[str, list[str]]] = {}
    for pos, fname in (("n", "noun"), ("v", "verb"), ("a", "adj"), ("r", "adv")):
        for line in open(wn_dir / f"data.{fname}", encoding="utf-8", errors="replace"):
            if line.startswith("  "):
                continue
            head, _, gloss = line.partition(" | ")
            parts = head.split()
            offset, n = parts[0], int(parts[3], 16)
            words = [parts[4 + 2 * i].replace("_", " ") for i in range(n)]
            words = [re.sub(r"\(\w+\)$", "", w) for w in words]
            definition = gloss.split("; \"")[0].split(";  \"")[0].strip().rstrip(";").strip()
            synsets[(pos, offset)] = (definition, words)
    out: dict[str, dict[str, list[tuple[str, list[str]]]]] = {}
    for pos, fname in (("n", "noun"), ("v", "verb"), ("a", "adj"), ("r", "adv")):
        for line in open(wn_dir / f"index.{fname}", encoding="utf-8", errors="replace"):
            if line.startswith("  "):
                continue
            parts = line.split()
            lemma = parts[0].replace("_", " ")
            synset_cnt = int(parts[2])
            offsets = parts[-synset_cnt:]
            senses = []
            for off in offsets[:4]:
                d, words = synsets.get((pos, off), ("", []))
                if d:
                    senses.append((d, [w for w in words if w.lower() != lemma][:4]))
            if senses:
                out.setdefault(lemma, {})[pos] = senses
    return out


def sozluk(args) -> None:
    out = Path(args.cikti)
    out.mkdir(parents=True, exist_ok=True)
    wn = _wordnet(Path(args.wordnet))
    tr: dict[str, dict[str, list[str]]] = {}
    for line in open(args.vikisozluk, encoding="utf-8"):
        e = json.loads(line)
        w = (e.get("word") or "").strip()
        if not w:
            continue
        tr.setdefault(w.lower(), {}).setdefault(e.get("pos") or "", []).extend(e.get("tr") or [])
    words = sorted(set(tr) | set(wn))
    b = Builder(out / "kutuphane.sqlite")
    for w in words:
        parts = []
        trs = tr.get(w, {})
        wns = wn.get(w, {})
        tr_all = []
        for pos, gl in trs.items():
            label = _POS_TR.get(pos, pos)
            items = "; ".join(dict.fromkeys(g.strip().rstrip(".") for g in gl if g.strip()))[:240]
            if items:
                tr_all.append(f"({label}) {items}" if label else items)
        if tr_all:
            parts.append("Türkçe: " + " · ".join(tr_all) + ".")
        en_all, syn_all = [], []
        for pos, senses in wns.items():
            defs = "; ".join(d for d, _ in senses[:3])
            en_all.append(f"({_POS_TR[pos]}) {defs}")
            for _, syn in senses:
                syn_all.extend(syn)
        if en_all:
            parts.append("İngilizce: " + " · ".join(en_all) + ".")
        syn = list(dict.fromkeys(syn_all))[:8]
        if syn:
            parts.append("Eş anlamlılar: " + ", ".join(syn) + ".")
        if not parts:
            continue
        text = f"{w}: " + " ".join(parts)
        b.add_document(w, f"sozluk:{w}", [(1, w, text[:900])])
    b.finish()
    write_manifest(
        out,
        tur="kutuphane",
        id="sozluk",
        ad="İngilizce–Türkçe Sözlük",
        kisa="Sözlük",
        oncelik=5,
        genel_arama=False,
        aciklama="İngilizce kelimelerin Türkçe anlamları, İngilizce tanımları ve eş anlamlıları",
        lisans="Türkçe anlamlar: Vikisözlük katkıcıları (CC BY-SA 4.0) · İngilizce tanımlar: WordNet 3.1, Princeton Üniversitesi",
        tarih=args.tarih,
        belge=b.doc_id,
        parca=b.chunk_id,
    )


# ------------------------------------------------------------------ tekilleştirme

def tekille(args) -> None:
    """Aynı metni taşıyan parçaları (iki dönemde aynı kitap, aynı sayfa) atarak
    kütüphaneyi yeniden kurar; içeriği tamamen tekrar olan kitap düşer."""
    src = Path(args.girdi)
    old_manifest = json.loads((src / "kutuphane.json").read_text(encoding="utf-8"))
    out = Path(args.cikti)
    out.mkdir(parents=True, exist_ok=True)
    old = sqlite3.connect(str(src / "kutuphane.sqlite"))
    b = Builder(out / "kutuphane.sqlite")
    seen: set[str] = set()
    dropped_chunks = dropped_docs = 0
    docs = old.execute("SELECT id, title, path, pages FROM documents ORDER BY title").fetchall()
    for doc_id, title, path, pages in docs:
        chunks = []
        for page, heading, text in old.execute(
            "SELECT page, heading, text FROM chunks WHERE doc_id = ? ORDER BY id", (doc_id,)
        ):
            key = re.sub(r"^\d+\s+", "", tr_fold(text))[:400]
            if len(key) > 60 and key in seen:
                dropped_chunks += 1
                continue
            seen.add(key)
            chunks.append((page, heading, text))
        if len(chunks) < 5:
            dropped_docs += 1
            continue
        b.add_document(title, path, chunks, pages=pages)
    b.finish()
    m = {k: v for k, v in old_manifest.items() if k not in ("bayt", "dosya", "belge", "parca")}
    write_manifest(out, **m, belge=b.doc_id, parca=b.chunk_id)
    print(f"atılan tekrar parça: {dropped_chunks}, tamamen tekrar kitap: {dropped_docs}")


# ------------------------------------------------------------------ paket

def paketle(args) -> None:
    out = Path(args.cikti)
    entries = []  # (arcname, path)
    for k in args.kutuphane or []:
        d = Path(k)
        man = json.loads((d / "kutuphane.json").read_text(encoding="utf-8"))
        for n in ("kutuphane.json", "kutuphane.sqlite"):
            entries.append((f"{man['id']}/{n}", d / n))
    if args.hazir:
        entries.append(("hazir-kitaplar/indeks.sqlite", Path(args.hazir)))
    manifest = {
        "tur": "kutuphane",
        "surum": 1,
        "files": [{"name": a, "bytes": p.stat().st_size} for a, p in entries],
    }
    mpath = out.with_suffix(".manifest.json")
    mpath.write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    with tarfile.open(out, "w", format=tarfile.USTAR_FORMAT if all(len(a) < 100 for a, _ in entries) else tarfile.PAX_FORMAT) as t:
        t.add(mpath, arcname="manifest.json")
        for a, p in entries:
            t.add(p, arcname=a)
    mpath.unlink()
    size = out.stat().st_size
    print(f"{out}: {size / 1e9:.2f} GB")
    if size > args.parca_mb * (1 << 20):
        # Telefona kolay aktarmak için parçalara böl (.001, .002…); uygulama sırayla birleştirir.
        with open(out, "rb") as src:
            i = 0
            while True:
                buf = src.read(args.parca_mb * (1 << 20))
                if not buf:
                    break
                i += 1
                Path(f"{out}.{i:03d}").write_bytes(buf)
        out.unlink()
        print(f"{i} parçaya bölündü")


# ------------------------------------------------------------------ katlama örnekleri

def katlama_ornekleri(args) -> None:
    samples = [
        "İSTANBUL", "Iğdır", "ıIİi", "Türkiye'nin başkenti Ankara'dır.", "ÇĞİÖŞÜ çğıöşü", "Âşık Veysel", "Mîrî", "Kûfe",
        "café é É", "Ahmet Mid­hat", "baş\u0002langıcından", "Ya￾vuz", "ok işareti", "Kelvin K",
        "Ελληνικά", "Кириллица", "العربية", "日本語", "emoji 😀 test", "ȧb", "1923-1938", "x²", "Ǆ ǅ ǆ", "ß ẞ",
        "  çok   boşluk  ", "TÜRKÇE İÇİN ı I i İ", "Hz. Muhammed (s.a.v.)", "ﬁ ligatür", "Œuvre", "Ðđ Ŋŋ Ħħ",
    ]
    files = sorted(glob.glob(os.path.join(args.girdi, "*", "wiki_*")))[:3]
    for f in files:
        with open(f, encoding="utf-8") as fh:
            for i, line in enumerate(fh):
                if i % 40 == 0:
                    samples.append(json.loads(line)["text"][:600])
                if len(samples) > 400:
                    break
    data = [[s, tr_fold(s)] for s in samples]
    Path(args.cikti).write_text(json.dumps(data, ensure_ascii=False, indent=0), encoding="utf-8")
    print(f"{len(data)} örnek")


def main() -> None:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    v = sub.add_parser("vikipedi")
    v.add_argument("--girdi", required=True, action="append")
    v.add_argument("--cikti", required=True)
    v.add_argument("--tarih", default=time.strftime("%Y-%m-%d"))
    v.add_argument("--en-az", dest="en_az", type=int, default=200)
    v.add_argument("--azami", type=int, default=5000)
    m = sub.add_parser("meb")
    m.add_argument("--girdi", required=True)
    m.add_argument("--cikti", required=True)
    m.add_argument("--tarih", default=time.strftime("%Y-%m-%d"))
    p = sub.add_parser("paketle")
    p.add_argument("--kutuphane", action="append")
    p.add_argument("--hazir")
    p.add_argument("--cikti", required=True)
    p.add_argument("--parca-mb", dest="parca_mb", type=int, default=1900)
    so = sub.add_parser("sozluk")
    so.add_argument("--wordnet", required=True)
    so.add_argument("--vikisozluk", required=True)
    so.add_argument("--cikti", required=True)
    so.add_argument("--tarih", default=time.strftime("%Y-%m-%d"))
    t = sub.add_parser("tekille")
    t.add_argument("--girdi", required=True)
    t.add_argument("--cikti", required=True)
    k = sub.add_parser("katlama-ornekleri")
    k.add_argument("--girdi", required=True)
    k.add_argument("--cikti", required=True)
    a = ap.parse_args()
    {"vikipedi": vikipedi, "meb": meb, "tekille": tekille, "sozluk": sozluk, "paketle": paketle, "katlama-ornekleri": katlama_ornekleri}[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main())
