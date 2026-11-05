import '../core/turkish_text.dart';

/// Sohbet cümleleri (selam, hal hatır, teşekkür, duygu, asistanın kendisi):
/// bunlar kitaplarda aranmaz; asistan doğal bir sohbetle karşılık verir.
/// "Merhaba, fotosentez nedir?" gibi selamla başlayan bilgi soruları sohbet
/// sayılmaz.
bool isSmallTalk(String text) {
  final f = trFold(text);
  if (f.isEmpty) return false;
  final words = f.split(' ');
  if (words.length > 9) return false;
  // Belirgin bir bilgi sorusu varsa sohbet değildir.
  if (_knowledgeAsk.hasMatch(f)) return false;
  if (_aboutAssistant.hasMatch(f)) return true;
  if (_greeting.hasMatch(f)) {
    final rest = f.replaceFirst(_greeting, '').trim();
    if (rest.isEmpty) return true;
    // "Peki fotosentez?" bir devam sorusudur; yalnızca dolgu sözler kalırsa sohbettir.
    if (rest.split(' ').every(_filler.contains)) return true;
    return _feeling.hasMatch(rest) || _aboutAssistant.hasMatch(rest);
  }
  return _feeling.hasMatch(f) && words.length <= 7;
}

const Set<String> _filler = {
  'sana', 'size', 'da', 'de', 'cok', 'hocam', 'dostum', 'arkadasim', 'asistan', 'asistanim', 'iyiyim', 'iyi',
  'sen', 'siz', 'nasilsin', 'nasilsiniz', 'ben', 'bende', 'ederim', 'ederiz', 'tesekkurler', 'tesekkur', 'sagol',
  'oldu', 'mi', 'misin', 'tamam', 'peki', 'evet', 'hayir', 'harika', 'super', 'guzel', 'ya', 'yani', 'hadi',
  'kolay', 'gelsin', 'gecmis', 'olsun', 'kendine', 'bak', 'aksamlar', 'geceler', 'gunler', 'merhaba', 'selam',
  'naber', 'nasil', 'gidiyor', 'ne', 'haber', 'senden', 'sizden', 'bugun', 'ayni', 'sekilde', 'anladim', 'tabii',
};

final RegExp _greeting = RegExp(
  r'^(cok )?(merhaba(lar)?|selam(lar)?|selamun aleykum|aleykum selam|gunaydin|tunaydin|iyi (aksamlar|geceler|gunler|calismalar)|'
  r'hey|alo|nasilsin(iz)?|naber|ne haber|nasil gidiyor|hosca kal|gorusuruz|gorusmek uzere|tesekkur(ler| ederim)?|'
  r'sagol(un)?|sag ol(un)?|eyvallah|cok sagol|tamam(dir)?|peki|anladim|harika|super|guzel|cok guzel|aferin|bravo|evet|hayir)\b',
);

final RegExp _aboutAssistant = RegExp(
  r'\b(sen kimsin|kimsin|adin ne|ismin ne|ne yapabilirsin|neler yapabilirsin|seni kim (yapti|yazdi|gelistirdi)|'
  r'nasil calisiyorsun|internete bagli misin|cevrimdisi misin)\b',
);

final RegExp _feeling = RegExp(
  r'\b(yoruldum|yorgunum|sikildim|uykum (var|geldi)|moralim|uzgunum|mutluyum|sevincliyim|heyecanliyim|stres(liyim)?|'
  r'kaygi|endiseliyim|korkuyorum|sinavim var|sinava (giriyorum|hazirlaniyorum)|calisamiyorum|odaklanamiyorum|'
  r'motivasyon|canim sikiliyor|basardim|gectim|kaldim)\b',
);

final RegExp _knowledgeAsk = RegExp(
  r'\b(nedir|ne demek(tir)?|nelerdir|kimdir|nerede(dir)?|ne zaman|hangi(si)?|neden|nicin|niye|nasil (olur|yapilir|hesaplanir)|'
  r'acikla|anlat|ozetle|tanimla|ornek ver|farki ne|kac (tane|yil|yilinda))\b',
);

/// "Saat kaç?", "Bugün günlerden ne?", "Bugünün tarihi ne?" gibi sorular
/// telefonun saatinden kesin olarak cevaplanır (dil modeli gerekmez).
String? clockAnswer(String text, DateTime now) {
  final f = trFold(text);
  if (f.split(' ').length > 8) return null;
  final askTime = RegExp(r'\bsaat (kac|ne)\b|\bsaati soyle').hasMatch(f);
  final askDay = RegExp(r'\b(gunlerden ne|hangi gun(deyiz)?|bugun ne gunu|bugun gunlerden)\b').hasMatch(f);
  final askDate = RegExp(r'\b(bugunun tarihi|tarih ne|bugun ayin kaci|ayin kaci|hangi aydayiz|hangi yildayiz|bugun ne tarih)\b')
      .hasMatch(f);
  if (!askTime && !askDay && !askDate) return null;
  final parts = <String>[];
  if (askDate || askDay) parts.add('Bugün ${trDate(now)}.');
  if (askTime) parts.add('Saat ${trTime(now)}.');
  return parts.join(' ');
}

const _months = [
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık', //
];
const _days = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

/// "5 Kasım 2026 Perşembe"
String trDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year} ${_days[d.weekday - 1]}';

/// "13.51"
String trTime(DateTime d) => '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';

/// Dil modeli yokken sohbet cümlelerine verilen kısa karşılık.
String smallTalkFallback(String text) {
  final f = trFold(text);
  if (RegExp(r'\b(tesekkur|sagol|sag ol|eyvallah)').hasMatch(f)) return 'Rica ederim, ne zaman istersen buradayım.';
  if (RegExp(r'\b(hosca kal|gorusuruz|iyi geceler)').hasMatch(f)) return 'Görüşmek üzere, başarılar!';
  if (_aboutAssistant.hasMatch(f)) {
    return 'Ben Eğitim Asistanı. Kitaplarını okuyup öğrenir, sorularını cevaplar ve test sorularını çözerim. '
        'Tamamen telefonunda, internetsiz çalışırım.';
  }
  return 'Merhaba! Kitaplarınla ilgili bir soru sorabilir ya da bir test sorusunu okuyabilirsin.';
}
