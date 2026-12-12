#!/usr/bin/env python3
"""Eğitim parçalarının özeti (iş akışı raporu için): python3 parca_ozeti.py tur1"""
import glob
import json
import sys

rows = sorted((json.load(open(f, encoding="utf-8")) for f in glob.glob(f"{sys.argv[1]}/*.json")), key=lambda r: r["parca"])
for r in rows:
    first = r["adimlar"][0]["kayip"] if r["adimlar"] else "-"
    last = sum(x["kayip"] for x in r["adimlar"][-5:]) / max(1, len(r["adimlar"][-5:])) if r["adimlar"] else "-"
    speed = r["adimlar"][-1]["token_sn"] if r["adimlar"] else "-"
    print(f"- parça {r['parca']}: {r['soru']}/{r['toplam_soru']} soru, kayıp {first} → {last:.3f} (ort. {r['ortalama_kayip']}), "
          f"{speed} token/sn, {r['sure_dk']} dk")
if rows:
    print(f"- toplam: {sum(r['soru'] for r in rows)} soru, {sum(r['token'] for r in rows):,} token")
