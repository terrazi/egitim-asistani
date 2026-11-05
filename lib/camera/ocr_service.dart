import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart'
    show InputImage, TextRecognitionScript, TextRecognizer;
import 'package:path_provider/path_provider.dart';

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

  Future<void> close() => _recognizer.close();
}
