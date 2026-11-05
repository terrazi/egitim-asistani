import 'index_store.dart';

/// "precipitate ne demek?", "meticulous kelimesinin anlamı nedir",
/// "What does 'undermine' mean?" → aranacak İngilizce kelime/ifade.
/// [explicit]: soru açıkça kelime anlamı soruyor ("Türkçesi", "kelimesi",
/// tırnak, İngilizce soru); düz "X ne demek" ise Türkçe bir terim de olabilir.
({String word, bool explicit})? dictionaryQuery(String question) {
  final q = question.trim().replaceAll(RegExp(r'[?!.]+$'), '').trim();
  final tr = RegExp(
    r'''^(["“'‘])?([A-Za-z][A-Za-z' -]{0,40}?)["”'’]?\s*(kelimesi(?:nin)?|sözcüğü(?:nün)?|ifadesi(?:nin)?|deyimi(?:nin)?)?\s*'''
    r'''(ne demek(?:tir)?|ne anlama gel(?:ir|iyor)|anlamı (?:nedir|ne)|türkçesi (?:nedir|ne)|türkçe(?:de)? ne demek)$''',
    caseSensitive: false,
  ).firstMatch(q);
  if (tr != null) {
    final explicit = tr.group(1) != null || tr.group(3) != null || tr.group(4)!.toLowerCase().startsWith('türkçe');
    return (word: tr.group(2)!.trim(), explicit: explicit);
  }
  final en = RegExp(r'''^(?:what does|what do)\s+["“'‘]?(.+?)["”'’]?\s+mean$|^(?:meaning of|define)\s+["“'‘]?(.+?)["”'’]?$''',
          caseSensitive: false)
      .firstMatch(q);
  if (en != null) return (word: (en.group(1) ?? en.group(2))!.trim(), explicit: true);
  return null;
}

/// Türkçede de aynı yazılan kelime mi ("atom: Türkçe: atom")? Böyle bir
/// kelimeyi düz "ne demek" sorusunda kitaplar cevaplar.
bool isCognate(String entry, String word) {
  final t = entry.indexOf('Türkçe:');
  if (t < 0) return false;
  final e = entry.indexOf('İngilizce:', t);
  final tr = (e < 0 ? entry.substring(t) : entry.substring(t, e)).toLowerCase();
  return RegExp('(^|[^a-zçğıöşü])${RegExp.escape(word.toLowerCase())}(\$|[^a-zçğıöşü])').hasMatch(tr);
}

/// Kelimenin sözlükteki maddesi; çekimli hâller kök hâle getirilerek de
/// denenir ("precipitated" → "precipitate", "studies" → "study").
List<ChunkRow> lookupWord(IndexStore dict, String word) {
  final w = word.trim().toLowerCase();
  if (w.isEmpty || w.length > 60) return const [];
  for (final cand in _lemmas(w)) {
    final hit = dict.lookupTitle(cand, limit: 1);
    if (hit.isNotEmpty) return hit;
  }
  return const [];
}

Iterable<String> _lemmas(String w) sync* {
  yield w;
  if (w.contains(' ')) {
    // "came up with" → "come up with" gibi düzensiz fiilleri bilmeyiz; ilk kelimeyi kökleştir.
    final parts = w.split(' ');
    for (final l in _lemmas(parts.first).skip(1)) {
      yield [l, ...parts.skip(1)].join(' ');
    }
    return;
  }
  if (w.endsWith('ies') && w.length > 4) yield '${w.substring(0, w.length - 3)}y';
  if (w.endsWith('ied') && w.length > 4) yield '${w.substring(0, w.length - 3)}y';
  if (w.endsWith('es') && w.length > 3) yield w.substring(0, w.length - 2);
  if (w.endsWith('s') && w.length > 3) yield w.substring(0, w.length - 1);
  if (w.endsWith('ed') && w.length > 3) {
    yield w.substring(0, w.length - 1); // precipitated → precipitate
    yield w.substring(0, w.length - 2); // walked → walk
    final stem = w.substring(0, w.length - 2);
    if (stem.length > 2 && stem[stem.length - 1] == stem[stem.length - 2]) yield stem.substring(0, stem.length - 1);
  }
  if (w.endsWith('ing') && w.length > 4) {
    final stem = w.substring(0, w.length - 3);
    yield stem;
    yield '${stem}e';
    if (stem.length > 2 && stem[stem.length - 1] == stem[stem.length - 2]) yield stem.substring(0, stem.length - 1);
  }
  if (w.endsWith('ly') && w.length > 4) yield w.substring(0, w.length - 2);
}

/// Maddenin İngilizce tanım ve eş anlamlılar kısmı (soru çözerken modele
/// ipucu olarak verilir).
String englishPart(String entry) {
  final i = entry.indexOf('İngilizce:');
  final s = i >= 0 ? entry.substring(i + 'İngilizce:'.length) : entry;
  return s.replaceAll('Eş anlamlılar:', 'Synonyms:').replaceAll('(isim)', '(n.)').replaceAll('(fiil)', '(v.)')
      .replaceAll('(sıfat)', '(adj.)').replaceAll('(zarf)', '(adv.)').trim();
}

/// Seslendirilecek kısım: Türkçe anlamlar varsa yalnız onlar
/// ("precipitate: çökelti; …"), yoksa maddenin tamamı.
String dictionarySpeech(String entry) {
  final t = entry.indexOf('Türkçe:');
  if (t < 0) return entry;
  final e = entry.indexOf('İngilizce:', t);
  final word = entry.substring(0, entry.indexOf(':')).trim();
  final tr = (e < 0 ? entry.substring(t + 7) : entry.substring(t + 7, e)).trim().replaceAll(' · ', '. ');
  return '$word kelimesinin Türkçe anlamı: $tr';
}
