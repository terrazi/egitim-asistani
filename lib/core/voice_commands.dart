/// Sesli kumanda: söylenen (ya da yazılan) cümle bir komutsa tanınır, değilse soru
/// olarak bırakılır. Komut, bilinen bir hedefle birlikte bir buyruk ("aç", "kapat",
/// "git", "göster", "başlat"…) içermelidir: "Ayarlar nedir?" ya da "fotosentezi aç"
/// (açıkla anlamında) soru sayılır.
library;

import 'turkish_text.dart';

enum CommandAction {
  // ekranlar
  openAssistant,
  openBooks,
  openKnowledge,
  openSettings,
  openMistakes,
  openPractice,
  openHistory,
  openCamera,
  openScan,
  goBack,
  // ayarlar
  setFast,
  setFull,
  setAuto,
  deepOn,
  deepOff,
  autoSpeakOn,
  autoSpeakOff,
  systemVoiceOn,
  systemVoiceOff,
  conversationOn,
  conversationOff,
  speakFaster,
  speakSlower,
  languageTr,
  languageEn,
  languageAuto,
  onlineOn,
  onlineOff,
  // okuma ve cevap
  stop,
  resume,
  repeat,
  why,
  // kamera / toplu tarama
  capture,
  finishScan,
  addBook,
  backup,
}

class VoiceCommand {
  const VoiceCommand(this.action, this.confirmation);
  final CommandAction action;

  /// Sesli onay ("Ayarlar açıldı").
  final String confirmation;
}

final RegExp _verbOpen = RegExp(r'\b(ac|acar misin|acsana|acin|gir|git|gec|goster|getir|bak|baslat|basla|kullan|yap|calistir|dön|don)\w*');
final RegExp _verbClose = RegExp(r'\b(kapat|kapa|durdur|iptal|kaldir|birak|cik)\w*');

bool _has(String f, String pattern) => RegExp(pattern).hasMatch(f);

/// [text] bir komutsa tanır; değilse null.
VoiceCommand? parseCommand(String text) {
  final f = trFold(text);
  if (f.isEmpty || f.split(' ').length > 9) return null; // uzun cümleler sorudur
  if (text.contains('?') && !_has(f, r'\b(acar misin|kapatir misin|gider misin|gosterir misin)\b')) return null;
  final open = _verbOpen.hasMatch(f);
  final close = _verbClose.hasMatch(f);

  // ---- okuma denetimi (tek sözcük yeter)
  if (_has(f, r'^(dur|sus|yeter|sessiz ol|durdur)$')) return const VoiceCommand(CommandAction.stop, '');
  if (_has(f, r'^(devam|devam et|kaldigin yerden devam( et)?)$')) return const VoiceCommand(CommandAction.resume, '');
  if (_has(f, r'^(tekrar (oku|soyle|et)|bir daha (oku|soyle)|yeniden oku)$')) {
    return const VoiceCommand(CommandAction.repeat, '');
  }
  if (_has(f, r'^(neden|niye|nicin|neden oyle|gerekcesi ne)$')) return const VoiceCommand(CommandAction.why, '');

  // ---- kamera ve toplu tarama
  if (_has(f, r'\b(testi|sorulari|sayfalari|kitabi)\s+(tara|tarat)') || _has(f, r'\btoplu (tarama|cekim)') || _has(f, r'\bseri cekim')) {
    return const VoiceCommand(CommandAction.openScan, 'Kamera açık, sayfaları göster. Bitince "çekim bitti" de.');
  }
  if (_has(f, r'\b(kamera\w*|goruntu al|sorulara bak|soruya bak|sayfaya bak|bu sayfayi oku|sayfayi oku|fotograf cek)')) {
    if (close && _has(f, r'\bkamera')) return const VoiceCommand(CommandAction.finishScan, 'Kamera kapatıldı.');
    if (open || _has(f, r'\b(goruntu al|sorulara bak|soruya bak|sayfaya bak|oku|cek)')) {
      return const VoiceCommand(CommandAction.openScan, 'Kamera açık, sayfaları göster. Bitince "çekim bitti" de.');
    }
  }
  if (_has(f, r'\b(goruntu tamam|cekim bitti|cekim tamam|tarama bitti|tamam bitti|sorulari (cevapla|coz)|cevaplamaya basla|cozmeye basla|coz bakalim)')) {
    return const VoiceCommand(CommandAction.finishScan, 'Tamam, çözmeye başlıyorum.');
  }
  if (_has(f, r'^(cek|bu sayfayi al|sayfayi al|sonraki sayfa|ekle)$')) return const VoiceCommand(CommandAction.capture, '');

  // ---- ekranlar
  if (open || close) {
    if (_has(f, r'\bayar')) {
      return close ? const VoiceCommand(CommandAction.goBack, '') : const VoiceCommand(CommandAction.openSettings, 'Ayarlar açıldı.');
    }
    if (_has(f, r'\bhata defter')) return const VoiceCommand(CommandAction.openMistakes, 'Hata defteri açıldı.');
    if (_has(f, r'\balistirma')) return const VoiceCommand(CommandAction.openPractice, 'Alıştırma açıldı.');
    if (_has(f, r'\b(gecmis|cozdugum sorular|eski sorular)')) return const VoiceCommand(CommandAction.openHistory, 'Geçmiş açıldı.');
    if (_has(f, r'\b(kitaplar|kitaplarim)\b') && !_has(f, r'\bkitap ekle')) {
      return const VoiceCommand(CommandAction.openBooks, 'Kitaplarım açıldı.');
    }
    if (_has(f, r'\bkitap (ekle|yukle)')) return const VoiceCommand(CommandAction.addBook, 'Kitap seç.');
    if (_has(f, r'\b(bilgi bankasi|ogrendiklerim|kavramlar)')) return const VoiceCommand(CommandAction.openKnowledge, 'Bilgi Bankası açıldı.');
    if (_has(f, r'\b(asistan|ana ekran|sohbet ekrani)\b')) return const VoiceCommand(CommandAction.openAssistant, '');
    if (_has(f, r'\byedek')) return const VoiceCommand(CommandAction.backup, 'Yedek hazırlanıyor.');

    // ---- ayarlar
    if (_has(f, r'\bhizli (cozum|kip|mod)')) {
      return close ? const VoiceCommand(CommandAction.setFull, 'Hızlı çözüm kapatıldı.') : const VoiceCommand(CommandAction.setFast, 'Hızlı çözüm açıldı.');
    }
    if (_has(f, r'\b(tam (kip|cozum)|en dogru kip)')) return const VoiceCommand(CommandAction.setFull, 'Tam çözüm kipi seçildi.');
    if (_has(f, r'\botomatik (hiz|kip|cozum)')) return const VoiceCommand(CommandAction.setAuto, 'Otomatik çözüm kipi seçildi.');
    if (_has(f, r'\bderin dusun')) {
      return close ? const VoiceCommand(CommandAction.deepOff, 'Derin düşünme kapatıldı.') : const VoiceCommand(CommandAction.deepOn, 'Derin düşünme açıldı.');
    }
    if (_has(f, r'\b(otomatik (sesli )?okuma|sesli okuma|sesli cevap)')) {
      return close ? const VoiceCommand(CommandAction.autoSpeakOff, 'Sesli okuma kapatıldı.') : const VoiceCommand(CommandAction.autoSpeakOn, 'Sesli okuma açıldı.');
    }
    if (_has(f, r'\b(telefonun sesi|samsung sesi)')) {
      return close ? const VoiceCommand(CommandAction.systemVoiceOff, 'Uygulamanın sesine geçildi.') : const VoiceCommand(CommandAction.systemVoiceOn, 'Telefonun sesi kullanılıyor.');
    }
    if (_has(f, r'\bsohbet (modu|kipi)')) {
      return close ? const VoiceCommand(CommandAction.conversationOff, 'Sohbet modu kapatıldı.') : const VoiceCommand(CommandAction.conversationOn, 'Sohbet modu açıldı.');
    }
    if (_has(f, r'\b(cevrimici yardim|internet yardimi|internet destegi|gemini)')) {
      return close ? const VoiceCommand(CommandAction.onlineOff, 'Çevrimiçi yardım kapatıldı.') : const VoiceCommand(CommandAction.onlineOn, 'Çevrimiçi yardım açıldı.');
    }
  }
  if (_has(f, r'\b(daha hizli (konus|oku)|hizlandir|hizli konus|hizli oku)')) return const VoiceCommand(CommandAction.speakFaster, 'Daha hızlı okuyacağım.');
  if (_has(f, r'\b(daha yavas (konus|oku)|yavasla|yavas konus|yavas oku)')) return const VoiceCommand(CommandAction.speakSlower, 'Daha yavaş okuyacağım.');
  if (_has(f, r'\b(konusma dili|dil)\w*\s+(ingilizce)') || _has(f, r'\bingilizce (konusacagim|dinle)')) {
    return const VoiceCommand(CommandAction.languageEn, 'Konuşma dili İngilizce.');
  }
  if (_has(f, r'\b(konusma dili|dil)\w*\s+(turkce)') || _has(f, r'\bturkce (konusacagim|dinle)')) {
    return const VoiceCommand(CommandAction.languageTr, 'Konuşma dili Türkçe.');
  }
  if (_has(f, r'\b(konusma dili|dil)\w*\s+otomatik')) return const VoiceCommand(CommandAction.languageAuto, 'Konuşma dili otomatik.');
  if (_has(f, r'^(geri (don|git|gel)|geri)$')) return const VoiceCommand(CommandAction.goBack, '');
  return null;
}
