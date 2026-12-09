/// LookCam / tcam ailesi Wi-Fi kameraların (CS2 PPPP) paketleri, akış birleştirme ve kare
/// ayırma. Windows programındaki sk/protocol.py ve sk/camera.py (DrwAssembler,
/// VideoFrameParser) ile AYNI kurallar; onlar da gerçek kamerada doğrulanmıştır.
library;

import 'dart:convert';
import 'dart:typed_data';

const int ppppMagic = 0xF1;
const int tP2pReq = 0x20, tLanSearch = 0x30;
const int tPunch = 0x41, tP2pRdy = 0x42, tP2pRdyAck = 0x43;
const int tDrw = 0xD0, tDrwAck = 0xD1;
const int tAlive = 0xE0, tAliveAck = 0xE1;
const int tClose = 0xF0;
const int devPort = 32100;
const int lanPort = 32108;
const int chVideo = 0;
const int chCmd = 1;
const List<int> envMagic = [0xA0, 0xAF, 0xAF, 0xAF];
const List<int> envTrailer = [0xF4, 0xF3, 0xF2, 0xF1];

const Map<String, String> _prefixMap = {
  '9': 'AHCC', 'B': 'BHCC', 'C': 'CHCC', 'F': 'FHBB', 'G': 'GHBB',
  'H': 'HHBB', 'I': 'IHBB', 'J': 'JHBB', 'K': 'KHBB', 'T': 'THBB', 'X': 'XHBB',
};

Uint8List ppppPacket(int type, [List<int> payload = const []]) =>
    Uint8List.fromList([ppppMagic, type, (payload.length >> 8) & 0xFF, payload.length & 0xFF, ...payload]);

bool _at(List<int> data, int i, List<int> mark) {
  if (i + mark.length > data.length) return false;
  for (var k = 0; k < mark.length; k++) {
    if (data[i + k] != mark[k]) return false;
  }
  return true;
}

/// JSON komutunu kameranın zarfına koyar. [now]: saniye cinsinden zaman (sınama için).
Uint8List mykjEncode(String jsonText, int tzHours, {int? now}) {
  final body = utf8.encode(jsonText);
  final buf = Uint8List(26 + body.length + 4);
  final view = ByteData.sublistView(buf);
  buf.setAll(0, envMagic);
  buf[4] = 0;
  buf[5] = tzHours & 0xFF;
  final t = (now ?? DateTime.now().millisecondsSinceEpoch ~/ 1000) + tzHours * 3600;
  view.setUint32(6, t & 0xFFFFFFFF, Endian.little);
  view.setUint32(10, (t >> 32) & 0xFFFFFFFF, Endian.little);
  view.setUint32(22, body.length, Endian.little);
  buf.setAll(26, body);
  buf.setAll(26 + body.length, envTrailer);
  return buf;
}

/// Zarflardaki JSON metinlerini çıkarır. Dönüş: (JSON listesi, kalan baytlar).
(List<String>, Uint8List) mykjExtract(List<int> data) {
  final out = <String>[];
  var i = 0;
  final n = data.length;
  final bytes = data is Uint8List ? data : Uint8List.fromList(data);
  final view = ByteData.sublistView(bytes);
  while (i + 26 <= n) {
    if (_at(bytes, i, envMagic)) {
      final length = view.getUint32(i + 22, Endian.little);
      if (length > 1000000) {
        i += 4;
        continue;
      }
      final start = i + 26;
      if (start + length > n) break;
      out.add(utf8.decode(bytes.sublist(start, start + length), allowMalformed: true));
      i = start + length;
      if (_at(bytes, i, envTrailer)) i += 4;
    } else {
      i++;
    }
  }
  return (out, Uint8List.fromList(bytes.sublist(i)));
}

Uint8List drwCommand(int channel, int index, String jsonText, int tzHours, {int? now}) =>
    ppppPacket(tDrw, [0xD1, channel, (index >> 8) & 0xFF, index & 0xFF, ...mykjEncode(jsonText, tzHours, now: now)]);

Uint8List drwAcknowledge(int channel, int index) =>
    ppppPacket(tDrwAck, [0xD1, channel, 0x00, 0x01, (index >> 8) & 0xFF, index & 0xFF]);

Uint8List drwSetup() => ppppPacket(tDrwAck, const [0xD1, 0x07, 0x00, 0x01, 0xAA, 0xAA]);

/// Kamera kimliği: "G123456ABCDE" ya da "GHBB-123456-ABCDE".
class CameraUid {
  const CameraUid(this.prefix, this.serial, this.suffix);
  final String prefix;
  final int serial;
  final String suffix;

  static CameraUid? parse(String? text) {
    final t = (text ?? '').trim().toUpperCase();
    if (t.contains('-')) {
      final parts = t.split('-');
      if (parts.length != 3) return null;
      final serial = int.tryParse(parts[1]);
      return serial == null ? null : CameraUid(parts[0], serial, parts[2]);
    }
    if (t.length < 8) return null;
    final prefix = _prefixMap[t[0]];
    final serial = int.tryParse(t.substring(1, 7));
    if (prefix == null || serial == null) return null;
    return CameraUid(prefix, serial, t.substring(7));
  }

  String get display => '$prefix-${serial.toString().padLeft(6, '0')}-$suffix';

  Uint8List get devicePayload {
    final buf = Uint8List(20);
    final pb = ascii.encode(prefix);
    buf.setAll(0, pb.take(4));
    final view = ByteData.sublistView(buf);
    view.setUint32(4, (serial >> 32) & 0xFFFFFFFF, Endian.big);
    view.setUint32(8, serial & 0xFFFFFFFF, Endian.big);
    final sb = ascii.encode(suffix);
    buf.setAll(12, sb.take(8));
    return buf;
  }

  Uint8List p2pRequestPayload(int localPort, {String? localIp}) {
    final buf = Uint8List(36);
    buf.setAll(0, ascii.encode(prefix).take(7));
    ByteData.sublistView(buf).setUint32(8, serial & 0xFFFFFFFF, Endian.big);
    buf.setAll(12, ascii.encode(suffix).take(7));
    buf[19] = 0x02;
    buf[20] = localPort & 0xFF;
    buf[21] = (localPort >> 8) & 0xFF;
    if (localIp != null) {
      final parts = localIp.split('.').map(int.tryParse).toList();
      if (parts.length == 4 && parts.every((p) => p != null && p >= 0 && p <= 255)) {
        for (var i = 0; i < 4; i++) {
          buf[22 + i] = parts[i]!;
        }
      }
    }
    return buf;
  }
}

/// Kameraya giden JSON komutları (alan sırası kameranın beklediği sıradır).
class LookcamCommands {
  static String _obj(List<(String, Object)> pairs) =>
      '{${pairs.map((p) => '${jsonEncode(p.$1)}:${jsonEncode(p.$2)}').join(',')}}';

  static String login(String password) => _obj([('pwd', password), ('cmd', 'LoginDev')]);

  static String appoint(String password, int tzHours, {int? now}) {
    final local = (now ?? DateTime.now().millisecondsSinceEpoch ~/ 1000) + tzHours * 3600;
    return _obj([
      ('state', 3), ('pwd', password), ('zone', tzHours), ('zone_s', tzHours * 3600), ('time', local), ('cmd', 'AppointDev'),
    ]);
  }

  static String deviceInfo() => _obj([('cmd', 'GetDevInfo')]);

  static String openVideo(int state, String password, int stream, int userId) => _obj([
        ('state', state), ('pwd', password), ('stream', stream), ('userid', userId), ('cmd', 'OpenVideo'),
      ]);
}

/// DRW paketlerini numarasına göre sıralar, tekrarları eler, kayıp boşlukları atlar.
class DrwAssembler {
  int? expected;
  final Map<int, List<int>> pending = {};
  double? pendingSince;
  int duplicates = 0;
  int lost = 0;
  static const int maxPending = 48;
  static const int maxAhead = 400;
  static const double maxWait = 0.3;

  static int _diff(int a, int b) {
    var d = (a - b) & 0xFFFF;
    if (d >= 0x8000) d -= 0x10000;
    return d;
  }

  /// Dönüş: (baytlar, boşluk atlandı mı). [now]: saniye.
  (Uint8List, bool) push(int index, List<int> body, double now) {
    final exp = expected;
    if (exp == null) {
      expected = (index + 1) & 0xFFFF;
      return (Uint8List.fromList(body), false);
    }
    final diff = _diff(index, exp);
    if (diff < 0) {
      duplicates++;
      return (Uint8List(0), false);
    }
    if (diff == 0) {
      final out = BytesBuilder(copy: false)..add(body);
      expected = (exp + 1) & 0xFFFF;
      _drain(out);
      if (pending.isEmpty) pendingSince = null;
      return (out.toBytes(), false);
    }
    if (pending.containsKey(index)) {
      duplicates++;
    } else {
      pending[index] = body;
      pendingSince ??= now;
    }
    final waited = now - (pendingSince ?? now);
    if (pending.length > maxPending || diff > maxAhead || waited > maxWait) return _skipGap();
    return (Uint8List(0), false);
  }

  void _drain(BytesBuilder out) {
    while (true) {
      final body = pending.remove(expected);
      if (body == null) break;
      out.add(body);
      expected = (expected! + 1) & 0xFFFF;
    }
  }

  (Uint8List, bool) _skipGap() {
    if (pending.isEmpty) return (Uint8List(0), false);
    int? bestKey;
    var bestDiff = 1 << 30;
    for (final key in pending.keys) {
      final d = _diff(key, expected!);
      if (d > 0 && d < bestDiff) {
        bestDiff = d;
        bestKey = key;
      }
    }
    if (bestKey == null) {
      pending.clear();
      pendingSince = null;
      return (Uint8List(0), false);
    }
    lost += bestDiff;
    expected = bestKey;
    final out = BytesBuilder(copy: false);
    _drain(out);
    if (pending.isEmpty) pendingSince = null;
    return (out.toBytes(), true);
  }
}

/// Bir video karesi (H.264, Annex-B baytları).
class LookcamFrame {
  LookcamFrame(this.header, this.payload, this.lossBefore);
  final Uint8List header;
  final Uint8List payload;

  /// Bu kareden önce paket kaybı oldu (görüntü bozuk olabilir).
  final bool lossBefore;
}

/// Kare biçimi: 01AFAFAF + 83 bayt başlık (uzunluk ofset 79, u32 LE) + yük + F4F3F2F1.
class VideoFrameParser {
  static const int headerSize = 83;
  static const int lenOff = 79;
  static const int maxPayload = 12 * 1024 * 1024;
  static const List<int> mark = [0x01, 0xAF, 0xAF, 0xAF];

  Uint8List _buf = Uint8List(0);
  bool lossPending = false;
  int framesParsed = 0;
  int resyncs = 0;

  void reset() {
    _buf = Uint8List(0);
    lossPending = false;
  }

  int _find(int from, int total) {
    for (var i = from; i + 4 <= total; i++) {
      if (_buf[i] == 0x01 && _buf[i + 1] == 0xAF && _buf[i + 2] == 0xAF && _buf[i + 3] == 0xAF) return i;
    }
    return -1;
  }

  List<LookcamFrame> append(List<int> data, {bool gapBefore = false}) {
    if (gapBefore) {
      if (_buf.isNotEmpty) resyncs++;
      _buf = Uint8List(0);
      lossPending = true;
    }
    if (data.isNotEmpty) {
      final joined = Uint8List(_buf.length + data.length)
        ..setAll(0, _buf)
        ..setAll(_buf.length, data);
      _buf = joined;
    }
    final frames = <LookcamFrame>[];
    var pos = 0;
    final total = _buf.length;
    final view = ByteData.sublistView(_buf);
    while (true) {
      final m = _find(pos, total);
      if (m < 0) {
        final tail = total - 3;
        if (tail > pos) pos = tail;
        break;
      }
      if (m > pos) resyncs++;
      pos = m;
      if (total - pos < headerSize) break;
      final plen = view.getUint32(pos + lenOff, Endian.little);
      if (plen <= 0 || plen > maxPayload) {
        pos += 4;
        continue;
      }
      final end = pos + headerSize + plen;
      if (total < end + 4) break;
      if (_at(_buf, end, envTrailer)) {
        frames.add(LookcamFrame(
          Uint8List.fromList(_buf.sublist(pos, pos + headerSize)),
          Uint8List.fromList(_buf.sublist(pos + headerSize, end)),
          lossPending,
        ));
        lossPending = false;
        framesParsed++;
        pos = end + 4;
      } else {
        resyncs++;
        lossPending = true;
        pos += 4;
      }
    }
    if (pos > 0) _buf = Uint8List.fromList(_buf.sublist(pos < 0 ? 0 : pos));
    return frames;
  }
}
