import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'lookcam_camera_source.dart';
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

  /// LookCam / tcam Wi-Fi kamerası (Sesli Kontrol'ün kamerası): kameranın kendi Wi-Fi ağına
  /// bağlanılır, kimlik (UID) ve parola ile görüntü alınır.
  lookcam,
}

extension CameraKindLabel on CameraKind {
  String get label => switch (this) {
        CameraKind.dahili => 'Telefon kamerası',
        CameraKind.usb => 'USB kamera (Android)',
        CameraKind.rtsp => 'Wi-Fi kamera (RTSP)',
        CameraKind.httpJpeg => 'Wi-Fi kamera (HTTP JPEG)',
        CameraKind.lookcam => 'Wi-Fi kamera (LookCam)',
      };
}

class CameraSourceConfig {
  const CameraSourceConfig({
    required this.kind,
    this.phoneCameraName,
    this.url,
    this.uid,
    this.password,
    this.cameraIp,
    this.highQuality = true,
    this.streamOverride = 0,
  });

  final CameraKind kind;

  /// [CameraKind.lookcam]: çekim akışı (deneme): 0 otomatik (görüntü kalitesine göre), 1 ana, 2 alt, 3 üçüncü akış.
  final int streamOverride;

  /// [CameraKind.dahili] için `CameraDescription.name`; null = arka kamera.
  final String? phoneCameraName;

  /// [CameraKind.rtsp] / [CameraKind.httpJpeg] için adres. Kullanıcı adı ve
  /// şifre gerekiyorsa gerçek uygulamada flutter_secure_storage'da tutulmalı.
  final String? url;

  /// [CameraKind.lookcam]: kamera kimliği (ör. GHBB-123456-ABCDE), parola (boşsa 123456),
  /// elle girilen kamera adresi (boşsa program kendisi bulur) ve görüntü kalitesi
  /// (true: 1920x1080, false: 640x360).
  final String? uid;
  final String? password;
  final String? cameraIp;
  final bool highQuality;

  CameraSourceConfig copyWith({String? url, String? uid, String? password, String? cameraIp, bool? highQuality, int? streamOverride}) =>
      CameraSourceConfig(
        kind: kind,
        phoneCameraName: phoneCameraName,
        url: url ?? this.url,
        uid: uid ?? this.uid,
        password: password ?? this.password,
        cameraIp: cameraIp ?? this.cameraIp,
        highQuality: highQuality ?? this.highQuality,
        streamOverride: streamOverride ?? this.streamOverride,
      );

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'phoneCameraName': phoneCameraName,
        'url': url,
        'uid': uid,
        'password': password,
        'cameraIp': cameraIp,
        'highQuality': highQuality,
        'streamOverride': streamOverride,
      };

  factory CameraSourceConfig.fromJson(Map<String, dynamic> j) => CameraSourceConfig(
        kind: CameraKind.values.firstWhere(
          (k) => k.name == j['kind'],
          orElse: () => CameraKind.dahili,
        ),
        phoneCameraName: j['phoneCameraName'] as String?,
        url: j['url'] as String?,
        uid: j['uid'] as String?,
        password: j['password'] as String?,
        cameraIp: j['cameraIp'] as String?,
        highQuality: j['highQuality'] != false,
        streamOverride: ((j['streamOverride'] as num?)?.toInt() ?? 0).clamp(0, 3).toInt(),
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
      CameraKind.lookcam => LookcamCameraSource(
          uid: c.uid ?? '',
          password: (c.password ?? '').isEmpty ? '123456' : c.password!,
          manualIp: c.cameraIp ?? '',
          highQuality: c.highQuality,
          streamOverride: c.streamOverride,
        ),
    };
