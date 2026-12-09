# -*- coding: utf-8 -*-
"""Otomatik taramanın özdeşlik sınamasını üretir: Windows programındaki kurallar (sk/spotter.py, sk/say.py) telefondaki karşılıklarıyla
(lib/sinav/question_spotter.dart, lib/sinav/exam_say.dart) AYNI sonucu vermelidir.
Kullanım: python3 tools/otomatik_sinama_uret.py <Windows klasörü> > test/sinav_otomatik_test.dart"""
import itertools, json, random, sys
sys.path.insert(0, sys.argv[1])
import sk.say as S
import sk.spotter as SP

def d(v):
    return json.dumps(v, ensure_ascii=False).replace("$", "\\$")

def dset(v):
    return "<int>{%s}" % ", ".join(str(x) for x in sorted(v))

out = []
def eq(dart, value):
    out.append("    expect(%s, %s);" % (dart, d(value)))

# ---------------------------------------------------------------- soru görme
PAGES = [
    "1. Aşağıdakilerden hangisi bankacılık işlemidir?\nA) Kredi verme\nB) Sigorta poliçesi\nC) Kira\n2. Buna göre x kaçtır?\nA) 5   B) 6   C) 7   D) 8",
    "1. Bölüm\nSayfa 3\n12",
    "7. Aşağıdakilerden hangisi doğrudur?",
    "A) bir\nB) iki\nC) üç",
    "l. Aşağıdakilerden hangisi bankacılık işlemidir sorusu\nA) Kredi\nB) Sigorta",
    "34) Which of the following is correct?\nA Study of banks\nB in which stage\nC) none\n35. 1.5 kg elma kaç liradır hesaplayınız\n(A) 3\n(B) 4",
    "12. Kısa\nA) x\nB) y",
    "301. Aşağıdakilerden hangisi doğrudur?\nA) bir\nB) iki",
    "5. Faiz oranı yüzde 7. yüzyılda mı belirlendi sorusu\nA) Evet\n7. yüzyılda değil\nB) Hayır\n6. Diğer soru metni burada yazıyor\nA) a B) b",
    "A) önceki sorunun şıkkı\nB) öteki şık\n9. Yeni sorunun kökü burada başlıyor",
    "",
    "Yalnız düz bir paragraf metni; içinde soru numarası ya da şık yok.",
    "3.Bitişik yazılmış soru kökü buradadır\nA.bir\nB.iki\nC]üç",
    "10 . Arada boşluk olan numara ve soru metni\nD) dört\nE) beş",
]
rng = random.Random(11)
WORDS = ["Aşağıdakilerden", "hangisi", "doğrudur", "banka", "sigorta", "faiz", "x", "kaçtır", "12", "3.5", "A)", "B)", "study", "Study", "(C)", "D.", "E", "in", "7.", "ve"]
for _ in range(25):
    rows = []
    for _ in range(rng.randint(2, 9)):
        kind = rng.random()
        text = " ".join(rng.choice(WORDS) for _ in range(rng.randint(1, 7)))
        if kind < 0.3:
            text = "%d%s %s" % (rng.randint(1, 320), rng.choice([".", ")", "", " ."]), text)
        elif kind < 0.65:
            text = "%s%s %s" % (rng.choice("ABCDE"), rng.choice([")", ".", "", "]"]), text)
        rows.append(text)
    PAGES.append("\n".join(rows))

spot = []
for page in PAGES:
    s = SP.sight(SP.page_lines(page))
    spot.append("    check(%s, %s, %s, %d, %s);" % (d(page), dset(s["numbers"]), "true" if s["looks"] else "false", s["chars"], d(s["cut"])))

BOXED = [
    [("7.", 0.1, 0.06, 0.05, 0.07), ("Aşağıdakilerden hangisi doğrudur?", 0.1, 0.5, 0.09, 0.9), ("A) bir", 0.2, 0.2, 0.09, 0.3), ("B) iki", 0.3, 0.2, 0.09, 0.3)],
    [("1. Hangisi doğrudur aşağıdakilerden?", 0.1, 0.25, 0.02, 0.48), ("A) bir", 0.2, 0.1, 0.02, 0.2), ("B) iki", 0.3, 0.1, 0.02, 0.2),
     ("5. Hangisi yanlıştır aşağıdakilerden?", 0.1, 0.75, 0.52, 0.98), ("A) üç", 0.2, 0.6, 0.52, 0.7), ("B) dört", 0.3, 0.6, 0.52, 0.7)],
    [("B) iki", 0.3, 0.2, 0.09, 0.3), ("A) bir", 0.2, 0.2, 0.09, 0.3), ("4. Sırası karışık gelen satırların sorusu", 0.1, 0.5, 0.09, 0.9)],
    [("12", 0.5, 0.5, 0.48, 0.52), ("Sayfa numarası tek başına kalır", 0.1, 0.5, 0.1, 0.9)],
    [("9)", 0.4, 0.05, 0.04, 0.06), ("Numaradan uzak başlayan satır birleşmez mi", 0.4, 0.6, 0.3, 0.9), ("A) x", 0.5, 0.2, 0.1, 0.3), ("B) y", 0.6, 0.2, 0.1, 0.3)],
]
boxed = []
for lines in BOXED:
    s = SP.sight(lines)
    dart_lines = "[%s]" % ", ".join("SpotLine(%s, %r, %r, %r, %r)" % (d(t), a, b, c, e) for t, a, b, c, e in lines)
    boxed.append("    checkLines(%s, %s, %s, %d, %s);" % (dart_lines, dset(s["numbers"]), "true" if s["looks"] else "false", s["chars"], d(s["cut"])))

parts = []
for text in ["34. Aşağıdakilerden hangisi", "1.5 kg", "34) Hangi", "7.", "0. sıfır", "300. son", "301. yok", "  12 ) boşluklu", "3.Bitişik", "A) 5 B) 6", "x 4. ortada"]:
    r = SP.numbered(text)
    parts.append("    expect(spotNumbered(%s), %s);" % (d(text), "isNull" if r is None else "(%d, %d)" % r))
for text in ["A) 5   B) 6   C) 7", "A study of", "A Study", "E in which stage", "(B) iki", "C. üç", "D]", "ABC) x", "kelime A) iç", "1) A)B)", "Ç) türkçe", "B", "E."]:
    parts.append("    expect(optionLetters(%s), %s);" % (d(text), "<String>{%s}" % ", ".join(d(x) for x in sorted(SP.option_letters(text)))))

# ---------------------------------------------------------------- kurallar ve cümleler
eq("[for (var n = 0; n <= 22; n++) countWord(n)]", [S.count_word(n) for n in range(0, 23)])
SETS = [set(), {1}, {1, 2, 4}, {2, 3}, {1, 2, 3, 4, 5}, {5, 9, 40}, set(range(1, 37)), set(range(1, 41)), {41, 50}]
for a in SETS:
    for first in (1, 3, 0):
        eq("nextMissing(%d, %s)" % (first, dset(a)), S.next_missing(first, a))
        eq("nextNew(%d, %s)" % (first, dset(a)), S.next_new(first, a))
        for count in (0, 5, 40):
            eq("missingLimit(%d, %s)" % (count, dset(a)), S.missing_limit(count, a))
            eq("missingBetween(%d, %d, %s)" % (first, count, dset(a)), S.missing_between(first, count, a))
            eq("examComplete(%d, %d)" % (count, S.next_missing(first, a)), S.exam_complete(count, S.next_missing(first, a)))
            for stale in (0, 2):
                eq("autoClosingPhase(%d, %d, %s, staleScans: %d)" % (count, first, dset(a), stale), S.closing(count, first, a, stale))
    for seen in ({1}, {2, 5}, {3, 9, 50}, set()):
        for ask in (1, 5):
            for limit in (0, 40):
                eq("acceptedQuestion(%s, %d, %s, limit: %d)" % (dset(seen), ask, dset(a), limit), S.accepted(seen, ask, a, limit))
rules = out; out = []
for minutes in (0, 5, 540, 545, 1430, 1439, 2000, -3):
    eq("clockText(%d)" % minutes, S.clock_text(minutes))
    for now in (0, 600, 8 * 3600, 9 * 3600 + 30, 10 * 3600, 15 * 3600 + 1, 20 * 3600, 86399):
        eq("momentSeconds(%d, %d)" % (minutes, now), S.moment_seconds(minutes, now))
times = out; out = []
for a, b in (("sayAutoRetry", "AUTO_RETRY"), ("sayAutoStopped", "AUTO_STOPPED"), ("sayAutoNoReader", "AUTO_NO_READER"),
             ("saySeriesGetReady", "SERIES_GET_READY"), ("saySeriesGo", "SERIES_GO")):
    eq(a, getattr(S, b))
for a, b in (("AutoTiming.questionCountdown", "QUESTION_COUNTDOWN"), ("AutoTiming.deadlineCountdown", "DEADLINE_COUNTDOWN"),
             ("AutoTiming.unreadSeconds", "UNREAD_SECONDS"), ("AutoTiming.unreadResetLooks", "UNREAD_RESET_LOOKS"), ("AutoTiming.minGap", "MIN_GAP"),
             ("AutoTiming.gateTick", "GATE_TICK"), ("AutoTiming.gapSeconds", "GAP_SECONDS"), ("AutoTiming.sequentialMaxWait", "SEQUENTIAL_MAX_WAIT"),
             ("AutoTiming.missingWindow", "MISSING_WINDOW"), ("AutoTiming.recentPast", "RECENT_PAST"), ("AutoTiming.tailQuestions", "TAIL_QUESTIONS"),
             ("AutoTiming.tailStaleScans", "TAIL_STALE_SCANS"), ("AutoTiming.firstNumberMax", "FIRST_NUMBER_MAX"),
             ("AutoTiming.questionCountMax", "QUESTION_COUNT_MAX"), ("AutoTiming.finalGap", "FINAL_GAP")):
    eq(a, getattr(S, b))
eq("[AutoTiming.emptyScanLimit(0), AutoTiming.emptyScanLimit(40)]", [S.empty_scan_limit(0), S.empty_scan_limit(40)])
eq("autoWaiting('9:05')", S.auto_waiting("9:05"))
eq("autoShow()", S.auto_show())
eq("autoLost()", S.auto_lost())
eq("autoUnread()", S.auto_unread())
eq("autoDeadline(null, 15)", S.auto_deadline(None, 15))
for n in (1, 7, 120):
    eq("autoShow(%d)" % n, S.auto_show(n))
    eq("autoSeen(%d)" % n, S.auto_seen(n))
    eq("autoLost(%d)" % n, S.auto_lost(n))
    eq("autoUnread(%d)" % n, S.auto_unread(n))
    eq("autoDeadline(%d, 15)" % n, S.auto_deadline(n, 15))
    eq("autoEmptyStop(%d)" % n, S.auto_empty_stop(n))
    eq("autoResumeReport(%d, 0)" % n, S.auto_resume_report(n, 0))
    eq("autoResumeReport(%d, 40, %d)" % (n, n), S.auto_resume_report(n, 40, n))
LISTS = [[3], [3, 4], [7, 12], [1, 2, 3, 4, 9], list(range(2, 30, 2))]
for l in LISTS:
    eq("autoMissing(%s)" % d(l), S.auto_missing(l))
    eq("autoGap(15, 9, %s)" % d(l), S.auto_gap(15, 9, l))
    eq("autoCompleted(%s)" % d(l), S.auto_completed(l))
    eq("autoCompleted(%s, %s)" % (d(l), d([40])), S.auto_completed(l, [40]))
    eq("autoCompleted(%s, %s)" % (d(l), d([40, 41])), S.auto_completed(l, [40, 41]))
    for sec in (120, 90, 60):
        eq("autoClosing(%s, %d, section: false)" % (d(l), sec), S.auto_closing(l, sec, False))
        eq("autoClosing(%s, %d, section: true)" % (d(l), sec), S.auto_closing(l, sec, True))
eq("autoGap(15, 3)", S.auto_gap(15, 3))
eq("autoWindowOver(section: true)", S.auto_window_over(True))
eq("autoWindowOver(section: false)", S.auto_window_over(False))
for v, dmg, bl in itertools.product((0, 5, 9, 10, 12, 30), (0, 3, 20), (0, 2, 15)):
    eq("pageIsBad(%d, %d, %d)" % (v, dmg, bl), S.page_is_bad(v, dmg, bl))
for dmg, bl in ((0, 0), (5, 0), (0, 4), (5, 9), (9, 5), (3, 3)):
    for pg in (1, 2, 3):
        eq("reviewText(%d, %d, %d)" % (pg, dmg, bl), S.review_text(pg, dmg, bl))
for nums in ([], [1, 2, 3], [1, 2, 3, 7, 9, 10, 11, 20], [4, 5, 9], [10, 11, 12, 13, 14], [3, 1, 2, 2]):
    eq("solidRuns(%s)" % d(nums), S.solid_runs(nums))
    for pg in (1, 4):
        eq("nextPageText(%d, good: true, seen: %s)" % (pg, d(S.solid_runs(nums))), S.next_page_text(pg, True, S.solid_runs(nums)))
        eq("nextPageText(%d, good: false)" % pg, S.next_page_text(pg, False))
eq("confirmedNumbers({1: 2, 2: 5, 3: 1, 0: 9, 7: 2})", S.confirmed_numbers({1: 2, 2: 5, 3: 1, 0: 9, 7: 2}))
eq("[slotText(10), slotText(120)]", [S.slot_text(10), S.slot_text(120)])
eq("[SeriesTiming.slotSeconds, SeriesTiming.reviewSeconds, SeriesTiming.minGoodFrames, SeriesTiming.confirmFrames, SeriesTiming.minSpokenRun]",
   [S.SLOT_SECONDS, S.REVIEW_SECONDS, S.MIN_GOOD_FRAMES, S.CONFIRM_FRAMES, S.MIN_SPOKEN_RUN])
eq("SeriesTiming.minGoodShare", S.MIN_GOOD_SHARE)
# ---------------------------------------------------------------- sesle soru okuma ve ortak paragraf
for t in ["beş altı yedi", "yirmi bir, 22 ve otuz", "yüz on iki", "on on bir on iki", "evet", "", "iki yüz on beş üç yüz bir", "Soru 5 ve 7.",
          "yirmi yirmi bir yirmi iki", "dokuz on", "kırk iki altmış yetmiş üç", "beş beş altı", "üç yüz bir dört yüz", "DÖRT ALTI", "on-on bir"]:
    eq("spokenNumbers(%s)" % d(t), S.spoken_numbers(t))
for t in ["Ortak paragrafı okuyorum", "ortag baragraf", "ortak para graf şu metin", "Ortakparagraf bir", "ortak nokta", "", "Ortak Paragraf: Bir gün",
          "paragraf ortak", "ORTAK PARAGRAF"]:
    eq("passageStartLength(%s)" % d(t), S.passage_start_length(t))
    eq("stripPassageStart(%s)" % d(t), S.strip_passage_start(t))
for t in ["soru beş hangisi Cevapla", "paragraf metni tamam", "gönder", "a b Tamamlandı.", "cevapla diyorum", "soru bir Gönder cevapla", ""]:
    eq("stripEndWord(%s)" % d(t), S.strip_end_word(t))
for t in ["a b c", " ".join(str(i) for i in range(40)), "", "  tek  "]:
    eq("heardText(%s)" % d(t), S.heard(t))
for w in ["İstanbul", "IŞIK", "Çağrı'nın", "paragraf!", "Üç.", "a-b"]:
    eq("[foldWord(%s), soundWord(%s)]" % (d(w), d(w)), [S.fold(w), S.sound(w)])
for n, sec in ((5, 0), (12, 2)):
    eq("[questionPhrase(%d, %d), confirmDeleteLast(%d, %d), confirmDeleteLastAgain(%d, %d), lastQuestionDeleted(%d)]" % (n, sec, n, sec, n, sec, n),
       [S.question_phrase(n, sec), S.confirm_delete_last(n, sec), S.confirm_delete_last_again(n, sec), S.last_question_deleted(n)])
eq("[passageFallback(7), passageReady([5, 6, 7]), passageReady([3])]", [S.passage_fallback(7), S.passage_ready([5, 6, 7]), S.passage_ready([3])])
eq("[spokenUserText('soru bir', 4), spokenUserText('soru bir', 4, hasAudio: true), withPassage('soru', 'metin', [5, 6])]",
   [S.spoken_user_text("soru bir", 4), S.spoken_user_text("soru bir", 4, True), S.with_passage("soru", "metin", [5, 6])])
eq("[sayListeningNow, sayNoQuestionHeard, sayNextQuestion, sayPassagePrompt, sayPassageTaken, sayPassageTargetsAgain, sayPassageEmpty, "
   "sayNothingToDeleteLast, sayDeleteCancelled, sayNothingHeard, sayNoListener]",
   [S.LISTENING_NOW, S.NO_QUESTION_HEARD, S.NEXT_QUESTION, S.PASSAGE_PROMPT, S.PASSAGE_TAKEN, S.PASSAGE_TARGETS_AGAIN, S.PASSAGE_EMPTY,
    S.NOTHING_TO_DELETE_LAST, S.DELETE_CANCELLED, S.NOTHING_HEARD, S.NO_LISTENER])
eq("[sendWords, finishWords]", [list(S.SEND_WORDS), list(S.FINISH_WORDS)])
eq("[sayCaptureSending, captureStarted(10), passageForCapture('metin', [5, 6, 7])]",
   [S.CAPTURE_SENDING, S.capture_started(10), S.passage_for_capture("metin", [5, 6, 7])])
eq("[for (final w in cleanupWindows) [w.$1, w.$2, w.$3]]", [[k, t, sec] for k, t, sec in S.CLEANUP_WINDOWS])
eq("[sayCleanupBusy, cleanupQuestion(4), cleanupQuestion(0), cleanupResult(4), cleanupResult(0)]",
   [S.CLEANUP_BUSY, S.cleanup_question(4), S.cleanup_question(0), S.cleanup_result(4), S.cleanup_result(0)])
eq("[sayNothingToEdit, sayAskDeleteNumber, sayAskRenumberFrom, sayNumberAgain, sayEditGivenUp, sayEditCancelled, sayRenumberCancelled, sayQuestionCancelled, cancelWords]",
   [S.NOTHING_TO_EDIT, S.ASK_DELETE_NUMBER, S.ASK_RENUMBER_FROM, S.NUMBER_AGAIN, S.EDIT_GIVEN_UP, S.EDIT_CANCELLED, S.RENUMBER_CANCELLED, S.QUESTION_CANCELLED,
    list(S.CANCEL_WORDS)])
eq("[askRenumberTo(5), noSuchRecord(9), sameNumber(6), confirmRenumber(5, 7, overwrite: false), confirmRenumber(6, 7, overwrite: true), "
   "confirmRenumberAgain(5, 7), questionRenumbered(5, 7), chosenQuestionDeleted(6)]",
   [S.ask_renumber_to(5), S.no_such_record(9), S.same_number(6), S.confirm_renumber(5, 7, False), S.confirm_renumber(6, 7, True),
    S.confirm_renumber_again(5, 7), S.question_renumbered(5, 7), S.chosen_question_deleted(6)])
for t in ["soru sekiz Soruyu İptal Et.", "soruyu iptal et diyorum", "iptal et", "", "SORUYU  İPTAL  ET"]:
    eq("endsWithCancel(%s)" % d(t), S.ends_with_cancel(t))
for t in ("soru beş a b soruyu iptal et", "tamam soruyu atla", "bir metin paragrafı iptal et", "Ortak paragrafı iptal et.", "paragrafı sil",
          "soruyu iptal", "soruyu atla dedim", "", "PARAGRAFI  SİL"):
    eq("cancelKind(%s)" % d(t), S.cancel_kind(t))
    eq("endsWithCancel(%s)" % d(t), S.ends_with_cancel(t))
eq("[skipWords, passageCancelWords, sayQuestionSkipped, sayPassageCancelled, sayStoredPassageCancelled, sayNoPassageToCancel, passageCancelCommands]",
   [list(S.SKIP_WORDS), list(S.PASSAGE_CANCEL_WORDS), S.QUESTION_SKIPPED, S.PASSAGE_CANCELLED, S.STORED_PASSAGE_CANCELLED, S.NO_PASSAGE_TO_CANCEL,
    S.PASSAGE_CANCEL_COMMANDS])
eq("[renumberSpoken('Soru 5, B şıkkı, armut', 7), renumberSpoken('Başka', 3)]", [S.renumber_spoken("Soru 5, B şıkkı, armut", 7), S.renumber_spoken("Başka", 3)])
phrases = out

print("// BU DOSYA ÜRETİLMİŞTİR (tools/otomatik_sinama_uret.py); elle değiştirmeyin.")
print("import 'package:egitim_asistani/sinav/exam_say.dart';")
print("import 'package:egitim_asistani/sinav/question_spotter.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print()
print("void checkLines(List<SpotLine> lines, Set<int> numbers, bool looks, int chars, String? cut) {")
print("  final s = questionSight(lines);")
print("  final where = lines.map((l) => l.text).join(' | ');")
print("  expect(s.numbers, numbers, reason: where);")
print("  expect(s.looks, looks, reason: where);")
print("  expect(s.chars, chars, reason: where);")
print("  expect(s.cut, cut, reason: where);")
print("}")
print()
print("void check(String page, Set<int> numbers, bool looks, int chars, String? cut) => checkLines(pageLines(page), numbers, looks, chars, cut);")
print()
print("void main() {")
for title, lines in (("soru görme: düz sayfalar Windows programıyla aynı sonuç", spot), ("soru görme: konumlu satırlar (ayrı numara, iki sütun)", boxed),
                     ("numara ve şık satırı kuralları aynı", parts), ("otomatik tarama karar kuralları aynı", rules),
                     ("saat hesabı aynı", times), ("otomatik tarama cümleleri ve süreleri aynı", phrases)):
    print("  test('%s', () {" % title)
    print("\n".join(lines))
    print("  });")
    print()
print("}")
