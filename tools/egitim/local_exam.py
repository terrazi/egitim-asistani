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

import json
import os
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
_INLINE = re.compile(r"(?:(?<=\s)|^)\(?([A-E])\)\s*(?=\S)")
_NEG_TR = re.compile(r"(değildir|değildi|yanlıştır|çıkarılamaz|söylenemez|ulaşılamaz|yoktur|değinilmemiştir|yer verilmemiştir|"
                     r"olamaz|bulunmamaktadır|gösterilemez|getirilemez|kullanılmamıştır|yoktu)\s*\??\s*$", re.I)
_NEG_EN = re.compile(r"\b(NOT|EXCEPT|LEAST|CANNOT)\b")
_EN_WORDS = re.compile(r"\b(the|of|and|to|is|are|was|which|that|with|for|it|be|this|have|has|in|on)\b", re.I)


_GROUP_TR = re.compile(r"(\d{1,3})\s*(?:\.|'?[^\s\d.]{1,4})?\s*(?:-|–|—|ve|ile|ila)\s*(\d{1,3})\s*(?:\.|'?[^\s\d.]{1,4})?\s*"
                       r"(?:[^\s\d]{1,12}\s+){0,2}soru", re.I)
_GROUP_EN = re.compile(r"\b[qgo]uestions?\s+(\d{1,3})\s*(?:-|–|—|to|through|and|&)\s*(\d{1,3})\b", re.I)
_REFERS = re.compile(r"parça|metin|paragraf|yukarıdaki|yazar|passage|text|author|paragraph", re.I)
PASSAGE_MIN = 120   # bundan kısa, numarasız ara yazı parça sayılmaz (önceki şıkkın devamı ya da üst bilgi)
OPTION_MAX = 200    # şıkkın devamı sayılan yazı bundan uzunsa şık değil, sonraki sorunun yazısıdır (araya girmiş parça)

# Yazı tanımanın şık harflerini bozması: "Cc)", "©)", "©7", "8)", "0)", "€)", "A]", "B}"… Yalnız sıradaki şık beklenirken kabul edilir.
_OPT_ANY = re.compile(r"^\s*[\(\[]?\s*(Cc|GC|[A-Ea-e©€£&pGOÖ068])\s*([\)\]\}\|\.,])\s*(.*)$")
# Ayracı okunamamış şık ("C5", "E 32", "E describe…"): yalnız sıradaki şıksa
_OPT_BARE = re.compile(r"^\s*(Cc|GC|[B-E©€£&pGOÖ])(?:\s+(?=[a-zçğıöşü0-9])|(?=[0-9]))(.*)$")
_OPT_BARE_C = re.compile(r"^\s*©\s*(.*)$")
# Bozuk okunmuş harfin olası şıkları ("©" C ya da E olabilir); rakamlar yalnız sıradaki şık beklenirken ve ")" ile kabul edilir
_ALIASES = {"Cc": "C", "GC": "C", "G": "C", "6": "C", "©": "CE", "€": "EC", "£": "E", "&": "E", "p": "D", "O": "D", "Ö": "D", "0": "D", "8": "B"}
# Satır içindeki şık işaretleri: "B) x", "©)25", "c) 48", "p) 36" (önünde boşluk ya da satır başı)
_TOK = re.compile(r"(?:(?<=\s)|^)\(?(Cc|GC|[A-Ea-e©€£&pGOÖ068])([\)\]\}])")
# Satır başındaki bir-iki karakterlik gürültü ("7 B) …", "i E) …", "_ A) …", "'B) …"); numara ("7.") gürültü sayılmaz
_NOISE = re.compile(r"^\s*(\S{1,2}\s+|[^A-Za-z0-9_\s(]{1,2})(?=\(?[A-E]\))")
_SENT_END = (".", "!", ":", '"', "”", "’", "'")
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


_WORD = re.compile(r"[A-Za-zÇĞİÖŞÜçğıöşüâîû]+")
_PROPER = re.compile(r"(?<=[a-zçğıöşü,;] )([A-ZÇĞİÖŞÜ][a-zçğıöşü]{3,})")
_CAP = re.compile(r"[A-ZÇĞİÖŞÜ]")
_COMMON = {"according", "passage", "following", "sentence", "paragraph", "author", "statement", "completes", "question",
           "questions", "mentioned", "stated", "inferred", "example", "because", "important", "people", "between", "however",
           "therefore", "although", "without", "another", "through", "should", "described", "suggests", "believed", "become",
           "different", "others", "aşağıdakilerden", "hangisidir", "hangisi", "parçada", "parçaya", "parçanın", "parçadan",
           "cümlesinde", "yukarıdaki", "aşağıdaki", "söylenebilir", "çıkarılabilir", "değildir", "olarak", "olduğu", "olduğunu",
           "arasında", "yalnızca", "birlikte", "anlatılmak", "istenen", "vurgulanan", "düşünce"}


def _low(word):
    return word.replace("İ", "i").replace("I", "ı").lower()


def _related(stem, passage):
    """Parçayı anmayan soru kökü parçayla aynı konuda mı: parçada cümle ortasında büyük harfle geçen bir özel ad kökte de geçiyor
    (kökte de büyük harfle: "Lombroso's ideas", "the First World War") ya da kökle parçanın altı ve daha uzun harfli en az iki ortak sözcüğü var."""
    words = {_low(w) for w in _WORD.findall(stem)}
    caps = {_low(w) for w in _WORD.findall(stem) if len(w) >= 4 and _CAP.match(w)}
    if caps & {_low(w) for w in _PROPER.findall(passage)}:
        return True
    long_p = {_low(w) for w in _WORD.findall(passage) if len(w) >= 6}
    return len({w for w in words if len(w) >= 6 and w in long_p and w not in _COMMON}) >= 2


def _cands(raw):
    if raw in "ABCDE":
        return raw
    if raw in "abcde":
        return raw.upper()
    return _ALIASES.get(raw, "")


def _next(letter):
    return chr(ord(letter) + 1) if letter else "A"


def _pick(raw, allowed, prev, seq):
    """İşaretin şık harfi: [allowed] içinde ve [prev]'den sonra gelen aday; [seq]'in ardılı (sıradaki şık) öncelikli. Rakam
    ("8)", "0)", "6)") yalnız sıradaki şıksa kabul edilir. Uymuyorsa None."""
    ok = [c for c in _cands(raw) if c in allowed and (prev is None or c > prev)]
    nxt = _next(seq)
    if nxt in ok:
        return nxt
    if raw.isdigit() or not ok:
        return None
    return ok[0]


def _tokens(line):
    """Satırdaki şık işaretleri: [(başlangıç, bitiş, ham işaret, düzgün mü)]; düzgün = büyük harf + ")"."""
    return [(m.start(), m.end(), m.group(1), m.group(1) in "ABCDE" and m.group(2) == ")") for m in _TOK.finditer(line)]


def _run(toks, allowed, prev, seq):
    """İlk işaretten başlayıp harfi sırayla artan şıklar: [(başlangıç, bitiş, harf, düzgün mü)]; ilk işaret uymuyorsa []. Uymayan
    ara işaretler önceki şıkkın metninde kalır."""
    run = []
    for start, end, raw, proper in toks:
        letter = _pick(raw, allowed, prev, seq)
        if letter is None:
            if not run:
                return []
            continue
        run.append((start, end, letter, proper))
        prev = seq = letter
    return run


def _texts(line, run):
    return [[l, line[e:(run[j + 1][0] if j + 1 < len(run) else len(line))].strip()] for j, (s, e, l, p) in enumerate(run)]


_GROUP_TAIL = re.compile(r"cevaplay|göre|parça|metn|paragraf|passage|text|below|according|refer", re.I)


# Noktasız basılmış / noktası okunamamış soru numaraları (yalnız noktalı numara hiç yoksa bakılır): "Soru 30", "30:", "30-",
# tek başına "30" satırı (ardından büyük harfle başlayan yazı gelir; tablo sayıları gibi art arda sayı satırları sayılmaz) ve
# cümle başında "30 Aşağıdaki…". Bunlar okunmazsa numara "sıradaki soru"dan verilirdi (30. soru 97 sayılıyordu). Aynı yazıda
# noktalı numarası okunan sorular varsa noktasız numara onlarla sıra tutmalıdır; tutmazsa okunamamış sayılır.
_CAP_START = "A-ZÇĞİÖŞÜ\"“'(‘"
_NUM_SORU = re.compile(r"^\s*soru\s*(\d{1,3})\s*[\.\):\-–]?\s*(.*)$", re.I)
_NUM_MARK = re.compile(r"^\s*(\d{1,3})\s*[:\-–]\s*([" + _CAP_START + r"].*)$")
_NUM_BARE = re.compile(r"^\s*(\d{1,3})\s*$")
_NUM_WORD = re.compile(r"^\s*(\d{1,3})\s+([" + _CAP_START + r"].*)$")
_CAP_LINE = re.compile(r"^\s*[" + _CAP_START + r"]*[A-ZÇĞİÖŞÜ]")


def _loose_num(lines, i):
    """[i]. satır noktasız yazılmış soru numarasıysa (numara, satırın kalanı); değilse None."""
    line = lines[i]
    first = i == 0 or lines[i - 1].rstrip().endswith(_SENT_END)
    m = _NUM_SORU.match(line) or (_NUM_MARK.match(line) if first else None)
    if m:
        return int(m.group(1)), m.group(2).strip()
    m = _NUM_BARE.match(line)
    if m:
        nxt = lines[i + 1] if i + 1 < len(lines) else ""
        prev = lines[i - 1] if i > 0 else ""
        if _CAP_LINE.match(nxt) and not _NUM_BARE.match(prev):
            return int(m.group(1)), ""
        return None
    m = _NUM_WORD.match(line) if first else None
    if m:
        return int(m.group(1)), m.group(2).strip()
    return None


def _group_at(lines, i):
    """[i]. satırdaki soru aralığı ve aralık yönergesinin kapladığı satır sayısı: (aralık, satır sayısı) ya da (None, 0). Satır
    ikiye bölünmüş okunduysa ("Answer questions 38-41 according" / "to the passage below.") sonrakiyle birlikte; yönergenin
    kısa, küçük harfle başlayan son parçası ("göre cevaplayınız.", "passage below.") da yönergeye sayılır."""
    r, k = group_range(lines[i]), 1
    if not r and i + 1 < len(lines) and not group_range(lines[i + 1]):
        r, k = group_range(lines[i] + " " + lines[i + 1]), 2
    if not r:
        return None, 0
    if i + k < len(lines):
        t = lines[i + k].strip()
        if len(t) < 35 and t[:1].islower() and t.endswith((".", ":", ",")) and _GROUP_TAIL.search(t):
            k += 1
    return r, k


def _inline_options(line):
    """Satırdaki yan yana şıklar ("[3. kök] A) x B) y C) z"): (öndeki yazı, [[harf, şık]]) ya da None. Düzgün "A)" ile başlayıp
    sırayla ilerlemeli ve en az ikisi düzgün okunmuş olmalı; aradaki bozuk okunmuş harfler ("c) 48", "p) 36", "©)25") de alınır."""
    toks = _tokens(line)
    for i, t in enumerate(toks):
        if t[2] != "A":
            continue
        run = _run(toks[i:], "ABCDE", None, None)
        if len(run) >= 2 and sum(1 for r in run if r[3]) >= 2:
            return line[:t[0]].strip(), _texts(line, run)
    return None


def _tail(letter, text, allowed):
    """Bir şıkkın metni içinde okunmuş sonraki şıklar ("89 D) 97"): [[harf, şık]…]; ilki [letter]. Sonraki şıklar [allowed]
    içinde olmalı; düzgün değillerse sıradaki şık olmalı."""
    toks = _tokens(text)
    for i in range(len(toks)):
        run = _run(toks[i:], allowed, letter, letter)
        if run and (any(r[3] for r in run) or run[0][2] == _next(letter)):
            return [[letter, text[:run[0][0]].strip()]] + _texts(text, run)
    return [[letter, text.strip()]]


def _opt_match(line, allowed, seq=None):
    """Satır başındaki şık ve aynı satırda ardından okunan şıklar: [[harf, şık]…] ya da None. Düzgün "A) …" her zaman; bozuk
    okunmuş biçim ("Cc)", "©)", "p)", "8)"…) ve başında bir-iki karakter gürültü olan satır ("7 B) …") yalnız harfi [allowed]
    içindeyken (sorunun henüz okunmamış şıkları); [seq] son okunan şık."""
    letter, rest = None, None
    m = _OPT.match(line)
    if m:
        letter, rest = m.group(1).upper(), m.group(2)
    else:
        nz = _NOISE.match(line)
        m = _OPT.match(line[nz.end():]) if nz and not re.match(r"^[0-9]+[.)]\s*$", nz.group(1)) else None
        if m and m.group(1) in (allowed + "A" if allowed else "AB"):
            letter, rest = m.group(1), m.group(2)
        elif allowed:
            m = _OPT_ANY.match(line)
            if m:
                raw, closer, rest = m.group(1), m.group(2), m.group(3)
                letter = _pick(raw, allowed, None, seq)
                if letter and closer == "," and letter != _next(seq):
                    letter = None
                if letter and raw.isdigit():     # "8)", "0)", "8.3": soru numarası olmasın
                    if rest.rstrip().endswith("?") or len(rest) > 80 or (closer == "." and not (rest[:1].islower() or len(rest) <= 12)):
                        letter = None
            if letter is None:
                m = _OPT_BARE.match(line)
                if m and _pick(m.group(1), allowed, None, seq) == _next(seq):
                    letter, rest = _next(seq), m.group(2)
            if letter is None and "C" in allowed:
                m = _OPT_BARE_C.match(line)
                if m:
                    letter, rest = "C", m.group(1)
    if letter is None:
        return None
    return _tail(letter, rest, allowed if letter in allowed else "ABCDE")


def _free(opts):
    """Sorunun henüz okunmamış şık harfleri."""
    have = {o[0] for o in opts}
    return "".join(l for l in "ABCDE" if l not in have)


def _close(segs, buf, opts):
    segs.append([buf, sorted(opts, key=lambda o: o[0])])


# ---------------------------------------------------------------- kareler arası oylama (aynı sorunun birkaç karedeki okunuşları)

FRAME_SEP = "\f"       # ocr_join(..., frames=True): birleşik yazı, ardından her karenin kendi yazısı bu işaretle ayrılarak
_LETTERS = set("abcçdefgğhıijklmnoöprsştuüvyzqwxâîû")
_LM = None


def qnorm(text):
    """Harf üçlüsü modeli için yazı: küçük harf (Türkçe I/İ), rakamlar "0", boşluklar tek boşluk, öteki işaretler "#"."""
    t = (text or "").replace("İ", "i").replace("I", "ı").lower()
    out = []
    for ch in t:
        if ch in _LETTERS:
            out.append(ch)
        elif "0" <= ch <= "9":
            out.append("0")
        elif ch in " \t\n\r":
            out.append(" ")
        else:
            out.append("#")
    return re.sub(r" +", " ", "".join(out)).strip()


def _lm():
    global _LM
    if _LM is None:
        try:
            with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "harf3.json"), encoding="utf-8") as f:
                _LM = json.load(f)
        except (OSError, ValueError):
            _LM = {"taban": 0.0, "u": {}}
    return _LM


def text_quality(text):
    """Yazının düzgünlüğü: harf üçlülerinin ortalama log10 olasılığı (soru bankasından); bozuk okunmuş yazıda düşüktür."""
    lm = _lm()
    table, floor = lm["u"], lm["taban"]
    t = " " + qnorm(text) + " "
    if len(t) < 5:
        return floor
    total = 0.0
    for i in range(len(t) - 2):
        total += table.get(t[i:i + 3], floor)
    return total / (len(t) - 2)


# ---------------------------------------------------------------- yazı tanımanın karıştırdığı harflerin sözlükle düzeltilmesi

_TOKEN = re.compile(r"[A-Za-zÇĞİÖŞÜçğıöşüâîûÂÎÛ0-9]+")
_DIGIT_IN = re.compile(r"[0-9]")
# Yazı tanımanın sık karıştırdığı harfler (bir sözcükte tek bir yer değiştirilir)
_CONFUSE = (("ı", "i"), ("i", "ı"), ("l", "i"), ("i", "l"), ("rn", "m"), ("m", "rn"), ("cl", "d"), ("s", "ş"), ("ş", "s"),
            ("g", "ğ"), ("ğ", "g"), ("u", "ü"), ("ü", "u"), ("o", "ö"), ("ö", "o"), ("c", "ç"), ("ç", "c"), ("e", "c"), ("c", "e"),
            ("q", "g"), ("h", "b"), ("1", "l"), ("1", "i"), ("0", "o"), ("5", "s"), ("ı", "l"), ("l", "ı"))
_VOCAB = None


def _vocab():
    global _VOCAB
    if _VOCAB is None:
        try:
            with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "sozcukler.json"), encoding="utf-8") as f:
                _VOCAB = json.load(f)
        except (OSError, ValueError):
            _VOCAB = {}
    return _VOCAB


def low(word):
    return word.replace("İ", "i").replace("I", "ı").lower()


def fix_word(word):
    """Sözlükte (soru bankasının sözcükleri) olmayan sözcükte yazı tanımanın karıştırdığı tek bir harf değiştirilince sözlükte
    olan tek (ya da açık ara en sık) sözcük çıkıyorsa o yazılır ("anlatılrnak" -> "anlatılmak", "fol1owing" -> "following");
    yoksa sözcük olduğu gibi kalır. Büyük harfli kısaltmalara ve kısa sözcüklere dokunulmaz."""
    vocab = _vocab()
    if not vocab or len(word) < 4 or word.isdigit() or not any(not ch.isdigit() for ch in word):
        return word
    letters = [ch for ch in word if not ("0" <= ch <= "9")]
    if len(letters) >= 2 and all(ch == ch.upper() and ch != ch.lower() for ch in letters):
        return word
    w = low(word)
    if w in vocab:
        return word
    found = {}
    for a, b in _CONFUSE:
        i = w.find(a)
        while i >= 0:
            cand = w[:i] + b + w[i + len(a):]
            if cand in vocab:
                found[cand] = vocab[cand]
            i = w.find(a, i + 1)
    if not found:
        return word
    ranked = sorted(found.items(), key=lambda kv: (-kv[1], kv[0]))
    if len(ranked) > 1 and ranked[0][1] < 3 * ranked[1][1]:
        return word
    best = ranked[0][0]
    first = word[0]
    if first != first.lower() and first == first.upper():
        best = best[0].upper() + best[1:]
    return best


def fix_line(line):
    """Satırdaki sözcükler fix_word ile düzeltilir (yalnız yazı tanımadan gelen yazıda kullanılır: ocr_join)."""
    return _TOKEN.sub(lambda m: fix_word(m.group(0)), line or "")


def _vote(cands):
    """Aynı numaralı sorunun okunuşları [(numara, parça, kök, şıklar)] -> tek soru: şıkkı çok olan (eşitse kökü düzgün olan) esas
    alınır; her şık için (başka karedekiler dahil) en düzgün okunuş seçilir, esasta eksik şık başka kareden tamamlanır; kök, en
    uzunun %80'inden kısa olmayan okunuşların en düzgünüdür; parça esasınki (yoksa en uzunu)."""
    base = cands[0]
    for c in cands[1:]:
        if (len(c[3]), text_quality(c[2])) > (len(base[3]), text_quality(base[2])):
            base = c
    longest = max(len(c[2]) for c in cands)
    stem = base[2]
    for c in cands:
        if len(c[2]) >= 0.8 * longest and text_quality(c[2]) > text_quality(stem):
            stem = c[2]
    passage = base[1] or max((c[1] for c in cands), key=len)
    opts = []
    for letter in "ABCDE":
        texts = [t for c in cands for l, t in c[3] if l == letter]
        if texts and (any(l == letter for l, _ in base[3]) or len(base[3]) < 5):
            best = texts[0]
            for t in texts[1:]:
                if text_quality(t) > text_quality(best):
                    best = t
            opts.append((letter, best))
    return (base[0], passage, stem, opts)


def _qwords(q):
    return {_low(w) for w in _WORD.findall(q[2] + " " + " ".join(t for _, t in q[3])) if len(w) >= 3}


def _twin(q, by_n):
    """Başka karelerde okunmuş sorulardan içeriği (kök + şıklar, en az üç harfli sözcükler) bununla aynı olanın numarası: ortak
    sözcükler bütün sözcüklerin en az %60'ı; birden çoksa en benzeri. Yoksa None."""
    words = _qwords(q)
    best, score = None, 0.6
    if not words:
        return None
    for n, cands in by_n.items():
        other = _qwords(cands[0])
        if not other:
            continue
        sim = len(words & other) / len(words | other)
        if sim >= score and (best is None or sim > score):
            best, score = n, sim
    return best


def split_exam(text, expected=None):
    """Kameradan ya da belgeden okunmuş yazıyı sorulara böler (_split_one). Yazı ocr_join(..., frames=True) ile geldiyse
    (birleşik yazı + her karenin yazısı, FRAME_SEP ile) her parça ayrı bölünür ve aynı numaralı sorunun okunuşları oylanır
    (_vote): bir karede bozuk ya da eksik okunan şık, kök başka karedeki düzgün okunuşla değiştirilir."""
    if FRAME_SEP not in (text or ""):
        return _split_one(text, expected)
    parts = text.split(FRAME_SEP)
    main = _split_one(parts[0], expected)
    by_n = {}
    for q in main:
        if q[0] is not None:
            by_n.setdefault(q[0], []).append(q)
    extra = []
    for part in parts[1:]:
        # tek karede numarası görünmeyen (kadraj dışında kalan) soru "sıradaki soru" sayılmaz (30. soru bir de 97 diye
        # çıkıyordu): numarası okunmadıysa içeriği aynı olan soruya katılır, öyle bir soru yoksa atılır
        for q in _split_one(part, None):
            if q[0] is None:
                twin = _twin(q, by_n)
                if twin is not None:
                    by_n[twin].append((twin,) + tuple(q[1:]))
                    continue
            if q[0] is None:
                continue
            if q[0] not in by_n:
                by_n[q[0]] = []
                extra.append(q[0])
            by_n[q[0]].append(q)
    out = [q if q[0] is None else _vote(by_n[q[0]]) for q in main]
    out += [_vote(by_n[n]) for n in sorted(extra)]
    return out


def _split_one(text, expected=None):
    """Kameradan ya da belgeden okunmuş yazıyı sorulara böler: [(numara, ortak parça, soru gövdesi, [(harf, şık)])].

    Şıklar (A'dan başlayan satırlar; yan yana basılmış şıklar yazı tanımada "A, C, E, B, D" sırasıyla da gelebilir) soru sonunu
    belirler; şıklardan önceki yazıda numaralı SON satır sorunun başıdır, ondan önceki uzun yazı birkaç soruya ortak parçadır
    ("1. - 3. soruları aşağıdaki parçaya göre cevaplayınız" satırı aralığı verir). Parça, aralıktaki sorulara; aralık yoksa hemen
    sonraki soruya ve parçaya gönderme yapan ("parçaya göre", "passage"…) sonraki sorulara eklenir. Numarası okunamayan soru,
    parçanın aralığının başı, öncekinin bir fazlası ya da sonrakinin bir eksiği (ilk soruysa `expected`) sayılır; aynı numara iki
    kez okunduysa (örtüşen kareler) şıkkı çok olan, eşitse gövdesi uzun olan kalır. İkiden az şıkkı olan soru atılır."""
    lines = [ln.strip() for ln in (text or "").replace("\r", "\n").split("\n") if ln.strip()]
    segs = []               # [yazı satırları, şıklar]
    buf, opts = [], []
    for line in lines:
        free = _free(opts) if opts else ""
        seq = opts[-1][0] if opts else None
        inl = _inline_options(line)
        if inl:                                      # yeni soru: "[3. kök] A) x B) y …"
            if opts:
                _close(segs, buf, opts)
                buf = []
            if inl[0]:
                buf.append(inl[0])
            opts = inl[1]
            continue
        # önceki satır bozuk okunmuş A şıkkı olabilir ("A6", "A] x"): B şıkkı bozuk okunmuş olsa da aranır
        broken = not opts and buf and not _NUM.match(buf[-1]) and _BROKEN_A.match(buf[-1])
        o = _opt_match(line, free if opts else ("BCDE" if broken else ""), seq if opts else ("A" if broken else None))
        if o:
            letter = o[0][0]
            if not opts and letter == "A":
                opts = o
                continue
            if opts and all(l in free for l, _ in o):    # sıradaki şık(lar) (yan yana basılmışlar "A, C, E, B, D" sırasıyla da gelebilir)
                opts.extend(o)
                continue
            if opts and letter == "A":               # yeni sorunun şıkları (önceki sorunun kalan şıkları okunamamış)
                _close(segs, buf, opts)
                buf, opts = [], o
                continue
            if not opts and letter == "B" and buf:
                a = _BROKEN_A.match(buf[-1])
                if a and not _NUM.match(buf[-1]):     # "A4", "A] x": A şıkkı bozuk okunmuş
                    buf.pop()
                    opts = [["A", a.group(1).strip()]] + o
                    continue
                if _STEM_END.search(buf[-1]):         # A şıkkı hiç okunamamış: soru kökünden sonra B ile başlar
                    opts = o
                    continue
        if opts:
            if _NUM.match(line) or group_range(line) or "E" not in free or len(opts[-1][1]) + len(line) > OPTION_MAX:
                _close(segs, buf, opts)
                buf, opts = [line], []
            else:
                opts[-1][1] = (opts[-1][1] + " " + line).strip()
            continue
        buf.append(line)
    if opts:
        _close(segs, buf, opts)

    items = []              # [numara, aralık, parça yazısı, kök, şıklar]
    loose_at = set()        # numarası noktasız okunan soruların sırası
    for buf, opts in segs:
        have = {o[0] for o in opts}
        kept = []
        for line in buf:    # okuma sırası karışıp kökün önüne/içine düşmüş eksik şıklar ("B) …", "D) …")
            m = _OPT.match(line)
            if m and m.group(1).upper() not in have and not _NUM.match(line):
                opts = sorted(opts + [[m.group(1).upper(), m.group(2).strip()]], key=lambda o: o[0])
                have.add(m.group(1).upper())
            else:
                kept.append(line)
        start, head, loose = None, None, False
        for i in range(len(kept) - 1, -1, -1):
            if _NUM.match(kept[i]) and not _group_at(kept, i)[0]:
                start = i
                m = _NUM.match(kept[i])
                head = (int(m.group(1)), m.group(2))
                break
        if start is None:
            for i in range(len(kept) - 1, -1, -1):
                if _group_at(kept, i)[0] or (i > 0 and _group_at(kept, i - 1)[0]):
                    continue
                head = _loose_num(kept, i)
                if head:
                    start, loose = i, True
                    break
        if start is None:
            pre, stem_lines, n = [], kept, None
            for i in range(len(kept)):
                r, used = _group_at(kept, i)
                if r:       # numarası okunamamış, aralık satırından sonra gelen soru: son (en çok üç) satır kök, öncesi parça
                    k = i + used
                    rest = kept[k:]
                    j = len(rest) - 1
                    while j > 0 and len(rest) - j < 3 and not rest[j - 1].rstrip().endswith(_SENT_END):
                        j -= 1
                    j = max(j, 0)
                    pre, stem_lines = kept[:k] + rest[:j], rest[j:]
                    break
        else:
            pre, n = kept[:start], head[0]
            stem_lines = ([head[1]] if head[1] else []) + kept[start + 1:]
        rng = None
        body = []
        found = []          # bu sorunun önündeki yazıda biten parçalar (okuma sırası karışmış): [(aralık, yazı)]
        i = 0
        while i < len(pre):
            r, used = _group_at(pre, i)
            if r:
                if rng and body:
                    found.append((rng, " ".join(body).strip()))
                rng = r
                body = []        # aralık satırından önceki yazı bu parçaya ait değil
                i += used
                continue
            if rng and _NUM.match(pre[i]):   # şıkları okunamamış numaralı soru: aralığın parçası burada biter
                found.append((rng, " ".join(body).strip()))
                rng, body = None, []
                i += 1
                continue
            body.append(pre[i])
            i += 1
        pre_text = " ".join(body).strip()
        if not rng and len(pre_text) < PASSAGE_MIN:
            if pre_text and items and len(body) <= 2 and not any(_NUM.match(l) for l in body):
                # kısa ara yazı: önceki sorunun son şıkkının devamı
                last = items[-1][4]
                last[-1] = (last[-1][0], (last[-1][1] + " " + pre_text).strip())
            pre_text = ""
        if loose:
            loose_at.add(len(items))
        items.append([n, rng, pre_text, "\n".join(stem_lines).strip(), [(l, t) for l, t in opts], found])

    # noktasız numara: aralığın dışındaysa ya da noktalı numarası okunan en yakın soruyla sıra tutmuyorsa okunamamış sayılır
    strict = [(i, it[0]) for i, it in enumerate(items) if it[0] is not None and i not in loose_at]
    for i in loose_at:
        it = items[i]
        if it[1] and not it[1][0] <= it[0] <= it[1][1]:
            it[0] = None
        elif strict:
            j, sn = min(strict, key=lambda x: abs(x[0] - i))
            if it[0] != sn + (i - j):
                it[0] = None

    # numaralar: okunamayan, parçanın aralığının başı ya da öncekinin bir fazlası sayılır
    last_n = None
    for it in items:
        if it[0] is None:
            it[0] = it[1][0] if it[1] else (last_n + 1 if last_n is not None else None)
        if it[0] is not None:
            last_n = it[0]
    lead = 0                # baştaki numarası okunamayan sorular
    while lead < len(items) and items[lead][0] is None:
        lead += 1
    # öncekinden çıkarılamadıysa sonrakinin bir eksiği
    for i in range(len(items) - 2, -1, -1):
        if items[i][0] is None and items[i + 1][0] is not None and items[i + 1][0] > 1:
            items[i][0] = items[i + 1][0] - 1
    # baştakiler "sıradaki soru"dan (expected) sayılır; ama yazıda sonraki sorunun numarası okunduysa ve sıradaki soru ondan
    # çıkan numaradan 2'den çok uzaksa (eski sınavdan kalmış ya da sayfa sırasız çekilmiş) yazıdaki sıra geçerlidir
    if lead and expected is not None and (items[0][0] is None or abs(items[0][0] - expected) <= 2):
        for k in range(lead):
            items[k][0] = expected + k
    # yanlış okunmuş numara ("34." yerine "54."): iki yanındaki sorular ardışık bir boşluk bırakıyorsa o boşluğun numarasıdır
    for i in range(1, len(items) - 1):
        p, n, q = items[i - 1][0], items[i][0], items[i + 1][0]
        if p is not None and q is not None and q - p == 2 and n != p + 1:
            items[i][0] = p + 1

    # ortak parçalar: aralık satırı okunduysa aralıktaki HER soruya (yazıdaki sırası ne olursa olsun; iki karede okunduysa uzunu);
    # aralık okunamadıysa parça, hemen sonraki ve onu izleyen, parçaya gönderme yapan sorulara
    ranges = []
    for n, rng, pre_text, stem, opts, found in items:
        for r, t in found + ([(rng, pre_text)] if rng and pre_text else []):
            if not t:
                continue
            same = [x for x in ranges if x[0] == r]
            if same:
                if len(t) > len(same[0][1]):
                    same[0][1] = t
            else:
                ranges.append([r, t])

    def bridges(k):
        """Parçaya gönderme yapmayan soru, hemen sonraki soru (kendi parçası yok, numarası ardışık) parçaya gönderme yapıyorsa
        aynı parçanın sorusudur."""
        if k + 1 >= len(items):
            return False
        a, b = items[k], items[k + 1]
        return (not b[2] and not b[1] and bool(_REFERS.search(b[3]))
                and (a[0] is None or b[0] is None or b[0] == a[0] + 1))

    out = []
    chain = ""
    for k, (n, rng, pre_text, stem, opts, found) in enumerate(items):
        hit = [r[1] for r in ranges if n is not None and r[0][0] <= n <= r[0][1]]
        own = pre_text if not rng else ""
        refers = bool(_REFERS.search(stem))
        if hit:
            use = hit[-1]
            if len(own) > len(use):     # aralığın parçası eksik okunmuş, sorunun önünde daha uzunu var
                use = own
            chain = ""
        elif own and (refers or bridges(k)):     # parçanın ilk sorusu parçayı anmasa da sonraki anıyorsa
            use = chain = own
        elif chain and (refers or bridges(k) or _related(stem, chain)):
            use = chain
        else:
            use = chain = ""
        if len(opts) >= 2:
            out.append((n, use, stem, opts))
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


def passage_head(numbers, text=""):
    """Yerel model için önceden verilmiş ortak paragrafın başı: birden çok soruysa "3. - 5. soruları aşağıdaki parçaya göre
    cevaplayınız." satırı, ardından paragrafın yazısı (sesle / yazıyla verildiyse; kamerayla çekildiyse karelerinin yazısı
    sorunun karelerininkiyle birlikte arkasından gelir). split_exam bu satırla paragrafı aralıktaki sorulara ekler."""
    nums = sorted({int(n) for n in (numbers or [])})
    lines = []
    if len(nums) >= 2 and nums[-1] - nums[0] <= 10:
        lines.append("%d. - %d. soruları aşağıdaki parçaya göre cevaplayınız." % (nums[0], nums[-1]))
    if text and text.strip():
        lines.append(text.strip())
    return "\n".join(lines)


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
