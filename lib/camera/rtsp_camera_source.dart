import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart' show Media, NativePlayer, Player;
import 'package:media_kit_video/media_kit_video.dart' show NoVideoControls, Video, VideoController;

import '../core/system_channel.dart';
import 'camera_source.dart';

/// Wi-Fi IP / aksiyon kamerası: RTSP akışı `media_kit` (libmpv) ile oynatılır,
/// tek kare `Player.screenshot()` ile alınır. İnternet gerekmez; telefon ve
/// kamera aynı yerel ağda (veya kameranın kendi Wi-Fi'sinde) olmalı.
class RtspCameraSource implements CameraSource {
  RtspCameraSource({required this.url});

  final String url; // ör. rtsp://192.168.1.50:554/stream1
  Player? _player;
  VideoController? _video;

  @override
  String get label => 'Wi-Fi kamera (RTSP)';

  @override
  Future<void> open() async {
    if (!url.startsWith('rtsp://') && !url.startsWith('rtsps://')) {
      throw ArgumentError('Geçerli bir RTSP adresi gir (rtsp://...).');
    }
    // Android: kameranın internetsiz Wi-Fi'sinde istekler mobil veriye kaçmasın.
    if (Platform.isAndroid) await SystemChannel.bindToWifi(true);

    final player = Player();
    // Düşük gecikme: RTSP'yi TCP ile al, tampon kullanma (mpv seçenekleri).
    // Desteklenmeyen seçenek kamerayı açmaya engel olmasın.
    final platform = player.platform;
    if (platform is NativePlayer) {
      const options = [
        ('demuxer-lavf-o', 'rtsp_transport=tcp'),
        ('cache', 'no'),
        ('untimed', 'yes'),
      ];
      for (final (key, value) in options) {
        try {
          await platform.setProperty(key, value);
        } catch (_) {}
      }
    }
    await player.setVolume(0); // kameranın sesi gerekmez
    _video = VideoController(player);
    await player.open(Media(url));
    _player = player;
  }

  @override
  Widget buildPreview(BuildContext context) {
    final v = _video;
    if (v == null) return const Center(child: CircularProgressIndicator());
    return Video(controller: v, controls: NoVideoControls);
  }

  @override
  Future<Uint8List?> captureJpeg() async => _player?.screenshot(format: 'image/jpeg');

  @override
  Future<void> close() async {
    await _player?.dispose();
    _player = null;
    _video = null;
    if (Platform.isAndroid) await SystemChannel.bindToWifi(false);
  }
}
