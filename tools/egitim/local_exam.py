# -*- coding: utf-8 -*-
"""Yerel modelle (internetsiz) sınav sorusu çözme — telefondaki çözücünün biçimi.

Telefondaki model (programın 4.672 açıklamalı sorusuyla eğitilmiş Qwen3.5 2B) her seçeneği bir satırda
değerlendirmeye ("A) baş: gerekçe | DOĞRU/YANLIŞ", son satır "CEVAP: harf") alıştırıldı. Windows da yerel
modele aynı istemi verir; satır biçimi llama-server'a GBNF kuralıyla zorlanır. Cevap, değerlendirmelerden
seçilir (olumlu soruda DOĞRU olan, olumsuz soruda YANLIŞ olan tek seçenek; değilse CEVAP satırı).

Bu dosyada yalnız saf işlevler vardır (sunucu çağrısı local_ai.py'de); depo tools/egitim/local_exam.py
aynı dosyadır (GitHub'daki deneme bunu kullanır).
"""
from __future__ import annotations

import re

ENGLISH_SYSTEM = '''You are an expert English teacher who prepares students for the YDS and YÖKDİL exams (C1-C2 level).
Rules:
- Read the question and every option carefully. Consider grammar, tense, vocabulary, collocations, logical connectors, meaning and context.
- Signal words decide the logic of the sentence: although, though, even though, despite, in spite of, however, nevertheless, whereas, while, yet = CONTRAST (the two parts are opposite or unexpected); because, since, as, due to, owing to = CAUSE; therefore, thus, hence, consequently, as a result, so = RESULT; if, unless, provided that, as long as = CONDITION; moreover, furthermore, in addition, besides = ADDITION; for instance, for example = EXAMPLE.
- In vocabulary and sentence-completion questions first decide what the blank must express (positive or negative, contrast or cause), then pick the option with exactly that meaning.
- Time expressions decide the tense (ago, since, for, by the time, today, now, next year). Mixed conditionals: "Had + V3 / If + past perfect" with a present time word takes "would + V1".
- Exactly one option is the correct answer.
- Write short reasons in English. Do not use bullet points or bold text.'''

TURKISH_SYSTEM = '''Sen dikkatli bir Türkçe öğretmenisin. Paragraf ve cümle sorularını yalnızca verilen metne ve Türkçenin anlam kurallarına göre çözersin.
Kurallar:
- Metinde açıkça söylenmeyeni varsayma; metnin ana düşüncesine ve akışına dikkat et.
- Kısa yaz. Madde işareti ve kalın yazı kullanma.'''

GENERAL_SYSTEM = '''Sen dikkatli ve titiz bir öğretmensin. Soruları bilgine dayanarak çözersin.
Kurallar:
- Her seçeneği (veya ifadeyi) tek tek değerlendir; acele etme.
- Kısa yaz. Madde işareti, kalın yazı ve başlık kullanma.'''

_NUM = re.compile(r"^\s*(?:soru\s*)?(\d{1,3})\s*[\.\)]\s*(.*)$", re.I)
_OPT = re.compile(r"^\s*\(?([A-Ea-e])\s*[\)\.]\s*(.*)$")
_INLINE = re.compile(r"(?:(?<=\s)|^)\(?([A-E])\)\s")
_NEG_TR = re.compile(r"(değildir|değildi|yanlıştır|çıkarılamaz|söylenemez|ulaşılamaz|yoktur|değinilmemiştir|yer verilmemiştir|"
                     r"olamaz|bulunmamaktadır|gösterilemez|getirilemez|kullanılmamıştır|yoktu)\s*\??\s*$", re.I)
_NEG_EN = re.compile(r"\b(NOT|EXCEPT|LEAST|CANNOT)\b")
_EN_WORDS = re.compile(r"\b(the|of|and|to|is|are|was|which|that|with|for|it|be|this|have|has|in|on)\b", re.I)


def split_questions(text, expected=None):
    """Yazıyı sorulara böler: [(numara, gövde, [(harf, şık)])]. Numarası okunamayan ilk soru `expected` alır."""
    out = []
    cur = None
    for raw in (text or "").replace("\r", "\n").split("\n"):
        line = raw.strip()
        if not line:
            continue
        m = _NUM.match(line)
        if m and (cur is None or cur[2]):  # yeni soru (öncekinin şıkları başladıysa ya da ilk soru)
            cur = [int(m.group(1)), [m.group(2)] if m.group(2) else [], []]
            out.append(cur)
            line = ""
        if not line:
            continue
        # aynı satırda birden çok şık: "A) x B) y"
        parts = [(mm.start(), mm.group(1)) for mm in _INLINE.finditer(line)]
        if len(parts) >= 2 and parts[0][0] == 0:
            if cur is None:
                cur = [expected, [], []]
                out.append(cur)
            for i, (pos, letter) in enumerate(parts):
                end = parts[i + 1][0] if i + 1 < len(parts) else len(line)
                cur[2].append([letter, line[pos:end].split(")", 1)[1].strip()])
            continue
        o = _OPT.match(line)
        if o and cur is not None and (not cur[2] and o.group(1).upper() == "A" or cur[2] and
                                      ord(o.group(1).upper()) == ord(cur[2][-1][0]) + 1):
            cur[2].append([o.group(1).upper(), o.group(2).strip()])
            continue
        if cur is None:
            cur = [expected, [], []]
            out.append(cur)
        if cur[2]:
            cur[2][-1][1] = (cur[2][-1][1] + " " + line).strip()
        else:
            cur[1].append(line)
    return [(n, "\n".join(b).strip(), [(l, t) for l, t in opts]) for n, b, opts in out]


def is_english(stem, options):
    text = stem + " " + " ".join(t for _, t in options)
    words = re.findall(r"[^\W\d_]+", text)
    if not words:
        return False
    turkish = sum(1 for w in words if re.search("[çğıöşüÇĞİÖŞÜ]", w))
    return turkish / len(words) < 0.05 and len(_EN_WORDS.findall(text)) >= 3


def negative_word(stem, english):
    if english:
        m = _NEG_EN.search(stem)
        return m.group(1) if m else None
    last = re.split(r"(?<=[.!?])\s+", stem.strip())[-1]
    m = _NEG_TR.search(last)
    return m.group(1) if m else None


def line_head(text):
    t = re.sub(r"\s+", " ", text.replace(":", " ")).strip()
    w = t.split(" ")
    return t if len(w) <= 6 else " ".join(w[:6]) + "…"


def _gbnf(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def grammar(options):
    heads = [line_head(t) for _, t in options]
    rules = ["root ::= " + " ".join(f"l{i}" for i in range(len(options))) + " ans"]
    for i, ((letter, _), head) in enumerate(zip(options, heads)):
        rules.append(f'l{i} ::= {_gbnf(f"{letter}) {head}: ")} r " | " v "\\n"')
    rules.append('v ::= "DOĞRU" | "YANLIŞ"')
    rules.append(r'r ::= [^\n|]{16,140}')
    rules.append('ans ::= "CEVAP: " (' + " | ".join(f'"{l}"' for l, _ in options) + ")")
    return "\n".join(rules)


def prompt(stem, options):
    """(sistem, kullanıcı, olumsuz mu) — telefondaki hızlı çözüm istemiyle aynı biçim."""
    english = is_english(stem, options)
    neg = negative_word(stem, english)
    opts = "\n".join(f"{l}) {t}" for l, t in options)
    heads = [(l, line_head(t)) for l, t in options]
    if english:
        b = f"QUESTION:\n{stem}\n{opts}\n\n"
        if neg:
            b += ("The question is negative (NOT / EXCEPT). Judge each option ignoring the negation: write DOĞRU if the option "
                  "is true or fits, YANLIŞ if it is false or does not fit. The answer is the option marked YANLIŞ. "
                  "Write one line per option: a short reason, then | and the verdict. Finally write CEVAP: letter. \n")
        else:
            b += ("For each option write one line: a short reason, then | and the verdict: DOĞRU if it is the correct answer, "
                  "otherwise YANLIŞ. Exactly one option is DOĞRU. Finally write CEVAP: letter. \n")
        b += "\n".join(f"{l}) {h}: short reason | DOĞRU or YANLIŞ" for l, h in heads) + "\nCEVAP: letter"
        return ENGLISH_SYSTEM, b, bool(neg)
    paragraph = len(stem.split()) >= 35
    b = f"SORU:\n{stem}\n{opts}\n\n"
    if neg:
        b += (f'Dikkat: soru olumsuz soruluyor ("{neg}"). Bu yüzden her seçeneği olumsuzluğu yok sayarak değerlendir: seçenekteki '
              'bilgi doğruysa, soru konusuyla uyuşuyorsa DOĞRU; yanlışsa, uyuşmuyorsa YANLIŞ yaz. Cevap, YANLIŞ olan (uymayan) seçenektir.\n')
    elif paragraph:
        b += ("Her seçeneği yalnızca verilen metne ve anlam kurallarına göre değerlendir: soruya doğru cevap oluyorsa DOĞRU, "
              "olmuyorsa YANLIŞ yaz. Cevap, DOĞRU olan seçenektir.\n")
    else:
        b += ("Her seçeneği tek tek değerlendir: seçenek soru kökündeki tanıma/bilgiye uyuyorsa ya da soruya doğru cevap oluyorsa "
              "DOĞRU, olmuyorsa YANLIŞ yaz. Cevap, DOĞRU olan seçenektir.\n")
    b += ("Her seçenek için bir satır yaz: önce kısa kısa gerekçe, sonra | işareti ve kararın (DOĞRU ya da YANLIŞ). "
          "Karar gerekçeyle tutarlı olmalı. Son satıra CEVAP: harf yaz:\n")
    b += "\n".join(f"{l}) {h}: kısa gerekçe | DOĞRU ya da YANLIŞ" for l, h in heads) + "\nCEVAP: harf"
    return (TURKISH_SYSTEM if paragraph else GENERAL_SYSTEM), b, bool(neg)


def answer(raw, options, negative):
    """Modelin satırlarından şık: tek uyan seçenek (olumsuzda tek uymayan), yoksa CEVAP satırı."""
    letters = [l for l, _ in options]
    verdict = {}
    for line in (raw or "").split("\n"):
        m = re.match(r"^\s*([A-E])\)\s.*\|\s*(DOĞRU|YANLIŞ)\s*$", line)
        if m and m.group(1) in letters:
            verdict.setdefault(m.group(1), m.group(2) == "DOĞRU")
    want = not negative
    cands = [l for l in letters if verdict.get(l) is want]
    if len(cands) == 1:
        return cands[0]
    m = re.search(r"CEVAP:\s*([A-E])", raw or "")
    return m.group(1) if m and m.group(1) in letters else None
