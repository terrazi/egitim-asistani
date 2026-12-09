# -*- coding: utf-8 -*-
"""Windows programının (sk/answers.py, sk/prompts.py) sınav talimat metinlerini Dart sabitlerine çevirir.
Üç sürümde talimatlar kelimesi kelimesine aynı olsun diye metinler elle yazılmaz, buradan üretilir.
Kullanım: python3 tools/sinav_metinleri_uret.py <EgitimAsistanim_Windows klasörü> > lib/sinav/exam_prompts.dart"""
import json, sys
sys.path.insert(0, sys.argv[1])
import sk.answers as A
import sk.prompts as PR

def dart(text):
    return json.dumps(text, ensure_ascii=False).replace("$", "\\$")

def sw(text):
    return text.replace("\\n", "\n").replace('\\"', '"')

print("// BU DOSYA ÜRETİLMİŞTİR (tools/sinav_metinleri_uret.py); elle değiştirmeyin.")
print("// Kaynak: Windows programı sk/answers.py ve sk/prompts.py. Üç sürümde talimat metinleri aynıdır.")
print()
print("/// Kamera taraması için sistem talimatı.")
print("const String pageSystem = %s;" % dart(A.PAGE_SYSTEM))
print()
print("/// PDF belgesi için sistem talimatı.")
print("const String docSystem = %s;" % dart(A.DOC_SYSTEM))
print()
print("/// Çözüm kuralları: iki sistem talimatına da eklenir (Windows: SOLVE_SECTION).")
print("const String solveSection = %s;" % dart(A.SOLVE_SECTION))
print()
print("/// Kaynaklara göre cevaplama açıkken sistem talimatına eklenir (Windows: SOURCE_INSTRUCTION).")
print("const String sourceInstruction = %s;" % dart(sw(PR.SOURCE_INSTRUCTION)))
print()
print("/// Kamera taramasının kullanıcı mesajı parçaları (bkz. pageText).")
print("const List<String> pageTextStrings = [")
for s in PR.PAGE_TEXT_STRINGS:
    print("  %s," % dart(sw(s)))
print("];")
print()
print("/// Kamerayla çekilen TEK soru için sistem talimatı (Windows: CAPTURE_SYSTEM; eski iPhone Sesli Kontrol: captureSystemPrompt).")
print("const String captureSystem = %s;" % dart(A.CAPTURE_SYSTEM))
print()
print("/// Sesle okunan soru için sistem talimatı (Windows: SPOKEN_SYSTEM; eski iPhone Sesli Kontrol: AnswerService.systemPrompt).")
print("const String spokenSystem = %s;" % dart(PR.SPOKEN_SYSTEM))
print()
print("const String traceSep = %s;" % dart(A.TRACE_SEP))
print("const String answersMark = %s;" % dart("=== CEVAPLAR ==="))
