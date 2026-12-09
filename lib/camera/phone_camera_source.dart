import 'dart:typed_data';

import 'package:camera/camera.dart'
    show CameraController, CameraDescription, CameraLensDirection, CameraPreview, ResolutionPreset, availableCameras;
import 'package:flutter/material.dart';

import 'camera_source.dart';

/// Telefonun dahili ön/arka kamerası (`camera` paketi).
class PhoneCameraSource implements CameraSource {
  PhoneCameraSource({this.cameraName, this.detailed = false});

  final String? cameraName;

  /// Kare yapay zekaya görüntü olarak gidecek: 1080p (yoksa telefon en yakınını seçer).
  final bool detailed;
  CameraController? _controller;

  /// Ayarlar ekranında listelemek için.
  static Future<List<CameraDescription>> list() => availableCameras();

  static String describe(CameraDescription d) {
    if (d.lensDirection == CameraLensDirection.back) return 'Arka kamera (${d.name})';
    if (d.lensDirection == CameraLensDirection.front) return 'Ön kamera (${d.name})';
    return 'Harici kamera (${d.name})';
  }

  @override
  String get label => 'Telefon kamerası';

  @override
  Future<void> open() async {
    final cams = await availableCameras();
    if (cams.isEmpty) throw StateError('Telefonda kamera bulunamadı.');
    final desc = cams.where((c) => c.name == cameraName).firstOrNull ??
        cams.where((c) => c.lensDirection == CameraLensDirection.back).firstOrNull ??
        cams.first;
    // Telefondaki OCR için 720p yeterli (daha fazlası katkı vermez, ısıtır). Sayfayı yapay zeka
    // okuyacaksa küçük yazılar için 1080p kullanılır.
    final ctrl = CameraController(
      desc,
      detailed ? ResolutionPreset.veryHigh : ResolutionPreset.high,
      enableAudio: false,
    );
    await ctrl.initialize();
    _controller = ctrl;
  }

  @override
  Widget buildPreview(BuildContext context) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return CameraPreview(c);
  }

  @override
  Future<Uint8List?> captureJpeg() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return null;
    final file = await c.takePicture();
    return file.readAsBytes();
  }

  @override
  Future<void> close() async {
    await _controller?.dispose();
    _controller = null;
  }
}
