import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:egitim_asistani/camera/camera_source.dart';
import 'package:egitim_asistani/camera/lookcam_camera_source.dart';
import 'package:egitim_asistani/camera/lookcam_protocol.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kameranın yerine geçen sahte cihaz: gerçek kameranın konuştuğu sırayla cevap verir.
class FakeCamera {
  late RawDatagramSocket sock;
  final List<String> commands = [];
  int videoIndex = 0;
  int cmdIndex = 0;
  Timer? _timer;
  InternetAddress? peer;
  int peerPort = 0;
  bool wrongPassword = false;
  int openVideoCount = 0;

  Future<void> start() async {
    sock = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, devPort);
    sock.listen((e) {
      if (e != RawSocketEvent.read) return;
      while (true) {
        final dg = sock.receive();
        if (dg == null) break;
        _handle(dg.data, dg.address, dg.port);
      }
    });
  }

  void _reply(String json) {
    sock.send(drwCommand(chCmd, cmdIndex++, json, 3), peer!, peerPort);
  }

  static Uint8List frame(List<int> payload) {
    final head = Uint8List(83)..setAll(0, VideoFrameParser.mark);
    ByteData.sublistView(head).setUint32(79, payload.length, Endian.little);
    return Uint8List.fromList([...head, ...payload, ...envTrailer]);
  }

  void _handle(Uint8List d, InternetAddress a, int port) {
    if (d.length < 4 || d[0] != ppppMagic) return;
    final type = d[1];
    if (type == tPunch || type == tP2pReq) {
      peer = a;
      peerPort = port;
      sock.send(ppppPacket(tPunch, d.sublist(4)), a, port);
    } else if (type == tDrw && d[5] == chCmd) {
      final index = (d[6] << 8) | d[7];
      sock.send(drwAcknowledge(chCmd, index), a, port);
      for (final text in mykjExtract(d.sublist(8)).$1) {
        final obj = jsonDecode(text) as Map<String, dynamic>;
        final cmd = obj['cmd'] as String;
        if (commands.isNotEmpty && commands.last == cmd && cmd != 'OpenVideo') continue;
        commands.add(cmd);
        if (cmd == 'LoginDev') _reply('{"cmd":"LoginDev","result":${wrongPassword ? -1 : 0}}');
        if (cmd == 'AppointDev') _reply('{"cmd":"AppointDev","result":0}');
        if (cmd == 'GetDevInfo') _reply('{"cmd":"GetDevInfo","result":0}');
        if (cmd == 'OpenVideo' && obj['state'] != 0) {
          openVideoCount++;
          _timer ??= Timer.periodic(const Duration(milliseconds: 30), (_) => _sendFrame());
        }
      }
    } else if (type == tAlive) {
      sock.send(ppppPacket(tAliveAck), a, port);
    }
  }

  void _sendFrame() {
    final key = videoIndex % 6 == 0;
    final nal = [0, 0, 0, 1, key ? 0x67 : 0x41, videoIndex & 0xFF, 1, 2, 3];
    final data = frame(nal);
    // Kareyi iki pakete böl; arada bir paketleri ters sırada gönder.
    final half = data.length ~/ 2;
    final p1 = ppppPacket(tDrw, [0xD1, chVideo, (videoIndex * 2 >> 8) & 0xFF, (videoIndex * 2) & 0xFF, ...data.sublist(0, half)]);
    final p2 = ppppPacket(tDrw, [0xD1, chVideo, ((videoIndex * 2 + 1) >> 8) & 0xFF, (videoIndex * 2 + 1) & 0xFF, ...data.sublist(half)]);
    if (videoIndex % 4 == 3) {
      sock.send(p2, peer!, peerPort);
      sock.send(p1, peer!, peerPort);
    } else {
      sock.send(p1, peer!, peerPort);
      sock.send(p2, peer!, peerPort);
    }
    videoIndex++;
  }

  void stop() {
    _timer?.cancel();
    sock.close();
  }
}

void main() {
  test('istemci sahte kameraya bağlanır, giriş yapar ve kareleri sırayla alır', () async {
    final cam = FakeCamera();
    await cam.start();
    final client = LookcamClient(uid: CameraUid.parse('GHBB-526029-XJPDT')!, password: '123456', manualIp: '127.0.0.1');
    final frames = <LookcamFrame>[];
    final states = <String>[];
    client.onFrame = frames.add;
    client.onStatus = states.add;
    final done = client.run();
    final t0 = DateTime.now();
    while (frames.length < 20 && DateTime.now().difference(t0).inSeconds < 20) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    client.requestStop();
    final reason = await done;
    cam.stop();
    expect(reason, 'Durduruldu');
    expect(cam.commands.take(4).toList(), ['LoginDev', 'AppointDev', 'GetDevInfo', 'OpenVideo']);
    expect(frames.length, greaterThanOrEqualTo(20));
    // Ters gelen paketler doğru sıraya dizilmiş: kare numaraları ardışık.
    for (var i = 0; i < 20; i++) {
      expect(frames[i].payload[5], i);
      expect(frames[i].lossBefore, isFalse);
    }
    expect(startsKeyFrame(frames[0].payload), isTrue);
    expect(startsKeyFrame(frames[1].payload), isFalse);
    expect(states, contains('Canlı'));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('yanlış parolada giriş reddi bildirilir', () async {
    final cam = FakeCamera()..wrongPassword = true;
    await cam.start();
    final client = LookcamClient(uid: CameraUid.parse('GHBB-526029-XJPDT')!, password: 'yanlis', manualIp: '127.0.0.1');
    final reason = await client.run();
    cam.stop();
    expect(reason, contains('şifre'));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('kamera ayarı (UID, parola, adres, kalite) saklanıp geri okunur', () {
    const c = CameraSourceConfig(kind: CameraKind.lookcam, uid: 'GHBB-526029-XJPDT', password: 'p', cameraIp: '192.168.100.1', highQuality: false);
    final back = CameraSourceConfig.fromJson(jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>);
    expect([back.kind, back.uid, back.password, back.cameraIp, back.highQuality],
        [CameraKind.lookcam, 'GHBB-526029-XJPDT', 'p', '192.168.100.1', false]);
    // Eski kayıtlar (yeni alanlar yok) bozulmaz.
    final old = CameraSourceConfig.fromJson({'kind': 'rtsp', 'url': 'rtsp://x'});
    expect([old.kind, old.url, old.uid, old.highQuality], [CameraKind.rtsp, 'rtsp://x', null, true]);
    expect(createCameraSource(c).label, 'LookCam Wi-Fi kamerası');
  });
}
