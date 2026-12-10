import 'dart:io';
import 'dart:math' as math;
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

  /// Karedeki satırlar tam kutularıyla ve yazının eğimi (eski TextTilt: satırların köşe noktalarından ortanca açı). Bakış sonucu
  /// ([questionSight]) bunlarla birlikte döner.
  Future<QuestionSight> readSight(Uint8List bytes, int width, int height, {String ext = 'jpg'}) async {
    final sight = QuestionSight();
    if (width <= 0 || height <= 0) return questionSight(const []);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/bakis_${DateTime.now().microsecondsSinceEpoch}.$ext');
    await file.writeAsBytes(bytes, flush: true);
    try {
      final result = await _recognizer.processImage(InputImage.fromFilePath(file.path));
      final spot = <SpotLine>[];
      final full = <(String, double, double, double, double)>[];
      final angles = <(double, double)>[];
      for (final block in result.blocks) {
        for (final line in block.lines) {
          final b = line.boundingBox;
          spot.add(SpotLine(line.text, b.top / height, b.center.dx / width, b.left / width, b.right / width));
          full.add((line.text, b.left / width, b.top / height, b.right / width, b.bottom / height));
          final c = line.cornerPoints;
          if (c.length >= 2) {
            final dx = (c[1].x - c[0].x).toDouble(), dy = (c[1].y - c[0].y).toDouble();
            if (dx != 0 || dy != 0) angles.add((math.atan2(-dy, dx) * 180 / math.pi, b.width / width));
          }
        }
      }
      final out = questionSight(spot);
      out.full = full;
      out.tilt = tiltOf(angles);
      return out;
    } catch (_) {
      return sight;
    } finally {
      if (await file.exists()) await file.delete();
    }
  }

  /// Satırların ortanca eğimi (en az dört geniş satır).
  static double? tiltOf(List<(double, double)> lines) {
    final angles = [for (final l in lines) if (l.$2 >= 0.15) l.$1]..sort();
    if (angles.length < 4) return null;
    final mid = angles.length ~/ 2;
    return angles.length.isOdd ? angles[mid] : (angles[mid - 1] + angles[mid]) / 2;
  }

  Future<void> close() => _recognizer.close();
}
