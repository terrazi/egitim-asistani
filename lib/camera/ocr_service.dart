import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart'
    show InputImage, TextRecognitionScript, TextRecognizer;
import 'package:path_provider/path_provider.dart';

import '../sinav/question_spotter.dart';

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

  /// Karedeki satırlar, konumlarıyla (0–1; otomatik taramada "soru görüldü" kuralı için). [width] ve [height]: görüntünün boyutu.
  Future<List<SpotLine>> readLines(Uint8List bytes, int width, int height, {String ext = 'jpg'}) async {
    if (width <= 0 || height <= 0) return const [];
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/bakis_${DateTime.now().microsecondsSinceEpoch}.$ext');
    await file.writeAsBytes(bytes, flush: true);
    try {
      final result = await _recognizer.processImage(InputImage.fromFilePath(file.path));
      return [
        for (final block in result.blocks)
          for (final line in block.lines)
            SpotLine(
              line.text,
              line.boundingBox.top / height,
              line.boundingBox.center.dx / width,
              line.boundingBox.left / width,
              line.boundingBox.right / width,
            ),
      ];
    } finally {
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> close() => _recognizer.close();
}
