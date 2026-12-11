# -*- coding: utf-8 -*-
"""Yalnız Sınav ve yalnız Eğitim sürümlerinin simgeleri: tools/simge_kaynak/<sürüm>.svg -> tools/simge_<sürüm>/ (iPhone AppIcon
dosyaları, Android mipmap ve uyarlanır simge) ve Windows için sk/data/simge_<sürüm>.ico/.png. Tam sürümün simgesi tools/simge/.

Kullanım: python3 tools/simge_uret.py [Windows klasörü]   (rsvg-convert ve Pillow gerekir)"""
import glob
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BG = {"sinav": "#5E0E16", "egitim": "#053A2D"}      # uyarlanır simgenin zemini (çizimin koyu ucu)
DENS = {"mdpi": (48, 108), "hdpi": (72, 162), "xhdpi": (96, 216), "xxhdpi": (144, 324), "xxxhdpi": (192, 432)}


def rounded(im, size, share=0.2237):
    t = im.resize((size, size), Image.LANCZOS).convert("RGBA")
    m = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size * 4 - 1, size * 4 - 1), int(size * 4 * share), fill=255)
    t.putalpha(m.resize((size, size), Image.LANCZOS))
    return t


def main():
    win = sys.argv[1] if len(sys.argv) > 1 else None
    ios_names = [os.path.basename(p) for p in glob.glob(os.path.join(ROOT, "tools/simge/ios/*.png"))]
    for ed, bg in BG.items():
        png = os.path.join(tempfile.mkdtemp(), ed + ".png")
        subprocess.run(["rsvg-convert", "-w", "1024", "-h", "1024", os.path.join(ROOT, "tools/simge_kaynak", ed + ".svg"), "-o", png], check=True)
        art = Image.open(png).convert("RGB")
        base = os.path.join(ROOT, "tools", "simge_" + ed)
        shutil.rmtree(base, ignore_errors=True)
        os.makedirs(os.path.join(base, "ios"))
        for n in ios_names:
            size = Image.open(os.path.join(ROOT, "tools/simge/ios", n)).size
            art.resize(size, Image.LANCZOS).save(os.path.join(base, "ios", n))
        res = os.path.join(base, "android", "res")
        for d, (legacy, fg) in DENS.items():
            os.makedirs(os.path.join(res, "mipmap-" + d))
            rounded(art, legacy).save(os.path.join(res, "mipmap-" + d, "ic_launcher.png"))
            canvas = Image.new("RGBA", (fg, fg), bg)
            inner = int(fg * 0.72)
            canvas.alpha_composite(rounded(art, inner), ((fg - inner) // 2, (fg - inner) // 2))
            canvas.convert("RGB").save(os.path.join(res, "mipmap-" + d, "ic_launcher_foreground.png"))
        os.makedirs(os.path.join(res, "mipmap-anydpi-v26"))
        os.makedirs(os.path.join(res, "values"))
        shutil.copy(os.path.join(ROOT, "tools/simge/android/res/mipmap-anydpi-v26/ic_launcher.xml"), os.path.join(res, "mipmap-anydpi-v26"))
        with open(os.path.join(res, "values", "ic_launcher_background.xml"), "w", encoding="utf-8") as f:
            f.write('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">%s</color>\n</resources>\n' % bg)
        if win:
            data = os.path.join(win, "sk", "data")
            rounded(art, 256).save(os.path.join(data, "simge_%s.png" % ed))
            rounded(art, 256).save(os.path.join(data, "simge_%s.ico" % ed),
                                   sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
        print("simge: %s hazır" % ed)


if __name__ == "__main__":
    main()
