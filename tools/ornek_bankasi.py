#!/usr/bin/env python3
"""Çözümlü örnek bankası: asistan her soruda bu bankadan aynı türdeki en
benzer çözümlü örneği okur (açık kitap sınavı gibi).

* Sayısal (ALES) örnekler kalıplardan rastgele sayılarla üretilir; her
  örneğin denklemi ve istenen değeri kodla doğrulanır.
* Sözel mantık örnekleri üretilir; tek çözümü olduğu bütün yerleşimler
  denenerek doğrulanır.
* İngilizce (YDS/YÖKDİL) ve Türkçe sözel örnekler elle yazılmıştır.
* Uygulamada soruya en benzer örnek seçilir. Ölçümde ise (deneme/sinav*)
  ölçülen soruya çok benzeyen örnekler atlanır (ExampleBank.maxSimilarity);
  böylece banka ölçümü şişirmez ama uygulamada eksiksiz kalır.

Çıktı: assets/ornekler/ornekler.jsonl  ({"tur", "soru", "cozum"})
"""
from __future__ import annotations

import itertools
import json
import math
import random
import re
import sys
from fractions import Fraction as F
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "ornekler" / "ornekler.jsonl"
random.seed(42)
items: list[dict] = []


# ------------------------------------------------------------ doğrulama
def ev(expr: str, x: float) -> float:
    e = expr.replace("^", "**").replace("√", "math.sqrt").replace("π", "math.pi")
    e = re.sub(r"(\d+)!", r"math.factorial(\1)", e)
    e = re.sub(r"\bC\(", "math.comb(", e)
    e = re.sub(r"\bP\(", "math.perm(", e)
    e = e.replace("ebob(", "math.gcd(").replace("ekok(", "math.lcm(").replace("sqrt(", "math.sqrt(")
    e = re.sub(r"mod\(([^,]+),([^)]+)\)", r"((\1)%(\2))", e)
    e = re.sub(r"\bpi\b", "math.pi", e)
    return float(eval(e, {"math": math, "x": x}))  # noqa: S307 (kendi ürettiğimiz ifadeler)


def math_item(tur: str, soru: str, bil: str, den: str, ist: str, x: float, sonuc) -> None:
    lhs, rhs = den.split("=")
    a, b = ev(lhs, x), ev(rhs, x)
    assert abs(a - b) < 1e-6 * (1 + abs(a)), (soru, den, x, a, b)
    v = ev(ist, x)
    want = float(sonuc) if not isinstance(sonuc, str) else ev(sonuc, 0)
    assert abs(v - want) < 1e-6 * (1 + abs(v)), (soru, ist, v, sonuc)
    s = fmt(sonuc)
    items.append({"tur": tur, "soru": soru,
                  "cozum": f"BİLİNMEYEN: x = {bil}\nDENKLEM: {den}\nİSTENEN: {ist}\nSONUÇ: {s}"})


def fmt(v) -> str:
    if isinstance(v, str):
        return v
    if isinstance(v, F):
        return str(v.numerator) if v.denominator == 1 else f"{v.numerator}/{v.denominator}"
    if isinstance(v, float) and not v.is_integer():
        return f"{v:.2f}".rstrip("0").rstrip(".").replace(".", ",")
    return str(int(v))


R = random.randint

# ------------------------------------------------------------ sayıdan sonra gelen Türkçe ekler (69'dur, 1/6'sını, %30'luk)
_ONES = {0: "sıfır", 1: "bir", 2: "iki", 3: "üç", 4: "dört", 5: "beş", 6: "altı", 7: "yedi", 8: "sekiz", 9: "dokuz"}
_TENS = {1: "on", 2: "yirmi", 3: "otuz", 4: "kırk", 5: "elli", 6: "altmış", 7: "yetmiş", 8: "seksen", 9: "doksan"}


def _last_word(n) -> str:
    """Sayının okunuşundaki son sözcük (ekin uyumu ona göre)."""
    n = abs(int(n))
    if n == 0:
        return "sıfır"
    if n % 10:
        return _ONES[n % 10]
    if n % 100:
        return _TENS[(n // 10) % 10]
    if n % 1000:
        return "yüz"
    if n % 1000000:
        return "bin"
    return "milyon"


def _vowel(word: str) -> str:
    for ch in reversed(word):
        if ch in "aı":
            return "ı"
        if ch in "ei":
            return "i"
        if ch in "ou":
            return "u"
        if ch in "öü":
            return "ü"
    return "i"


def ek_dir(n) -> str:
    """'dir / 'dır / 'dur / 'dür / 'tir…: 69'dur, 70'tir, 4'tür."""
    w = _last_word(n)
    return "'" + ("t" if w[-1] in "çfhkpsşt" else "d") + _vowel(w) + "r"


def ek_ini(n) -> str:
    """İyelik + belirtme: 1/3'ünü, 1/6'sını, 1/5'ini."""
    w, v = _last_word(n), _vowel(_last_word(n))
    return "'" + ("s" + v + "n" + v if w[-1] in "aeıioöuü" else v + "n" + v)


def ek_lik(n) -> str:
    """-lik eki: %30'luk, %25'lik, %40'lık."""
    w = _last_word(n)
    return "'l" + _vowel(w) + "k"

NAMES = ["Ali", "Ayşe", "Can", "Elif", "Murat", "Zeynep", "Kerem", "Selin", "Emre", "Derya"]


# ------------------------------------------------------------ ALES sayısal
def gen_math(n: int = 8) -> None:
    for _ in range(n):  # iki sayı: toplam ve fark
        small, d = R(5, 60), R(2, 30)
        s = 2 * small + d
        math_item("math", f"İki sayının toplamı {s}, farkı {d}{ek_dir(d)}. Büyük sayı kaçtır?", "küçük sayı",
                  f"x + (x + {d}) = {s}", f"x + {d}", small, small + d)
    for _ in range(n):  # yaş: k katı, t yıl sonra m katı
        k, m = random.choice([(3, 2), (4, 2), (5, 3), (4, 3), (5, 2)])
        x = R(3, 12)
        t = F(x * (k - m), m - 1)
        if t.denominator != 1 or t > 30:
            continue
        a, b = random.sample(NAMES, 2)
        math_item("math", f"{gen(a)} yaşı {gen(b)} yaşının {k} katıdır. {int(t)} yıl sonra {gen(a)} yaşı {gen(b)} yaşının {m} katı "
                  f"olacaktır. Buna göre {gen(a)} bugünkü yaşı kaçtır?", f"{gen(b)} bugünkü yaşı",
                  f"{k}*x + {int(t)} = {m}*(x + {int(t)})", f"{k}*x", x, k * x)
    for _ in range(n):  # iki ürün, toplam adet ve tutar
        p1, p2 = random.sample([3, 4, 5, 6, 8, 9, 12, 15], 2)
        tot = R(8, 20)
        x = R(1, tot - 1)
        pay = p1 * x + p2 * (tot - x)
        math_item("math", f"Tanesi {p1} TL olan defterlerden ve tanesi {p2} TL olan kalemlerden toplam {tot} tane alınıp "
                  f"{pay} TL ödenmiştir. Kaç kalem alınmıştır?", "alınan defter sayısı",
                  f"{p1}*x + {p2}*({tot} - x) = {pay}", f"{tot} - x", x, tot - x)
    for _ in range(n):  # paranın kesirleri
        a, b = random.choice([(3, 4), (4, 5), (2, 3), (5, 6), (3, 5)])
        x = a * b * R(10, 60)
        left = F(x) * (1 - F(1, a)) * (1 - F(1, b))
        math_item("math", f"Bir kişi parasının 1/{a}{ek_ini(a)}, sonra kalan parasının 1/{b}{ek_ini(b)} harcayınca geriye {left} TL kalıyor. "
                  f"Başlangıçta kaç TL'si vardı?", "başlangıçtaki para",
                  f"x*(1 - 1/{a})*(1 - 1/{b}) = {left}", "x", x, x)
    for _ in range(n):  # ortalama
        k, avg = R(4, 12), R(40, 80)
        x = R(30, 100)
        if (k * avg + x) % (k + 1):
            continue
        new = (k * avg + x) // (k + 1)
        math_item("math", f"{k} sayının aritmetik ortalaması {avg}{ek_dir(avg)}. Bu sayılara bir sayı daha eklenince ortalama {new} "
                  f"oluyor. Eklenen sayı kaçtır?", "eklenen sayı", f"({k}*{avg} + x)/{k + 1} = {new}", "x", x, x)
    for _ in range(n):  # kümeler
        both = R(3, 12)
        a, b = both + R(5, 20), both + R(5, 20)
        math_item("math", f"Bir sınıftaki her öğrenci İngilizce ya da Almancadan en az birini bilmektedir. İngilizce bilen {a}, "
                  f"Almanca bilen {b}, ikisini de bilen {both} öğrenci olduğuna göre sınıf kaç kişidir?",
                  "sınıf mevcudu", f"x = {a} + {b} - {both}", "x", a + b - both, a + b - both)


def gen_percent(n: int = 7) -> None:
    for _ in range(n):  # art arda zam ve indirim
        a, b = random.choice([(10, 20), (20, 25), (25, 20), (50, 20), (20, 10), (40, 25)])
        x = R(4, 40) * 100
        final = F(x) * (100 + a) / 100 * (100 - b) / 100
        if final.denominator != 1:
            continue
        math_item("mathPercent", f"Bir ürünün fiyatına önce %{a} zam, sonra yeni fiyat üzerinden %{b} indirim yapılmıştır. "
                  f"Ürünün son fiyatı {final} TL olduğuna göre ilk fiyatı kaç TL'dir?", "ilk fiyat",
                  f"x*(1 + {a}/100)*(1 - {b}/100) = {final}", "x", x, x)
    for _ in range(n):  # iki karışım
        m1, m2 = R(2, 8) * 10, R(2, 8) * 10
        p1, p2 = random.sample([10, 15, 20, 25, 30, 40], 2)
        res = F(m1 * p1 + m2 * p2, m1 + m2)
        if res.denominator != 1:
            continue
        math_item("mathPercent", f"Tuz oranı %{p1} olan {m1} gram tuzlu su ile tuz oranı %{p2} olan {m2} gram tuzlu su "
                  f"karıştırılıyor. Yeni karışımın tuz oranı yüzde kaçtır?", "yeni tuz yüzdesi",
                  f"x = ({m1}*{p1} + {m2}*{p2})/({m1} + {m2})", "x", float(res), res)
    for _ in range(n):  # basit faiz
        P, r, t = R(2, 20) * 1000, random.choice([10, 12, 15, 20, 25]), R(1, 4)
        math_item("mathPercent", f"{P} TL, yıllık %{r} basit faizle {t} yıllığına bankaya yatırılıyor. Elde edilen faiz kaç TL'dir?",
                  "faiz", f"x = {P}*{r}*{t}/100", "x", P * r * t / 100, P * r * t // 100)
    for _ in range(n):  # kâr yüzdesi
        m = R(5, 40) * 20
        k = random.choice([10, 15, 20, 25, 30, 40, 50])
        s = m * (100 + k) // 100
        if m * (100 + k) % 100:
            continue
        math_item("mathPercent", f"Maliyeti {m} TL olan bir ürün {s} TL'ye satılıyor. Satıcının kârı yüzde kaçtır?",
                  "kâr yüzdesi", f"{m}*(1 + x/100) = {s}", "x", k, k)
    for _ in range(n):  # çözelti, su buharlaştırma
        m, p = R(3, 10) * 20, random.choice([10, 20, 25])
        q = random.choice([v for v in [20, 25, 30, 40, 50] if v > p])
        salt = F(m * p, 100)
        rest = salt * 100 / q
        x = m - rest
        if x.denominator != 1 or x <= 0:
            continue
        math_item("mathPercent", f"Tuz oranı %{p} olan {m} gram tuzlu sudan kaç gram su buharlaştırılırsa tuz oranı %{q} olur?",
                  "buharlaşan su", f"{m}*{p}/100 = ({m} - x)*{q}/100", "x", float(x), x)


def gen_rates(n: int = 7) -> None:
    for _ in range(n):  # birlikte iş
        a, b = random.choice([(6, 12), (10, 15), (12, 24), (20, 30), (9, 18), (15, 10), (8, 24)])
        x = F(a * b, a + b)
        if x.denominator != 1:
            continue
        p, q = random.sample(NAMES, 2)
        math_item("mathRates", f"{p} bir işi tek başına {a} günde, {q} aynı işi {b} günde bitirebiliyor. İkisi birlikte bu "
                  f"işi kaç günde bitirir?", "birlikte bitirme süresi (gün)", f"1/{a} + 1/{b} = 1/x", "x", float(x), x)
    for _ in range(n):  # doldurma ve boşaltma
        a, b = random.choice([(4, 12), (6, 15), (8, 24), (10, 15), (12, 20), (5, 20)])
        x = F(a * b, b - a)
        if x.denominator != 1:
            continue
        math_item("mathRates", f"Boş bir havuzu A musluğu {a} saatte dolduruyor, B musluğu dolu havuzu {b} saatte boşaltıyor. "
                  f"İki musluk birlikte açılırsa boş havuz kaç saatte dolar?", "dolma süresi (saat)",
                  f"1/{a} - 1/{b} = 1/x", "x", float(x), x)
    for _ in range(n):  # karşılıklı hareket
        v1, v2 = R(4, 10) * 10, R(4, 10) * 10
        t = R(2, 6)
        d = (v1 + v2) * t
        math_item("mathRates", f"Aralarında {d} km bulunan iki kentten saatteki hızları {v1} km ve {v2} km olan iki araç aynı anda "
                  f"birbirine doğru yola çıkıyor. Araçlar kaç saat sonra karşılaşır?", "karşılaşma süresi (saat)",
                  f"{v1}*x + {v2}*x = {d}", "x", t, t)
    for _ in range(n):  # yetişme
        v1 = R(4, 8) * 10
        v2 = v1 + R(1, 4) * 10
        t0 = R(1, 3)
        x = F(v1 * t0, v2 - v1)
        if x.denominator != 1:
            continue
        math_item("mathRates", f"Saatte {v1} km hızla giden bir araçtan {t0} saat sonra aynı yerden, aynı yöne saatte {v2} km "
                  f"hızla ikinci bir araç yola çıkıyor. İkinci araç kaç saat sonra birinciye yetişir?",
                  "ikinci aracın yetişme süresi (saat)", f"{v2}*x = {v1}*(x + {t0})", "x", float(x), x)
    for _ in range(n):  # bir işçi işi bırakınca
        a, b = random.choice([(10, 15), (12, 24), (6, 12), (20, 30), (8, 12)])
        d = R(1, 3)
        rest = 1 - d * (F(1, a) + F(1, b))
        if rest <= 0:
            continue
        x = rest * b
        if x.denominator != 1:
            continue
        p, q = random.sample(NAMES, 2)
        math_item("mathRates", f"{p} bir işi {a} günde, {q} {b} günde bitirebiliyor. İkisi birlikte {d} gün çalıştıktan sonra "
                  f"{p} ayrılıyor. Kalan işi {q} kaç günde bitirir?", f"{q}nin kalan işi bitirme süresi",
                  f"{d}*(1/{a} + 1/{b}) + x/{b} = 1", "x", float(x), x)


def gen_counting(n: int = 7) -> None:
    for _ in range(n):  # iki top, ikisi de aynı renk
        r, w = R(2, 6), R(2, 7)
        pr = F(math.comb(r, 2), math.comb(r + w, 2))
        math_item("mathCounting", f"Bir torbada {r} kırmızı ve {w} beyaz top vardır. Torbadan rastgele 2 top çekiliyor. İkisinin "
                  f"de kırmızı olma olasılığı kaçtır?", "olasılık", f"x = C({r},2)/C({r + w},2)", "x", float(pr), pr)
    for _ in range(n):  # en az bir
        a, b, k = R(2, 4), R(3, 6), 3
        v = math.comb(a + b, k) - math.comb(b, k)
        math_item("mathCounting", f"{a} kadın ve {b} erkek arasından içinde en az bir kadın bulunan {k} kişilik kaç farklı grup "
                  f"seçilebilir?", "grup sayısı", f"x = C({a + b},{k}) - C({b},{k})", "x", v, v)
    for _ in range(n):  # komite
        m, w, i, j = R(4, 7), R(3, 6), R(1, 3), R(1, 2)
        v = math.comb(m, i) * math.comb(w, j)
        math_item("mathCounting", f"{m} erkek ve {w} kadın arasından {i} erkek ve {j} kadından oluşan kaç farklı ekip kurulabilir?",
                  "ekip sayısı", f"x = C({m},{i})*C({w},{j})", "x", v, v)
    words = ["ANKARA", "KAYAK", "ELMA", "KALEM", "ARABA", "SINIF", "DEFTER"]
    for w in words:  # harflerin dizilişi
        cnt = [w.count(c) for c in sorted(set(w))]
        v = math.factorial(len(w)) // math.prod(math.factorial(c) for c in cnt)
        den = "*".join(f"{c}!" for c in cnt if c > 1) or "1"
        math_item("mathCounting", f"{w} kelimesinin harfleri yer değiştirilerek anlamlı ya da anlamsız kaç farklı kelime "
                  f"yazılabilir?", "kelime sayısı", f"x = {len(w)}!/({den})", "x", v, v)
    for _ in range(n):  # iki zar
        s = R(3, 11)
        c = sum(1 for a in range(1, 7) for b in range(1, 7) if a + b == s)
        math_item("mathCounting", f"İki zar birlikte atılıyor. Üst yüze gelen sayıların toplamının {s} olma olasılığı kaçtır?",
                  "olasılık", f"x = {c}/36", "x", c / 36, F(c, 36))
    for _ in range(n):  # yan yana
        k = R(4, 7)
        v = 2 * math.factorial(k - 1)
        math_item("mathCounting", f"{k} kişi bir sıraya, belirli iki kişi yan yana olmak koşuluyla kaç farklı şekilde dizilebilir?",
                  "diziliş sayısı", f"x = 2*{k - 1}!", "x", v, v)


def gen_number(n: int = 7) -> None:
    for _ in range(n):  # ebob parça
        g = R(3, 12)
        a, b = g * R(2, 6), g * R(2, 6)
        if math.gcd(a, b) != g or a == b:
            continue
        v = a // g + b // g
        math_item("mathNumber", f"{a} cm ve {b} cm uzunluğundaki iki tel, hiç artmayacak biçimde eşit ve olabildiğince uzun "
                  f"parçalara ayrılıyor. Toplam kaç parça elde edilir?", "toplam parça sayısı",
                  f"x = {a}/ebob({a},{b}) + {b}/ebob({a},{b})", "x", v, v)
    for _ in range(n):  # ekok tekrar
        a, b = random.sample([4, 6, 8, 9, 10, 12, 15, 18, 20], 2)
        l = math.lcm(a, b)
        math_item("mathNumber", f"Bir lamba {a} saniyede bir, diğeri {b} saniyede bir yanmaktadır. İkisi birlikte yandıktan en "
                  f"az kaç saniye sonra yeniden birlikte yanarlar?", "süre (saniye)", f"x = ekok({a},{b})", "x", l, l)
    for _ in range(n):  # bölüm ve kalan
        b, q = R(5, 15), R(5, 30)
        r = R(1, b - 1)
        math_item("mathNumber", f"Bir sayı {b} ile bölündüğünde bölüm {q}, kalan {r} oluyor. Bu sayı kaçtır?", "bölünen sayı",
                  f"x = {b}*{q} + {r}", "x", b * q + r, b * q + r)
    for _ in range(n):  # katın kalanı
        b, r, k = R(5, 9), 0, R(2, 7)
        r = R(1, b - 1)
        v = (k * r) % b
        math_item("mathNumber", f"Bir sayının {b} ile bölümünden kalan {r}{ek_dir(r)}. Bu sayının {k} katının {b} ile bölümünden kalan "
                  f"kaçtır?", "kalan", f"x = mod({k}*{r}, {b})", "x", v, v)
    for _ in range(n):  # bölen sayısı
        e = [R(1, 4), R(0, 2), R(0, 2)]
        num = 2 ** e[0] * 3 ** e[1] * 5 ** e[2]
        if num < 20:
            continue
        cnt = (e[0] + 1) * (e[1] + 1) * (e[2] + 1)
        parts = "*".join(f"{p}^{k}" for p, k in zip([2, 3, 5], e) if k)
        math_item("mathNumber", f"{num} sayısının kaç tane pozitif tam sayı böleni vardır?", "pozitif bölen sayısı",
                  f"x = {'*'.join(f'({k}+1)' for k in e if k)}", "x", cnt, cnt)
        items[-1]["cozum"] = f"{num} = {parts}.\n" + items[-1]["cozum"]
    for _ in range(n):  # rakamları yer değiştirme
        a, b = R(1, 9), R(1, 9)
        if a <= b:
            continue
        s = 11 * (a + b)
        math_item("mathNumber", f"İki basamaklı AB sayısı ile BA sayısının toplamı {s}{ek_dir(s)}. A − B = {a - b} olduğuna göre AB "
                  f"sayısı kaçtır?", "B rakamı (A = x + %d)" % (a - b), f"11*((x + {a - b}) + x) = {s}",
                  f"10*(x + {a - b}) + x", b, 10 * a + b)


def gen_operation(n: int = 7) -> None:
    for _ in range(n):
        p, q = R(1, 4), R(1, 3)
        u, v, w = R(1, 6), R(1, 6), R(1, 5)
        first = p * u - q * v
        res = p * first - q * w
        math_item("mathOperation", f"a ∆ b = {p if p != 1 else ''}a − {q if q != 1 else ''}b işlemi tanımlanıyor. Buna göre ({u} ∆ {v}) ∆ {w} işleminin sonucu kaçtır?",
                  "işlemin sonucu", f"x = {p}*({p}*{u} - {q}*{v}) - {q}*{w}", "x", res, res)
    for _ in range(n):
        a, b, c = R(2, 4), R(-5, 6), R(1, 4)
        inner = a * c + b
        res = a * inner + b
        math_item("mathOperation", f"f(x) = {a}x {'+' if b >= 0 else '−'} {abs(b)} olduğuna göre f(f({c})) kaçtır?",
                  "f(f(" + str(c) + "))", f"x = {a}*({a}*{c} + ({b})) + ({b})", "x", res, res)
    for _ in range(n):
        a, b, k = R(2, 5), R(1, 9), R(1, 6)
        val = a * k + b
        math_item("mathOperation", f"f(x) = ax + {b} fonksiyonunda f({k}) = {val} olduğuna göre a kaçtır?", "a",
                  f"x*{k} + {b} = {val}", "x", a, a)
    for _ in range(n):
        u, v = R(2, 6), R(1, 9)
        res = u * u + v
        math_item("mathOperation", f"a ⊗ b = a² + b işlemine göre {u} ⊗ {v} kaçtır?", "işlemin sonucu",
                  f"x = {u}^2 + {v}", "x", res, res)


def gen_geometry(n: int = 7) -> None:
    for _ in range(n):
        k = R(2, 4)
        a = R(3, 12)
        per = 2 * (a + k * a)
        math_item("mathGeometry", f"Uzun kenarı kısa kenarının {k} katı olan bir dikdörtgenin çevresi {per} cm'dir. Bu dikdörtgenin "
                  f"alanı kaç cm²'dir?", "kısa kenar", f"2*(x + {k}*x) = {per}", f"x*{k}*x", a, k * a * a)
    for (p, q, r) in [(3, 4, 5), (6, 8, 10), (5, 12, 13), (8, 15, 17), (9, 12, 15), (7, 24, 25)]:
        math_item("mathGeometry", f"Hipotenüsü {r} cm, dik kenarlarından biri {p} cm olan dik üçgenin alanı kaç cm²'dir?",
                  "diğer dik kenar", f"{p}^2 + x^2 = {r}^2", f"{p}*x/2", q, F(p * q, 2))
    for k in range(5, 11):
        math_item("mathGeometry", f"{k} kenarlı bir düzgün çokgenin bir iç açısı kaç derecedir?", "bir iç açı",
                  f"x = ({k} - 2)*180/{k}", "x", (k - 2) * 180 / k, F((k - 2) * 180, k))
    for _ in range(n):
        a, b, c = random.choice([(2, 3, 4), (1, 2, 3), (3, 4, 5), (2, 3, 5), (1, 3, 5), (4, 5, 6)])
        tot = a + b + c
        if 180 % tot:
            continue
        math_item("mathGeometry", f"Bir üçgenin iç açıları {a}, {b} ve {c} sayılarıyla orantılıdır. En büyük açı kaç derecedir?",
                  "orantı katsayısı", f"{a}*x + {b}*x + {c}*x = 180", f"{c}*x", 180 / tot, c * 180 // tot)
    for _ in range(n):
        r = R(2, 9)
        math_item("mathGeometry", f"Çevresi {2 * r}π cm olan dairenin alanı kaç cm²'dir?", "yarıçap",
                  f"2*pi*x = {2 * r}*pi", "pi*x^2", r, f"{r * r}*pi")
        items[-1]["cozum"] = items[-1]["cozum"].replace(f"SONUÇ: {r * r}*pi", f"SONUÇ: {r * r}π")


# ------------------------------------------------------------ sözel mantık
def gen(name: str) -> str:
    """Türkçe tamlayan eki: Ali'nin, Banu'nun, Cem'in, Doruk'un."""
    vowels = [c for c in name.lower() if c in "aeıioöuü"]
    v = vowels[-1] if vowels else "e"
    h = {"a": "ı", "ı": "ı", "e": "i", "i": "i", "o": "u", "u": "u", "ö": "ü", "ü": "ü"}[v]
    return f"{name}'{'n' if name[-1].lower() in 'aeıioöuü' else ''}{h}n"


def gen_logic(count: int = 24) -> None:
    people_sets = [["Ahu", "Banu", "Cem", "Doruk", "Eda"], ["Kaan", "Lale", "Mert", "Nur", "Oya"],
                   ["Pelin", "Rıza", "Sena", "Tuna", "Umut"]]
    made = 0
    tries = 0
    while made < count and tries < 20000:
        tries += 1
        names = random.choice(people_sets)[: random.choice([4, 5])]
        n = len(names)
        sol = list(range(1, n + 1))
        random.shuffle(sol)
        pos = dict(zip(names, sol))
        cons = []
        pool = []
        for a in names:
            pool.append(("kesin", a, None))
            pool.append(("degil", a, None))
            for b in names:
                if a != b:
                    pool.append(("hemen_sag", a, b))
                    pool.append(("sag", a, b))
        random.shuffle(pool)

        def holds(c, p):
            kind, a, b = c
            if kind == "kesin":
                return p[a] == pos[a]
            if kind == "degil":
                return p[a] != c_val[c]
            if kind == "hemen_sag":
                return p[a] == p[b] + 1
            return p[a] > p[b]

        c_val = {}
        texts = []
        for c in pool:
            kind, a, b = c
            if kind == "degil":
                wrong = random.choice([k for k in range(1, n + 1) if k != pos[a]])
                c_val[c] = wrong
            if not holds(c, pos):
                continue
            if kind == "kesin" and random.random() < 0.6:
                continue
            cons.append(c)
            sols = [dict(zip(names, perm)) for perm in itertools.permutations(range(1, n + 1))
                    if all(holds(k, dict(zip(names, perm))) for k in cons)]
            if len(sols) == 1:
                break
        if len(sols) != 1 or len(cons) < 3 or len(cons) > 5:
            continue
        target = random.choice(range(1, n + 1))
        who = [a for a in names if pos[a] == target][0]
        for kind, a, b in cons:
            if kind == "kesin":
                texts.append(f"- {a} soldan {pos[a]}. sıradadır.")
            elif kind == "degil":
                texts.append(f"- {a} soldan {c_val[(kind, a, b)]}. sırada değildir.")
            elif kind == "hemen_sag":
                texts.append(f"- {a}, {gen(b)} hemen sağındadır.")
            else:
                texts.append(f"- {a}, {gen(b)} sağında bir yerdedir.")
        soru = (f"{', '.join(names[:-1])} ve {names[-1]} soldan sağa {n} sandalyeye birer kişi olacak biçimde oturmuştur.\n"
                + "\n".join(texts) + f"\nBuna göre soldan {target}. sırada kim oturmaktadır?")
        dsl = []
        for kind, a, b in cons:
            dsl.append({"kesin": f"KOŞUL: {a} = {pos[a]}", "degil": f"KOŞUL: {a} != {c_val.get((kind, a, b), 0)}",
                        "hemen_sag": f"KOŞUL: {a} = {b} + 1", "sag": f"KOŞUL: {a} > {b}"}[kind])
        tablo = ", ".join(f"{k} {a}" for k, a in sorted((v, a) for a, v in pos.items()))
        cozum = (f"KİŞİLER: {', '.join(names)}\nDEĞERLER: 1-{n}\n" + "\n".join(dsl) + f"\nSORU: {target}\n"
                 f"(Program bütün yerleşimleri dener; tek yerleşim: {tablo}. Cevap: {who}.)")
        items.append({"tur": "logic", "soru": soru, "cozum": cozum})
        made += 1


# ------------------------------------------------------------ formül rehberinden ek örnekler
def gen_formulas() -> None:
    for (p, final) in [(25, 150), (20, 240), (40, 180), (15, 340)]:  # eski değeri bulma
        old = F(final * 100, 100 - p)
        math_item("mathPercent", f"Bir ürün %{p} indirimle {final} TL'ye satılmaktadır. İndirimden önceki fiyatı kaç TL'dir?",
                  "indirimden önceki fiyat", f"x*(1 - {p}/100) = {final}", "x", float(old), old)
    for (lo, hi, t, tot) in [(20, 50, 30, 90), (10, 40, 25, 120), (15, 35, 20, 80)]:  # karışım oranı (H−T)/(T−L)
        low = F(tot * (hi - t), hi - lo)
        math_item("mathPercent", f"Tuz oranı %{lo} ve %{hi} olan iki tuzlu sudan karıştırılarak %{t}{ek_lik(t)} {tot} gram tuzlu su "
                  f"elde ediliyor. %{lo}{ek_lik(lo)} tuzlu sudan kaç gram kullanılmıştır?", f"%{lo}{ek_lik(lo)} sudan alınan miktar",
                  f"x*{lo} + ({tot} - x)*{hi} = {tot}*{t}", "x", float(low), low)
    for (m, s) in [(300, 400), (240, 300), (450, 600)]:  # kâr marjı (satışa göre)
        math_item("mathPercent", f"Maliyeti {m} TL olan bir ürün {s} TL'ye satılıyor. Kâr, satış fiyatının yüzde kaçıdır?",
                  "kârın satış fiyatına oranı (yüzde)", f"x = ({s} - {m})/{s}*100", "x", (s - m) / s * 100, F((s - m) * 100, s))
    for (a, d, n) in [(5, 3, 20), (7, 4, 15), (-2, 5, 12)]:  # aritmetik dizi
        math_item("math", f"İlk terimi {a} ve ortak farkı {d} olan bir aritmetik dizinin {n}. terimi kaçtır?", f"{n}. terim",
                  f"x = {a} + ({n} - 1)*{d}", "x", a + (n - 1) * d, a + (n - 1) * d)
        math_item("math", f"İlk terimi {a} ve ortak farkı {d} olan bir aritmetik dizinin ilk {n} teriminin toplamı kaçtır?",
                  f"ilk {n} terimin toplamı", f"x = {n}*(2*{a} + ({n} - 1)*{d})/2", "x", n * (2 * a + (n - 1) * d) / 2,
                  n * (2 * a + (n - 1) * d) // 2)
    for n in (10, 12):  # kareler toplamı
        v = n * (n + 1) * (2 * n + 1) // 6
        math_item("math", f"1² + 2² + 3² + ... + {n}² toplamı kaçtır?", "toplam", f"x = {n}*({n} + 1)*(2*{n} + 1)/6", "x", v, v)
    for (b, c) in [(7, 10), (9, 20), (5, 6)]:  # kökler toplamı ve çarpımı
        math_item("math", f"x² − {b}x + {c} = 0 denkleminin kökleri toplamı kaçtır?", "kökler toplamı (−b/a)",
                  f"x = -(-{b})/1", "x", b, b)
        math_item("math", f"x² − {b}x + {c} = 0 denkleminin kökleri çarpımı kaçtır?", "kökler çarpımı (c/a)",
                  f"x = {c}/1", "x", c, c)
    for (v, tren, tunel) in [(72, 180, 300), (54, 120, 330), (90, 200, 550)]:  # tren, km/sa → m/sn
        t = F(tren + tunel) / (F(v * 1000, 3600))
        math_item("mathRates", f"{v} km/sa sabit hızla giden {tren} m uzunluğundaki bir tren, {tunel} m uzunluğundaki bir tüneli "
                  f"tamamen kaç saniyede geçer?", "geçiş süresi (saniye)", f"x = ({tren} + {tunel})/({v}*1000/3600)", "x",
                  float(t), t)
    for (ab, ac, bc) in [(6, 9, 10), (4, 6, 15), (8, 12, 25)]:  # açıortay teoremi
        bd = F(bc * ab, ab + ac)
        math_item("mathGeometry", f"ABC üçgeninde |AB| = {ab} cm, |AC| = {ac} cm ve |BC| = {bc} cm'dir. A açısının iç açıortayı "
                  f"BC kenarını D noktasında kesiyor. |BD| kaç cm'dir?", "|BD|", f"x/({bc} - x) = {ab}/{ac}", "x", float(bd), bd)
    for (a, b, c) in [(13, 14, 15), (5, 5, 6), (7, 15, 20)]:  # Heron
        s = (a + b + c) / 2
        area = math.sqrt(s * (s - a) * (s - b) * (s - c))
        assert area.is_integer()
        math_item("mathGeometry", f"Kenar uzunlukları {a} cm, {b} cm ve {c} cm olan üçgenin alanı kaç cm²'dir?", "alan",
                  f"x = sqrt({fmt(s)}*({fmt(s)} - {a})*({fmt(s)} - {b})*({fmt(s)} - {c}))", "x", area, int(area))
    for (r, d) in [(4, 3), (5, 2), (3, 3)]:  # kafes yolları
        v = math.comb(r + d, r)
        math_item("mathCounting", f"Bir ızgarada yalnızca sağa ve yukarı birer birim ilerleyerek {r} birim sağdaki ve {d} birim "
                  f"yukarıdaki noktaya kaç farklı yoldan gidilebilir?", "yol sayısı", f"x = C({r + d},{r})", "x", v, v)
    for n in (5, 6):  # blok: belirli iki kişi yan yana
        v = 2 * math.factorial(n - 1)
        math_item("mathCounting", f"{n} kişi düz bir sıraya dizilecektir. Belirli iki kişinin yan yana olduğu kaç farklı sıralama "
                  f"vardır?", "sıralama sayısı", f"x = 2*{n - 1}!", "x", v, v)
        w = math.factorial(n) // 2
        math_item("mathCounting", f"{n} kişi düz bir sıraya dizilecektir. Ali'nin Banu'dan önce olduğu kaç farklı sıralama "
                  f"vardır?", "sıralama sayısı", f"x = {n}!/2", "x", w, w)


def gen_logic_rules(count: int = 16) -> None:
    """Yan yana, yan yana değil, aralarında k kişi ve "ise" koşullu bilgileri."""
    people_sets = [["Arda", "Berk", "Ceren", "Duru", "Ege"], ["Figen", "Gaye", "Hakan", "İpek", "Kemal"]]
    made = tries = 0
    while made < count and tries < 40000:
        tries += 1
        names = random.choice(people_sets)[: random.choice([4, 5])]
        n = len(names)
        perm = list(range(1, n + 1))
        random.shuffle(perm)
        pos = dict(zip(names, perm))
        pool = []
        for a in names:
            pool.append(("kesin", a, None, None))
            pool.append(("degil", a, None, random.choice([k for k in range(1, n + 1) if k != pos[a]])))
            for b in names:
                if a < b:
                    pool.append(("yan", a, b, None))
                    pool.append(("yan_degil", a, b, None))
                    pool.append(("arada", a, b, abs(pos[a] - pos[b]) - 1))
                if a != b:
                    pool.append(("hemen_sag", a, b, None))
                    i = random.randint(1, n)
                    pool.append(("ise", a, b, (i, pos[b] if pos[a] == i else random.choice([k for k in range(1, n + 1) if k != i]))))
        random.shuffle(pool)

        def holds(c, p):
            kind, a, b, v = c
            return {
                "kesin": lambda: p[a] == pos[a],
                "degil": lambda: p[a] != v,
                "yan": lambda: abs(p[a] - p[b]) == 1,
                "yan_degil": lambda: abs(p[a] - p[b]) >= 2,
                "arada": lambda: abs(p[a] - p[b]) == v + 1,
                "hemen_sag": lambda: p[a] == p[b] + 1,
                "ise": lambda: p[a] != v[0] or p[b] == v[1],
            }[kind]()

        cons, sols = [], []
        for c in pool:
            if not holds(c, pos) or (c[0] == "kesin" and random.random() < 0.8) or (c[0] == "arada" and c[3] < 1):
                continue
            cons.append(c)
            sols = [dict(zip(names, pp)) for pp in itertools.permutations(range(1, n + 1))
                    if all(holds(k, dict(zip(names, pp))) for k in cons)]
            if len(sols) == 1:
                break
        kinds = {c[0] for c in cons}
        if len(sols) != 1 or not 3 <= len(cons) <= 5 or not kinds & {"yan", "yan_degil", "arada", "ise"}:
            continue
        texts, dsl = [], []
        for kind, a, b, v in cons:
            if kind == "kesin":
                texts.append(f"- {a} soldan {pos[a]}. sıradadır."); dsl.append(f"{a} = {pos[a]}")
            elif kind == "degil":
                texts.append(f"- {a} soldan {v}. sırada değildir."); dsl.append(f"{a} != {v}")
            elif kind == "yan":
                texts.append(f"- {a} ile {b} yan yanadır."); dsl.append(f"|{a} - {b}| = 1")
            elif kind == "yan_degil":
                texts.append(f"- {a} ile {b} yan yana değildir."); dsl.append(f"|{a} - {b}| >= 2")
            elif kind == "arada":
                texts.append(f"- {a} ile {b} arasında tam {v} kişi vardır."); dsl.append(f"|{a} - {b}| = {v + 1}")
            elif kind == "hemen_sag":
                texts.append(f"- {a}, {gen(b)} hemen sağındadır."); dsl.append(f"{a} = {b} + 1")
            else:
                texts.append(f"- {a} soldan {v[0]}. sıradaysa {b} soldan {v[1]}. sıradadır.")
                dsl.append(f"{a} = {v[0]} ise {b} = {v[1]}")
        ask = random.choice(names)
        soru = (f"{', '.join(names[:-1])} ve {names[-1]} soldan sağa {n} sandalyeye birer kişi olacak biçimde oturmuştur.\n"
                + "\n".join(texts) + f"\nBuna göre {ask} soldan kaçıncı sırada oturmaktadır?")
        tablo = ", ".join(f"{k} {a}" for k, a in sorted((v, a) for a, v in pos.items()))
        cozum = (f"KİŞİLER: {', '.join(names)}\nDEĞERLER: 1-{n}\n" + "\n".join(f"KOŞUL: {d}" for d in dsl)
                 + f"\nSORU: {ask}\n(Program bütün yerleşimleri dener; tek yerleşim: {tablo}. Cevap: {pos[ask]}.)")
        items.append({"tur": "logic", "soru": soru, "cozum": cozum})
        made += 1


def gen_matching(count: int = 12) -> None:
    groups = [(["Ayla", "Barış", "Cem", "Dilek"], ["elma", "armut", "kiraz", "üzüm"], "meyveyi en çok sevmektedir"),
              (["Kaan", "Leyla", "Mert", "Nil"], ["Ankara", "İzmir", "Bursa", "Adana"], "şehirde yaşamaktadır"),
              (["Orhan", "Pınar", "Rana", "Sinan"], ["piyano", "keman", "gitar", "flüt"], "çalgıyı çalmaktadır")]
    made = tries = 0
    while made < count and tries < 5000:
        tries += 1
        people, things, verb = random.choice(groups)
        sol = dict(zip(people, random.sample(things, 4)))
        cons = []
        pool = []
        for p in people:
            pool.append(("eq", p, sol[p]))
            pool.append(("ne", p, random.choice([t for t in things if t != sol[p]])))
            other = random.choice([t for t in things if t != sol[p]])
            pool.append(("or", p, (sol[p], other) if random.random() < 0.5 else (other, sol[p])))
        random.shuffle(pool)
        sols = None
        for c in pool:
            if c[0] == "eq" and random.random() < 0.7:
                continue
            cons.append(c)
            sols = [dict(zip(people, perm)) for perm in itertools.permutations(things)
                    if all((perm[people.index(p)] == v) if k == "eq" else (perm[people.index(p)] != v) if k == "ne"
                           else (perm[people.index(p)] in v) for k, p, v in cons)]
            if len(sols) == 1:
                break
        if not sols or len(sols) != 1 or len(cons) < 3 or len(cons) > 5:
            continue
        asked = random.choice(people)
        text = []
        dsl = []
        for k, p, v in cons:
            if k == "eq":
                text.append(f"- {p}, {v} ile ilgilidir.")
                dsl.append(f"KOŞUL: {p} = {v}")
            elif k == "ne":
                text.append(f"- {p}, {v} ile ilgili değildir.")
                dsl.append(f"KOŞUL: {p} != {v}")
            else:
                text.append(f"- {p}, {v[0]} ya da {v[1]} ile ilgilidir.")
                dsl.append(f"KOŞUL: {p} = {v[0]} veya {p} = {v[1]}")
        soru = (f"{', '.join(people[:-1])} ve {people[-1]} adlı dört kişiden her biri {', '.join(things)} seçeneklerinden "
                f"farklı birine göre eşleşmiştir ({verb}).\n" + "\n".join(text) + f"\nBuna göre {asked} hangisiyle eşleşmiştir?")
        cozum = (f"KİŞİLER: {', '.join(people)}\nDEĞERLER: {', '.join(things)}\n" + "\n".join(dsl) + f"\nSORU: {asked}\n"
                 f"(Program bütün eşleşmeleri dener; tek eşleşme: " + ", ".join(f"{p} {sol[p]}" for p in people) +
                 f". Cevap: {sol[asked]}.)")
        items.append({"tur": "logic", "soru": soru, "cozum": cozum})
        made += 1


# ------------------------------------------------------------ İngilizce ve Türkçe (elle yazılmış)
def q(text: str, opts: list[str]) -> str:
    return text.strip() + "\n" + "\n".join(f"{'ABCDE'[i]}) {o}" for i, o in enumerate(opts))


def add(tur: str, text: str, opts: list[str], cozum: str) -> None:
    items.append({"tur": tur, "soru": q(text, opts), "cozum": cozum.strip()})


def english_and_turkish() -> None:
    V = "enVocabulary"
    add(V, "Despite repeated warnings from experts, the government was slow to ---- the risks posed by rising sea levels.",
        ["acknowledge", "conceal", "exaggerate", "postpone", "inherit"],
        "Thinking: \"Despite repeated warnings\" = contrast: the warnings were clear but the government was slow to accept them. "
        "acknowledge = accept that something is true: fits. conceal = hide, exaggerate = overstate: not the contrast. Answer: A) acknowledge")
    add(V, "The professor's lectures were so ---- that even the most complex theories seemed easy to understand.",
        ["lucid", "tedious", "obscure", "redundant", "hostile"],
        "Thinking: \"so ... that even complex theories seemed easy\" = result: the lectures were very clear. lucid = clear and easy "
        "to understand: fits. obscure = unclear, tedious = boring: opposite. Answer: A) lucid")
    add(V, "Many species that were once ---- in the region have now become rare because of habitat loss.",
        ["abundant", "extinct", "scarce", "fragile", "dormant"],
        "Thinking: \"once ... have now become rare\" = contrast between past and present, so in the past they were common. "
        "abundant = existing in large numbers: fits. scarce = rare: no contrast. extinct cannot become rare. Answer: A) abundant")
    add(V, "The company had to ---- its expansion plans when sales fell sharply during the economic crisis.",
        ["shelve", "accelerate", "announce", "finance", "publicise"],
        "Thinking: sales fell sharply = bad situation, so the plans were stopped or delayed. shelve = postpone, put aside: fits. "
        "accelerate = speed up: illogical in a crisis. Answer: A) shelve")
    add(V, "Researchers were unable to ---- the cause of the disease, so the treatment focused only on its symptoms.",
        ["pinpoint", "spread", "overlook", "postpone", "celebrate"],
        "Thinking: \"so the treatment focused only on its symptoms\" = result: they could not find the exact cause. pinpoint = "
        "identify exactly: fits. overlook = fail to notice (not \"unable to\"). Answer: A) pinpoint")
    add(V, "The witness's account was ---- with the evidence found at the scene, so the police believed her.",
        ["consistent", "incompatible", "irrelevant", "contradictory", "unfamiliar"],
        "Thinking: \"so the police believed her\" = result: her account matched the evidence. consistent with = in agreement with: "
        "fits. incompatible / contradictory = not matching: the police would not believe her. Answer: A) consistent")
    add(V, "Because the instructions were extremely ----, most participants misunderstood what they were supposed to do.",
        ["ambiguous", "precise", "concise", "explicit", "thorough"],
        "Thinking: \"Because\" = cause: the instructions caused misunderstanding, so they were unclear. ambiguous = having more than "
        "one possible meaning: fits. precise, explicit = clear: opposite. Answer: A) ambiguous")
    add(V, "The new law is intended to ---- discrimination in the workplace by making unfair dismissals easier to challenge.",
        ["curb", "promote", "justify", "conceal", "ignore"],
        "Thinking: a law that makes unfair dismissals easier to challenge reduces discrimination. curb = restrict, limit: fits. "
        "promote / justify = support: opposite aim. Answer: A) curb")
    add(V, "Unless we ---- our consumption of fossil fuels, the effects of climate change will become even more severe.",
        ["cut down on", "run out of", "look forward to", "put up with", "come up with"],
        "Thinking: \"Unless\" = if not: if we do not reduce fossil fuels, effects get worse. cut down on = reduce: fits. "
        "run out of = have no more left: not something we choose. put up with = tolerate. Answer: A) cut down on")
    add(V, "The two reports reached ---- different conclusions, even though they were based on the same data.",
        ["strikingly", "barely", "hardly", "equally", "rarely"],
        "Thinking: \"even though they were based on the same data\" = contrast: the conclusions were very different. strikingly = "
        "noticeably, remarkably: fits. barely / hardly = almost not: opposite. Answer: A) strikingly")

    G = "enGrammar"
    add(G, "By the time the new hospital opens next year, the city ---- over 200 million dollars on the project.",
        ["will have spent", "has spent", "had spent", "spent", "is spending"],
        "Thinking: \"By the time\" + present simple about the future (opens next year) = completed before a future moment: future "
        "perfect. will have spent: fits. had spent = before a past moment: wrong time. Answer: A) will have spent")
    add(G, "If the researchers ---- the samples more carefully, they would not have contaminated them.",
        ["had handled", "handled", "have handled", "would handle", "handle"],
        "Thinking: main clause \"would not have contaminated\" = third conditional (unreal past), so the if clause needs past perfect. "
        "had handled: fits. handled = type 2 (present). Answer: A) had handled")
    add(G, "The bridge ---- since early morning, so drivers are being advised to use alternative routes.",
        ["has been closed", "was closing", "had closed", "closes", "will be closed"],
        "Thinking: \"since early morning\" + present situation (are being advised) = present perfect; a bridge is closed by "
        "someone = passive. has been closed: fits. had closed: past perfect and active. Answer: A) has been closed")
    add(G, "The missing documents ---- by mistake, as nobody remembers seeing them after the cleaners left.",
        ["must have been thrown away", "should throw away", "can throw away", "would have thrown away", "had to throw away"],
        "Thinking: a confident guess about the past from evidence = must have + V3; documents are thrown away by someone = passive. "
        "must have been thrown away: fits. should throw away = advice: wrong meaning. Answer: A) must have been thrown away")
    add(G, "No sooner ---- the stage than the audience began to applaud.",
        ["had the singer stepped onto", "the singer had stepped onto", "did the singer step onto", "the singer stepped onto",
         "has the singer stepped onto"],
        "Thinking: \"No sooner\" at the start needs inversion and past perfect: No sooner had + subject + V3 ... than. "
        "had the singer stepped onto: fits. Without inversion the sentence is wrong. Answer: A) had the singer stepped onto")
    add(G, "The scientist ---- discovery changed our understanding of genetics was awarded the Nobel Prize.",
        ["whose", "which", "who", "whom", "where"],
        "Thinking: the blank connects \"the scientist\" and \"discovery\": the discovery belongs to the scientist = possession. "
        "whose: fits. who would need a verb right after it. Answer: A) whose")
    add(G, "Many people avoid ---- important decisions when they are tired or under stress.",
        ["making", "to make", "make", "to have made", "made"],
        "Thinking: \"avoid\" is followed by V-ing. making: fits. to make: infinitive is not used after avoid. Answer: A) making")
    add(G, "The new safety rules apply ---- all employees, regardless ---- their position in the company.",
        ["to / of", "for / to", "on / from", "with / at", "in / for"],
        "Thinking: \"apply to\" = be relevant for; \"regardless of\" is a fixed phrase. Both blanks must be right: to / of: fits. "
        "Answer: A) to / of")
    add(G, "The more time students spend reading, ---- their vocabulary becomes.",
        ["the richer", "richer", "the richest", "more rich", "as rich"],
        "Thinking: \"The more ..., the + comparative ...\" structure. the richer: fits. Answer: A) the richer")
    add(G, "Hardly ---- the experiment when the power went off.",
        ["had they started", "they had started", "did they start", "they started", "have they started"],
        "Thinking: \"Hardly\" at the start = inversion with past perfect: Hardly had + subject + V3 ... when. had they started: "
        "fits. Answer: A) had they started")

    C = "enConnector"
    add(C, "---- the high cost of living, the number of people moving to the capital continues to rise.",
        ["In spite of", "Although", "Because of", "Since", "Unless"],
        "Thinking: high cost should stop people, but the number rises = contrast. A noun phrase follows (the high cost of living), so "
        "we need a preposition: In spite of: fits. Although needs a clause. Because of = cause: wrong relation. Answer: A) In spite of")
    add(C, "The experiment was repeated several times ---- the results could be confirmed.",
        ["so that", "even though", "unless", "whereas", "as if"],
        "Thinking: the second part is the purpose of repeating the experiment. so that + clause = purpose: fits. even though = "
        "contrast. Answer: A) so that")
    add(C, "Some birds migrate thousands of kilometres every year; ----, others spend their whole lives in the same area.",
        ["by contrast", "therefore", "for instance", "moreover", "as a result"],
        "Thinking: birds that migrate vs birds that stay = opposite situations: contrast. After \";\" with a comma we need a sentence "
        "adverb: by contrast: fits. therefore = result. Answer: A) by contrast")
    add(C, "The museum was closed for several months ---- the damage caused by the flood.",
        ["owing to", "although", "in order to", "despite", "so that"],
        "Thinking: the flood damage is the reason for closing = cause, followed by a noun phrase: owing to (= because of): fits. "
        "despite = contrast. Answer: A) owing to")
    add(C, "You will not be allowed to take the exam ---- you bring a valid identity card.",
        ["unless", "because", "so that", "whereas", "once"],
        "Thinking: bringing an ID is the condition: if you do not bring it, you cannot take the exam. unless = if not: fits. "
        "Answer: A) unless")
    add(C, "The new medicine is very effective; ----, it has several serious side effects.",
        ["nevertheless", "therefore", "for example", "similarly", "in other words"],
        "Thinking: effective (positive) vs serious side effects (negative) = contrast; sentence adverb after \";\": nevertheless: fits. "
        "Answer: A) nevertheless")

    SC = "enSentenceCompletion"
    add(SC, "Although the city has invested heavily in public transport, ----.",
        ["traffic congestion remains a serious problem", "more people now travel by bus and metro",
         "public transport has become cheaper and faster", "the city's population is growing quickly",
         "investment in transport is very important"],
        "Thinking: \"Although\" = contrast: heavy investment should solve transport problems, so the main clause must say the problem "
        "continues. \"traffic congestion remains a serious problem\": fits. \"more people travel by bus\" is an expected result, no "
        "contrast. Answer: A) traffic congestion remains a serious problem")
    add(SC, "----, the team would have won the championship.",
        ["If their best player had not been injured", "Because their best player is very talented",
         "Unless their coach changes the tactics", "When the season starts next month", "Since they lost the last game"],
        "Thinking: the main clause \"would have won\" is third conditional, so the missing part is \"If + had + V3\". \"If their best "
        "player had not been injured\": fits. The others have the wrong tense or no condition. Answer: A)")
    add(SC, "Scientists now believe that the dinosaurs died out ----.",
        ["after a huge asteroid struck the Earth", "which are found in many museums", "so that the climate becomes warmer",
         "unless new fossils are discovered", "whether they were warm-blooded"],
        "Thinking: the sentence needs a time or reason clause explaining the extinction in the past. \"after a huge asteroid struck "
        "the Earth\": past and logical. \"which are found in museums\" has no noun to refer to. Answer: A)")
    add(SC, "The more carefully you plan your budget, ----.",
        ["the less likely you are to run out of money", "you spent too much money last month",
         "the bank will close your account", "money is not important at all", "unless you have a credit card"],
        "Thinking: \"The more ...\" needs \"the + comparative ...\" in the second part. \"the less likely you are to run out of money\": "
        "right structure and logical. Answer: A)")

    T = "enTranslation"
    add(T, "Even if the weather improves, the outdoor concert is unlikely to take place as planned.\nBu cümlenin Türkçe karşılığı aşağıdakilerden hangisidir?",
        ["Hava düzelse bile açık hava konserinin planlandığı gibi yapılması pek olası değil.",
         "Hava düzeldiği için açık hava konseri planlandığı gibi yapılacak.",
         "Hava düzelmezse açık hava konseri kesinlikle iptal edilecek.",
         "Açık hava konseri, hava düzelene kadar ertelenmiştir.",
         "Hava ne kadar düzelirse açık hava konseri o kadar kalabalık olur."],
        "Thinking: even if = \"-se bile\"; unlikely to = \"pek olası değil\"; as planned = \"planlandığı gibi\". Option A keeps all "
        "three parts. B turns it into cause, C changes the condition and certainty. Answer: A)")
    add(T, "Bu yöntemin etkili olup olmadığını anlamak için daha fazla araştırma yapılması gerekmektedir.\nBu cümlenin İngilizce karşılığı aşağıdakilerden hangisidir?",
        ["More research needs to be done to understand whether this method is effective.",
         "This method is effective, so no more research needs to be done.",
         "More research has shown that this method is not effective.",
         "Researchers have understood why this method is more effective.",
         "This method will be effective only if more research is done."],
        "Thinking: \"olup olmadığını\" = whether; \"yapılması gerekmektedir\" = needs to be done (passive necessity); \"anlamak için\" = "
        "to understand. A keeps all parts. B and C state a conclusion that the original does not. Answer: A)")
    add(T, "It was not until the invention of the printing press that books became widely available.\nWhich of the following is the closest in meaning to the sentence above?",
        ["Books became widely available only after the printing press was invented.",
         "Books were widely available before the printing press was invented.",
         "The printing press made books less available than before.",
         "Books were invented at the same time as the printing press.",
         "The printing press was not used to produce books."],
        "Thinking: \"It was not until X that Y\" = Y happened only after X. A says the same. B reverses the time order. Answer: A)")
    add(T, "Not only does regular exercise improve physical health, but it also reduces stress.\nBu cümlenin Türkçe karşılığı aşağıdakilerden hangisidir?",
        ["Düzenli egzersiz yalnızca beden sağlığını iyileştirmekle kalmaz, aynı zamanda stresi de azaltır.",
         "Düzenli egzersiz beden sağlığını iyileştirmez ama stresi azaltır.",
         "Düzenli egzersiz stresi azalttığı için beden sağlığını iyileştirir.",
         "Stresi azaltmak için düzenli egzersizden başka yol yoktur.",
         "Düzenli egzersiz beden sağlığını iyileştirir ama stresi artırabilir."],
        "Thinking: \"Not only ... but also\" = \"yalnızca ... değil, aynı zamanda ... de\": both effects are positive and added. "
        "A keeps both. B adds a negation, C turns addition into cause. Answer: A)")

    PC = "enParagraphCompletion"
    add(PC, "Sleep plays a vital role in learning. ---- For this reason, students who stay up all night before an exam often "
            "perform worse than those who get a full night's sleep.\nWhich of the following best completes the paragraph?",
        ["During sleep, the brain strengthens the connections that store newly learned information.",
         "Some students prefer to study in groups rather than alone.",
         "Exams are usually held in the morning in most schools.",
         "Coffee is the most popular drink among university students.",
         "Many people have trouble falling asleep in noisy cities."],
        "Thinking: the missing sentence must explain WHY sleep helps learning, because the next sentence starts with \"For this "
        "reason\" and draws a conclusion about sleep and exams. Option A gives that reason. The others change the topic. Answer: A)")
    add(PC, "Electric scooters have become a popular way to travel short distances in cities. They are cheap, quick and easy to "
            "use. ---- As a result, several cities have introduced strict rules on where they can be ridden and parked.\nWhich of the following best completes the paragraph?",
        ["However, they have also caused many accidents and blocked pavements.",
         "Electric cars are becoming cheaper every year.",
         "Many people enjoy cycling at the weekend.",
         "The first scooters were produced in the early twentieth century.",
         "Scooters can be bought in most large shops."],
        "Thinking: the previous sentences are positive; the next sentence says cities introduced strict rules \"as a result\", so the "
        "missing sentence must give a problem. Option A (\"However ... accidents and blocked pavements\") connects both. Answer: A)")

    IR = "enIrrelevant"
    add(IR, "(I) Honeybees play a key role in agriculture by pollinating many food crops. (II) Without them, the production of fruits "
            "such as apples and almonds would fall dramatically. (III) Honey has been used as a medicine since ancient times. "
            "(IV) In recent years, however, bee populations have declined sharply in many countries. (V) Scientists warn that "
            "this decline could threaten global food security.\nWhich of the numbered sentences is irrelevant to the overall meaning of the passage?",
        ["I", "II", "III", "IV", "V"],
        "Thinking: the topic is bees' role in pollination and food production, and the threat of their decline. Sentence III is "
        "about honey as a medicine: same key word (honey/bees) but a different focus. Answer: C) III")

    D = "enDialogue"
    add(D, "Customer: I bought this jacket last week, but the zip broke after one day.\nShop assistant: ----\nCustomer: Yes, here it is.\n"
           "Shop assistant: Thank you. Would you like a refund or a replacement?\nWhich of the following best completes the dialogue?",
        ["I'm sorry to hear that. Do you have the receipt?", "Have you seen our new collection?",
         "We don't sell jackets in this shop.", "Our shop closes at six o'clock.", "Would you like to try it on?"],
        "Thinking: the customer answers \"Yes, here it is\", so the assistant must ask for something the customer can hand over: "
        "the receipt. Option A also responds politely to the complaint. Answer: A)")

    R_ = "enReading"
    add(R_, "Urban gardens are spreading in many cities around the world. Supporters say they provide fresh food, bring neighbours "
            "together and help cool the city in summer. Critics, however, point out that the soil in cities is often polluted "
            "and that the gardens produce only a small amount of food compared with farms.\nAccording to the passage, critics of "
            "urban gardens argue that ----.",
        ["the food they produce is limited and the soil may be unsafe", "they make cities hotter in summer",
         "they prevent neighbours from meeting each other", "they should replace all farms", "they are spreading too slowly"],
        "Thinking: the question asks about the critics; the passage says: polluted soil and only a small amount of food. Option A "
        "says the same. B and C are the opposite of what supporters say. Answer: A)")

    # ---------------- Türkçe sözel
    add("trMainIdea", "İnsanlar çoğu zaman başarıyı yetenekle açıklar. Oysa yapılan araştırmalar, uzun süre düzenli çalışan "
        "kişilerin yetenekli ama düzensiz çalışanlardan daha ileri gittiğini göstermektedir. Yetenek bir başlangıç avantajı "
        "sağlayabilir; ancak bu avantajı kalıcı kılan, sabır ve emektir.\nBu parçada asıl anlatılmak istenen aşağıdakilerden hangisidir?",
        ["Başarıda belirleyici olan, yetenekten çok düzenli ve sabırlı çalışmadır.", "Yetenekli insanlar her zaman başarılı olur.",
         "Araştırmalar yeteneğin önemini kanıtlamıştır.", "Düzenli çalışmak yetenekli insanlar için gereksizdir.",
         "Başarı yalnızca şansa bağlıdır."],
        "Düşünme: Konu başarının kaynağı. Yazarın yargısı \"Oysa\" ve \"ancak\" sözcüklerinden sonra geliyor: kalıcı başarıyı "
        "sabır ve emek sağlar. A bu yargıyı karşılıyor; B ve C parçaya ters, E parçada yok. Cevap: A)")
    add("trMainIdea", "Bir kentin kimliği yalnızca büyük yapılarından oluşmaz. Dar sokakları, mahalle kahveleri, pazar yerleri ve "
        "orada yaşayanların gündelik alışkanlıkları da o kimliğin parçasıdır. Bu yüzden kentleri yenilerken yalnızca yapıları değil, "
        "bu yaşam biçimini de korumak gerekir.\nBu parçada vurgulanmak istenen aşağıdakilerden hangisidir?",
        ["Kent yenilenirken o kentin gündelik yaşam biçimi de korunmalıdır.", "Büyük yapılar kentin tek kimliğidir.",
         "Mahalle kahveleri kentlerde azalmaktadır.", "Pazar yerleri kentlerin en önemli yapılarıdır.",
         "Eski yapılar yıkılıp yerine yenileri yapılmalıdır."],
        "Düşünme: Yargı son cümlede, \"Bu yüzden\"den sonra: kenti yenilerken yaşam biçimi de korunmalı. A bunu söylüyor; "
        "C ve D ayrıntı ya da parçada olmayan bilgi. Cevap: A)")
    add("trInference", "Arılar, çiçeklerin rengini ve kokusunu birlikte kullanarak besin bulur. Deneylerde kokusu olmayan yapay "
        "çiçeklere daha az arı gelmiş, ancak renkleri parlak olan yapay çiçekler kokusuzlara göre daha çok ilgi görmüştür.\n"
        "Bu parçadan aşağıdakilerden hangisi çıkarılamaz?",
        ["Arılar en çok kırmızı renkli çiçekleri tercih eder.", "Arılar besin ararken kokudan yararlanır.",
         "Renk, arıların çiçek seçiminde etkilidir.", "Arılar yapay çiçeklere de gelebilmektedir.",
         "Arılar besin bulurken birden fazla ipucu kullanır."],
        "Düşünme: Her seçeneği parçayla karşılaştır. B, C, D, E parçada açıkça var. \"En çok kırmızı\" ise parçada hiç geçmiyor: "
        "dayanağı olmayan yargı çıkarılamaz. Cevap: A)")
    add("trInference", "Eskiden yalnızca uzmanların kullandığı haritalama programları artık herkesin telefonunda. Bu programlar "
        "sayesinde insanlar hiç bilmedikleri bir kentte bile yollarını kolayca bulabiliyor. Ne var ki bazı araştırmacılar, bu "
        "kolaylığın insanların yön bulma becerisini zayıflattığını düşünüyor.\nBu parçadan aşağıdakilerden hangisi çıkarılabilir?",
        ["Teknolojinin sağladığı kolaylık, bazı becerilerin zayıflamasına yol açabilir.",
         "Haritalama programları yalnızca uzmanlar tarafından kullanılır.", "İnsanlar artık hiç kaybolmamaktadır.",
         "Araştırmacıların tümü haritalama programlarını yararlı bulur.", "Telefonlar kentlerde daha çok kullanılır."],
        "Düşünme: B parçaya ters (eskiden öyleydi), C abartılı (\"hiç\"), D parçayla çelişiyor (\"bazı araştırmacılar\" tersini "
        "düşünüyor), E parçada yok. A, son cümleden doğrudan çıkıyor. Cevap: A)")
    add("trWordMeaning", "“Yeni müdür, ilk günden herkesin gözünü açtı.” cümlesinde “gözünü açmak” sözüyle anlatılmak istenen "
        "aşağıdakilerden hangisidir?",
        ["dikkatli ve uyanık olmalarını sağlamak", "uykudan uyandırmak", "göz muayenesi yaptırmak", "yorgun düşürmek",
         "işten çıkarmak"],
        "Düşünme: Müdür insanları gerçekten uyandırmıyor; deyim mecaz anlamda kullanılmış: uyarmak, dikkatli olmalarını sağlamak. "
        "B sözcüğün gerçek anlamı, ele. Cevap: A)")
    add("trWordMeaning", "“Bu konuda söylediklerin, işin özünü kavradığını gösteriyor.” cümlesindeki “özünü kavramak” sözüyle "
        "anlatılmak istenen aşağıdakilerden hangisidir?",
        ["en temel ve önemli noktasını anlamak", "ayrıntılarını ezberlemek", "kısa sürede bitirmek", "başkalarına anlatmak",
         "yanlışlarını bulmak"],
        "Düşünme: \"Öz\" burada bir şeyin en temel, asıl kısmıdır; \"kavramak\" anlamaktır. Anlamı kendi sözümüzle söylersek: "
        "asıl önemli noktayı anlamak. Cevap: A)")
    add("trCompletion", "Bitkiler de çevrelerindeki tehlikelere tepki verebilir. ---- Örneğin bazı domates bitkileri, böcek "
        "saldırısına uğradıklarında havaya özel kimyasallar salarak çevredeki bitkileri uyarır.\nBu parçada boş bırakılan yere "
        "aşağıdakilerden hangisi getirilmelidir?",
        ["Hatta bazı bitkiler birbirleriyle bir tür iletişim kurar.", "Domates en çok yetiştirilen sebzelerden biridir.",
         "Böcekler tarım için her zaman zararlıdır.", "Bitkiler güneş ışığı olmadan yaşayamaz.",
         "Bitkilerin kökleri toprağı sıkı tutar."],
        "Düşünme: Boşluktan sonra \"Örneğin\" ile bitkilerin birbirini uyarması anlatılıyor; demek ki boşlukta bu örneğin genel "
        "yargısı olmalı: bitkiler birbirleriyle iletişim kurar. A öncekini sürdürüp sonrakine zemin hazırlıyor. Cevap: A)")
    add("trFlow", "(I) Düzenli kitap okuyan çocukların kelime dağarcığı daha hızlı gelişir. (II) Okudukları hikâyeler, onların "
        "hayal gücünü de besler. (III) Kâğıt, ilk olarak Çin'de üretilmiştir. (IV) Ayrıca kitap okumak, çocukların dikkat süresini "
        "uzatır. (V) Bu nedenle ailelerin çocuklarına okuma alışkanlığı kazandırması önemlidir.\nBu parçada numaralanmış "
        "cümlelerden hangisi düşüncenin akışını bozmaktadır?",
        ["I", "II", "III", "IV", "V"],
        "Düşünme: Konu kitap okumanın çocuklara yararları. III. cümle kâğıdın tarihini anlatıyor; kitapla ilgili olsa da "
        "yararlardan söz etmiyor ve akışı bozuyor. Cevap: C) III")


# ------------------------------------------------------------ deneme setleriyle örtüşenleri ele
def stems(s: str) -> set[str]:
    words = re.findall(r"[a-zA-ZçğıöşüÇĞİÖŞÜâîû]+", s.lower())
    return {w[:5] for w in words if len(w) > 2}


def main() -> None:
    gen_math()
    gen_percent()
    gen_rates()
    gen_counting()
    gen_number()
    gen_operation()
    gen_geometry()
    gen_logic()
    gen_matching()
    english_and_turkish()
    gen_formulas()
    gen_logic_rules()
    tests = []
    for f in sorted((ROOT / "deneme").glob("sinav*/sorular.jsonl")):
        for line in f.read_text(encoding="utf-8").splitlines():
            if line.strip():
                tests.append(stems(json.loads(line)["soru"].split("\nA)")[0]))
    seen, kept, near = set(), [], 0
    for it in items:
        key = it["soru"]
        if key in seen:
            continue
        seen.add(key)
        s = stems(it["soru"].split("\nA)")[0])
        if max((len(s & t) / len(s | t) for t in tests if s | t), default=0) >= 0.45:
            near += 1
        kept.append(it)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with OUT.open("w", encoding="utf-8") as fh:
        for it in kept:
            fh.write(json.dumps(it, ensure_ascii=False) + "\n")
    from collections import Counter
    print(f"{len(kept)} örnek → {OUT}; {near} tanesi deneme sorularına çok benziyor (ölçümde atlanır)")
    print(Counter(it["tur"] for it in kept))


if __name__ == "__main__":
    sys.exit(main())
