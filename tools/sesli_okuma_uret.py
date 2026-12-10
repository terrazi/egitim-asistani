# -*- coding: utf-8 -*-
"""Sesle okumanın eski iPhone ayarları (numara sor, sonraki soruyu iste, "son cümleyi sil", akıllı devam, İngilizce dikte) için özdeşlik
sınaması: Windows'taki sk/say.py ne diyorsa telefondaki lib/sinav/exam_say.dart da aynısını demelidir.
Kullanım: python3 tools/sesli_okuma_uret.py <Windows klasörü> > test/sesli_okuma_test.dart"""
import itertools
import json
import random
import sys

sys.path.insert(0, sys.argv[1])
import sk.say as S  # noqa: E402


def d(v):
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, tuple):
        return "(%s)" % ", ".join(d(x) for x in v)
    return json.dumps(v, ensure_ascii=False).replace("$", "\\$")


out = []


def eq(dart, value):
    out.append("    expect(%s, %s);" % (dart, d(value)))


# ---- sabitler ve cümleler
for dart, py in (("sayAskNumber", "ASK_NUMBER"), ("sayAskNumberAgain", "ASK_NUMBER_AGAIN"), ("numberAttempts", "NUMBER_ATTEMPTS"),
                 ("sayNextQuestion", "NEXT_QUESTION"), ("maxQuestionNumber", "MAX_QUESTION_NUMBER"), ("sayNothingToDelete", "NOTHING_TO_DELETE"),
                 ("deleteSentenceWords", "DELETE_SENTENCE_WORDS"), ("partialMinWords", "PARTIAL_MIN_WORDS"), ("lastSentenceWords", "LAST_SENTENCE_WORDS")):
    value = getattr(S, py)
    eq(dart, list(value) if isinstance(value, tuple) else value)
for q in (5, 12, 40, 80):
    eq("askNumberAgainInSection(%d)" % q, S.ask_number_again_in_section(q))
for attempt in (1, 2, 3, 4):
    eq("reask(sayAskNumberAgain, %d)" % attempt, S.reask(S.ASK_NUMBER_AGAIN, attempt))
eq("numberedQuestion('hangisi doğrudur', 17)", S.numbered("hangisi doğrudur", 17))
for n in list(range(1, 25)) + [30, 47, 99, 100, 101, 145, 199, 200, 250]:
    eq("ordinalInQuestion(%d)" % n, S.ordinal_in_question(n))
for passage, number, sentence in itertools.product((False, True), (None, 3, 25, 150), ("", "Türkiye'nin başkenti olan şehir")):
    eq("continuePartial(passage: %s, number: %s, sentence: %s)" % (d(passage), d(number), d(sentence)), S.continue_partial(passage, number, sentence))
for english in ("", "  question one which one is correct  "):
    for has_audio in (False, True):
        eq("spokenUserText('soru bir hangisi', 4, hasAudio: %s, english: %s)" % (d(has_audio), d(english)),
           S.spoken_user_text("soru bir hangisi", 4, has_audio, english))
consts = out
out = []

# ---- okunan numara
HEADS = ["soru", "Soru", "SORU", "soru numarası", "soru no", "", "bu soru", "ve soru"]
NUMS = ["7", "12", "yedi", "on iki", "yirmi beş", "doksan dokuz", "yüz", "570", "peş", "yeti", "dörd", "sekizz", "yedinci", "on ikinci",
        "yüzüncü", "5.", "5 inci", "otuz", "bir", "iki yüz", "0"]
TEXTS = []
for h, n in itertools.product(HEADS, NUMS):
    TEXTS.append(("%s %s hangisi doğrudur" % (h, n)).strip())
    TEXTS.append(("%s %s hangisi doğrudur" % (n, h)).strip())
TEXTS += ["bir soru soracağım", "aşağıdakilerden hangisi 3 kişi", "hangisi doğrudur soru 4", "aşağıdakilerden hangisi doğrudur ve yanlıştır soru 4",
          "Ortak paragraf", "", "İkinci soru", "Soru: 14. Aşağıdakilerden", "Soru-15", "soru on beşinci", "SORU YİRMİ"]
for t in TEXTS:
    for limit in (0, 20, 150):
        eq("questionNumberIn(%s, %d)" % (d(t), limit), S.question_number_in(t, limit))
REPLIES = ["yedi", "soru yedi", "yedinci soru", "yirmi beş", "12", "numara on iki tamam", "peş", "sıradaki", "sıradaki numara", "geç", "atla",
           "numarasız", "sıradakini ver", "bilmiyorum", "soru beş hangisi doğrudur bir", "570", "", "evet", "tamam", "otuz iki", "yüz",
           "Soru Yirmi Bir", "sırada", "gecç"]
for t in REPLIES:
    eq("standaloneNumber(%s, 0)" % d(t), S.standalone_number(t, 0))
    eq("standaloneNumber(%s, 20)" % d(t), S.standalone_number(t, 20))
    eq("wantsSequence(%s)" % d(t), S.wants_sequence(t))
    eq("numberReply(%s, 0, 40)" % d(t), S.number_reply(t, 0, 40))
rng = random.Random(7)
WORDS = ["beş", "peş", "yedi", "yeti", "on", "yirmi", "soru", "sıradaki", "numara", "otuzuncu", "dokuzuncu", "kitap", "ali", "12", "3", "yüz",
         "iki", "ikinci", "sekizinci", "geç", "seksen", "altmış", "dört", "dörd", "tamam", "inci"]
for _ in range(400):
    t = " ".join(rng.choice(WORDS) for _ in range(rng.randint(1, 7)))
    eq("questionNumberIn(%s, 0)" % d(t), S.question_number_in(t, 0))
    eq("numberReply(%s, 0, 9)" % d(t), S.number_reply(t, 0, 9))
for a, b in [("abc", "abc"), ("abc", "abd"), ("abc", "acb"), ("abc", "abcd"), ("abcd", "abc"), ("abc", "xyz"), ("", "a"), ("sekiz", "sekizz"),
             ("dokuz", "dokus"), ("ab", "ba"), ("abcde", "abced")]:
    eq("withinOneEdit(%s, %s)" % (d(a), d(b)), S.within_one_edit(a, b))
for w in ["peş", "yeti", "sekizz", "dokus", "beşten", "yediye", "onda", "kitap", "doksan", "altmışınci"]:
    folded = S.spoken_tokens(w)[0]
    eq("numberWord(%s)" % d(folded), S.number_word(folded))
eq("spokenTokens('Soru İKİ, ışık-Çağ: 12.')", S.spoken_tokens("Soru İKİ, ışık-Çağ: 12."))
numbers = out
out = []

# ---- son cümleyi sil, son cümle
PARTS = [["soru beş hangisi", "yanlış okudum burayı", "son cümleyi sil"], ["soru beş hangisi", "yanlış okudum son cümleyi sil"],
         ["soru beş hangisi", "son cümleyi silin"], ["son cümleyi sil"], ["a b c d e f g h i j", "son sözü sil"], [],
         ["bir", "", "son kısmı sil"], ["birinci söz", "ikinci söz", "az önce söylediğimi sil"], ["x", "son cümleyi iptal et"],
         ["Soru 3. Metin.", "Son Cümleyi Sil."]]
for p in PARTS:
    eq("deleteLastSentence(%s)" % d(p), S.delete_last_sentence(p))
for t in ["burada son cümleyi sil", "Son cümleyi silin.", "son cümle", "son söylediğimi sil", "son cümleyi silmek", "", "SON SÖZÜ SİL"]:
    eq("endsWithDelete(%s)" % d(t), S.ends_with_delete(t))
    eq("stripDelete(%s)" % d(t), S.strip_delete(t))
for t in ["Birinci cümle burada. İkinci cümle de şu.", "Uzun bir cümle. Evet.", "3.5 metre uzunluk", "a b. c d", "", "...",
          "soru üç aşağıdakilerden hangisi. Türkiye'nin başkenti olan şehir", " ".join("s%d" % i for i in range(30)),
          "Bir! İki? Üç dört beş altı", "Soru on. Şıklar şunlar: A) bir B) iki"]:
    eq("lastSentence(%s)" % d(t), S.last_sentence(t))
deleting = out

print("// ÜRETİLMİŞ DOSYA: tools/sesli_okuma_uret.py <Windows klasörü> > test/sesli_okuma_test.dart")
print("// Beklenen değerleri Windows programı (sk/say.py) üretir; elle değiştirmeyin.")
print("import 'package:egitim_asistani/sinav/exam_say.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print()
print("void main() {")
for title, block in (("sesle okuma: sabitler ve cümleler Windows ile aynı", consts), ("okunan soru numarası ve numara yanıtı Windows ile aynı", numbers),
                     ("son cümleyi sil ve son cümle Windows ile aynı", deleting)):
    print("  test(%s, () {" % d(title))
    print("\n".join(block))
    print("  });")
print("}")
