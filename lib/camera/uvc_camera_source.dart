import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_ffi_uvc/flutter_ffi_uvc.dart';

import 'camera_source.dart';

/// USB-C OTG ile takılan UVC kamera (yalnızca Android; iPhone desteklemez).
/// API adları flutter_ffi_uvc pub.dev sayfasındaki örneklerden alınmıştır.
class UvcCameraSource implements CameraSource {
  /// Bu derlemede USB kamera desteği var mı? (Derleme USB kamerasız
  /// yapıldıysa tools/usb_kamerayi_cikar.py bu dosyayı false ile değiştirir.)
  static const bool supported = true;

  int? _textureId;
  int _w = 1280, _h = 720;

  @override
  String get label => 'USB kamera';

  @override
  Future<void> open() async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('USB kamera yalnızca Android\'de desteklenir. '
          'iPhone için Wi-Fi kamera seç.');
    }
    final devices = await uvcCamera.listUsbDevices();
    if (devices.isEmpty) {
      throw StateError('Takılı USB kamera bulunamadı. Kamerayı USB-C (OTG) ile tak ve tekrar dene.');
    }
    await uvcCamera.openUsbDevice(devices.first.deviceId); // USB izni burada istenir
    final textureId = await uvcCamera.createPreviewTexture();
    // reliability: önce düşük çözünürlük/MJPEG; bant genişliği sorunlarını önler.
    final result = await uvcCamera.startPreviewAuto();
    if (!result.success) {
      await uvcCamera.disposePreviewTexture(textureId);
      await uvcCamera.closeUsbDevice();
      throw StateError('USB kamera görüntü vermedi.');
    }
    _w = result.mode!.width;
    _h = result.mode!.height;
    await uvcCamera.attachPreviewTexture(textureId, width: _w, height: _h);
    _textureId = textureId;
  }

  @override
  Widget buildPreview(BuildContext context) {
    final id = _textureId;
    if (id == null) return const Center(child: CircularProgressIndicator());
    return AspectRatio(aspectRatio: _w / _h, child: Texture(textureId: id));
  }

  @override
  Future<Uint8List?> captureJpeg() async {
    final picture = uvcCamera.takePicture(quality: 90);
    return picture?.jpegBytes;
  }

  @override
  Future<void> close() async {
    final id = _textureId;
    _textureId = null;
    await uvcCamera.stopPreview();
    if (id != null) await uvcCamera.disposePreviewTexture(id);
    await uvcCamera.closeUsbDevice();
  }
}
