#!/usr/bin/env python3
"""USB (UVC) kamera desteğini derlemeden çıkarır.

USB kamera eklentisi yerel C kodu derler. Bu derleme bir sebeple başarısız
olursa GitHub'daki otomatik derleme bu betiği çalıştırıp APK'yı USB kamerasız
yeniden üretir; telefon kamerası ve Wi-Fi kameralar çalışmaya devam eder.
"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent.parent

pubspec = ROOT / "pubspec.yaml"
text = pubspec.read_text(encoding="utf-8")
text = re.sub(r"^\s*flutter_ffi_uvc:.*\n", "", text, flags=re.MULTILINE)
pubspec.write_text(text, encoding="utf-8")

stub = '''import 'package:flutter/material.dart';

import 'camera_source.dart';

/// Bu derlemede USB kamera desteği yok (tools/usb_kamerayi_cikar.py).
class UvcCameraSource implements CameraSource {
  static const bool supported = false;

  @override
  String get label => 'USB kamera';

  @override
  Future<void> open() async {
    throw UnsupportedError('Bu derlemede USB kamera desteği yok. Telefon kamerasını veya Wi-Fi kamerayı kullan.');
  }

  @override
  Widget buildPreview(BuildContext context) => const SizedBox.shrink();

  @override
  Future<Uint8List?> captureJpeg() async => null;

  @override
  Future<void> close() async {}
}
'''
stub = "import 'dart:typed_data';\n\n" + stub
(ROOT / "lib" / "camera" / "uvc_camera_source.dart").write_text(stub, encoding="utf-8")
print("USB kamera desteği bu derlemeden çıkarıldı.")
