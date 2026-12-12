#!/usr/bin/env python3
"""Eğitim verisini hazırlar: her soru için programın istemi (egitim_verisi_test.dart
çıktısı) ve modelin yazması gereken cevap (programın biçim kuralına uyan satırlar).

  Sözel (YDS, ALES): her seçenek için "A) baş: gerekçe | DOĞRU/YANLIŞ", sonra "CEVAP: harf".
      Doğru seçeneğin gerekçesi açıklamalı çözümden, öteki seçeneklerinki çözümde o
      seçenekten söz eden cümleden; söz edilmiyorsa kısa genel gerekçe.
  Sayısal: BİLİNMEYEN / DENKLEM / İSTENEN / SONUÇ / CEVAP (çözümdeki satırlar).
  Mantık: koşul dili (KİŞİLER / DEĞERLER / KOŞUL / SORU / seçenekler).

Kullanım: python3 tools/egitim/veri_hazirla.py egitim-istemleri.jsonl egitim.jsonl
"""
from __future__ import annotations

import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent

# solver.dart buildGrammar: r ::= [^\n|]{16,140}
REASON_MIN, REASON_MAX = 16, 140
# solver.dart parseVerdicts'in seçenek etiketi kalıpları (gerekçede geçerse satırı böler)
LETTER_MARK = re.compile(r"(?<!\w)\(?([A-Ea-e])(?:\s?[).:\-–]|\s+(?:seçeneği|şıkkı|şık)(?!\w)\s*[:,\-–]?)")
ROMAN_MARK = re.compile(r"(?<!\w)(IV|V|I{1,3})\s?[).:\-–]")
DIGIT_MARK = re.compile(r"(?<!\w)(\d{1,2})\s?[).:\-–]")
ROMAN_TOKEN = re.compile(r"(?<![A-Za-z])(IV|V|I{1,3})(?![A-Za-z])")


def answers_by_text() -> dict[str, str]:
    out = {}
    for line in (ROOT / "assets/quiz/sorular.jsonl").read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        m = json.loads(line)
        out[re.sub(r"^\s*\d{1,4}\s*\.\s*", "", m["text"]).strip()] = m["answer"]
    return out


def explanation_body(cozum: str) -> str:
    s = re.sub(r"^(Thinking|Düşünme):\s*", "", cozum.strip())
    s = re.sub(r"\s*(Answer|Cevap):\s*[A-E]\)\s.*$", "", s, flags=re.S)
    return s.strip()


def sentences(text: str) -> list[str]:
    parts = re.split(r"(?<=[.!?])\s+", text)
    return [p.strip() for p in parts if p.strip()]


OTHERS = re.compile(r"^(Diğerleri|Diğer seçenekler|Öteki seçenekler|Ötekiler|Kalan seçenekler|The others|Other options|"
                    r"The other options|The rest|All the others|None of the others)\b", re.I)


def clean_reason(text: str, labels: list[str], roman: bool, digits: bool) -> str:
    s = text.replace("|", "/").replace("\n", " ")
    # Baştaki seçenek listesi ("D ve E parçaya aykırıdır", "C'deki ...") satırın kendisinde belli
    s = re.sub(r"^\(?[A-E]\)?(?:'[a-zçğıöşü]+)?(?:(?:,\s*|\s+ve\s+|\s*/\s*)\(?[A-E]\)?(?:'[a-zçğıöşü]+)?)*\s+", "", s)
    s = re.sub(r"\s*\([A-E](?:\s*(?:,|ve|/)\s*[A-E])*\)", "", s)  # "(B)" göndermeleri
    s = LETTER_MARK.sub(lambda m: m.group(1) + " ", s)
    if roman:
        s = ROMAN_MARK.sub(lambda m: m.group(1) + " ", s)
    if digits:
        s = DIGIT_MARK.sub(lambda m: m.group(1) + " ", s)
    s = re.sub(r"\bCEVAP\b", "cevap", s)
    s = re.sub(r"\bCevap\s*:", "cevap", s)
    s = re.sub(r"\s+", " ", s).strip(" ,;:-–")
    if s and s[0].islower() and not s.startswith(("\"", "'")):
        s = s[0].upper() + s[1:]
    return s


def fit(text: str) -> str:
    """En çok 140 karakter: önce cümle/yan cümle sınırında, olmazsa sözcük sınırında kısaltılır."""
    if len(text) <= REASON_MAX:
        return text
    cut = text[:REASON_MAX]
    for sep in (". ", "; ", ", ", ": ", " - "):
        i = cut.rfind(sep)
        if i >= 60:
            return cut[:i].rstrip(" ,;:-")
    i = cut.rfind(" ")
    return cut[: i if i > 60 else REASON_MAX].rstrip(" ,;:-")


def mentions(sentence: str, letter: str, text: str, english: bool) -> bool:
    if re.search(rf"(?<![\wA-Za-z])\(?{letter}\)?(?:'[a-zçğıöşü]+)?(?=[\s,.)/:;]|$)", sentence):
        # tek harfli İngilizce "A" sözcüğü sayılmaz
        if not (english and letter == "A" and re.search(r"(?<!\w)A\s+[a-z]", sentence)):
            return True
    t = text.strip().lower().rstrip(".")
    if 2 <= len(t) <= 40:
        low = sentence.lower()
        if english:
            words = [w for w in re.split(r"[\s/]+", t) if len(w) > 2]
            return bool(words) and all(re.search(rf"\b{re.escape(w)}\b", low) for w in words)
        stem = t[: max(4, int(len(t) * 0.8))]
        return stem in low
    return False


def generic(english: bool, blank: bool, domain: str, fits: bool) -> str:
    if english:
        if fits:
            return "this is true according to the passage" if not blank else "this fits the sentence"
        return "does not fit the meaning and grammar of the blank" if blank else "the passage does not support this option"
    if fits:
        return "Parçada bu bilgiye yer verilmiştir" if domain == "paragraf" else "Bu bilgi soruyla uyuşuyor"
    if blank:
        return "Boşluğa anlam bakımından uymuyor"
    if domain == "paragraf":
        return "Parçada bu yargıyı destekleyen bir ifade yok"
    return "Soruda istenen bilgiye uymuyor"


def verbal_target(r: dict, answer: str) -> str | None:
    labels, heads = r["labels"], r["heads"]
    english = r["domain"] == "ingilizce"
    roman = r["oncullu"]
    digits = bool(labels) and labels[0].isdigit()
    body = explanation_body(r["cozum"])
    sents = sentences(body)
    blank = "----" in r["soru"] or "…" in r["soru"]
    opts = {o["letter"]: o["text"] for o in r["options"]}
    neg = r["negative"]

    if r["oncullu"]:
        ans_text = opts.get(answer, "")
        chosen = {s for s in ROMAN_TOKEN.findall(ans_text)}
        if not chosen:
            return None
        single = all(len(ROMAN_TOKEN.findall(t)) == 1 for t in opts.values())
        if single:
            if neg:
                return None  # tek cümle seçilen olumsuz soru: kurallar belirsiz
            truth = {lab: lab in chosen for lab in labels}
        else:
            truth = {lab: (lab in chosen) != neg for lab in labels}
        texts = dict(zip(labels, r["statements"]))
    else:
        if answer not in labels:
            return None
        truth = {lab: (lab == answer) != neg for lab in labels}
        texts = opts

    def mentioned(part: str, lab: str) -> bool:
        if r["oncullu"]:
            return bool(re.search(rf"(?<![A-Za-z]){lab}(?![A-Za-z])", part))
        return mentions(part, lab, texts.get(lab, ""), english)

    def own_text(lab: str) -> str:
        """Çözümde bu seçenekten söz eden kısım: önce ';' ile ayrılmış parça, kısa kalırsa bütün cümle."""
        out = []
        for sent in sents:
            if not mentioned(sent, lab):
                continue
            parts = [p for p in sent.split(";") if mentioned(p, lab)]
            piece = "; ".join(p.strip() for p in parts) if parts else sent
            if len(clean_reason(piece, labels, roman, digits)) < REASON_MIN:
                piece = sent
            out.append(piece)
        return " ".join(out)

    others = next((s for s in sents if OTHERS.match(s)), None)
    lines = []
    for lab, head in zip(labels, heads):
        is_answer = lab == answer if not r["oncullu"] else lab in {s for s in ROMAN_TOKEN.findall(opts.get(answer, ""))}
        own = own_text(lab)
        if is_answer:
            first = sents[0] if sents else body
            picked = first if (not own or own == first or first in own) else f"{first} {own}"
            reason = clean_reason(picked, labels, roman, digits)
            if len(reason) < REASON_MIN:
                reason = clean_reason(body, labels, roman, digits)
        else:
            reason = clean_reason(own, labels, roman, digits) if own else ""
            if len(reason) < REASON_MIN and others and not r["oncullu"]:
                reason = clean_reason(others, labels, roman, digits)
            if len(reason) < REASON_MIN:
                reason = generic(english, blank, r["domain"], truth[lab])
        reason = fit(reason)
        if len(reason) < REASON_MIN:
            reason = generic(english, blank, r["domain"], truth[lab])
        if "|" in reason or "\n" in reason:
            return None
        lines.append(f"{lab}) {head}: {reason} | {'DOĞRU' if truth[lab] else 'YANLIŞ'}")
    if r["kind"] == "dogruYanlis":
        return "\n".join(lines) + "\n"
    return "\n".join(lines) + f"\nCEVAP: {answer}"


MATH_TOK = re.compile(r"^(?:[-0-9xX+*/()., ^%!|;√π]|C\(|P\(|sqrt\(|ebob\(|ekok\(|mod\(|pi|sin\(|cos\(|tan\()+$")


def math_target(r: dict, answer: str) -> str | None:
    lines = {}
    for line in r["cozum"].splitlines():
        k, _, v = line.partition(": ")
        if k in ("BİLİNMEYEN", "DENKLEM", "İSTENEN", "SONUÇ"):
            lines[k] = v.strip()
    if len(lines) != 4 or not lines["BİLİNMEYEN"].startswith("x = "):
        return None
    unk = lines["BİLİNMEYEN"][4:]
    if len(unk) > 80:
        # biçim kuralı en çok 80 karakter: sözcük sınırında kısaltılır, açık parantez kapatılır
        cut = unk[:78]
        cut = cut[: max(cut.rfind(" "), cut.rfind(";"), cut.rfind(","))].rstrip(" ,;:(")
        cut += ")" * max(0, cut.count("(") - cut.count(")"))
        unk = cut
    if not (2 <= len(unk) <= 80):
        return None
    eq = lines["DENKLEM"]
    if eq.count("=") < 1:
        return None
    left, _, right = eq.partition("=")
    for side in (left, right, lines["İSTENEN"]):
        if not side or len(side) > 70 * 4 or not MATH_TOK.match(side):
            return None
    if "=" in right:  # grammar: side "=" side (tek eşittir)
        return None
    if not (1 <= len(lines["SONUÇ"]) <= 60):
        return None
    return (f"BİLİNMEYEN: x = {unk}\nDENKLEM: {left}={right}\nİSTENEN: {lines['İSTENEN']}\n"
            f"SONUÇ: {lines['SONUÇ']}\nCEVAP: {answer}")


def logic_target(r: dict, answer: str) -> str | None:
    text = r["cozum"].split("\n(Program", 1)[0].strip()
    out = []
    kos = 0
    letters = [o["letter"] for o in r["options"]]
    seen_letters = []
    for line in text.splitlines():
        k, _, v = line.partition(": ")
        if k == "KİŞİLER" and 3 <= len(v) <= 150:
            out.append(line)
        elif k == "DEĞERLER" and 1 <= len(v) <= 150:
            out.append(line)
        elif k == "KOŞUL" and 3 <= len(v) <= 120:
            kos += 1
            out.append(line)
        elif k == "SORU" and 1 <= len(v) <= 40:
            out.append(line)
        elif k in letters and 1 <= len(v) <= 100:
            seen_letters.append(k)
            out.append(line)
        else:
            return None
    if not (1 <= kos <= 10) or (seen_letters and seen_letters != letters):
        return None
    return "\n".join(out) + "\n"


def main() -> None:
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    keys = answers_by_text()
    stats, drops = Counter(), Counter()
    with dst.open("w", encoding="utf-8") as f:
        for line in src.read_text(encoding="utf-8").splitlines():
            r = json.loads(line)
            answer = keys.get(r["soru"].strip())
            if answer is None:
                drops["cevap anahtarı yok"] += 1
                continue
            coz = r["cozum"]
            if r["domain"] == "mantik-kosul":
                target = logic_target(r, answer)
            elif r["domain"] == "matematik" and r["kind"] == "coktanSecmeli":
                target = math_target(r, answer) if coz.startswith("BİLİNMEYEN:") else None
            elif coz.startswith(("Thinking:", "Düşünme:")):
                target = verbal_target(r, answer)
            else:
                target = None
            key = f"{r['domain']}{' (kısa istem)' if r['compact'] else ''}"
            if target is None:
                drops[key] += 1
                continue
            stats[key] += 1
            f.write(json.dumps({"no": r["no"], "compact": r["compact"], "domain": r["domain"], "system": r["system"],
                                "user": r["user"], "assistant": target}, ensure_ascii=False) + "\n")
    print("Eğitim örnekleri:", dict(stats), "toplam", sum(stats.values()))
    print("Atlanan:", dict(drops))


if __name__ == "__main__":
    main()
