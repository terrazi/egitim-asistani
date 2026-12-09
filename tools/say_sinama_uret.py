# -*- coding: utf-8 -*-
"""Sesli cümlelerin özdeşlik sınamasını üretir: Windows programındaki sk/say.py ne diyorsa telefondaki lib/sinav/exam_say.dart da
AYNISINI demelidir. Kullanım: python3 tools/say_sinama_uret.py <Windows klasörü> > test/sinav_say_test.dart"""
import json, sys
sys.path.insert(0, sys.argv[1])
import sk.say as S

def d(v):
    return json.dumps(v, ensure_ascii=False).replace("$", "\\$")

out = []
def eq(dart, value):
    out.append("    expect(%s, %s);" % (dart, d(value)))

CONSTS = [("sayQuestionSent", "QUESTION_SENT"), ("sayStillWaiting", "STILL_WAITING"), ("sayGapChecking", "GAP_CHECKING"),
          ("sayGapCameraConnect", "GAP_CAMERA_CONNECT"), ("sayConfirmEnd", "CONFIRM_END"), ("sayConfirmEndAgain", "CONFIRM_END_AGAIN"),
          ("sayEndCancelled", "END_CANCELLED"), ("sayStartingNew", "STARTING_NEW"), ("sayReviewStopped", "REVIEW_STOPPED"),
          ("sayReviewMenu", "REVIEW_MENU"), ("sayReviewMenuAgain", "REVIEW_MENU_AGAIN"), ("sayReviewNoAnswer", "REVIEW_NO_ANSWER"),
          ("sayReviewBack", "REVIEW_BACK"), ("sayNothingToReplay", "NOTHING_TO_REPLAY"), ("sayNothingToRepeat", "NOTHING_TO_REPEAT"),
          ("sayCommandNotUnderstood", "COMMAND_NOT_UNDERSTOOD"), ("sayNoSections", "NO_SECTIONS"),
          ("sayConfirmSectionEnd", "CONFIRM_SECTION_END"), ("sayConfirmSectionEndAgain", "CONFIRM_SECTION_END_AGAIN"),
          ("saySectionEndCancelled", "SECTION_END_CANCELLED"), ("sayReviewMenuSection", "REVIEW_MENU_SECTION"),
          ("sayNextSectionDefault", "NEXT_SECTION_DEFAULT"), ("sayAllSectionsDone", "ALL_SECTIONS_DONE"),
          ("saySectionFolderFailed", "SECTION_FOLDER_FAILED"), ("sayHelpText", "HELP")]
for dart, py in CONSTS:
    eq(dart, getattr(S, py))
eq("reminderLimit", S.REMINDER_LIMIT)
eq("menuWait.inSeconds", int(S.MENU_WAIT))
eq("stillWaitingEvery.inSeconds", int(S.STILL_WAITING_EVERY))
eq("maxQuestion", S.MAX_QUESTION)
eq("sectionSlots", S.SECTION_SLOTS)
consts = out; out = []

eq("[for (var n = 0; n <= 101; n++) cardinal(n)]", [S.cardinal(n) for n in range(0, 102)])
eq("[for (var n = 0; n <= 101; n++) ordinal(n)]", [S.ordinal(n) for n in range(0, 102)])
eq("[for (var n = 1; n <= 100; n++) ordinalCapital(n)]", [S.ordinal_capital(n) for n in range(1, 101)])
numbers = out; out = []

LISTS = [[], [4], [3, 5], [1, 2, 3], [1, 2, 3, 4], [9, 1, 2, 3, 4, 7, 10, 11, 12, 13, 20], list(range(1, 40, 2)), [5, 5, 6, 7, 8, 30]]
for l in LISTS:
    eq("listText(%s)" % d(l), S.list_text(l))
    eq("compactList(%s)" % d(l), S.compact_list(l))
    eq("missingAnswers(%s, %d)" % (d(l), max(l) if l else 0), S.missing_answers(l, max(l) if l else 0))
    eq("sectionMissing(%s, 40)" % d(l), S.section_missing(l, 40))
    eq("testCompleted(7, %s)" % d(l), S.test_completed(7, l))
    eq("sectionCompleted(2, 5, %s)" % d(l), S.section_completed(2, 5, l))
    eq("testCompletedSections([3, 0, 4], 3, %s)" % d(l), S.test_completed_sections([3, 0, 4], 3, l))
eq("missingAnswers(const [], 9)", S.missing_answers([], 9))
eq("missingAnswers(%s, 30)" % d(list(range(1, 20))), S.missing_answers(list(range(1, 20)), 30))
eq("testCompleted(0)", S.test_completed(0))
eq("testCompleted(%d, %s)" % (3, d(list(range(1, 20)))), S.test_completed(3, list(range(1, 20))))
eq("testCompletedSections([0, 0], 1)", S.test_completed_sections([0, 0], 1))
eq("sectionCompleted(1, 0)", S.section_completed(1, 0))
lists = out; out = []

for attempt in (1, 2, 3, 4):
    eq("reask(sayConfirmEndAgain, %d)" % attempt, S.reask(S.CONFIRM_END_AGAIN, attempt))
for c in (0, 1, 12):
    eq("reviewStart(%d, ending: true)" % c, S.review_start(c, True))
    eq("reviewStart(%d, ending: false)" % c, S.review_start(c, False))
    eq("reviewStartSection(%d)" % c, S.review_start_section(c))
    eq("reviewReport(%d)" % c, S.review_report(c))
    eq("statusText(%d, %d)" % (c, c + 1), S.status(c, c + 1))
    eq("noAnswerFor(%d)" % (c + 1), S.no_answer_for(c + 1))
for sec in (1, 2, 3, 4):
    for q in (0, 40):
        eq("sectionStart(%d, %d)" % (sec, q), S.section_start(sec, q))
        eq("sectionHere(%d, %d)" % (sec, q), S.section_here(sec, q))
    eq("askNextSection(%d)" % sec, S.ask_next_section(sec))
    eq("askNextSectionAgain(%d)" % sec, S.ask_next_section_again(sec))
eq("numberRejected(45, 40)", S.number_rejected(45, 40))
sentences = out; out = []

# Sesli komut tablosundaki her söyleniş telefonda aynı numarayı vermelidir
table = S.answer_command_phrases()
cases = []
for name, text in table.items():
    n = int(name.split(":")[1])
    for phrase in text.split(","):
        cases.append((phrase.strip(), n))

print("// BU DOSYA ÜRETİLMİŞTİR (tools/say_sinama_uret.py); elle değiştirmeyin.")
print("import 'package:egitim_asistani/sinav/exam_commands.dart';")
print("import 'package:egitim_asistani/sinav/exam_say.dart';")
print("import 'package:flutter_test/flutter_test.dart';")
print()
print("void main() {")
for title, lines in (("cümle sabitleri Windows programıyla aynı", consts), ("sayı sözcükleri aynı", numbers),
                     ("numara listeleri ve tamamlanma cümleleri aynı", lists), ("değişkenli cümleler aynı", sentences)):
    print("  test('%s', () {" % title)
    print("\n".join(lines))
    print("  });")
    print()
print("  test('numaralı cevap komutu: Windows tablosundaki her söyleniş aynı numarayı verir', () {")
print("    const cases = <(String, int)>[")
for phrase, n in cases:
    print("      (%s, %d)," % (d(phrase), n))
print("    ];")
print("    for (final (phrase, n) in cases) {")
print("      expect(examAnswerNumber(phrase), n, reason: phrase);")
print("      expect(examCommandOf(phrase), ExamCommand.answer, reason: phrase);")
print("    }")
print("    expect(examAnswerNumber('5. sorunun cevabını tekrarla'), 5);")
print("    expect(examAnswerNumber('Beşinci sorunun cevabı'), 5);")
print("    expect(examAnswerNumber('cevapları tekrarla'), isNull);")
print("    expect(examAnswerNumber('Soru 5, A şıkkı'), isNull);")
print("  });")
print("}")
