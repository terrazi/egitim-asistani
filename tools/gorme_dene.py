# -*- coding: utf-8 -*-
"""Görüntüyü doğrudan gören yerel model denemesi (GitHub'da çalışır: Model denemesi, veri = gorme).

Programın eğitilmiş dil modeli (Qwen3.5 2B) görme bölümüyle (mmproj) llama-server'da açılır; kameradan çekilmiş gibi bozulmuş soru
kırpıntıları (gorme_veri/sorular.jsonl: resim, doğru cevap, yazı tanımanın okuduğu metin, temiz metin) şu kiplerde çözdürülür:
  temiz      : yalnız temiz yazı (görme bölümü yüklenmez; kıyas)
  yazi       : yalnız yazı tanımanın okuduğu metin (bugünkü yol)
  gorselN    : yalnız görüntü (uzun kenarı N piksel)
  karmaN     : görüntü + yazı tanımanın metni
Her kipte doğruluk, soru başına süre ve sunucunun en yüksek bellek kullanımı (VmHWM) raporlanır.
Kullanım: python3 tools/gorme_dene.py KIP SUNUCU MODEL MMPROJ VERI_KLASORU"""
import base64
import io
import json
import os
import re
import subprocess
import sys
import time
import urllib.request
from collections import Counter

from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "egitim"))
import local_exam as LE  # noqa: E402  (programın yerel çözüm istemi, GBNF kuralı ve cevap seçimi)

PORT = 8099
SYSTEM = ("Sen dikkatli bir öğretmensin. Çoktan seçmeli sınav sorularını çözersin. Türkçe sorularda Türkçe, İngilizce sorularda "
          "İngilizce düşün. Kısa yaz; madde işareti ve kalın yazı kullanma.")
END = "Şıkları kısaca değerlendir; en son satıra yalnızca 'CEVAP: <harf>' yaz."
ANS = re.compile(r"(?:CEVAP|ANSWER)[^A-Za-zÇĞİÖŞÜçğıöşü]{0,8}([A-E])\b", re.I)
LAST = re.compile(r"(?:^|[^A-Za-z])([A-E])\s*[\)\.:]")


def image_part(path, side):
    im = Image.open(path).convert("RGB")
    w, h = im.size
    s = side / float(max(w, h))
    if s < 1:
        im = im.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "JPEG", quality=90)
    return {"type": "image_url", "image_url": {"url": "data:image/jpeg;base64," + base64.b64encode(buf.getvalue()).decode()}}


def ask(content, max_tokens=600, system=SYSTEM, grammar=None):
    body = {"messages": [{"role": "system", "content": system}, {"role": "user", "content": content}], "temperature": 0.2,
            "max_tokens": max_tokens, "chat_template_kwargs": {"enable_thinking": False}}
    if grammar:
        body["grammar"] = grammar
    req = urllib.request.Request("http://127.0.0.1:%d/v1/chat/completions" % PORT, data=json.dumps(body).encode("utf-8"),
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=1200) as r:
        data = json.load(r)
    return data["choices"][0]["message"]["content"] or "", data.get("usage", {})


def peak_mb(pid):
    try:
        for line in open("/proc/%d/status" % pid):
            if line.startswith("VmHWM:"):
                return int(line.split()[1]) // 1024
    except OSError:
        pass
    return 0


def main(kip, server, model, mmproj, folder):
    rows = [json.loads(l) for l in open(os.path.join(folder, "sorular.jsonl"), encoding="utf-8") if l.strip()]
    side = int(re.sub(r"\D", "", kip) or 0)
    vision = kip.startswith(("gorsel", "karma"))
    # telefondaki gibi tek bağlam: tek yuva, istem önbelleği yok
    cmd = [server, "-m", model, "-c", "2048", "-np", "1", "--cache-ram", "0", "-t", str(os.cpu_count() or 4), "--port", str(PORT),
           "--no-warmup"]
    if vision:
        cmd += ["--mmproj", mmproj]
    proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=open("sunucu.log", "w"))
    for _ in range(600):
        try:
            with urllib.request.urlopen("http://127.0.0.1:%d/health" % PORT, timeout=5) as r:
                if r.status == 200:
                    break
        except Exception:
            time.sleep(1)
    if proc.poll() is not None:
        print(open("sunucu.log", encoding="utf-8", errors="replace").read()[-3000:])
        sys.exit("sunucu açılamadı")
    loaded = peak_mb(proc.pid)
    ok, tot, by, times, toks, out = 0, 0, {}, [], [], []
    for r in rows:
        # Programın yolu: yazı sorulara ayrılır, her şık için "X) baş: gerekçe | DOĞRU/YANLIŞ" satırı (GBNF ile), cevap LE.answer
        source = r["temiz"] if kip == "temiz" else r["yazi"]
        qs = [q for q in LE.split_questions(source or "") if 2 <= len(q[2]) <= 5]
        stem, opts = (qs[0][1], qs[0][2]) if qs else ("", [])
        neg = False
        if kip in ("temiz", "yazi") or (kip.startswith("karma") and opts):
            if not opts:
                reply, usage, dt = "(soru ayrılamadı)", {}, 0.0
                given = "?"
                t0 = None
            else:
                system, user, neg = LE.prompt(stem, opts)
                gram = LE.grammar(opts)
                content = [{"type": "text", "text": user}]
                if kip.startswith("karma"):
                    content = [image_part(os.path.join(folder, r["resim"]), side),
                               {"type": "text", "text": "Görüntüdeki soru aşağıda yazı tanımayla okunmuştur; okunan yazıda hata "
                                                        "varsa görüntüye göre düzelterek değerlendir.\n\n" + user}]
        else:
            # yalnız görüntü: şıkların yazısı bilinmez; satırlar serbest başlıkla
            letters = "ABCDE"
            system = LE.GENERAL_SYSTEM
            user = ("Görüntüde %d. soru (varsa paragrafıyla) var. Soruyu ve şıkları görüntüden oku. Her seçenek için bir satır yaz: "
                    "önce seçeneğin kısa yazısı ve kısa gerekçe, sonra | işareti ve kararın (DOĞRU ya da YANLIŞ). Son satıra CEVAP: harf "
                    "yaz:\n" % r["numara"]) + "\n".join("%s) ...: kısa gerekçe | DOĞRU ya da YANLIŞ" % l for l in letters) + "\nCEVAP: harf"
            opts = [(l, "") for l in letters]
            gram = "\n".join(["root ::= " + " ".join("l%d" % i for i in range(5)) + " ans"] +
                               ['l%d ::= "%s) " r " | " v "\\n"' % (i, l) for i, l in enumerate(letters)] +
                               ['v ::= "DOĞRU" | "YANLIŞ"', r'r ::= [^\n|]{16,180}', 'ans ::= "CEVAP: " ("A" | "B" | "C" | "D" | "E")'])
            content = [image_part(os.path.join(folder, r["resim"]), side), {"type": "text", "text": user}]
        if not (kip in ("temiz", "yazi") and not opts):
            t0 = time.time()
            try:
                heads = sum(len(LE.line_head(t)) // 2 + 3 for _, t in opts)
                reply, usage = ask(content, max_tokens=min(900, 40 + heads + 70 * len(opts)), system=system, grammar=gram)
            except Exception as e:
                reply, usage = "HATA: %r" % (e,), {}
            dt = time.time() - t0
            given = LE.answer(reply, opts, neg) or "?"
        good = given == r["cevap"]
        ok += good
        tot += 1
        for k in (r["kaynak"], "zor" if r["zor"] else "normal"):
            by.setdefault(k, Counter())["dogru"] += good
            by[k]["toplam"] += 1
        times.append(dt)
        toks.append(usage.get("prompt_tokens", 0))
        out.append({"id": r["id"], "cevap": r["cevap"], "verilen": given, "sure": round(dt, 1), "istem": usage.get("prompt_tokens"),
                    "yanit": reply[-400:]})
        print("%s %03d: beklenen %s, verilen %s %s (%.1f sn, %s belirteç, tepe %d MB) | %s" % (
            kip, r["id"], r["cevap"], given, "✓" if good else "✗", dt, usage.get("prompt_tokens"), peak_mb(proc.pid),
            reply.strip().replace("\n", " ⏎ ")[-220:]), flush=True)
    peak = peak_mb(proc.pid)
    proc.terminate()
    rep = ["## %s" % kip, "", "**%d sorudan %d doğru** (%%%d)." % (tot, ok, round(100.0 * ok / max(tot, 1))),
           "Soru başına ortalama %.1f sn (en uzun %.1f); istem ortalama %d belirteç." % (
               sum(times) / max(len(times), 1), max(times or [0]), sum(toks) / max(len(toks), 1)),
           "Sunucu belleği: yüklenince %d MB, en yüksek %d MB (bağlam 2048%s)." % (loaded, peak, ", görme bölümü açık" if vision else ""),
           "", "| Tür | Doğru |", "| --- | --- |"]
    rep += ["| %s | %d/%d |" % (k, c["dogru"], c["toplam"]) for k, c in sorted(by.items())]
    print("\n".join(rep))
    with open(os.environ.get("GITHUB_STEP_SUMMARY", "ozet.md"), "a", encoding="utf-8") as f:
        f.write("\n".join(rep) + "\n\n")
    json.dump({"kip": kip, "dogru": ok, "toplam": tot, "tepe_mb": peak, "yuklenince_mb": loaded, "sorular": out},
              open("gorme-%s.json" % kip, "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main(*sys.argv[1:6])
