// ÜRETİLMİŞ DOSYA: tools/yerel_uret.py <Windows klasörü> > test/yerel_test.dart
// Beklenen değerleri Windows programı (sk/local_ai.py) üretir; elle değiştirmeyin.
import 'package:egitim_asistani/rag/local_mode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("yerel yapay zekanın kuralları (yer, istem, cevap temizleme, karşılaştırma, yazı birleştirme) Windows ile aynı", () {
    expect(localName, "Yerel model");
    expect(localDefaultMode, "fallback");
    expect(localNoteNoText, "Yerel model soruyu göremez; yazısı okunamadığı için yerel model cevap vermedi.");
    expect(localNoteFallback, "Öteki modellere ulaşılamadı; cevap yerel modelden (internetsiz) geldi.");
    expect(localNoteFirst, "Önce yerel modelin cevabı okundu.");
    expect(localNoteFirstSame, "%s yerel modelle aynı cevabı verdi.");
    expect(localNoteFirstChanged, "%s farklı cevap verdi; cevap onunla yenilendi.");
    expect(localNoteFailed, "Yerel model cevap veremedi: %s");
    expect(localExamSystem, "Sen çoktan seçmeli sınav sorularını çözen bir yardımcısın. Sana kameradan ya da belgeden okunmuş soru metni verilir; okuma hataları olabilir. Her soru için doğru şıkkı bul ve yalnız şu biçimde bir satır yaz: Soru N, X (N sorunun numarası, X doğru şıkkın harfi). Açıklama, gerekçe ya da başka bir şey yazma. Metinde çözülecek soru yoksa yalnız SORU YOK yaz.");
    expect(localNoteOnlyUnsupported, "Yalnız yerel model seçili: öteki modeller kullanılmıyor ve bu iş yerel modelle yapılamıyor (yerel model resim ve PDF dosyası göremez).");
    expect(localModes, ["off", "first", "last", "fallback", "only"]);
    expect(localModeLabels, {"off": "Kapalı", "first": "İlk sırada (önce yerel model, sonra ötekiler)", "last": "Son sırada (önce ötekiler, en son yerel model)", "fallback": "Yalnız ötekilere ulaşılamazsa", "only": "Yalnız yerel model (öteki modeller kullanılmaz)"});
    expect(effectiveLocalMode("off", true), "off");
    expect(effectiveLocalMode("off", false), "off");
    expect(localTutorPosition("off"), null);
    expect(effectiveLocalMode("first", true), "first");
    expect(effectiveLocalMode("first", false), "off");
    expect(localTutorPosition("first"), "first");
    expect(effectiveLocalMode("last", true), "last");
    expect(effectiveLocalMode("last", false), "off");
    expect(localTutorPosition("last"), "last");
    expect(effectiveLocalMode("fallback", true), "fallback");
    expect(effectiveLocalMode("fallback", false), "off");
    expect(localTutorPosition("fallback"), "last");
    expect(effectiveLocalMode("only", true), "only");
    expect(effectiveLocalMode("only", false), "only");
    expect(localTutorPosition("only"), "only");
    expect(effectiveLocalMode("xx", true), "off");
    expect(effectiveLocalMode("xx", false), "off");
    expect(localTutorPosition("xx"), null);
    expect(effectiveLocalMode("", true), "off");
    expect(effectiveLocalMode("", false), "off");
    expect(localTutorPosition(""), null);
    expect(localExamPrompt(" metin ", 5, "kısa"), "Numarası okunamayan ilk soru 5. sorudur.\nEk talimat: kısa\nSoru metni:\nmetin");
    expect(localExamPrompt("a\nb", null, ""), "Soru metni:\na\nb");
    expect(localExamPrompt("x", 0, "  "), "Soru metni:\nx");
    expect(localExamPrompt("Soru 3 ...", 12, "Türkçe cevapla"), "Numarası okunamayan ilk soru 12. sorudur.\nEk talimat: Türkçe cevapla\nSoru metni:\nSoru 3 ...");
    expect(cleanLocalAnswers("<think>uzun</think>\n**Soru 12:** B\n13) c\nSoru 12, D\nAçıklama: çünkü...\nQuestion 14 - (E)\n", null), "Soru 12, B\nSoru 13, C\nSoru 14, E");
    expect(cleanLocalAnswers("<think>uzun</think>\n**Soru 12:** B\n13) c\nSoru 12, D\nAçıklama: çünkü...\nQuestion 14 - (E)\n", 7), "Soru 12, B\nSoru 13, C\nSoru 14, E");
    expect(cleanLocalAnswers("B", null), "");
    expect(cleanLocalAnswers("B", 7), "Soru 7, B");
    expect(cleanLocalAnswers("Cevap: (d).", null), "");
    expect(cleanLocalAnswers("Cevap: (d).", 7), "Soru 7, D");
    expect(cleanLocalAnswers("SORU YOK", null), "SORU YOK");
    expect(cleanLocalAnswers("SORU YOK", 7), "SORU YOK");
    expect(cleanLocalAnswers("Soru yok.\nSoru 2, A", null), "Soru 2, A");
    expect(cleanLocalAnswers("Soru yok.\nSoru 2, A", 7), "Soru 2, A");
    expect(cleanLocalAnswers("12 Bu soruda", null), "");
    expect(cleanLocalAnswers("12 Bu soruda", 7), "");
    expect(cleanLocalAnswers("Soru 5: Ankara", null), "");
    expect(cleanLocalAnswers("Soru 5: Ankara", 7), "");
    expect(cleanLocalAnswers("1-A\n2-b\n3 - C\n4.D\n5) E)", null), "Soru 1, A\nSoru 2, B\nSoru 3, C\nSoru 4, D\nSoru 5, E");
    expect(cleanLocalAnswers("1-A\n2-b\n3 - C\n4.D\n5) E)", 7), "Soru 1, A\nSoru 2, B\nSoru 3, C\nSoru 4, D\nSoru 5, E");
    expect(cleanLocalAnswers("  soru 7 , b  ", null), "Soru 7, B");
    expect(cleanLocalAnswers("  soru 7 , b  ", 7), "Soru 7, B");
    expect(cleanLocalAnswers("**Soru 9**: C", null), "Soru 9, C");
    expect(cleanLocalAnswers("**Soru 9**: C", 7), "Soru 9, C");
    expect(cleanLocalAnswers("Yanıt: E", null), "");
    expect(cleanLocalAnswers("Yanıt: E", 7), "Soru 7, E");
    expect(cleanLocalAnswers("answer: a", null), "");
    expect(cleanLocalAnswers("answer: a", 7), "Soru 7, A");
    expect(cleanLocalAnswers("Soru 3, F", null), "");
    expect(cleanLocalAnswers("Soru 3, F", 7), "");
    expect(cleanLocalAnswers("Soru 1, A\n\nSoru 1, B", null), "Soru 1, A");
    expect(cleanLocalAnswers("Soru 1, A\n\nSoru 1, B", 7), "Soru 1, A");
    expect(cleanLocalAnswers("Soru 101, B\nSoru 1000, A", null), "Soru 101, B");
    expect(cleanLocalAnswers("Soru 101, B\nSoru 1000, A", 7), "Soru 101, B");
    expect(cleanLocalAnswers("Doğru cevap B şıkkıdır.", null), "");
    expect(cleanLocalAnswers("Doğru cevap B şıkkıdır.", 7), "");
    expect(cleanLocalAnswers("SORU YOK\nSoru 4, C", null), "Soru 4, C");
    expect(cleanLocalAnswers("SORU YOK\nSoru 4, C", 7), "Soru 4, C");
    expect(cleanLocalAnswers("Soru 6 (B)", null), "Soru 6, B");
    expect(cleanLocalAnswers("Soru 6 (B)", 7), "Soru 6, B");
    expect(cleanLocalAnswers("Soru 8 – D", null), "Soru 8, D");
    expect(cleanLocalAnswers("Soru 8 – D", 7), "Soru 8, D");
    expect(cleanLocalAnswers("", null), "");
    expect(cleanLocalAnswers("", 7), "");
    expect(cleanLocalAnswers("<think>Soru 1, A</think>Soru 1, C", null), "Soru 1, C");
    expect(cleanLocalAnswers("<think>Soru 1, A</think>Soru 1, C", 7), "Soru 1, C");
    expect(optionKey("A şıkkı"), "A");
    expect(optionKey("(b)"), "B");
    expect(optionKey("Doğru"), "DOĞRU");
    expect(optionKey("e) metin"), "E");
    expect(optionKey("Ankara"), "ANKARA");
    expect(optionKey("  c "), "C");
    expect(optionKey(""), "");
    expect(optionKey("Aşağı"), "AŞAĞI");
    expect(optionKey("ışık"), "IŞIK");
    expect(optionKey("Yanlış"), "YANLIŞ");
    expect(optionKey("D şıkkı — gerekçe"), "D");
    expect(compareAnswers([(1, "A şıkkı"), (2, "B şıkkı"), (3, "Doğru")], [(1, "A"), (2, "C"), (3, "doğru")]).$1, 2);
    expect(compareAnswers([(1, "A şıkkı"), (2, "B şıkkı"), (3, "Doğru")], [(1, "A"), (2, "C"), (3, "doğru")]).$2, [(2, "B şıkkı", "C")]);
    { final (same, diffs) = compareAnswers([(2, "B")], [(3, "D"), (1, "A"), (null, "A"), (3, "E"), (2, "A")]); expect(same, 0); expect(diffs, [(2, "B", "A")]); expect(localDifferenceNote(same, diffs), "Yerel model 1 soruda farklı cevap verdi (Soru 2: A)."); expect(localDifferenceSpoken(diffs), "Yerel model 2. soruda A dedi."); }
    { final (same, diffs) = compareAnswers([(4, "d")], [(2, "B"), (6, "A")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(1, "A"), (5, "E")], [(1, "B"), (2, "C")]); expect(same, 0); expect(diffs, [(1, "A", "B")]); expect(localDifferenceNote(same, diffs), "Yerel model 1 soruda farklı cevap verdi (Soru 1: B)."); expect(localDifferenceSpoken(diffs), "Yerel model 1. soruda B dedi."); }
    { final (same, diffs) = compareAnswers([(5, "a"), (null, "e"), (2, "b"), (4, "D"), (1, "D")], [(2, "A"), (6, "E"), (6, "C")]); expect(same, 0); expect(diffs, [(2, "b", "A")]); expect(localDifferenceNote(same, diffs), "Yerel model 1 soruda farklı cevap verdi (Soru 2: A)."); expect(localDifferenceSpoken(diffs), "Yerel model 2. soruda A dedi."); }
    { final (same, diffs) = compareAnswers([], [(4, "C"), (6, "E")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(3, "b")], [(2, "D"), (3, "B"), (1, "C"), (2, "A")]); expect(same, 1); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model de aynı cevabı verdi (1 soru)."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([], []); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(5, "E"), (4, "d"), (5, "c")], [(2, "B"), (5, "B"), (null, "D"), (1, "D"), (2, "B")]); expect(same, 0); expect(diffs, [(5, "E", "B"), (5, "c", "B")]); expect(localDifferenceNote(same, diffs), "Yerel model 2 soruda farklı cevap verdi (Soru 5: B, Soru 5: B)."); expect(localDifferenceSpoken(diffs), "Yerel model 5. soruda B, 5. soruda B dedi."); }
    { final (same, diffs) = compareAnswers([(3, "e"), (2, "d")], [(2, "A")]); expect(same, 0); expect(diffs, [(2, "d", "A")]); expect(localDifferenceNote(same, diffs), "Yerel model 1 soruda farklı cevap verdi (Soru 2: A)."); expect(localDifferenceSpoken(diffs), "Yerel model 2. soruda A dedi."); }
    { final (same, diffs) = compareAnswers([], [(1, "C"), (6, "E"), (4, "B"), (null, "C"), (1, "C")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(null, "A"), (2, "B"), (2, "a")], []); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(2, "a"), (1, "b")], [(5, "A"), (2, "E"), (1, "D"), (2, "B")]); expect(same, 0); expect(diffs, [(2, "a", "B"), (1, "b", "D")]); expect(localDifferenceNote(same, diffs), "Yerel model 2 soruda farklı cevap verdi (Soru 2: B, Soru 1: D)."); expect(localDifferenceSpoken(diffs), "Yerel model 2. soruda B, 1. soruda D dedi."); }
    { final (same, diffs) = compareAnswers([(3, "e"), (1, "a")], [(null, "C"), (null, "D"), (1, "C"), (6, "C")]); expect(same, 0); expect(diffs, [(1, "a", "C")]); expect(localDifferenceNote(same, diffs), "Yerel model 1 soruda farklı cevap verdi (Soru 1: C)."); expect(localDifferenceSpoken(diffs), "Yerel model 1. soruda C dedi."); }
    { final (same, diffs) = compareAnswers([(4, "B"), (3, "D")], [(1, "A"), (null, "A"), (null, "B")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(5, "C"), (4, "A"), (4, "c"), (4, "D")], [(null, "A"), (6, "E")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(3, "D"), (3, "D")], [(3, "D")]); expect(same, 2); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model de aynı cevabı verdi (2 soru)."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(null, "D"), (3, "c"), (1, "b")], [(3, "B")]); expect(same, 0); expect(diffs, [(3, "c", "B")]); expect(localDifferenceNote(same, diffs), "Yerel model 1 soruda farklı cevap verdi (Soru 3: B)."); expect(localDifferenceSpoken(diffs), "Yerel model 3. soruda B dedi."); }
    { final (same, diffs) = compareAnswers([], []); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(2, "D"), (4, "D")], [(3, "C")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(2, "A")], [(4, "A"), (4, "D")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(5, "A"), (3, "b"), (null, "b"), (1, "e"), (1, "a")], [(5, "D"), (6, "C")]); expect(same, 0); expect(diffs, [(5, "A", "D")]); expect(localDifferenceNote(same, diffs), "Yerel model 1 soruda farklı cevap verdi (Soru 5: D)."); expect(localDifferenceSpoken(diffs), "Yerel model 5. soruda D dedi."); }
    { final (same, diffs) = compareAnswers([(4, "D"), (5, "E"), (2, "b")], [(null, "C"), (5, "B"), (null, "D")]); expect(same, 0); expect(diffs, [(5, "E", "B")]); expect(localDifferenceNote(same, diffs), "Yerel model 1 soruda farklı cevap verdi (Soru 5: B)."); expect(localDifferenceSpoken(diffs), "Yerel model 5. soruda B dedi."); }
    { final (same, diffs) = compareAnswers([(1, "E"), (5, "A"), (1, "c"), (4, "c")], [(3, "D"), (1, "A"), (1, "B"), (null, "E"), (2, "A")]); expect(same, 0); expect(diffs, [(1, "E", "B"), (1, "c", "B")]); expect(localDifferenceNote(same, diffs), "Yerel model 2 soruda farklı cevap verdi (Soru 1: B, Soru 1: B)."); expect(localDifferenceSpoken(diffs), "Yerel model 1. soruda B, 1. soruda B dedi."); }
    { final (same, diffs) = compareAnswers([(3, "D"), (4, "A"), (1, "C")], [(4, "C"), (6, "E"), (6, "D"), (4, "D"), (null, "A")]); expect(same, 0); expect(diffs, [(4, "A", "D")]); expect(localDifferenceNote(same, diffs), "Yerel model 1 soruda farklı cevap verdi (Soru 4: D)."); expect(localDifferenceSpoken(diffs), "Yerel model 4. soruda D dedi."); }
    { final (same, diffs) = compareAnswers([], [(4, "A"), (3, "E"), (6, "C"), (4, "B"), (null, "C")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([], [(null, "C"), (6, "C"), (6, "A"), (null, "E")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(3, "D"), (2, "b"), (1, "c")], [(null, "A"), (null, "E"), (6, "C")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([(3, "b"), (5, "c"), (null, "D"), (5, "E")], [(3, "A"), (6, "E"), (1, "C")]); expect(same, 0); expect(diffs, [(3, "b", "A")]); expect(localDifferenceNote(same, diffs), "Yerel model 1 soruda farklı cevap verdi (Soru 3: A)."); expect(localDifferenceSpoken(diffs), "Yerel model 3. soruda A dedi."); }
    { final (same, diffs) = compareAnswers([(1, "C")], [(3, "C"), (2, "E")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    { final (same, diffs) = compareAnswers([], [(1, "A"), (5, "C"), (null, "E"), (null, "D"), (6, "E")]); expect(same, 0); expect(diffs, []); expect(localDifferenceNote(same, diffs), "Yerel model bu soruları cevaplayamadı."); expect(localDifferenceSpoken(diffs), ""); }
    expect(localDifferenceSpoken([(1, "A", "B"), (2, "A", "B"), (3, "A", "B"), (4, "A", "B"), (5, "A", "B"), (6, "A", "B")]), "Yerel model 1. soruda B, 2. soruda B, 3. soruda B dedi. 3 soruda daha farklı.");
    expect(localDifferenceNote(0, [(1, "A", "B"), (2, "A", "B"), (3, "A", "B"), (4, "A", "B"), (5, "A", "B"), (6, "A", "B"), (7, "A", "B")]), "Yerel model 7 soruda farklı cevap verdi (Soru 1: B, Soru 2: B, Soru 3: B, Soru 4: B, Soru 5: B).");
    expect(ocrJoin([[("A) 3", 0.521, 0.105, 0.9, 0.95), ("ışık", 0.229, 0.18, 0.9, 0.95), ("1. İki artı iki?", 0.677, 0.105, 0.9, 0.95), ("Soru 2", 0.913, 0.5, 0.9, 0.95)], [("Soru 2", 0.787, 0.2, 0.9, 0.95), ("  ", 0.141, 0.105, 0.9, 0.95)], [("ışık", 0.133, 0.104, 0.9, 0.95), ("D) altı", 0.178, 0.105, 0.9, 0.95), ("1. iki  artı iki?", 0.576, 0.5, 0.9, 0.95), ("A) 3", 0.077, 0.104, 0.9, 0.95), ("ışık", 0.654, 0.105, 0.9, 0.95)]]), "A) 3\n1. İki artı iki?\nışık\nSoru 2\nD) altı");
    expect(ocrJoin([]), "");
    expect(ocrJoin([]), "");
    expect(ocrJoin([]), "");
    expect(ocrJoin([[], [("B) 4", 0.584, 0.5, 0.9, 0.95)]]), "B) 4");
    expect(ocrJoin([]), "");
    expect(ocrJoin([]), "");
    expect(ocrJoin([[("C) beş", 0.675, 0.5, 0.9, 0.95), ("IŞIK", 0.853, 0.5, 0.9, 0.95), ("1. iki  artı iki?", 0.897, 0.105, 0.9, 0.95), ("ışık", 0.23, 0.327, 0.9, 0.95), ("Soru 2", 0.996, 0.2, 0.9, 0.95)]]), "1. iki  artı iki?\nSoru 2\nışık\nC) beş");
    expect(ocrJoin([[("IŞIK", 0.438, 0.105, 0.9, 0.95), ("B) 4", 0.897, 0.5, 0.9, 0.95)], [("ışık", 0.404, 0.1, 0.9, 0.95), ("B) 4", 0.511, 0.458, 0.9, 0.95), ("ışık", 0.604, 0.1, 0.9, 0.95), ("IŞIK", 0.483, 0.2, 0.9, 0.95)], [("A) 3", 0.149, 0.105, 0.9, 0.95), ("B) 4", 0.948, 0.5, 0.9, 0.95), ("D) altı", 0.547, 0.105, 0.9, 0.95), ("1. İki artı iki?", 0.524, 0.1, 0.9, 0.95)]]), "IŞIK\nB) 4\n1. İki artı iki?\nA) 3\nD) altı");
    expect(ocrJoin([[]]), "");
    expect(ocrJoin([[], []]), "");
    expect(ocrJoin([[], [("IŞIK", 0.61, 0.104, 0.9, 0.95), ("B) 4", 0.655, 0.953, 0.9, 0.95), ("A) 3", 0.56, 0.694, 0.9, 0.95), ("Soru 2", 0.156, 0.104, 0.9, 0.95), ("IŞIK", 0.484, 0.104, 0.9, 0.95)]]), "Soru 2\nIŞIK\nA) 3\nB) 4");
    expect(ocrJoin([[("abcdefgh", 0.1, 0.1, 1.0, 1.0), ("ijklmnop", 0.1, 0.2, 1.0, 1.0), ("qrs", 0.1, 0.3, 1.0, 1.0)]], limit: 12), "abcdefgh\nijklmnop");
  });
}
