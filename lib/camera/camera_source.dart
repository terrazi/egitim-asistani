import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'mjpeg_camera_source.dart';
import 'phone_camera_source.dart';
import 'rtsp_camera_source.dart';
import 'uvc_camera_source.dart';

/// Ayarlarda seçilebilen kamera türleri.
enum CameraKind {
  /// Telefonun ön/arka kamerası (iPad'de harici USB kamera da burada listelenir).
  dahili,

  /// Android'e USB-C OTG ile takılan UVC kamera.
  usb,

  /// Wi-Fi IP / aksiyon kamerası (RTSP). Bluetooth eşleşmeli kameraların
  /// görüntüsü de genellikle bu yoldan gelir.
  rtsp,

  /// HTTP üzerinden JPEG anlık görüntü veren kaynak (ESP32-CAM `/capture`,
  /// go2rtc `/api/frame.jpeg?src=...` vb.).
  httpJpeg,
}

extension CameraKindLabel on CameraKind {
  String get label => switch (this) {
        CameraKind.dahili => 'Telefon kamerası',
        CameraKind.usb => 'USB kamera (Android)',
        CameraKind.rtsp => 'Wi-Fi kamera (RTSP)',
        CameraKind.httpJpeg => 'Wi-Fi kamera (HTTP JPEG)',
      };
}

class CameraSourceConfig {
  const CameraSourceConfig({required this.kind, this.phoneCameraName, this.url});

  final CameraKind kind;

  /// [CameraKind.dahili] için `CameraDescription.name`; null = arka kamera.
  final String? phoneCameraName;

  /// [CameraKind.rtsp] / [CameraKind.httpJpeg] için adres. Kullanıcı adı ve
  /// şifre gerekiyorsa gerçek uygulamada flutter_secure_storage'da tutulmalı.
  final String? url;

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'phoneCameraName': phoneCameraName,
        'url': url,
      };

  factory CameraSourceConfig.fromJson(Map<String, dynamic> j) => CameraSourceConfig(
        kind: CameraKind.values.firstWhere(
          (k) => k.name == j['kind'],
          orElse: () => CameraKind.dahili,
        ),
        phoneCameraName: j['phoneCameraName'] as String?,
        url: j['url'] as String?,
      );
}

/// Tüm kamera kaynaklarının ortak arayüzü: önizleme + tek kare JPEG.
abstract class CameraSource {
  String get label;

  /// Kaynağı açar. Hata mesajı Türkçe ve kullanıcıya gösterilebilir olmalı.
  Future<void> open();

  Widget buildPreview(BuildContext context);

  /// O anki kareyi JPEG olarak döndürür (canlı video modele gönderilmez).
  Future<Uint8List?> captureJpeg();

  Future<void> close();
}

/// [detailed]: kare bir yapay zeka modeline görüntü olarak gidecekse telefon kamerası daha
/// yüksek çözünürlükte açılır (küçük yazılar okunabilsin). Yalnız telefondaki OCR için gerekmez.
CameraSource createCameraSource(CameraSourceConfig c, {bool detailed = false}) => switch (c.kind) {
      CameraKind.dahili => PhoneCameraSource(cameraName: c.phoneCameraName, detailed: detailed),
      CameraKind.usb => UvcCameraSource(),
      CameraKind.rtsp => RtspCameraSource(url: c.url ?? ''),
      CameraKind.httpJpeg => HttpJpegCameraSource(url: c.url ?? ''),
    };
