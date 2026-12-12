#!/usr/bin/env python3
"""Windows programının yerel model kullanımını dener: llama-server'a Windows programının
sınav istemiyle (EXAM_SYSTEM + "Soru metni:", cevap "Soru N, X") deneme soruları sorulur.
Eğitilen model bu biçimi bozmamalı (telefondaki satır biçimine kaymamalı).

Kullanım: python3 windows_dene.py <sunucu adresi> <ad> deneme/sinav/sorular.jsonl ... > rapor
İstem ve ayıklama, Windows programındaki sk/local_ai.py'den aynen alınmıştır.
"""
from __future__ import annotations

import json
import re
import sys
import time
import urllib.request

# --- sk/local_ai.py (Windows 6.3) ---------------------------------------------------------------
EXAM_SYSTEM = (
    "Sen çoktan seçmeli sınav sorularını çözen bir yardımcısın. Sana kameradan ya da belgeden okunmuş soru metni verilir; "
    "okuma hataları olabilir. Her soru için doğru şıkkı bul ve yalnız şu biçimde bir satır yaz: Soru N, X (N sorunun "
    "numarası, X doğru şıkkın harfi). Açıklama, gerekçe ya da başka bir şey yazma. Metinde çözülecek soru yoksa yalnız "
    "SORU YOK yaz.")


def exam_prompt(text, expected=None, extra=""):
    lines = []
    if expected:
        lines.append("Numarası okunamayan ilk soru %d. sorudur." % int(expected))
    if extra and extra.strip():
        lines.append("Ek talimat: " + extra.strip())
    lines.append("Soru metni:")
    lines.append(text.strip())
    return "\n".join(lines)


_LINE = re.compile(r"^\s*(?:\*\*)?\s*(?:soru|question)?\s*(\d{1,3})\s*[\.\):,\-–]?\s*(?:\*\*)?\s*[:,\-–]?\s*\(?([A-Ea-e])\)?(?![A-Za-zÇĞİÖŞÜçğıöşü])",
                   re.I)
_BARE = re.compile(r"^\s*(?:cevap|yanıt|answer)?\s*[:\-]?\s*\(?([A-Ea-e])\)?\s*[\.\)]?\s*$", re.I)


def clean_answers(raw, expected=None):
    text = re.sub(r"<think>.*?</think>", " ", raw or "", flags=re.S)
    out, seen = [], set()
    no_question = False
    for part in text.replace("\r", "\n").split("\n"):
        line = part.strip()
        if not line:
            continue
        if line.strip(" .*").lower() == "soru yok":
            no_question = True
            continue
        m = _LINE.match(line)
        if m:
            n, letter = int(m.group(1)), m.group(2).upper()
            if n not in seen:
                seen.add(n)
                out.append("Soru %d, %s" % (n, letter))
            continue
        b = _BARE.match(line)
        if b and expected and not out:
            out.append("Soru %d, %s" % (int(expected), b.group(1).upper()))
            seen.add(int(expected))
    if not out and no_question:
        return "SORU YOK"
    return "\n".join(out)
# ------------------------------------------------------------------------------------------------


def chat(url, system, user, max_tokens=160, temperature=0.1, grammar=None):
    body = {"messages": [{"role": "system", "content": system}, {"role": "user", "content": user}],
            "max_tokens": max_tokens, "temperature": temperature, "stream": False, "chat_template_kwargs": {"enable_thinking": False}}
    if grammar:
        body["grammar"] = grammar
    req = urllib.request.Request(url + "/v1/chat/completions", data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=600) as r:
        obj = json.load(r)
    return obj["choices"][0]["message"]["content"] or ""


MODE = "eski"


def main() -> None:
    global MODE
    url, name, files = sys.argv[1], sys.argv[2], sys.argv[3:]
    if files and files[0] in ("eski", "secenek"):
        MODE, files = files[0], files[1:]
    name = f"{name} · {'seçenek seçenek (6.4)' if MODE == 'secenek' else 'eski istem (6.3)'}"
    rows = [json.loads(l) for f in files for l in open(f, encoding="utf-8") if l.strip()]
    ok = fmt = 0
    t0 = time.time()
    samples = []
    import local_exam as LE  # Windows 6.4 sk/local_exam.py ile aynı dosya
    for i, r in enumerate(rows, 1):
        text = f"{i}. {r['soru']}"
        if MODE == "secenek":
            qs = LE.split_questions(text)
            raw, clean = "", ""
            if len(qs) == 1 and qs[0][0] == i and 2 <= len(qs[0][2]) <= 5:
                n, stem, opts = qs[0]
                system, user, neg = LE.prompt(stem, opts)
                heads = sum(len(LE.line_head(t)) // 2 + 3 for _, t in opts)
                raw = chat(url, system, user, max_tokens=min(900, 40 + heads + 58 * len(opts)), temperature=0.2,
                           grammar=LE.grammar(opts))
                letter = LE.answer(raw, opts, neg)
                clean = f"Soru {i}, {letter}" if letter else ""
        else:
            raw = chat(url, EXAM_SYSTEM, exam_prompt(text))
            clean = clean_answers(raw, i)
        m = re.fullmatch(rf"Soru {i}, ([A-E])", clean)
        if m:
            fmt += 1
            ok += m.group(1) == r["cevap"]
        if len(samples) < 4 or not m:
            samples.append(f"  {i}: {raw.strip()[:160]!r} → {clean!r} (doğru {r['cevap']})")
    print(f"### Windows istemi · {name}\n- doğru: **{ok}/{len(rows)}**, biçime uyan cevap: {fmt}/{len(rows)}, "
          f"{(time.time() - t0) / len(rows):.1f} sn/soru\n- örnekler ve biçim dışı cevaplar:\n```\n" + "\n".join(samples[:14]) + "\n```")


if __name__ == "__main__":
    main()
