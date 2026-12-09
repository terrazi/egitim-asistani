/// Tarama karelerinden (JPEG) çok sayfalı PDF: her kare kendi sayfasında, yeniden
/// sıkıştırılmadan. Windows programındaki sk/pdfwrap.py (jpegs_to_pdf) ile aynı yapı;
/// kayıt klasörüne "tarama_SSDDSS.pdf" olarak yazılır.
library;

import 'dart:convert';
import 'dart:typed_data';

const double _dpi = 150.0;

/// (genişlik, yükseklik, bileşen sayısı); JPEG değilse ya da desteklenmiyorsa null.
(int, int, int)? jpegInfo(Uint8List data) {
  if (data.length < 4 || data[0] != 0xFF || data[1] != 0xD8) return null;
  var i = 2;
  final n = data.length;
  while (i + 4 <= n) {
    if (data[i] != 0xFF) {
      i++;
      continue;
    }
    final marker = data[i + 1];
    if (marker == 0xFF) {
      i++;
      continue;
    }
    if (marker == 0x01 || marker == 0xD8 || (marker >= 0xD0 && marker <= 0xD7)) {
      i += 2;
      continue;
    }
    if (marker == 0xD9) break;
    final length = (data[i + 2] << 8) | data[i + 3];
    if (marker >= 0xC0 && marker <= 0xCF && marker != 0xC4 && marker != 0xC8 && marker != 0xCC) {
      if (i + 10 > n) break;
      final precision = data[i + 4];
      final height = (data[i + 5] << 8) | data[i + 6];
      final width = (data[i + 7] << 8) | data[i + 8];
      final comps = data[i + 9];
      if (precision != 8 || width == 0 || height == 0 || (comps != 1 && comps != 3)) return null;
      return (width, height, comps);
    }
    i += 2 + length;
  }
  return null;
}

String _num(double v) {
  final r = (v * 100).round() / 100;
  return r == r.roundToDouble() ? r.toStringAsFixed(1) : r.toString();
}

/// Her JPEG'i kendi sayfasına koyar. Geçersiz kareler atlanır; hiç geçerli kare yoksa null.
Uint8List? jpegsToPdf(List<Uint8List> jpegs, {String title = ''}) {
  final pages = <(Uint8List, (int, int, int))>[];
  for (final j in jpegs) {
    final info = jpegInfo(j);
    if (info != null) pages.add((j, info));
  }
  if (pages.isEmpty) return null;
  final safeTitle = String.fromCharCodes(
    title.codeUnits.where((c) => c >= 32 && c < 127 && c != 0x28 && c != 0x29 && c != 0x5C).take(80),
  );
  final count = pages.length;
  final pageNums = [for (var i = 0; i < count; i++) 3 + 3 * i];
  final infoNum = 3 + 3 * count;
  final parts = <(int, List<int>)>[
    (1, ascii.encode('<< /Type /Catalog /Pages 2 0 R >>')),
    (2, ascii.encode('<< /Type /Pages /Kids [${pageNums.map((k) => '$k 0 R').join(' ')}] /Count $count >>')),
  ];
  for (var i = 0; i < count; i++) {
    final k = pageNums[i];
    final jpeg = pages[i].$1;
    final (width, height, comps) = pages[i].$2;
    final pw = _num(width * 72.0 / _dpi), ph = _num(height * 72.0 / _dpi);
    final cs = comps == 3 ? '/DeviceRGB' : '/DeviceGray';
    final content = ascii.encode('q $pw 0 0 $ph 0 0 cm /Im0 Do Q');
    parts.add((
      k,
      ascii.encode('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $pw $ph] '
          '/Resources << /XObject << /Im0 ${k + 1} 0 R >> >> /Contents ${k + 2} 0 R >>'),
    ));
    parts.add((
      k + 1,
      [
        ...ascii.encode('<< /Type /XObject /Subtype /Image /Width $width /Height $height /ColorSpace $cs '
            '/BitsPerComponent 8 /Filter /DCTDecode /Length ${jpeg.length} >>\nstream\n'),
        ...jpeg,
        ...ascii.encode('\nendstream'),
      ],
    ));
    parts.add((k + 2, [...ascii.encode('<< /Length ${content.length} >>\nstream\n'), ...content, ...ascii.encode('\nendstream')]));
  }
  parts.add((infoNum, ascii.encode('<< /Producer (Egitim Asistanim)${safeTitle.isEmpty ? '' : ' /Title ($safeTitle)'} >>')));
  final out = BytesBuilder(copy: false);
  out.add(ascii.encode('%PDF-1.4\n'));
  out.add([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);
  final offsets = <int, int>{};
  for (final (id, body) in parts) {
    offsets[id] = out.length;
    out.add(ascii.encode("$id 0 obj\n"));
    out.add(body);
    out.add(ascii.encode('\nendobj\n'));
  }
  final xref = out.length;
  out.add(ascii.encode('xref\n0 ${parts.length + 1}\n0000000000 65535 f \n'));
  for (final (id, _) in parts) {
    out.add(ascii.encode('${offsets[id]!.toString().padLeft(10, '0')} 00000 n \n'));
  }
  out.add(ascii.encode('trailer\n<< /Size ${parts.length + 1} /Root 1 0 R /Info $infoNum 0 R >>\nstartxref\n$xref\n%%EOF\n'));
  return out.toBytes();
}
