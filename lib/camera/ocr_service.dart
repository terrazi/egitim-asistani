import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart'
    show InputImage, TextRecognitionScript, TextRecognizer;
import 'package:path_provider/path_provider.dart';

import 'question_split.dart';

/// Cihaz içi OCR (Google ML Kit, Latin alfabesi; Türkçe harfler dahil).
/// İnternet gerektirmez.
class OcrService {
  final TextRecognizer _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  Future<String> readFile(String path) async {
    final result = await _recognizer.processImage(InputImage.fromFilePath(path));
    return result.text;
  }

  Future<String> readImageBytes(Uint8List bytes, {String ext = 'jpg'}) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ocr_${DateTime.now().microsecondsSinceEpoch}.$ext');
    await file.writeAsBytes(bytes, flush: true);
    try {
      return await readFile(file.path);
    } finally {
      // Görüntü saklanmaz; yalnızca okunan metin kullanılır.
      if (await file.exists()) await file.delete();
    }
  }

  /// Satırları görüntüdeki yerleriyle okur (soruları ayırmak için).
  Future<({String text, List<OcrLine> lines, double width, double height})> readImageLines(Uint8List bytes) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ocr_${DateTime.now().microsecondsSinceEpoch}.jpg');
    await file.writeAsBytes(bytes, flush: true);
    try {
      final result = await _recognizer.processImage(InputImage.fromFilePath(file.path));
      final lines = <OcrLine>[
        for (final b in result.blocks)
          for (final l in b.lines)
            OcrLine(l.text, l.boundingBox.left, l.boundingBox.top, l.boundingBox.right, l.boundingBox.bottom),
      ];
      var size = jpegSize(bytes);
      final maxRight = lines.isEmpty ? 0.0 : lines.map((l) => l.right).reduce(math.max);
      final maxBottom = lines.isEmpty ? 0.0 : lines.map((l) => l.bottom).reduce(math.max);
      if (size == null) {
        size = (width: maxRight * 1.02 + 1, height: maxBottom * 1.02 + 1);
      } else if (maxRight > size.width * 1.05 || maxBottom > size.height * 1.05) {
        size = (width: size.height, height: size.width); // yön bilgisi tutmadıysa
      }
      return (text: result.text, lines: lines, width: size.width, height: size.height);
    } finally {
      // Görüntü saklanmaz; yalnızca okunan metin kullanılır.
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> close() => _recognizer.close();
}
