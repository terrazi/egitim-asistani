#!/usr/bin/env python3
"""`flutter create --platforms ios` çıktısını bu uygulama için ayarlar.

- native/ios/AppDelegate.swift → ios/Runner/AppDelegate.swift
- Info.plist: mikrofon/kamera izin açıklamaları, görünen ad, Dosyalar
  uygulamasında görünme, UIScene yaşam döngüsü (yoksa eklenir)
- En düşük iOS sürümü 16.0 (Podfile ve Xcode projesi): ML Kit ve
  sherpa-onnx yeni iOS ister; iPhone 12 mini iOS 18+ çalıştırır.

Yalnızca derleme makinesinde (GitHub Actions, macOS) çalışır.
"""
from pathlib import Path
import re
import shutil
import sys

ROOT = Path(__file__).resolve().parent.parent
IOS = ROOT / "ios"
MIN_IOS = "16.0"

if not IOS.is_dir():
    sys.exit("ios/ klasörü yok: önce `flutter create --platforms ios .` çalıştır.")

# 1) AppDelegate
shutil.copyfile(ROOT / "native/ios/AppDelegate.swift", IOS / "Runner/AppDelegate.swift")
print("AppDelegate.swift kopyalandı")

# 2) Info.plist
plist_path = IOS / "Runner/Info.plist"
plist = plist_path.read_text(encoding="utf-8")
extra = (ROOT / "native/ios/Info.plist-ekleri.xml").read_text(encoding="utf-8")
extra = re.sub(r"<!--.*?-->", "", extra, flags=re.DOTALL).strip()

extra += """
<key>UIFileSharingEnabled</key>
<true/>
<key>LSSupportsOpeningDocumentsInPlace</key>
<true/>
"""

if "UIApplicationSceneManifest" not in plist:
    extra += """
<key>UIApplicationSceneManifest</key>
<dict>
  <key>UIApplicationSupportsMultipleScenes</key>
  <false/>
  <key>UISceneConfigurations</key>
  <dict>
    <key>UIWindowSceneSessionRoleApplication</key>
    <array>
      <dict>
        <key>UISceneClassName</key>
        <string>UIWindowScene</string>
        <key>UISceneDelegateClassName</key>
        <string>FlutterSceneDelegate</string>
        <key>UISceneConfigurationName</key>
        <string>flutter</string>
        <key>UISceneStoryboardFile</key>
        <string>Main</string>
      </dict>
    </array>
  </dict>
</dict>
"""
    print("UIScene yapılandırması eklendi")

# Aynı anahtar iki kez olmasın: şablonda varsa önce çıkar.
for key in re.findall(r"<key>([^<]+)</key>", extra):
    if key in ("UISceneConfigurations", "UIWindowSceneSessionRoleApplication", "UISceneClassName",
               "UISceneDelegateClassName", "UISceneConfigurationName", "UISceneStoryboardFile",
               "UIApplicationSupportsMultipleScenes", "NSAllowsLocalNetworking", "CFBundleURLName", "CFBundleURLSchemes"):
        continue  # iç içe anahtarlar
    plist = re.sub(
        rf"\s*<key>{re.escape(key)}</key>\s*(<true/>|<false/>|<string>[^<]*</string>)",
        "",
        plist,
        count=1,
    )

idx = plist.rfind("</dict>")
if idx < 0:
    sys.exit("Info.plist beklenen biçimde değil")
plist = plist[:idx] + extra + "\n" + plist[idx:]

# Ana ekranda görünen ad
plist = re.sub(
    r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)",
    r"\1Eğitim Asistanım\2",
    plist,
)
plist_path.write_text(plist, encoding="utf-8")
print("Info.plist ayarlandı")

# 3) Podfile: en düşük iOS sürümü
podfile = IOS / "Podfile"
if not podfile.exists():
    # Flutter Podfile'ı ilk derlemede üretir; platform satırı yorumlu kalırsa
    # CocoaPods sürümü Xcode projesinden (aşağıda 16.0) alır.
    print("Podfile henüz yok (derlemede üretilecek)")
    pod = None
else:
    pod = podfile.read_text(encoding="utf-8")
if pod is not None:
  pod, n = re.subn(r"^#?\s*platform :ios, '[\d.]+'", f"platform :ios, '{MIN_IOS}'", pod, flags=re.MULTILINE)
  if n == 0:
      pod = f"platform :ios, '{MIN_IOS}'\n" + pod
  # Bağımlılıkların hepsi aynı en düşük sürümle derlensin.
  if "IPHONEOS_DEPLOYMENT_TARGET" not in pod:
      pod = pod.replace(
          "flutter_additional_ios_build_settings(target)",
          "flutter_additional_ios_build_settings(target)\n"
          "    target.build_configurations.each do |config|\n"
          f"      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '{MIN_IOS}'\n"
          "    end",
      )
  podfile.write_text(pod, encoding="utf-8")
  print("Podfile ayarlandı")

# 4) Xcode projesi
pbx = IOS / "Runner.xcodeproj/project.pbxproj"
text = pbx.read_text(encoding="utf-8")
text = re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;", f"IPHONEOS_DEPLOYMENT_TARGET = {MIN_IOS};", text)
pbx.write_text(text, encoding="utf-8")
print(f"En düşük iOS sürümü: {MIN_IOS}")

# 5) Uygulama simgesi: tools/simge/ios altındaki hazır (opak, tam kare) dosyalar,
#    Flutter'ın ürettiği AppIcon kümesindeki aynı adlı dosyaların yerine konur.
icons_src = Path(__file__).resolve().parent / "simge" / "ios"
icons_dst = IOS / "Runner/Assets.xcassets/AppIcon.appiconset"
if icons_src.exists() and icons_dst.exists():
    replaced, missing = 0, []
    for target in sorted(icons_dst.glob("*.png")):
        source = icons_src / target.name
        if source.exists():
            shutil.copyfile(source, target)
            replaced += 1
        else:
            missing.append(target.name)
    print(f"Simge: {replaced} dosya değiştirildi" + (f"; karşılığı olmayan: {', '.join(missing)}" if missing else ""))
else:
    print("Simge: AppIcon kümesi ya da tools/simge/ios bulunamadı, varsayılan simge kalıyor")
