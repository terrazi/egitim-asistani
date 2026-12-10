import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart' show Media, NativePlayer, Player;
import 'package:media_kit_video/media_kit_video.dart' show NoVideoControls, Video, VideoController;

import '../core/system_channel.dart';
import 'camera_source.dart';
import 'lookcam_battery.dart';
import 'lookcam_protocol.dart';

/// LookCam / tcam Wi-Fi kamerasına bağlanan istemci (Windows programındaki CameraSession ile
/// aynı sıra): ağda kamerayı arar, el sıkışır, giriş yapar, görüntüyü ister ve gelen H.264
/// karelerini [onFrame] ile verir. Telefon kameranın kendi Wi-Fi ağına bağlı olmalıdır.
class LookcamClient {
  LookcamClient({
    required this.uid,
    required this.password,
    this.manualIp = '',
    this.videoState = 1,
    this.videoStream = 1,
  });

  final CameraUid uid;
  final String password;
  final String manualIp;
  final int videoState;
  final int videoStream;

  void Function(LookcamFrame frame)? onFrame;
  void Function(String text)? onStatus;

  RawDatagramSocket? _sock;
  InternetAddress? _camAddress;
  int _camPort = 0;
  bool connected = false;
  bool closedByCamera = false;
  bool _stop = false;
  final Map<String, Map<String, dynamic>> _replies = {};
  final Set<int> _acked = {};
  int _cmdIndex = 0;
  Uint8List _cmdBytes = Uint8List(0);
  final DrwAssembler _videoAsm = DrwAssembler();
  final DrwAssembler _cmdAsm = DrwAssembler();
  final VideoFrameParser _parser = VideoFrameParser();
  double _lastRx = 0;
  double _lastVideoRx = 0;
  int videoPackets = 0;
  int framesDelivered = 0;

  /// Son paket kaybının zamanı (sn); yakın zamanda kayıp olduysa görüntü bozuk olabilir.
  double lastLoss = -1e9;

  final Stopwatch _clock = Stopwatch()..start();
  double get _now => _clock.elapsedMicroseconds / 1e6;
  int get _tz => DateTime.now().timeZoneOffset.inHours;

  String get statistics => 'paket $videoPackets, kare $framesDelivered, kayıp ${_videoAsm.lost}, tekrar ${_videoAsm.duplicates}';

  void requestStop() => _stop = true;

  void _status(String text) => onStatus?.call(text);

  void _tx(List<int> data, InternetAddress address, int port) {
    try {
      _sock?.send(data, address, port);
    } catch (_) {}
  }

  void _txCam(List<int> data) {
    final a = _camAddress;
    if (a != null) _tx(data, a, _camPort);
  }

  /// [duration] kadar ya da [until] doğru olana dek bekler (paketler dinleyicide işlenir).
  Future<void> _pump(double duration, [bool Function()? until]) async {
    final deadline = _now + duration;
    while (_now < deadline && !_stop) {
      if (until != null && until()) return;
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
  }

  /// Bağlanır ve görüntü akışını sürdürür; bitiş nedenini döndürür.
  Future<String> run() async {
    final RawDatagramSocket sock;
    try {
      sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      sock.broadcastEnabled = true;
    } catch (e) {
      return 'Ağ soketi açılamadı: $e';
    }
    _sock = sock;
    final sub = sock.listen((event) {
      if (event != RawSocketEvent.read) return;
      while (true) {
        final dg = sock.receive();
        if (dg == null) break;
        _handle(dg.data, dg.address, dg.port);
      }
    });
    try {
      return await _run();
    } finally {
      await sub.cancel();
      sock.close();
      _sock = null;
    }
  }

  Future<String> _run() async {
    _status('Kameraya bağlanılıyor…');
    _lastRx = _now;
    if (!await _connect(40)) {
      return _stop ? 'Durduruldu' : 'Kamera bulunamadı. Telefon kameranın Wi-Fi ağına bağlı mı?';
    }
    _txCam(drwSetup());
    await _pump(0.3);
    _status('Giriş yapılıyor…');
    final login = await _command(LookcamCommands.login(password), 'LoginDev');
    final result = login?['result'];
    if (result is int && result != 0) return 'Kamera girişi reddetti (şifre yanlış olabilir)';
    await _command(LookcamCommands.appoint(password, _tz), 'AppointDev', tries: 3);
    await _command(LookcamCommands.deviceInfo(), 'GetDevInfo', tries: 3);
    _status('Görüntü isteniyor…');
    final userId = 1 + math.Random().nextInt(100);
    await _openVideo(userId);
    var lastKeep = _now;
    var streamStart = _now;
    var openRetries = 0;
    var packetsAtStart = videoPackets;
    while (!_stop) {
      await _pump(0.1);
      if (closedByCamera) return 'Kamera bağlantıyı kapattı';
      final now = _now;
      if (now - lastKeep > 2) {
        _txCam(ppppPacket(tAlive));
        lastKeep = now;
      }
      if (now - _lastRx > 6) return 'Kameradan 6 sn cevap gelmedi';
      if (videoPackets != packetsAtStart) {
        packetsAtStart = videoPackets;
        streamStart = now;
        openRetries = 0;
        _status('Canlı');
      } else if (now - math.max(_lastVideoRx, streamStart) > 4) {
        if (openRetries < 2) {
          openRetries++;
          await _openVideo(userId);
          streamStart = _now;
        } else {
          return 'Görüntü akışı durdu';
        }
      }
    }
    final close = drwCommand(chCmd, _cmdIndex & 0xFFFF, LookcamCommands.openVideo(0, password, videoStream, userId), _tz);
    _txCam(close);
    _txCam(close);
    _txCam(ppppPacket(tClose));
    return 'Durduruldu';
  }

  Future<void> _openVideo(int userId) =>
      _command(LookcamCommands.openVideo(videoState, password, videoStream, userId), null, tries: 3, gap: 0.3);

  static bool _usable(String ip) =>
      !(ip.startsWith('127.') || ip.startsWith('169.254.') || ip.startsWith('0.') || ip.startsWith('255.'));

  Future<bool> _connect(double timeout) async {
    final locs = <String>[];
    try {
      for (final ni in await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false)) {
        for (final a in ni.addresses) {
          if (_usable(a.address) && !locs.contains(a.address)) locs.add(a.address);
        }
      }
    } catch (_) {}
    var nets = <String>[];
    for (final ip in locs) {
      final base = ip.substring(0, ip.lastIndexOf('.'));
      if (!nets.contains(base)) nets.add(base);
    }
    final targets = <String>[];
    for (final ip in [if (manualIp.trim().isNotEmpty) manualIp.trim(), for (final b in nets) '$b.1', '192.168.100.1']) {
      if (!targets.contains(ip) && !locs.contains(ip)) targets.add(ip);
    }
    if (nets.isEmpty) nets = ['192.168.100'];
    final did = uid.devicePayload;
    final punch = ppppPacket(tPunch, did);
    final lan = ppppPacket(tLanSearch);
    final req = ppppPacket(tP2pReq, uid.p2pRequestPayload(_sock?.port ?? 0, localIp: locs.isEmpty ? null : locs.first));
    final bcasts = ['255.255.255.255', for (final b in nets) '$b.255'];
    final t0 = _now;
    var scans = 0;
    InternetAddress? addr(String ip) => InternetAddress.tryParse(ip);
    while (!connected && !_stop && _now - t0 < timeout) {
      for (final b in bcasts) {
        final a = addr(b);
        if (a != null) _tx(lan, a, lanPort);
      }
      for (final ip in targets) {
        final a = addr(ip);
        if (a == null) continue;
        _tx(punch, a, devPort);
        _tx(req, a, devPort);
        _tx(lan, a, lanPort);
      }
      final elapsed = _now - t0;
      if ((scans == 0 && elapsed > 4) || (scans == 1 && elapsed > 12)) {
        scans++;
        for (final base in nets) {
          for (var host = 1; host < 255; host++) {
            final ip = '$base.$host';
            final a = locs.contains(ip) ? null : addr(ip);
            if (a != null) _tx(punch, a, devPort);
          }
        }
      }
      await _pump(0.4, () => connected);
    }
    return connected;
  }

  Future<Map<String, dynamic>?> _command(String jsonText, String? waitName, {int tries = 6, double gap = 0.4}) async {
    if (_camAddress == null) return null;
    final index = _cmdIndex & 0xFFFF;
    _cmdIndex++;
    final packet = drwCommand(chCmd, index, jsonText, _tz);
    if (waitName != null) _replies.remove(waitName);
    for (var i = 0; i < tries && !_stop; i++) {
      _txCam(packet);
      if (waitName != null) {
        await _pump(gap, () => _replies.containsKey(waitName));
        if (_replies.containsKey(waitName)) return _replies[waitName];
      } else {
        await _pump(gap, () => _acked.contains(index));
        if (_acked.contains(index)) break;
      }
    }
    return waitName == null ? null : _replies[waitName];
  }

  void _handle(Uint8List data, InternetAddress address, int port) {
    if (data.length < 4 || data[0] != ppppMagic) return;
    final cam = _camAddress;
    if (cam != null && cam.address != address.address) return;
    final type = data[1];
    final plen = (data[2] << 8) | data[3];
    final payload = data.sublist(4, math.min(data.length, 4 + plen));
    _lastRx = _now;
    final did = uid.devicePayload;
    if (type == tPunch || type == tP2pRdy) {
      _camAddress = address;
      _camPort = port;
      _tx(ppppPacket(tP2pRdy, did), address, port);
      _tx(ppppPacket(tP2pRdyAck, did), address, port);
      connected = true;
    } else if (type == tP2pRdyAck) {
      _camAddress = address;
      _camPort = port;
      connected = true;
    } else if (type == tAlive) {
      _tx(ppppPacket(tAliveAck), address, port);
    } else if (type == tClose) {
      closedByCamera = true;
    } else if (type == tDrwAck) {
      _handleDrwAck(payload);
    } else if (type == tDrw) {
      _handleDrw(payload, address, port);
    }
  }

  void _handleDrwAck(Uint8List p) {
    if (p.length < 4 || p[0] != 0xD1 || p[1] != chCmd) return;
    final count = (p[2] << 8) | p[3];
    var i = 4;
    for (var k = 0; k < count; k++) {
      if (i + 1 >= p.length) break;
      _acked.add((p[i] << 8) | p[i + 1]);
      i += 2;
    }
  }

  void _handleDrw(Uint8List p, InternetAddress address, int port) {
    if (p.length < 4 || p[0] != 0xD1) return;
    final channel = p[1];
    final index = (p[2] << 8) | p[3];
    _tx(drwAcknowledge(channel, index), address, port);
    final body = p.sublist(4);
    final now = _now;
    if (channel == chCmd) {
      final r = _cmdAsm.push(index, body, now);
      if (r.$1.isNotEmpty) _processCommandBytes(r.$1);
    } else if (channel == chVideo) {
      videoPackets++;
      _lastVideoRx = now;
      final r = _videoAsm.push(index, body, now);
      if (r.$2) lastLoss = now;
      if (r.$1.isNotEmpty || r.$2) {
        for (final frame in _parser.append(r.$1, gapBefore: r.$2)) {
          framesDelivered++;
          if (frame.lossBefore) lastLoss = now;
          onFrame?.call(frame);
        }
      }
    }
  }

  void _processCommandBytes(Uint8List data) {
    final joined = Uint8List(_cmdBytes.length + data.length)
      ..setAll(0, _cmdBytes)
      ..setAll(_cmdBytes.length, data);
    final r = mykjExtract(joined);
    _cmdBytes = r.$2;
    for (final text in r.$1) {
      try {
        final obj = jsonDecode(text);
        if (obj is Map && obj['cmd'] is String) _replies[obj['cmd'] as String] = obj.cast<String, dynamic>();
      } catch (_) {}
    }
  }
}

/// Kare bir anahtar kareyle mi başlıyor (H.264: SPS = 7 ya da IDR = 5 birimi)?
bool startsKeyFrame(List<int> payload) {
  final n = math.min(payload.length, 96);
  for (var i = 0; i + 3 < n; i++) {
    if (payload[i] == 0 && payload[i + 1] == 0 && payload[i + 2] == 1) {
      final type = payload[i + 3] & 0x1F;
      if (type == 7 || type == 5) return true;
      if (type == 1) return false;
    }
  }
  return false;
}

/// LookCam Wi-Fi kamerası: görüntü kameranın kendi protokolüyle alınır, H.264 akışı yerel bir
/// bağlantıdan `media_kit` oynatıcısına verilir; önizleme ve tek kare oradan gelir. Kamera
/// koparsa kendiliğinden yeniden bağlanır.
class LookcamCameraSource implements CameraSource {
  LookcamCameraSource({required this.uid, this.password = '123456', this.manualIp = '', this.highQuality = true, this.streamOverride = 0});

  /// Çekim akışı (deneme): 0 otomatik, 1–3 o akış (bkz. [lookcamStreamChoice]).
  final int streamOverride;

  /// En son kare ne zaman geldi (nöbetçi: kamera kapalı mı).
  DateTime? lastFrameAt;

  /// Son 3 saniyede kare geldi mi.
  bool get live => lastFrameAt != null && DateTime.now().difference(lastFrameAt!) < const Duration(seconds: 3);

  final String uid;
  final String password;
  final String manualIp;

  /// true: yüksek (1920x1080), false: düşük (640x360) akış.
  final bool highQuality;

  /// Kameranın pili: kare başlığından okunur ve süzülür (bkz. lookcam_battery.dart).
  final BatteryMonitor battery = BatteryMonitor();

  /// Kabul edilen pil değeri değişince çağrılır ('charging' | 0…4).
  void Function(Object level)? onBattery;

  /// Şu an geçerli pil bilgisi (yoksa null).
  Object? get batteryLevel => battery.current(DateTime.now().millisecondsSinceEpoch / 1000.0);

  LookcamClient? _client;
  ServerSocket? _server;
  final List<Socket> _sinks = [];
  final List<Uint8List> _gop = [];
  int _gopBytes = 0;
  Player? _player;
  VideoController? _video;
  bool _closed = false;

  /// Durum metni (bağlanıyor, canlı, koptu…); önizlemenin üstünde gösterilir.
  final ValueNotifier<String> status = ValueNotifier<String>('Kamera kapalı');

  @override
  String get label => 'LookCam Wi-Fi kamerası';

  @override
  Future<void> open() async {
    final parsed = CameraUid.parse(uid);
    if (parsed == null) {
      throw ArgumentError('Kamera kimliği (UID) geçersiz. Ayarlar > Sınav > Kamera bölümünden girin (ör. GHBB-123456-ABCDE).');
    }
    _closed = false;
    // Android: kameranın internetsiz Wi-Fi'sinde paketler mobil veriye kaçmasın.
    if (Platform.isAndroid) await SystemChannel.bindToWifi(true);
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    server.listen((socket) {
      // Yeni bağlanan oynatıcı, son anahtar kareden başlayan görüntüyü hemen alır.
      for (final part in _gop) {
        socket.add(part);
      }
      _sinks.add(socket);
      socket.done.catchError((_) {}).whenComplete(() => _sinks.remove(socket));
      socket.listen((_) {}, onError: (_) {}, cancelOnError: true);
    });
    unawaited(_loop(parsed));

    final player = Player();
    final platform = player.platform;
    if (platform is NativePlayer) {
      // Ham H.264 akışı, tamponsuz ve düşük gecikmeli (desteklenmeyen seçenek açılışı engellemesin).
      const options = [
        ('demuxer-lavf-format', 'h264'),
        ('demuxer-lavf-probesize', '32768'),
        ('demuxer-lavf-analyzeduration', '0'),
        ('cache', 'no'),
        ('untimed', 'yes'),
      ];
      for (final (key, value) in options) {
        try {
          await platform.setProperty(key, value);
        } catch (_) {}
      }
    }
    await player.setVolume(0);
    _video = VideoController(player);
    await player.open(Media('tcp://127.0.0.1:${server.port}'));
    _player = player;
  }

  /// Bağlantı döngüsü: kamera koparsa bekleyip yeniden dener (2, 4, 6, 8 sn).
  Future<void> _loop(CameraUid parsed) async {
    var attempt = 0;
    while (!_closed) {
      final client = LookcamClient(
        uid: parsed,
        password: password,
        manualIp: manualIp,
        videoState: lookcamStreamChoice(highQuality, streamOverride).$1,
        videoStream: lookcamStreamChoice(highQuality, streamOverride).$2,
      );
      _client = client;
      client.onStatus = (text) => status.value = text;
      client.onFrame = (frame) {
        lastFrameAt = DateTime.now();
        final level = battery.feed(frame.header, DateTime.now().millisecondsSinceEpoch / 1000.0);
        if (level != null) onBattery?.call(level);
        if (startsKeyFrame(frame.payload)) {
          _gop.clear();
          _gopBytes = 0;
        }
        if (_gop.isNotEmpty || startsKeyFrame(frame.payload)) {
          _gop.add(frame.payload);
          _gopBytes += frame.payload.length;
          if (_gopBytes > 6 * 1024 * 1024) {
            _gop.clear();
            _gopBytes = 0;
          }
        }
        for (final sink in List<Socket>.of(_sinks)) {
          try {
            sink.add(frame.payload);
          } catch (_) {
            _sinks.remove(sink);
          }
        }
      };
      final reason = await client.run();
      if (_closed) break;
      attempt = client.framesDelivered > 0 ? 1 : attempt + 1;
      final wait = math.min(2 * attempt, 8);
      status.value = '$reason - $wait sn sonra yeniden denenecek';
      for (var i = 0; i < wait * 5 && !_closed; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
    status.value = 'Kamera kapalı';
  }

  @override
  Widget buildPreview(BuildContext context) {
    final v = _video;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (v == null) const Center(child: CircularProgressIndicator()) else Video(controller: v, controls: NoVideoControls),
        Positioned(
          left: 8,
          bottom: 8,
          right: 8,
          child: ValueListenableBuilder<String>(
            valueListenable: status,
            builder: (context, text, _) => text == 'Canlı'
                ? const SizedBox.shrink()
                : Text(text, style: const TextStyle(color: Colors.white, backgroundColor: Colors.black54)),
          ),
        ),
      ],
    );
  }

  @override
  Future<Uint8List?> captureJpeg() async {
    if ((_client?.framesDelivered ?? 0) == 0) return null;
    return _player?.screenshot(format: 'image/jpeg');
  }

  @override
  Future<void> close() async {
    _closed = true;
    _client?.requestStop();
    await _player?.dispose();
    _player = null;
    _video = null;
    for (final sink in List<Socket>.of(_sinks)) {
      sink.destroy();
    }
    _sinks.clear();
    _gop.clear();
    _gopBytes = 0;
    await _server?.close();
    _server = null;
    if (Platform.isAndroid) await SystemChannel.bindToWifi(false);
  }
}

/// İstenecek görüntü (seviye, akış) (Windows: protocol.stream_choice; eski streamChoice): "Çekim akışı (deneme)" seçiliyse o akış; değilse
/// görüntü kalitesi: yüksek (1, 1), düşük (2, 2).
(int, int) lookcamStreamChoice(bool highQuality, int override) => switch (override) {
      1 => (1, 1),
      2 => (2, 2),
      3 => (2, 3),
      _ => highQuality ? (1, 1) : (2, 2),
    };
