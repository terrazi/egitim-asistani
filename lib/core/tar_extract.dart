import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Küçük USTAR (tar) okuyucu. Yalnızca normal dosya ve klasörleri açar;
/// "../" içeren veya mutlak yollar atlanır. Ek paket gerektirmez.
///
/// [paths] arka arkaya eklenmiş parçalardır (paket.tar.001, .002 ...); tek
/// dosya da olabilir. Senkron çalışır; `Isolate.run` içinde çağır.
/// Dönüş: açılan dosya sayısı. [onProgress] ~8 MB'ta bir (okunan, toplam) bildirir.
int extractTarFiles(List<String> paths, String outDir, {void Function(int done, int total)? onProgress}) {
  final reader = _ChainReader(paths);
  var total = 0;
  for (final p in paths) {
    try {
      total += File(p).lengthSync();
    } catch (_) {}
  }
  var done = 0, lastReport = 0;
  void progress(int n) {
    done += n;
    if (onProgress != null && done - lastReport >= 8 << 20) {
      lastReport = done;
      onProgress(done, total);
    }
  }

  try {
    var count = 0;
    final header = Uint8List(512);
    final buf = Uint8List(1 << 20);
    while (true) {
      if (!reader.readFully(header)) break;
      if (header.every((b) => b == 0)) break; // arşiv sonu
      final name = _field(header, 0, 100);
      final prefix = _field(header, 345, 155);
      final size = _octal(header, 124, 12);
      final type = header[156];
      final padding = (size + 511) ~/ 512 * 512 - size;
      final rel = _safeRelative(prefix.isEmpty ? name : '$prefix/$name');

      final isFile = type == 0x30 /* '0' */ || type == 0;
      final isDir = type == 0x35 /* '5' */;
      if (rel != null && isFile) {
        final f = File('$outDir/$rel');
        f.parent.createSync(recursive: true);
        final tmp = File('${f.path}.part');
        final out = tmp.openSync(mode: FileMode.write);
        try {
          var left = size;
          while (left > 0) {
            final n = reader.read(buf, math.min(buf.length, left));
            if (n <= 0) throw const FileSystemException('Paket eksik (parçaların hepsi seçilmeli)');
            out.writeFromSync(buf, 0, n);
            left -= n;
            progress(n);
          }
        } finally {
          out.closeSync();
        }
        if (f.existsSync()) f.deleteSync();
        tmp.renameSync(f.path);
        count++;
      } else {
        if (rel != null && isDir) Directory('$outDir/$rel').createSync(recursive: true);
        reader.skip(size);
      }
      reader.skip(padding);
    }
    onProgress?.call(total, total);
    return count;
  } finally {
    reader.close();
  }
}

/// Tek tar dosyası için kısayol.
int extractTarFile(String tarPath, String outDir) => extractTarFiles([tarPath], outDir);

/// Birden çok dosyayı tek akış gibi okur.
class _ChainReader {
  _ChainReader(this.paths);
  final List<String> paths;
  int _index = -1;
  RandomAccessFile? _current;

  RandomAccessFile? _file() {
    while (true) {
      final c = _current;
      if (c != null) return c;
      _index++;
      if (_index >= paths.length) return null;
      _current = File(paths[_index]).openSync();
    }
  }

  /// En fazla [max] bayt okur; akış bittiyse 0 döner.
  int read(Uint8List buf, int max) {
    while (true) {
      final f = _file();
      if (f == null) return 0;
      final n = f.readIntoSync(buf, 0, max);
      if (n > 0) return n;
      f.closeSync();
      _current = null;
    }
  }

  /// Tamponu doldurur; akış en başta bittiyse false.
  bool readFully(Uint8List buf) {
    var filled = 0;
    while (filled < buf.length) {
      final f = _file();
      if (f == null) {
        if (filled == 0) return false;
        throw const FileSystemException('Paket beklenmedik şekilde bitti');
      }
      final n = f.readIntoSync(buf, filled, buf.length);
      if (n <= 0) {
        f.closeSync();
        _current = null;
        continue;
      }
      filled += n;
    }
    return true;
  }

  void skip(int count) {
    final tmp = Uint8List(8192);
    var left = count;
    while (left > 0) {
      final n = read(tmp, math.min(tmp.length, left));
      if (n <= 0) throw const FileSystemException('Paket beklenmedik şekilde bitti');
      left -= n;
    }
  }

  void close() {
    _current?.closeSync();
    _current = null;
  }
}

String _field(Uint8List b, int offset, int length) {
  var end = offset;
  while (end < offset + length && b[end] != 0) {
    end++;
  }
  return utf8.decode(b.sublist(offset, end), allowMalformed: true).trim();
}

int _octal(Uint8List b, int offset, int length) {
  final s = _field(b, offset, length).replaceAll(' ', '');
  return s.isEmpty ? 0 : int.parse(s, radix: 8);
}

String? _safeRelative(String path) {
  var s = path.replaceAll('\\', '/');
  while (s.startsWith('./')) {
    s = s.substring(2);
  }
  while (s.endsWith('/')) {
    s = s.substring(0, s.length - 1);
  }
  if (s.isEmpty || s.startsWith('/') || s.split('/').contains('..')) return null;
  return s;
}
