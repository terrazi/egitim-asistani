/// Sınav bölümünün sesli komutları (Windows programındaki COMMANDS tablosuyla aynı söylenişler).
/// Aynı işler ekrandaki düğmelerle de yapılır.
library;

import 'exam_say.dart';
import 'shortcuts.dart';

enum ExamCommand {
  scan, stop, pdf, repeat, clear, status,
  /// Otomatik tarama: soru kamerada görülünce / süre dolunca taramalar kendiliğinden başlar.
  auto,
  // okuma komutları ve bölümler (eski iPhone Sesli Kontrol'deki komutlar)
  review, last, missing, endSection, end, help, sayAgain,
  // sesle soru okuma (eski iPhone Sesli Kontrol)
  dictate, heard, deleteLast, renumber, deleteNumber,
  /// "Soruyu çek": kameranın önündeki tek soru çekilir ve yalnız o cevaplanır.
  capture,
  /// "Beşinci sorunun cevabını tekrarla": numara [examAnswerNumber] ile okunur.
  answer,
  /// Rapor, ses seviyesi ve kamera ayarı komutları ("şarj durumu", "sesi kıs", "önizlemeyi kapat"): adı [examNamedCommand] verir.
  named,
  // sorulan soruya cevaplar (yalnız soru sorulmuşken geçerlidir)
  yes, no, goOn, again, finish,
}

/// Sorulan soruya cevap olan komutlar ve akıştaki adları.
const Map<ExamCommand, String> examReplyNames = {
  ExamCommand.yes: 'yes',
  ExamCommand.no: 'no',
  ExamCommand.goOn: 'continue',
  ExamCommand.again: 'again',
  ExamCommand.finish: 'finish',
};

const Map<ExamCommand, String> examCommandPhrases = {
  ExamCommand.scan: 'taramayı başlat, tarama başlat, taramaya başla, başlat',
  ExamCommand.stop: 'durdur, dur, iptal',
  ExamCommand.pdf: "pdf gönder, dosyayı gönder, pdf'i gönder",
  ExamCommand.repeat: 'tekrar oku, cevapları oku, yeniden oku',
  ExamCommand.clear: 'yeni test, testi sıfırla',
  ExamCommand.status: 'durum nedir, durum',
  ExamCommand.auto: 'otomatik taramayı başlat, otomatik başlat, sınavı başlat',
  ExamCommand.review: 'cevapları tekrarla, cevapları baştan oku',
  ExamCommand.last: 'son cevabı tekrarla, son cevabı oku',
  ExamCommand.missing: 'cevapsız soruları söyle, cevapsız sorular',
  ExamCommand.endSection: 'bölümü tamamla, bölümü bitir',
  ExamCommand.end: 'testi bitir, testi tamamla, sınavı bitir',
  ExamCommand.help: 'yardım, komutları say',
  ExamCommand.sayAgain: 'bir daha söyle, yeniden söyle, tekrar söyle, anlamadım, duyamadım',
  ExamCommand.capture: 'soruyu çek, soru çek, tek soru çek, bu soruyu çek',
  ExamCommand.dictate: 'soru oku, soruyu oku, soru okuyacağım, soruyu okuyacağım',
  ExamCommand.heard: 'ne duydun, ne anladın',
  ExamCommand.deleteLast: 'son soruyu sil, son kaydı sil',
  ExamCommand.renumber: 'numarayı düzelt, numara düzelt, numarayı değiştir, soru numarasını değiştir',
  ExamCommand.deleteNumber: 'soru sil, bir soruyu sil, soruyu sil',
  ExamCommand.yes: 'evet, bitirmek istiyorum',
  ExamCommand.no: 'hayır',
  ExamCommand.goOn: 'devam',
  ExamCommand.again: 'tekrar',
  ExamCommand.finish: 'bitir',
};

const Map<String, String> _plain = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u'};

/// Küçük harf, Türkçe harfler sadeleşmiş, noktalama atılmış sözcükler.
List<String> commandWords(String text) {
  final lower = text.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
  final buf = StringBuffer();
  for (final ch in lower.split('')) {
    final c = _plain[ch] ?? ch;
    if (RegExp(r'[a-z0-9]').hasMatch(c)) {
      buf.write(c);
    } else if (ch == "'" || ch == '’') {
      // "pdf'i" -> "pdfi"
    } else {
      buf.write(' ');
    }
  }
  return buf.toString().split(' ').where((w) => w.isNotEmpty).toList();
}

final List<(ExamCommand, List<String>)> _table = () {
  final out = <(ExamCommand, List<String>)>[];
  for (final e in examCommandPhrases.entries) {
    for (final phrase in e.value.split(',')) {
      out.add((e.key, commandWords(phrase)));
    }
  }
  // Uzun söyleniş önce denensin ("taramayı başlat", "başlat"tan önce).
  out.sort((a, b) => b.$2.length.compareTo(a.$2.length));
  return out;
}();

/// Duyulan söz bir komut mu? Kısa sözlerde (en çok 4 sözcük) söyleniş sözcük sözcük aranır;
/// uzun cümleler komut sayılmaz (okunan cevabın yankısı yanlışlıkla komut olmasın).
ExamCommand? examCommandOf(String heard) {
  final words = commandWords(heard);
  if (examAnswerNumber(heard) != null) return ExamCommand.answer;
  if (examNamedCommand(heard) != null) return ExamCommand.named;
  if (words.isEmpty || words.length > 4) return null;
  for (final (command, phrase) in _table) {
    for (var i = 0; i + phrase.length <= words.length; i++) {
      var same = true;
      for (var k = 0; k < phrase.length; k++) {
        if (words[i + k] != phrase[k]) {
          same = false;
          break;
        }
      }
      if (same) return command;
    }
  }
  return null;
}

/// "Beşinci sorunun cevabını tekrarla", "5. sorunun cevabını oku", "yirmi bir numaralı sorunun cevabını tekrarla",
/// "soru beş cevabını tekrarla" → soru numarası; böyle bir komut değilse null.
int? examAnswerNumber(String heard) {
  final words = commandWords(heard);
  if (words.length < 3 || words.length > 7) return null;
  final ci = words.indexWhere((w) => w == 'cevabini' || w == 'cevabi');
  if (ci < 1) return null;
  final verb = ci + 1 < words.length ? words[ci + 1] : '';
  if (words.last != 'cevabi' && verb != 'tekrarla' && verb != 'oku' && verb != 'soyle') return null;
  final head = words.sublist(0, ci);
  if (!head.any((w) => w == 'sorunun' || w == 'soru' || w == 'sorusunun')) return null;
  return spokenNumber([for (final w in head) if (w != 'sorunun' && w != 'soru' && w != 'sorusunun' && w != 'numarali') w]);
}


final List<(String, List<String>)> _namedTable = () {
  final out = <(String, List<String>)>[];
  for (final table in [passageCaptureCommands, passageCancelCommands, resendCommands, settingCommands, framingCommands, volumeCommandPhrases(), reportCommands, videoSecondsPhrases(), trialCommands, shortcutCommands]) {
    for (final e in table.entries) {
      for (final phrase in e.value.split(',')) {
        out.add((e.key, commandWords(phrase)));
      }
    }
  }
  // Uzun söyleniş önce denensin ("ses seviyesi kaç", "ses seviyesi"nden önce).
  out.sort((a, b) => b.$2.length.compareTo(a.$2.length));
  return out;
}();

/// Rapor, ses seviyesi, kamera ayarı ve öteki adlandırılmış komutların adı: "report:battery", "volume:50", "volume:up", "set:preview:0",
/// "resend", "view_check", "capture_passage"; değilse null.
/// Söz en çok altı sözcük olmalı ve söyleniş sözcük sözcük geçmelidir (soru metni komut sayılmasın).
String? examNamedCommand(String heard) {
  final words = commandWords(heard);
  if (words.isEmpty || words.length > 6) return null;
  for (final (name, phrase) in _namedTable) {
    for (var i = 0; i + phrase.length <= words.length; i++) {
      var same = true;
      for (var k = 0; k < phrase.length; k++) {
        if (words[i + k] != phrase[k]) {
          same = false;
          break;
        }
      }
      if (same) return name;
    }
  }
  return null;
}
