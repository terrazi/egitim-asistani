import 'dart:io';
import 'dart:typed_data';

import 'package:egitim_asistani/audio/speech_text.dart';
import 'package:egitim_asistani/core/tar_extract.dart';
import 'package:egitim_asistani/audio/interrupt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Seslendirme parçaları', () {
    test('cümlelere bölünür ve okunuşa hazırlanır', () {
      expect(
        speechChunks('3. ünite [K1] önemlidir. İkinci cümle.'),
        ['üçüncü ünite önemlidir.', 'İkinci cümle.'],
      );
    });

    test('çok uzun cümle virgüllerden bölünür', () {
      final parts = List.generate(12, (i) => 'bu bir uzun parça numara $i');
      final chunks = speechChunks('${parts.join(', ')}.');
      expect(chunks.length, greaterThan(1));
      for (final c in chunks) {
        expect(c.length, lessThanOrEqualTo(220));
      }
      expect(chunks.join(', '), '${parts.join(', ')}.');
    });
  });

  group('Konuşma tanıma temizliği', () {
    test('Whisper uydurmaları atılır', () {
      expect(cleanTranscript('Altyazı M.K.'), '');
      expect(cleanTranscript('İzlediğiniz için teşekkürler.'), '');
    });

    test('ses etiketleri silinir, soru korunur', () {
      expect(cleanTranscript('[Müzik] Fotosentez nedir?'), 'Fotosentez nedir?');
    });
  });

  group('Ses verisi', () {
    test('Whisper için başa ve sona sessizlik eklenir', () {
      final padded = padForWhisper(Float32List.fromList([0.5, 0.5]), 16000);
      expect(padded.length, 4000 + 2 + 16000);
      expect(padded[4000], 0.5);
      expect(padded.last, 0);
    });

    test('16 bit PCM dönüşümü ve kırpma', () {
      final pcm = floatToPcm16(Float32List.fromList([0, 1, -1, 2]));
      expect(pcm.buffer.asInt16List(pcm.offsetInBytes, 4), [0, 32767, -32767, 32767]);
    });
  });

  group('Tar açma', () {
    test('klasörler ve dosyalar açılır', () {
      final out = Directory.systemTemp.createTempSync('tar_test');
      try {
        final n = extractTarFile('test/veri/ornek.tar', out.path);
        expect(n, 4);
        expect(File('${out.path}/phontab').readAsStringSync(), 'phon');
        expect(File('${out.path}/lang/trk/tr').readAsStringSync(), 'name turkish\nlanguage tr\n');
        expect(File('${out.path}/voices/!v/m1').readAsStringSync(), 'variant');
        expect(File('${out.path}/bos').lengthSync(), 0);
      } finally {
        out.deleteSync(recursive: true);
      }
    });
  });

  group('Söz kesme', () {
    test('devam, dur ve yeni soru ayırt edilir', () {
      expect(classifyInterrupt('Kaldığın yerden devam et'), InterruptIntent.devam);
      expect(classifyInterrupt('devam'), InterruptIntent.devam);
      expect(classifyInterrupt('Tamam, anlatmaya devam edebilirsin.'), InterruptIntent.devam);
      expect(classifyInterrupt('Dur.'), InterruptIntent.dur);
      expect(classifyInterrupt('bir dakika'), InterruptIntent.dur);
      expect(classifyInterrupt('Fotosentezin devamı nedir?'), InterruptIntent.yeniSoru);
      expect(classifyInterrupt('Peki mitoz nerede görülür?'), InterruptIntent.yeniSoru);
      expect(classifyInterrupt('  '), InterruptIntent.bos);
    });

    test('asistanın kendi sesinin yankısı söz kesme sayılmaz', () {
      const spoken = ['Fotosentez yeşil bitkilerin besin üretme sürecidir.', 'Kloroplastta gerçekleşir.'];
      expect(looksLikeEcho('fotosentez yeşil bitkilerin besin', spoken), isTrue);
      expect(looksLikeEcho('mitoz nerede görülür', spoken), isFalse);
    });
  });
}
