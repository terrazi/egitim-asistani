import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/system_channel.dart';
import 'camera_source.dart';

/// HTTP üzerinden JPEG anlık görüntü veren Wi-Fi kaynakları:
/// ESP32-CAM (`http://<ip>/capture`), go2rtc
/// (`http://<ip>:1984/api/frame.jpeg?src=kamera`) gibi. Önizleme saniyede
/// ~2 kare çekilerek gösterilir; sürekli video çözmekten çok daha az pil ve
/// işlemci harcar. Sürekli akış (MJPEG /stream) adresi değil, tek kare
/// adresi girilmelidir.
class HttpJpegCameraSource implements CameraSource {
  HttpJpegCameraSource({required this.url, this.previewInterval = const Duration(milliseconds: 500)});

  final String url;
  final Duration previewInterval;

  final ValueNotifier<Uint8List?> _frame = ValueNotifier(null);
  final HttpClient _client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  Timer? _timer;
  bool _busy = false;

  @override
  String get label => 'Wi-Fi kamera (HTTP JPEG)';

  @override
  Future<void> open() async {
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      throw ArgumentError('Geçerli bir HTTP adresi gir (http://...).');
    }
    if (Platform.isAndroid) await SystemChannel.bindToWifi(true);
    final first = await _fetch();
    if (first == null) {
      throw StateError('Kameradan görüntü alınamadı: $url\n'
          'Telefonun kameranın Wi-Fi ağına bağlı olduğunu ve adresin tek kare (JPEG) verdiğini kontrol et.');
    }
    _frame.value = first;
    _timer = Timer.periodic(previewInterval, (_) async {
      if (_busy) return; // önceki istek bitmeden yenisini atma
      _busy = true;
      final f = await _fetch();
      if (f != null) _frame.value = f;
      _busy = false;
    });
  }

  Future<Uint8List?> _fetch() async {
    try {
      final req = await _client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 3));
      final resp = await req.close().timeout(const Duration(seconds: 4));
      if (resp.statusCode != 200) {
        await resp.drain<void>();
        return null;
      }
      final mime = resp.headers.contentType?.mimeType ?? '';
      final bytes = await consolidateHttpClientResponseBytes(resp).timeout(const Duration(seconds: 5));
      final looksLikeJpeg = bytes.length > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8;
      if (!mime.startsWith('image/') && !looksLikeJpeg) return null;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget buildPreview(BuildContext context) => ValueListenableBuilder<Uint8List?>(
        valueListenable: _frame,
        builder: (context, bytes, child) => bytes == null
            ? const Center(child: CircularProgressIndicator())
            : Image.memory(bytes, gaplessPlayback: true, fit: BoxFit.contain),
      );

  @override
  Future<Uint8List?> captureJpeg() async => await _fetch() ?? _frame.value;

  @override
  Future<void> close() async {
    _timer?.cancel();
    _timer = null;
    _client.close(force: true);
    if (Platform.isAndroid) await SystemChannel.bindToWifi(false);
  }
}
