# -*- coding: utf-8 -*-
"""Derlemeden önce uygulamayı seçilen sürüme ayarlar: ad, uygulama kimliği, simge, iPhone kestirme dönüş adresi.

Kullanım: python3 tools/surum_yamala.py tam|sinav|egitim [android|ios]
Aynı projede art arda çalıştırılabilir (her çağrı bir öncekinin ayarını değiştirir). Dart tarafı `--dart-define=SURUM=...` ile
derlenir (lib/core/edition.dart).

- tam   : "Eğitim Asistanım", com.ornek.egitim_asistani (eski sürümlerle aynı: üzerine kurulur, veriler korunur)
- sinav : telefonun ana ekranında "Sınav Modülü" (programın adı "Eğitim Asistanım (Sınav Modülü)"), kimlik sonuna .sinav,
          kestirme adresi egitimasistanimsinav://
- egitim: telefonun ana ekranında "Eğitim Modülü" (programın adı "Eğitim Asistanım (Eğitim Modülü)"), kimlik sonuna .egitim
"""
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Simgenin altındaki kısa ad (lib/core/edition.dart kShortName ile aynı)
NAMES = {"tam": "Eğitim Asistanım", "sinav": "Sınav Modülü", "egitim": "Eğitim Modülü"}
SCHEMES = {"tam": "egitimasistanim", "sinav": "egitimasistanimsinav", "egitim": "egitimasistanimegitim"}


def suffix(edition):
    return "" if edition == "tam" else "." + edition


def icons(edition):
    """Sürümün simge klasörü: tam -> tools/simge (açık kitap ve yıldız), sinav -> tools/simge_sinav (kalem),
    egitim -> tools/simge_egitim (yeşil zeminde açık kitap)."""
    return ROOT / "tools" / ("simge" if edition == "tam" else "simge_" + edition)


def android(edition):
    manifest = ROOT / "android/app/src/main/AndroidManifest.xml"
    xml = manifest.read_text(encoding="utf-8")
    xml = re.sub(r'android:label="[^"]*"', 'android:label="%s"' % NAMES[edition], xml, count=1)
    manifest.write_text(xml, encoding="utf-8")
    kts = ROOT / "android/app/build.gradle.kts"
    g = kts.read_text(encoding="utf-8")
    g = re.sub(r"^\s*applicationIdSuffix\s*=.*\n", "", g, flags=re.MULTILINE)
    if edition != "tam":
        m = re.search(r"defaultConfig\s*\{", g)
        if not m:
            sys.exit("build.gradle.kts içinde defaultConfig yok")
        end = g.find("\n", m.end())
        g = g[:end] + '\n        applicationIdSuffix = "%s"' % suffix(edition) + g[end:]
    kts.write_text(g, encoding="utf-8")
    src = icons(edition) / "android" / "res"
    if src.exists():
        shutil.copytree(src, ROOT / "android/app/src/main/res", dirs_exist_ok=True)
    print("Android: %s (%s), simge: %s" % (NAMES[edition], suffix(edition) or "asıl kimlik", src.parent.parent.name))


def ios(edition):
    plist_path = ROOT / "ios/Runner/Info.plist"
    plist = plist_path.read_text(encoding="utf-8")
    plist = re.sub(r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)", r"\g<1>%s\g<2>" % NAMES[edition], plist)
    plist = re.sub(r"(<key>CFBundleURLSchemes</key>\s*<array>\s*<string>)[^<]*(</string>)", r"\g<1>%s\g<2>" % SCHEMES[edition], plist)
    plist_path.write_text(plist, encoding="utf-8")
    pbx_path = ROOT / "ios/Runner.xcodeproj/project.pbxproj"
    pbx = pbx_path.read_text(encoding="utf-8")

    def fix(m):
        value = m.group(2)
        if value.endswith("RunnerTests"):
            return m.group(0)
        base = re.sub(r"\.(sinav|egitim)$", "", value)
        return m.group(1) + base + suffix(edition) + ";"

    pbx = re.sub(r"(PRODUCT_BUNDLE_IDENTIFIER = )([^;]+);", fix, pbx)
    pbx_path.write_text(pbx, encoding="utf-8")
    src = icons(edition) / "ios"
    dst = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    copied = 0
    if src.exists() and dst.exists():
        for target in dst.glob("*.png"):
            if (src / target.name).exists():
                shutil.copyfile(src / target.name, target)
                copied += 1
    print("iPhone: %s (%s, %s://), simge: %s (%d dosya)" % (NAMES[edition], suffix(edition) or "asıl kimlik", SCHEMES[edition],
                                                         src.parent.name, copied))


def main():
    edition = sys.argv[1] if len(sys.argv) > 1 else "tam"
    if edition not in NAMES:
        sys.exit("sürüm tam, sinav ya da egitim olmalı")
    which = sys.argv[2] if len(sys.argv) > 2 else "android"
    (android if which == "android" else ios)(edition)


if __name__ == "__main__":
    main()
