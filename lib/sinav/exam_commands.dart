/// Sınav bölümünün sesli komutları (Windows programındaki COMMANDS tablosuyla aynı söylenişler).
/// Aynı işler ekrandaki düğmelerle de yapılır.
library;

enum ExamCommand { scan, stop, pdf, repeat, clear, status }

const Map<ExamCommand, String> examCommandPhrases = {
  ExamCommand.scan: 'taramayı başlat, tarama başlat, taramaya başla, başlat',
  ExamCommand.stop: 'durdur, dur, iptal',
  ExamCommand.pdf: "pdf gönder, dosyayı gönder, pdf'i gönder",
  ExamCommand.repeat: 'tekrar oku, cevapları oku, yeniden oku',
  ExamCommand.clear: 'yeni test, testi sıfırla',
  ExamCommand.status: 'durum nedir, durum',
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
