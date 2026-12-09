/// Soru PDF'inin sayfalarını yapay zekaya gidecek biçime çevirir: her sayfa için bir görüntü
/// (JPEG, ~150 dpi) ve varsa sayfanın metni. Windows programı da PDF'i modellere sayfa
/// görüntüsü + metin olarak verir (sk/openai.py, sk/claude.py, sk/modal.py: _pdf_parts).
library;

import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as im;
import 'package:pdfrx/pdfrx.dart' show PdfDocument, PdfPage;

class PdfPageShot {
  const PdfPageShot(this.jpeg, this.text);
  final Uint8List jpeg;
  final String text;
}

/// Sayfa görüntüsünün uzun kenarı en çok bu kadar piksel olur (A4, 150 dpi ≈ 1754).
const int pdfPageLongSide = 1800;

Future<String> _text(PdfPage page) async {
  try {
    final dynamic t = await page.loadText();
    if (t == null) return '';
    return ((t.fullText as String?) ?? '').trim();
  } catch (_) {
    return '';
  }
}

Future<Uint8List?> _image(PdfPage page) async {
  final long = page.width > page.height ? page.width : page.height;
  if (long <= 0) return null;
  final scale = pdfPageLongSide / long;
  final img = await page.render(fullWidth: page.width * scale, fullHeight: page.height * scale);
  if (img == null) return null;
  final int w = img.width, h = img.height;
  final Uint8List bgra;
  try {
    bgra = Uint8List.fromList(img.pixels);
  } finally {
    img.dispose();
  }
  return Isolate.run(() {
    final image = im.Image.fromBytes(
      width: w,
      height: h,
      bytes: bgra.buffer,
      bytesOffset: bgra.offsetInBytes,
      numChannels: 4,
      order: im.ChannelOrder.bgra,
    );
    return im.encodeJpg(image, quality: 85);
  });
}

/// PDF'in bütün sayfaları. [onPage]: ilerleme (okunan sayfa, toplam). [cancelled] doğru olursa durur.
Future<List<PdfPageShot>> readPdfPages(
  String path, {
  void Function(int done, int total)? onPage,
  bool Function()? cancelled,
}) async {
  final doc = await PdfDocument.openFile(path);
  try {
    final out = <PdfPageShot>[];
    final total = doc.pages.length;
    for (var i = 0; i < total; i++) {
      if (cancelled?.call() ?? false) break;
      final page = doc.pages[i];
      final jpeg = await _image(page);
      final text = await _text(page);
      if (jpeg != null) out.add(PdfPageShot(jpeg, text));
      onPage?.call(i + 1, total);
    }
    return out;
  } finally {
    await doc.dispose();
  }
}
