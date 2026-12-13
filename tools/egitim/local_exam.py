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


_GROUP_TR = re.compile(r"(\d{1,3})\s*(?:\.|'?[^\s\d.]{1,4})?\s*(?:-|–|—|ve|ile|ila)\s*(\d{1,3})\s*(?:\.|'?[^\s\d.]{1,4})?\s*"
                       r"(?:[^\s\d]{1,12}\s+){0,2}soru", re.I)
_GROUP_EN = re.compile(r"\bquestions?\s+(\d{1,3})\s*(?:-|–|—|to|through|and|&)\s*(\d{1,3})\b", re.I)
_REFERS = re.compile(r"parça|metin|paragraf|yukarıdaki|yazar|passage|text|author|paragraph", re.I)
PASSAGE_MIN = 120   # bundan kısa, numarasız ara yazı parça sayılmaz (önceki şıkkın devamı ya da üst bilgi)

# Yazı tanımanın şık harflerini bozması: "Cc)", "©)", "©7", "8)", "0)", "€)", "A]", "B}"… Yalnız sıradaki şık beklenirken kabul edilir.
_OPT_ANY = re.compile(r"^\s*[\(\[]?\s*(Cc|[A-Ea-e©€80OÖ])\s*[\)\]\}\|\.]\s*(.*)$")
_OPT_BARE_C = re.compile(r"^\s*©\s*(.*)$")
_ALIASES = {"Cc": "C", "©": "C", "€": "E", "8": "B", "0": "D", "O": "D", "Ö": "D"}
_BROKEN_A = re.compile(r"^\s*[\(\[]?\s*[A4]\s*[\)\]\}\|\.]?\s*([^a-zçğıöşü\s?].{0,38})$")
_STEM_END = re.compile(r"(\?|-{3,}\.?|…)\s*$")


_CUE = re.compile(r"göre|cevapla|ilgili|bağlı|dayan", re.I)


def group_range(line):
    """"1. - 3. soruları aşağıdaki parçaya göre…" / "1 ile 3 arasındaki soruları bu metne göre…" / "Questions 31-34 refer to…"
    satırındaki soru aralığı; yoksa None. Türkçede aralık satır başında olmalı ya da satırda "göre, cevaplayınız, ilgili…" geçmeli;
    satır başka numaralı bir soruyla başlıyorsa (ör. "12. Bu parçada 3-4 kişinin…") aralık sayılmaz."""
    line = line or ""
    for rx in (_GROUP_EN, _GROUP_TR):
        m = rx.search(line)
        if not m:
            continue
        a, b = int(m.group(1)), int(m.group(2))
        if not 0 < a < b <= a + 10:
            continue
        if rx is _GROUP_TR and m.start() > 2 and not _CUE.search(line):
            continue
        n = _NUM.match(line)
        if n and int(n.group(1)) != a:
            continue
        return a, b
    return None


def _inline_options(line, first="A"):
    """Satırdaki yan yana şıklar ("… A) x B) y C) z"): (öndeki yazı, [[harf, şık]]) ya da None. Şıklar [first] harfinden başlayıp
    sırayla ilerlemeli ve en az ikisi aynı satırda olmalı."""
    parts = [(mm.start(), mm.group(1)) for mm in _INLINE.finditer(line)]
    for i, (pos, letter) in enumerate(parts):
        if letter != first:
            continue
        run = [parts[i]]
        for pos2, l2 in parts[i + 1:]:
            if ord(l2) == ord(run[-1][1]) + 1:
                run.append((pos2, l2))
        if len(run) < 2:
            continue
        out = []
        for j, (p0, l0) in enumerate(run):
            end = run[j + 1][0] if j + 1 < len(run) else len(line)
            out.append([l0, line[p0:end].split(")", 1)[1].strip()])
        return line[:pos].strip(), out
    return None


def _opt_match(line, expected):
    """Şık satırı: (harf, metin) ya da None. Düzgün "A) …" her zaman; bozuk okunmuş biçim yalnız [expected] harfi beklenirken."""
    m = _OPT.match(line)
    if m:
        return m.group(1).upper(), m.group(2).strip()
    if expected is None:
        return None
    m = _OPT_ANY.match(line)
    if m:
        letter = _ALIASES.get(m.group(1), m.group(1).upper())
        if letter == expected:
            return letter, m.group(2).strip()
    if expected == "C":
        m = _OPT_BARE_C.match(line)
        if m:
            return "C", m.group(1).strip()
    return None


def split_exam(text, expected=None):
    """Kameradan ya da belgeden okunmuş yazıyı sorulara böler: [(numara, ortak parça, soru gövdesi, [(harf, şık)])].

    Şıklar (A'dan başlayıp sırayla ilerleyen satırlar) soru sonunu belirler; şıklardan önceki yazıda numaralı SON satır sorunun
    başıdır, ondan önceki uzun yazı birkaç soruya ortak parçadır ("1. - 3. soruları aşağıdaki parçaya göre cevaplayınız" satırı
    aralığı verir). Parça, aralıktaki sorulara; aralık yoksa hemen sonraki soruya ve parçaya gönderme yapan ("parçaya göre",
    "passage"…) sonraki sorulara eklenir. Numarası okunamayan soru öncekinin bir fazlası (ilk soruysa `expected`) sayılır; aynı
    numara iki kez okunduysa (örtüşen kareler) şıkkı çok olan, eşitse gövdesi uzun olan kalır. İkiden az şıkkı olan soru atılır."""
    lines = [ln.strip() for ln in (text or "").replace("\r", "\n").split("\n") if ln.strip()]
    segs = []               # [yazı satırları, şıklar]
    buf, opts = [], []
    for line in lines:
        inl = _inline_options(line, chr(ord(opts[-1][0]) + 1)) if opts and opts[-1][0] < "E" else None
        if inl and not inl[0]:                       # önceki şıkların devamı ("C) z D) w")
            opts.extend(inl[1])
            continue
        inl = _inline_options(line)
        if inl:                                      # yeni soru: "[3. kök] A) x B) y …"
            if opts:
                segs.append([buf, opts])
                buf = []
            if inl[0]:
                buf.append(inl[0])
            opts = inl[1]
            continue
        o = _opt_match(line, chr(ord(opts[-1][0]) + 1) if opts and opts[-1][0] < "E" else None)
        if o:
            letter, rest = o
            if (not opts and letter == "A") or (opts and ord(letter) == ord(opts[-1][0]) + 1):
                opts.append([letter, rest])
                continue
            if not opts and letter == "B" and buf:
                a = _BROKEN_A.match(buf[-1])
                if a and not _NUM.match(buf[-1]):     # "A4", "A] x": A şıkkı bozuk okunmuş
                    buf.pop()
                    opts = [["A", a.group(1).strip()], ["B", rest]]
                    continue
                if _STEM_END.search(buf[-1]):         # A şıkkı hiç okunamamış: soru kökünden sonra B ile başlar
                    opts = [["B", rest]]
                    continue
        if opts:
            if _NUM.match(line) or group_range(line) or opts[-1][0] == "E":
                segs.append([buf, opts])
                buf, opts = [line], []
            else:
                opts[-1][1] = (opts[-1][1] + " " + line).strip()
            continue
        buf.append(line)
    if opts:
        segs.append([buf, opts])

    out = []
    passage, prange, last_n = "", None, None
    for k, (buf, opts) in enumerate(segs):
        start = None
        for i in range(len(buf) - 1, -1, -1):
            if _NUM.match(buf[i]) and not group_range(buf[i]):
                start = i
                break
        if start is None:
            pre, stem_lines, n = [], buf, None
        else:
            m = _NUM.match(buf[start])
            pre, n = buf[:start], int(m.group(1))
            stem_lines = ([m.group(2)] if m.group(2) else []) + buf[start + 1:]
        rng = None
        body = []
        for line in pre:
            r = group_range(line)
            if r:
                rng = r
                body = []        # aralık satırından önceki yazı bu parçaya ait değil
            else:
                body.append(line)
        pre_text = " ".join(body).strip()
        new_passage = bool(rng) or len(pre_text) >= PASSAGE_MIN
        if not new_passage and pre_text and out:
            last = out[-1][3]    # kısa ara yazı: önceki sorunun son şıkkının devamı
            last[-1] = (last[-1][0], (last[-1][1] + " " + pre_text).strip())
        if n is None:
            n = last_n + 1 if last_n is not None else expected
        stem = "\n".join(stem_lines).strip()
        if new_passage:
            passage, prange = pre_text, rng
            use = passage
        elif passage and (prange and n is not None and prange[0] <= n <= prange[1] or
                          not prange and _REFERS.search(stem)):
            use = passage
        else:
            use = ""
            if not prange or (n is not None and n > prange[1]):
                passage, prange = "", None
        if n is not None:
            last_n = n
        if len(opts) >= 2:
            out.append((n, use, stem, [(l, t) for l, t in opts]))
    best = {}
    order = []
    for q in out:
        key = q[0]
        if key is None:
            order.append(q)
            continue
        old = best.get(key)
        if old is None:
            best[key] = q
            order.append(key)
        elif (len(q[3]), len(q[2])) > (len(old[3]), len(old[2])):
            best[key] = q
    return [best[x] if not isinstance(x, tuple) else x for x in order]


def split_questions(text, expected=None):
    """split_exam'ın kısa biçimi: [(numara, gövde, [(harf, şık)])]; gövde = ortak parça + soru."""
    return [(n, ("%s\n\n%s" % (p, stem)).strip() if p else stem, opts) for n, p, stem, opts in split_exam(text, expected)]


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
