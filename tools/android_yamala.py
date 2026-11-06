#!/usr/bin/env python3
"""`flutter create` ile üretilen Android projesini bu uygulamaya göre ayarlar.

Yaptıkları:
  * MainActivity.kt'yi android_ekleri/ klasöründen yerine koyar.
  * AndroidManifest.xml: izinler, uygulama adı, yerel ağ kamerası için HTTP izni.
  * app/build.gradle.kts: minSdk 26, yalnızca arm64 (APK küçülür),
    yinelenen .so dosyaları, küçültme (R8) ve lint kapalı (eklenti uyumu için).

Proje kök klasöründe çalıştır:  python3 tools/android_yamala.py
"""
from __future__ import annotations

import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ANDROID = ROOT / "android"
PACKAGE_PATH = Path("com/ornek/egitim_asistani")


def fail(msg: str) -> None:
    print(f"HATA: {msg}", file=sys.stderr)
    sys.exit(1)


def patch_main_activity() -> None:
    kotlin_root = ANDROID / "app" / "src" / "main" / "kotlin"
    # flutter create'in ürettiği MainActivity'yi (kt veya java) kaldır.
    for old in list((ANDROID / "app" / "src" / "main").rglob("MainActivity.*")):
        old.unlink()
    dest_dir = kotlin_root / PACKAGE_PATH
    dest_dir.mkdir(parents=True, exist_ok=True)
    for src in sorted((ROOT / "android_ekleri").glob("*.kt")):
        shutil.copyfile(src, dest_dir / src.name)
        print(f"{src.name} -> {(dest_dir / src.name).relative_to(ROOT)}")


PERMISSIONS = [
    "android.permission.RECORD_AUDIO",
    "android.permission.CAMERA",
    "android.permission.INTERNET",  # yalnızca yerel ağdaki Wi-Fi kamera için
    "android.permission.ACCESS_NETWORK_STATE",
    "android.permission.ACCESS_WIFI_STATE",
    "android.permission.MODIFY_AUDIO_SETTINGS",
    "android.permission.BLUETOOTH_CONNECT",
    "android.permission.POST_NOTIFICATIONS",  # toplu çözüm bitince bildirim
]

FEATURES = [
    "android.hardware.usb.host",
    "android.hardware.camera",
    "android.hardware.camera.any",
    "android.hardware.microphone",
]


def patch_manifest() -> None:
    path = ANDROID / "app" / "src" / "main" / "AndroidManifest.xml"
    if not path.exists():
        fail(f"{path} bulunamadı. Önce 'flutter create' çalışmalı.")
    xml = path.read_text(encoding="utf-8")

    lines = []
    for p in PERMISSIONS:
        if f'android:name="{p}"' not in xml:
            lines.append(f'    <uses-permission android:name="{p}" />')
    if 'android.permission.BLUETOOTH"' not in xml:
        lines.append('    <uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />')
    for f in FEATURES:
        if f'android:name="{f}"' not in xml:
            lines.append(f'    <uses-feature android:name="{f}" android:required="false" />')
    if lines:
        idx = xml.find("<application")
        if idx < 0:
            fail("AndroidManifest.xml içinde <application> bulunamadı.")
        xml = xml[:idx] + "\n".join(lines) + "\n\n    " + xml[idx:]

    # Telefonun seslendirme motorlarına (Samsung, Google) bağlanabilmek için (Android 11+ paket görünürlüğü)
    if "android.intent.action.TTS_SERVICE" not in xml:
        tts_intent = '<intent>\n            <action android:name="android.intent.action.TTS_SERVICE" />\n        </intent>'
        if "<queries>" in xml:  # Flutter şablonunda PROCESS_TEXT için zaten var
            xml = xml.replace("<queries>", "<queries>\n        " + tts_intent, 1)
        else:
            idx = xml.find("<application")
            xml = xml[:idx] + "<queries>\n        " + tts_intent + "\n    </queries>\n\n    " + xml[idx:]

    # Ana ekran kısayolları (uygulama simgesine uzun basınca): kamera ve toplu tarama
    if "android.app.shortcuts" not in xml:
        m = re.search(r'<category android:name="android.intent.category.LAUNCHER"\s*/>\s*</intent-filter>', xml)
        if m:
            xml = xml[:m.end()] + '\n            <meta-data android:name="android.app.shortcuts" android:resource="@xml/kisayollar" />' + xml[m.end():]
    res = ANDROID / "app" / "src" / "main" / "res"
    (res / "xml").mkdir(parents=True, exist_ok=True)
    (res / "values").mkdir(parents=True, exist_ok=True)
    (res / "values" / "kisayollar.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        '    <string name="kisayol_kamera">Kamerayla soru çöz</string>\n'
        '    <string name="kisayol_tara">Testi tara</string>\n'
        '    <string name="kisayol_gecmis">Geçmiş</string>\n</resources>\n', encoding="utf-8")
    def shortcut(sid: str, label: str, icon: str, eylem: str) -> str:
        return (f'    <shortcut android:shortcutId="{sid}" android:enabled="true" android:icon="@mipmap/ic_launcher"\n'
                f'        android:shortcutShortLabel="@string/{label}" android:shortcutLongLabel="@string/{label}">\n'
                f'        <intent android:action="android.intent.action.VIEW"\n'
                f'            android:targetPackage="com.ornek.egitim_asistani"\n'
                f'            android:targetClass="com.ornek.egitim_asistani.MainActivity">\n'
                f'            <extra android:name="eylem" android:value="{eylem}" />\n'
                f'        </intent>\n    </shortcut>\n')
    (res / "xml" / "kisayollar.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<shortcuts xmlns:android="http://schemas.android.com/apk/res/android">\n'
        + shortcut("kamera", "kisayol_kamera", "", "kamera") + shortcut("tara", "kisayol_tara", "", "tara")
        + shortcut("gecmis", "kisayol_gecmis", "", "gecmis") + '</shortcuts>\n', encoding="utf-8")

    # Uygulama adı
    xml = re.sub(r'android:label="[^"]*"', 'android:label="Eğitim Asistanı"', xml, count=1)
    # Wi-Fi kameraların çoğu şifresiz HTTP kullanır (yerel ağ).
    if "usesCleartextTraffic" not in xml:
        xml = xml.replace("<application", '<application\n        android:usesCleartextTraffic="true"', 1)

    path.write_text(xml, encoding="utf-8")
    print("AndroidManifest.xml güncellendi")


def insert_after_line(text: str, pattern: str, addition: str, what: str) -> str:
    m = re.search(pattern, text, flags=re.MULTILINE)
    if not m:
        fail(f"build.gradle.kts içinde '{what}' bulunamadı.")
    end = text.find("\n", m.end())
    end = len(text) if end < 0 else end
    return text[:end] + "\n" + addition + text[end:]


def patch_gradle() -> None:
    kts = ANDROID / "app" / "build.gradle.kts"
    if not kts.exists():
        fail("android/app/build.gradle.kts bulunamadı (Flutter 3.29+ gerekir).")
    g = kts.read_text(encoding="utf-8")
    if "// egitim_asistani yaması" in g:
        print("build.gradle.kts zaten yamalı")
        return

    # 1) minSdk
    if re.search(r"^\s*minSdk\s*=", g, flags=re.MULTILINE):
        g = re.sub(r"^(\s*)minSdk\s*=.*$", r"\1minSdk = 26", g, count=1, flags=re.MULTILINE)
    else:
        g = insert_after_line(g, r"defaultConfig\s*\{", "        minSdk = 26", "defaultConfig {")

    # 2) Yalnızca arm64 (tüm güncel Android telefonlar); APK yarı yarıya küçülür.
    g = insert_after_line(
        g,
        r"^\s*minSdk\s*=\s*26\s*$",
        '        ndk { abiFilters.clear(); abiFilters.add("arm64-v8a") }',
        "minSdk = 26",
    )

    # 3) Release: küçültme kapalı (ML Kit / ONNX sınıfları silinmesin).
    if re.search(r"signingConfig\s*=\s*signingConfigs\.getByName\(\"debug\"\)", g):
        g = insert_after_line(
            g,
            r"signingConfig\s*=\s*signingConfigs\.getByName\(\"debug\"\)",
            "            isMinifyEnabled = false\n            isShrinkResources = false",
            "signingConfig",
        )
    else:
        g = insert_after_line(
            g,
            r"^\s*release\s*\{",
            '            signingConfig = signingConfigs.getByName("debug")\n'
            "            isMinifyEnabled = false\n            isShrinkResources = false",
            "release {",
        )

    # 4) Paketleme ve lint ayarları android { } bloğunun başına.
    block = """    // egitim_asistani yaması
    packaging {
        jniLibs {
            pickFirsts += setOf("**/libc++_shared.so", "**/libonnxruntime.so")
            useLegacyPackaging = false
        }
    }
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }"""
    g = insert_after_line(g, r"^android\s*\{", block, "android {")

    kts.write_text(g, encoding="utf-8")
    print("build.gradle.kts güncellendi")


def patch_gradle_properties() -> None:
    path = ANDROID / "gradle.properties"
    text = path.read_text(encoding="utf-8") if path.exists() else ""
    if "org.gradle.jvmargs" not in text:
        text += "\norg.gradle.jvmargs=-Xmx6g -XX:MaxMetaspaceSize=2g -XX:+HeapDumpOnOutOfMemoryError\n"
        path.write_text(text, encoding="utf-8")
        print("gradle.properties güncellendi")


def main() -> None:
    if not ANDROID.exists():
        fail("android/ klasörü yok. Önce: flutter create --org com.ornek --project-name egitim_asistani --platforms android .")
    patch_main_activity()
    patch_manifest()
    patch_gradle()
    patch_gradle_properties()
    print("\n--- android/app/build.gradle.kts ---")
    print((ANDROID / "app" / "build.gradle.kts").read_text(encoding="utf-8"))


if __name__ == "__main__":
    main()
