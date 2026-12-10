// ÜRETİLMİŞ DOSYA: tools/emin_uret.py <Windows klasörü> > test/emin_test.dart
// Beklenen değerleri Windows programı (sk/sure.py) üretir; elle değiştirmeyin.
import 'package:egitim_asistani/rag/sure_vote.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("güven ölçümü (şık kaydırma, sayım, eşik önerisi) Windows ile aynı", () {
    expect(sureChoiceLabel((3, 3)), "3 kez çöz, üçü de aynıysa cevapla");
    expect(sureChoiceLabel((5, 4)), "5 kez çöz, en az dördü aynıysa cevapla");
    expect(sureChoiceLabel((5, 5)), "5 kez çöz, beşi de aynıysa cevapla");
    expect(sureChoices, [(3, 3), (5, 4), (5, 5)]);
    expect(sureDefault, (3, 3));
    expect(voteOrders(2, 1), [[0, 1]]);
    expect(voteOrders(2, 3), [[0, 1], [1, 0], [1, 0]]);
    expect(voteOrders(2, 5), [[0, 1], [1, 0], [1, 0], [0, 1], [1, 0]]);
    expect(voteOrders(2, 6), [[0, 1], [1, 0], [1, 0], [0, 1], [1, 0], [0, 1]]);
    expect(voteOrders(3, 1), [[0, 1, 2]]);
    expect(voteOrders(3, 3), [[0, 1, 2], [1, 2, 0], [2, 0, 1]]);
    expect(voteOrders(3, 5), [[0, 1, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0], [0, 2, 1]]);
    expect(voteOrders(3, 6), [[0, 1, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0], [0, 2, 1], [1, 0, 2]]);
    expect(voteOrders(4, 1), [[0, 1, 2, 3]]);
    expect(voteOrders(4, 3), [[0, 1, 2, 3], [1, 2, 3, 0], [2, 3, 0, 1]]);
    expect(voteOrders(4, 5), [[0, 1, 2, 3], [1, 2, 3, 0], [2, 3, 0, 1], [3, 0, 1, 2], [3, 2, 1, 0]]);
    expect(voteOrders(4, 6), [[0, 1, 2, 3], [1, 2, 3, 0], [2, 3, 0, 1], [3, 0, 1, 2], [3, 2, 1, 0], [0, 3, 2, 1]]);
    expect(voteOrders(5, 1), [[0, 1, 2, 3, 4]]);
    expect(voteOrders(5, 3), [[0, 1, 2, 3, 4], [1, 2, 3, 4, 0], [2, 3, 4, 0, 1]]);
    expect(voteOrders(5, 5), [[0, 1, 2, 3, 4], [1, 2, 3, 4, 0], [2, 3, 4, 0, 1], [3, 4, 0, 1, 2], [4, 0, 1, 2, 3]]);
    expect(voteOrders(5, 6), [[0, 1, 2, 3, 4], [1, 2, 3, 4, 0], [2, 3, 4, 0, 1], [3, 4, 0, 1, 2], [4, 0, 1, 2, 3], [4, 3, 2, 1, 0]]);
    expect(permutedText(' Hangisi? ', ['bir', 'iki ', 'üç', 'dört', 'beş'], [2, 3, 4, 0, 1]), "Hangisi?\nA) üç\nB) dört\nC) beş\nD) bir\nE) iki");
    expect(mapBack([0, 1, 2, 3, 4], "A"), "A");
    expect(mapBack([0, 1, 2, 3, 4], "B"), "B");
    expect(mapBack([0, 1, 2, 3, 4], "C"), "C");
    expect(mapBack([0, 1, 2, 3, 4], "D"), "D");
    expect(mapBack([0, 1, 2, 3, 4], "E"), "E");
    expect(mapBack([0, 1, 2, 3, 4], "F"), null);
    expect(mapBack([0, 1, 2, 3, 4], null), null);
    expect(mapBack([2, 3, 4, 0, 1], "A"), "C");
    expect(mapBack([2, 3, 4, 0, 1], "B"), "D");
    expect(mapBack([2, 3, 4, 0, 1], "C"), "E");
    expect(mapBack([2, 3, 4, 0, 1], "D"), "A");
    expect(mapBack([2, 3, 4, 0, 1], "E"), "B");
    expect(mapBack([2, 3, 4, 0, 1], "F"), null);
    expect(mapBack([2, 3, 4, 0, 1], null), null);
    expect(mapBack([4, 3, 2, 1, 0], "A"), "E");
    expect(mapBack([4, 3, 2, 1, 0], "B"), "D");
    expect(mapBack([4, 3, 2, 1, 0], "C"), "C");
    expect(mapBack([4, 3, 2, 1, 0], "D"), "B");
    expect(mapBack([4, 3, 2, 1, 0], "E"), "A");
    expect(mapBack([4, 3, 2, 1, 0], "F"), null);
    expect(mapBack([4, 3, 2, 1, 0], null), null);
    expect(mapBack([1, 2, 3, 0], "A"), "B");
    expect(mapBack([1, 2, 3, 0], "B"), "C");
    expect(mapBack([1, 2, 3, 0], "C"), "D");
    expect(mapBack([1, 2, 3, 0], "D"), "A");
    expect(mapBack([1, 2, 3, 0], "E"), null);
    expect(mapBack([1, 2, 3, 0], "F"), null);
    expect(mapBack([1, 2, 3, 0], null), null);
    { final v = tally(["B", "E", "B", "B"]); expect((v.top, v.agree, v.runs), ("B", 3, 4)); expect(sureNote(v), "Emin değilim: 4 çözümün 3 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "4 çözümün 3 tanesinde aynı cevap çıktı."); expect(v.sure(3), true); expect(v.sure(4), false); }
    { final v = tally(["D", "E", "B", "E"]); expect((v.top, v.agree, v.runs), ("E", 2, 4)); expect(sureNote(v), "Emin değilim: 4 çözümün 2 tanesinde E çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "4 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B", "B"]); expect((v.top, v.agree, v.runs), ("B", 2, 2)); expect(sureNote(v), "Emin değilim: 2 çözümün 2 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "2 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D", null, "E", "B", "B"]); expect((v.top, v.agree, v.runs), ("B", 2, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 2 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D"]); expect((v.top, v.agree, v.runs), ("D", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B", "A", "E"]); expect((v.top, v.agree, v.runs), ("B", 1, 3)); expect(sureNote(v), "Emin değilim: 3 çözümün 1 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "3 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["E"]); expect((v.top, v.agree, v.runs), ("E", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde E çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D", null, null, "E"]); expect((v.top, v.agree, v.runs), ("D", 1, 4)); expect(sureNote(v), "Emin değilim: 4 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "4 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["E", "A"]); expect((v.top, v.agree, v.runs), ("E", 1, 2)); expect(sureNote(v), "Emin değilim: 2 çözümün 1 tanesinde E çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "2 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["A", "A", "A", "B", "B"]); expect((v.top, v.agree, v.runs), ("A", 3, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 3 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 3 tanesinde aynı cevap çıktı."); expect(v.sure(3), true); expect(v.sure(4), false); }
    { final v = tally(["A", "B", "D", "C", "D"]); expect((v.top, v.agree, v.runs), ("D", 2, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 2 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B", "B", "E", "B", null]); expect((v.top, v.agree, v.runs), ("B", 3, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 3 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 3 tanesinde aynı cevap çıktı."); expect(v.sure(3), true); expect(v.sure(4), false); }
    { final v = tally(["D", "A", null]); expect((v.top, v.agree, v.runs), ("D", 1, 3)); expect(sureNote(v), "Emin değilim: 3 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "3 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D"]); expect((v.top, v.agree, v.runs), ("D", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D", "E", "B"]); expect((v.top, v.agree, v.runs), ("D", 1, 3)); expect(sureNote(v), "Emin değilim: 3 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "3 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally([null]); expect((v.top, v.agree, v.runs), (null, 0, 1)); expect(sureNote(v), "Emin değilim: çözümlerde cevap çıkmadı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 0 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["C", "B", "B"]); expect((v.top, v.agree, v.runs), ("B", 2, 3)); expect(sureNote(v), "Emin değilim: 3 çözümün 2 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "3 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["C", "A", "A", "E", "B"]); expect((v.top, v.agree, v.runs), ("A", 2, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 2 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D"]); expect((v.top, v.agree, v.runs), ("D", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B"]); expect((v.top, v.agree, v.runs), ("B", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D", "A", "A"]); expect((v.top, v.agree, v.runs), ("A", 2, 3)); expect(sureNote(v), "Emin değilim: 3 çözümün 2 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "3 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B"]); expect((v.top, v.agree, v.runs), ("B", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["A", "D"]); expect((v.top, v.agree, v.runs), ("A", 1, 2)); expect(sureNote(v), "Emin değilim: 2 çözümün 1 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "2 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally([null, "D", "D", "A"]); expect((v.top, v.agree, v.runs), ("D", 2, 4)); expect(sureNote(v), "Emin değilim: 4 çözümün 2 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "4 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally([null, "B", "B", null, "C"]); expect((v.top, v.agree, v.runs), ("B", 2, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 2 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["A", "C", "C"]); expect((v.top, v.agree, v.runs), ("C", 2, 3)); expect(sureNote(v), "Emin değilim: 3 çözümün 2 tanesinde C çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "3 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D"]); expect((v.top, v.agree, v.runs), ("D", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B"]); expect((v.top, v.agree, v.runs), ("B", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally([null, "A"]); expect((v.top, v.agree, v.runs), ("A", 1, 2)); expect(sureNote(v), "Emin değilim: 2 çözümün 1 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "2 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["A"]); expect((v.top, v.agree, v.runs), ("A", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B", "D", "B", null]); expect((v.top, v.agree, v.runs), ("B", 2, 4)); expect(sureNote(v), "Emin değilim: 4 çözümün 2 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "4 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B", "D", "E", "B", null]); expect((v.top, v.agree, v.runs), ("B", 2, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 2 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D", null]); expect((v.top, v.agree, v.runs), ("D", 1, 2)); expect(sureNote(v), "Emin değilim: 2 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "2 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["A", "D", "D", "B"]); expect((v.top, v.agree, v.runs), ("D", 2, 4)); expect(sureNote(v), "Emin değilim: 4 çözümün 2 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "4 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["C"]); expect((v.top, v.agree, v.runs), ("C", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde C çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["C", "A", "B", "B", "D"]); expect((v.top, v.agree, v.runs), ("B", 2, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 2 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally([null, "E", "A", "A", "B"]); expect((v.top, v.agree, v.runs), ("A", 2, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 2 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D", "C"]); expect((v.top, v.agree, v.runs), ("D", 1, 2)); expect(sureNote(v), "Emin değilim: 2 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "2 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B"]); expect((v.top, v.agree, v.runs), ("B", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["C", "B", "C", "D", "A"]); expect((v.top, v.agree, v.runs), ("C", 2, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 2 tanesinde C çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["A"]); expect((v.top, v.agree, v.runs), ("A", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["E", null]); expect((v.top, v.agree, v.runs), ("E", 1, 2)); expect(sureNote(v), "Emin değilim: 2 çözümün 1 tanesinde E çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "2 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["A", "E"]); expect((v.top, v.agree, v.runs), ("A", 1, 2)); expect(sureNote(v), "Emin değilim: 2 çözümün 1 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "2 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["C", "E", "D"]); expect((v.top, v.agree, v.runs), ("C", 1, 3)); expect(sureNote(v), "Emin değilim: 3 çözümün 1 tanesinde C çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "3 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["E", "D"]); expect((v.top, v.agree, v.runs), ("E", 1, 2)); expect(sureNote(v), "Emin değilim: 2 çözümün 1 tanesinde E çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "2 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B", "B", "D", "B", null]); expect((v.top, v.agree, v.runs), ("B", 3, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 3 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 3 tanesinde aynı cevap çıktı."); expect(v.sure(3), true); expect(v.sure(4), false); }
    { final v = tally(["C", "B"]); expect((v.top, v.agree, v.runs), ("C", 1, 2)); expect(sureNote(v), "Emin değilim: 2 çözümün 1 tanesinde C çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "2 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B", null, "B", "B", null]); expect((v.top, v.agree, v.runs), ("B", 3, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 3 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 3 tanesinde aynı cevap çıktı."); expect(v.sure(3), true); expect(v.sure(4), false); }
    { final v = tally(["B", null, "D", "D", "E"]); expect((v.top, v.agree, v.runs), ("D", 2, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 2 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D"]); expect((v.top, v.agree, v.runs), ("D", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["A"]); expect((v.top, v.agree, v.runs), ("A", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["A"]); expect((v.top, v.agree, v.runs), ("A", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["C", "B", null, null, "D"]); expect((v.top, v.agree, v.runs), ("C", 1, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 1 tanesinde C çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D", "B", "E"]); expect((v.top, v.agree, v.runs), ("D", 1, 3)); expect(sureNote(v), "Emin değilim: 3 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "3 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["C", "E", "B", null]); expect((v.top, v.agree, v.runs), ("C", 1, 4)); expect(sureNote(v), "Emin değilim: 4 çözümün 1 tanesinde C çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "4 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["B"]); expect((v.top, v.agree, v.runs), ("B", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D", "E"]); expect((v.top, v.agree, v.runs), ("D", 1, 2)); expect(sureNote(v), "Emin değilim: 2 çözümün 1 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "2 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["E", "A", "C", "B", "B"]); expect((v.top, v.agree, v.runs), ("B", 2, 5)); expect(sureNote(v), "Emin değilim: 5 çözümün 2 tanesinde B çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "5 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["A"]); expect((v.top, v.agree, v.runs), ("A", 1, 1)); expect(sureNote(v), "Emin değilim: 1 çözümün 1 tanesinde A çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "1 çözümün 1 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    { final v = tally(["D", "D", "B"]); expect((v.top, v.agree, v.runs), ("D", 2, 3)); expect(sureNote(v), "Emin değilim: 3 çözümün 2 tanesinde D çıktı. Bu soruyu bırakıyorum."); expect(sureConfirmed(v), "3 çözümün 2 tanesinde aynı cevap çıktı."); expect(v.sure(3), false); expect(v.sure(4), false); }
    {
      final sc = sureScores([(["B", "B", "C", "E", "B"], "C"), (["E", "C", "A", "A", "C"], "E"), (["D", "A", "B", "C", "D"], "C"), (["A", "E", "A", "D", "E"], "A"), (["C", "C", "E", "D", "A"], "A"), (["E", "D", "E", "A", "E"], "E"), (["D", "E", "B", "C", "D"], "D"), (["C", "D", "B", "D", "C"], "D"), (["A", "C", "A", "C", "D"], "B"), (["C", "E", "A", "C", "A"], "D"), (["E", "C", "D", "C", "B"], "C")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 11, 0, 0), ((5, 4), 11, 0, 0), ((5, 5), 11, 0, 0)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 0/11, doğru 0 (%0)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 0/11, doğru 0 (%0)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 0/11, doğru 0 (%0)"]);
      expect(recommendSure(sc), null);
    }
    {
      final sc = sureScores([(["A", "A", "A", "A", "A"], "A"), (["D", "D", "D", "D", "D"], "D"), (["E", "C", "C", "C", "C"], "C"), (["D", "B", "B", "B", "D"], "B"), (["C", "E", "E", "E", "E"], "E"), (["A", "E", "C", "A", "A"], "A"), (["A", "A", "A", "A", "A"], "A"), (["D", "B", "A", "A", "D"], "A"), (["E", "D", "D"], "B"), (["E", "E", "E"], "E"), (["C", "C", "C", "C", "C"], "C"), (["E", "D", "E"], "D"), (["E", "E", "E", "E", "E"], "E"), (["E", "E", "E"], "E"), (["A", "A", "A", "A", "D"], "A"), (["C", "C", "D", "C", "C"], "C"), (["B", "D", "A", "D", "D"], "D"), (["C", "C", "C", "C", "C"], "C"), (["E", "E", "A", "E", "E"], "E"), (["E", "E", "E", "E", "E"], "E"), (["E", "E", "B", "E", "E"], "E"), (["A", "B", "B", "B", "B"], "B"), (["E", "A", "A", "A", "A"], "A"), (["A", "A", "C", "A", "A"], "A"), (["C", "C", "C", "C", "C"], "C"), (["D", "E", "E", "E", "C"], "E"), (["A", "A", "A", "A", "A"], "A"), (["D", "D", "D", "D", "B"], "D"), (["D", "D", "D", "D", "D"], "D"), (["A", "D", "A", "A", "A"], "A"), (["C", "B", "D", "C", "C"], "C"), (["E", "E", "E", "E", "E"], "E"), (["C", "E", "C", "C", "C"], "C"), (["C", "C", "C", "C", "C"], "C"), (["B", "A", "B", "B", "B"], "B"), (["D", "D", "D", "D", "D"], "D"), (["C", "E", "A", "C", "A"], "C"), (["E", "E", "B", "E", "D"], "E"), (["E", "D", "E", "E", "E"], "E"), (["E", "E", "E", "E", "E"], "E")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 40, 18, 18), ((5, 4), 36, 28, 28), ((5, 5), 36, 14, 14)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 18/40, doğru 18 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 28/36, doğru 28 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 14/36, doğru 14 (%100)"]);
      expect(recommendSure(sc), (5, 4));
    }
    {
      final sc = sureScores([(["D", "C", "A", "C", "B"], "E"), (["B", "A", "D", "B", "A"], "D"), (["B", "C", "A", "B", "D"], "A"), (["D", "E", "B", "B", "A"], "E"), (["E", "C", "E", "B", "B"], "E"), (["B", "A", "A"], "B"), (["A", "E", "A", "B", "C"], "C"), (["C", "B", "A", "D", "E"], "D"), (["D", "C", "E", "E", "B"], "B"), (["D", "A", "D", "D", "D"], "D"), (["C", "E", "C", "C", "B"], "C"), (["C", "C", "E", "C", "C"], "B"), (["E", "C", "A", "D", "B"], "D"), (["B", "E", "A", "C", "B"], "E"), (["C", "D", "E", "E", "A"], "E")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 15, 0, 0), ((5, 4), 14, 2, 1), ((5, 5), 14, 0, 0)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 0/15, doğru 0 (%0)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 2/14, doğru 1 (%50)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 0/14, doğru 0 (%0)"]);
      expect(recommendSure(sc), null);
    }
    {
      final sc = sureScores([(["B", "C", "D", "C", "C"], "C"), (["C", "C", "D", "A", "A"], "E"), (["C", "D", "D", "A", "A"], "D"), (["B", "A", "A", "B", "D"], "A"), (["A", "A", "B", "B", "D"], "D"), (["A", "B", "A", "A", "A"], "A")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 6, 0, 0), ((5, 4), 6, 1, 1), ((5, 5), 6, 0, 0)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 0/6, doğru 0 (%0)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 1/6, doğru 1 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 0/6, doğru 0 (%0)"]);
      expect(recommendSure(sc), null);
    }
    {
      final sc = sureScores([(["E", "E", "E", "C", "E"], "E"), (["E", "C", "E", "A", "E"], "E"), (["B", "B", "E", "C", "A"], "B"), (["C", "B", "B", "B", "D"], "B"), (["B", "E", "B", "E", "B"], "B"), (["E", "E", "E", "B", "A"], "E"), (["C", "C", "C", "C", "E"], "C"), (["E", "D", "E", "E", "D"], "E"), (["B", "B", "C", "B", "B"], "B"), (["E", "E", "E", "E", "E"], "E"), (["A", "D", "D", "D", "D"], "D"), (["B", "B", "B", "B", "B"], "B"), (["D", "E", "E", "E", "E"], "E"), (["E", "A", "A", "A", "A"], "A"), (["A", "A", "A", "A", "A"], "A"), (["D", "D", "D", "D", "D"], "D"), (["E", "A", "A", "A", "A"], "A"), (["D", "D", "D", "D", "B"], "D"), (["E", "E", "E", "E", "E"], "E"), (["A", "B", "B", "C", "B"], "B"), (["C", "C", "C", "B", "C"], "C"), (["A", "A", "A", "A", "A"], "A"), (["C", "C", "C", "B", "C"], "C"), (["E", "E", "E", "C", "E"], "E"), (["A", "A", "A"], "A"), (["E", "E", "D", "E", "E"], "E"), (["B", "D", "B", "B", "B"], "B"), (["B", "B", "B", "B", "B"], "B"), (["B", "B", "B", "B", "B"], "B"), (["B", "B", "B", "E", "C"], "B"), (["D", "D", "A", "D", "E"], "D"), (["C", "C", "C", "D", "E"], "C"), (["C", "C", "C", "C", "C"], "C"), (["D", "E", "E", "E", "E"], "E"), (["C", "D", "D"], "D"), (["E", "B", "B", "B", "B"], "B"), (["E", "E", "A", "E", "E"], "E"), (["D", "D", "D", "D", "D"], "D")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 38, 20, 20), ((5, 4), 36, 26, 26), ((5, 5), 36, 10, 10)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 20/38, doğru 20 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 26/36, doğru 26 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 10/36, doğru 10 (%100)"]);
      expect(recommendSure(sc), (5, 4));
    }
    {
      final sc = sureScores([(["D", "C", "C", "C", "C"], "C"), (["A", "A", "A", "A", "A"], "A"), (["E", "E", "E", "E", "E"], "E"), (["C", "C", "C"], "C"), (["D", "C", "C", "C", "C"], "C"), (["B", "B", "B", "B", "B"], "B"), (["E", "E", "E", "B", "E"], "E"), (["A", "A", "A", "A", "A"], "A"), (["C", "C", "C", "B", "C"], "C"), (["C", "C", "C", "C", "C"], "C"), (["D", "E", "E", "E", "C"], "E"), (["D", "D", "D", "D", "D"], "D"), (["E", "E", "E", "E", "E"], "E"), (["C", "C", "C", "C", "C"], "C"), (["D", "A", "D", "D", "D"], "D"), (["B", "B", "B", "B", "B"], "B"), (["E", "A", "A", "A", "A"], "A"), (["A", "A", "A", "A", "A"], "A"), (["E", "E", "E", "E", "E"], "E")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 19, 14, 14), ((5, 4), 18, 17, 17), ((5, 5), 18, 11, 11)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 14/19, doğru 14 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 17/18, doğru 17 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 11/18, doğru 11 (%100)"]);
      expect(recommendSure(sc), (5, 4));
    }
    {
      final sc = sureScores([(["D", "D", "D", "A", "D"], "D"), (["E", "E", "A"], "E"), (["B", "A", "A", "A", "A"], "A"), (["E", "E", "E", "E", "C"], "E"), (["E", "C", "C", "C", "C"], "C"), (["E", "B", "E", "E", "D"], "E"), (["D", "D", "D", "D", "D"], "D"), (["B", "D", "B", "B", "B"], "B"), (["E", "C", "E", "E", "E"], "E"), (["C", "C", "C", "C", "C"], "C"), (["C", "A", "C", "C", "C"], "C"), (["A", "A", "A", "A", "A"], "A"), (["D", "D", "D", "D", "D"], "D"), (["E", "E", "E", "E", "E"], "E"), (["B", "B", "B", "B", "B"], "B"), (["A", "A", "A", "A", "A"], "A"), (["C", "A", "B", "E", "E"], "E"), (["B", "C", "A"], "A"), (["D", "D", "C", "D", "D"], "D"), (["B", "C", "B"], "B"), (["E", "E", "E", "E", "E"], "E"), (["C", "C", "C", "C", "C"], "C"), (["C", "A", "A", "A", "A"], "A"), (["C", "C", "B", "C", "C"], "C"), (["C", "C", "A"], "C"), (["A", "A", "A", "D", "A"], "A"), (["D", "D", "D", "D", "B"], "D"), (["E", "B", "E", "D", "E"], "E"), (["E", "E", "E", "E", "C"], "E"), (["C", "B", "B", "B", "C"], "C"), (["C", "E", "E", "E", "E"], "E"), (["E", "A", "A", "C", "B"], "B"), (["A", "D", "D", "D", "D"], "D"), (["C", "C", "E", "B", "E"], "E"), (["E", "B", "B", "B", "B"], "B"), (["D", "D", "D", "D", "B"], "D"), (["C", "C", "C", "B", "C"], "C"), (["A", "A", "A", "D", "A"], "A")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 38, 17, 17), ((5, 4), 34, 28, 28), ((5, 5), 34, 9, 9)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 17/38, doğru 17 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 28/34, doğru 28 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 9/34, doğru 9 (%100)"]);
      expect(recommendSure(sc), (5, 4));
    }
    {
      final sc = sureScores([(["D", "C", "E", "B", "D"], "D"), (["B", "A", "C", "D", "C"], "B"), (["C", "C", "A", "C", "E"], "A"), (["A", "A", "A", "B", "B"], "A"), (["E", "A", "E", "E", "B"], "D"), (["D", "A", "A", "E", "A"], "C"), (["C", "D", "C", "C", "C"], "C"), (["D", "E", "A", "D", "D"], "E"), (["A", "B", "C", "C", "C"], "C"), (["C", "C", "B", "B", "B"], "D"), (["C", "D", "B", "A", "C"], "B"), (["A", "C", "E", "C", "B"], "E"), (["B", "A", "C", "C", "A"], "D"), (["A", "E", "D", "D", "E"], "B"), (["D", "D", "D", "D", "E"], "A"), (["D", "E", "A", "B", "C"], "A"), (["D", "D", "B", "D", "B"], "C"), (["E", "C", "A", "C", "C"], "B"), (["D", "D", "B", "E", "D"], "D"), (["A", "E", "A", "B", "B"], "B"), (["B", "A", "E", "E", "D"], "A"), (["E", "B", "D", "C", "C"], "A"), (["B", "E", "B", "C", "E"], "E"), (["A", "C", "D", "A", "D"], "E"), (["D", "A", "C", "D", "E"], "C"), (["C", "A", "D", "D", "D"], "A"), (["C", "C", "C", "A", "B"], "E"), (["C", "C", "E", "A", "B"], "A"), (["A", "E", "C", "A", "B"], "A"), (["E", "E", "B", "D", "B"], "D"), (["A", "D", "B", "E", "C"], "E"), (["A", "B", "E", "C", "D"], "B"), (["C", "A", "D", "E", "A"], "A"), (["A", "B", "E"], "C")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 34, 3, 1), ((5, 4), 33, 2, 1), ((5, 5), 33, 0, 0)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 3/34, doğru 1 (%33)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 2/33, doğru 1 (%50)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 0/33, doğru 0 (%0)"]);
      expect(recommendSure(sc), null);
    }
    {
      final sc = sureScores([(["C", "C", "C", "C", "C"], "C"), (["E", "E", "E", "E", "E"], "E"), (["A", "E", "E", "E", "D"], "E"), (["D", "B", "B", "A", "B"], "B"), (["C", "C", "C", "B", "E"], "C"), (["B", "D", "C", "C", "B"], "B"), (["A", "A", "A", "A", "A"], "A"), (["E", "E", "A", "A", "E"], "E"), (["E", "D", "D"], "D"), (["D", "C", "C", "C", "B"], "D"), (["E", "E", "E", "C", "E"], "E"), (["D", "C", "A", "A", "A"], "A"), (["C", "D", "D"], "D"), (["A", "D", "B", "E", "B"], "B"), (["C", "B", "A", "D", "C"], "C"), (["A", "B", "A", "A", "A"], "A"), (["A", "C", "E", "A", "A"], "A"), (["A", "E", "A", "E", "E"], "E")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 18, 5, 5), ((5, 4), 16, 5, 5), ((5, 5), 16, 3, 3)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 5/18, doğru 5 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 5/16, doğru 5 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 3/16, doğru 3 (%100)"]);
      expect(recommendSure(sc), (3, 3));
    }
    {
      final sc = sureScores([(["D", "D", "D", "D", "B"], "D"), (["E", "C", "E", "D", "E"], "E"), (["D", "D", "D", "B", "C"], "D"), (["D", "D", "D", "D", "D"], "D"), (["E", "E", "D", "E", "E"], "E"), (["E", "A", "C", "E", "D"], "E"), (["C", "A", "B", "B", "E"], "B"), (["E", "E", "E", "C", "C"], "E"), (["C", "C", "A"], "A"), (["C", "C", "C", "C", "C"], "C"), (["A", "D", "A", "B", "E"], "A"), (["E", "C", "B", "C", "E"], "B"), (["C", "E", "B", "B", "B"], "B"), (["A", "E", "E", "A", "E"], "E"), (["A", "A", "C", "B", "E"], "C"), (["B", "E", "E", "B", "A"], "E"), (["D", "A", "E", "D", "C"], "D"), (["C", "C", "B", "A", "E"], "C"), (["B", "E", "A", "E", "E"], "E"), (["C", "C", "E"], "C"), (["A", "E", "E", "D", "D"], "E"), (["C", "C", "C", "C", "C"], "C"), (["C", "D", "C", "C", "C"], "C"), (["B", "D", "C", "E", "D"], "D"), (["A", "A", "A", "A", "E"], "A"), (["B", "A", "B", "A", "A"], "A"), (["A", "A", "B"], "A")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 27, 7, 7), ((5, 4), 24, 7, 7), ((5, 5), 24, 3, 3)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 7/27, doğru 7 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 7/24, doğru 7 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 3/24, doğru 3 (%100)"]);
      expect(recommendSure(sc), (3, 3));
    }
    {
      final sc = sureScores([(["A", "A", "D"], "D"), (["A", "B", "A", "A", "B"], "A"), (["B", "C", "B", "C", "B"], "C"), (["C", "D", "B", "A", "D"], "D"), (["C", "E", "D", "E", "C"], "C"), (["A", "A", "A", "E", "A"], "A"), (["C", "E", "E", "D", "B"], "C"), (["A", "E", "A"], "B"), (["C", "B", "A", "C", "D"], "C"), (["B", "B", "E", "E", "E"], "E"), (["C", "C", "E", "E", "E"], "E"), (["C", "D", "B", "E", "B"], "D"), (["C", "C", "D", "B", "C"], "D")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 13, 1, 1), ((5, 4), 11, 1, 1), ((5, 5), 11, 0, 0)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 1/13, doğru 1 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 1/11, doğru 1 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 0/11, doğru 0 (%0)"]);
      expect(recommendSure(sc), null);
    }
    {
      final sc = sureScores([(["D", "E", "A", "D", "A"], "A"), (["A", "E", "D", "E", "E"], "E"), (["A", "A", "A", "D", "C"], "A"), (["D", "A", "D"], "B"), (["E", "B", "D", "B", "C"], "D"), (["C", "C", "A", "A", "C"], "C")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 6, 1, 1), ((5, 4), 5, 0, 0), ((5, 5), 5, 0, 0)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 1/6, doğru 1 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 0/5, doğru 0 (%0)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 0/5, doğru 0 (%0)"]);
      expect(recommendSure(sc), null);
    }
    {
      final sc = sureScores([(["A", "B", "D"], "D"), (["C", "C", "C", "E", "A"], "C"), (["A", "D", "D", "D", "A"], "D"), (["B", "A", "A", "E", "A"], "A"), (["D", "A", "D", "A", "D"], "D"), (["A", "E", "E", "D", "E"], "E"), (["D", "E", "A", "A", "B"], "A"), (["D", "D", "D", "E", "D"], "D"), (["A", "D", "D"], "D"), (["E", "C", "D", "E", "D"], "D"), (["B", "B", "C", "E", "C"], "B"), (["A", "C", "C", "C", "C"], "C"), (["A", "A", "B", "D", "B"], "A"), (["D", "D", "D", "B", "D"], "D"), (["E", "E", "E", "E", "E"], "E"), (["E", "A", "B", "B", "E"], "B"), (["E", "C", "E", "E", "E"], "E"), (["B", "B", "B", "D", "E"], "B"), (["E", "A", "A", "D", "A"], "A"), (["E", "D", "B", "B", "A"], "B"), (["E", "A", "C", "C", "E"], "E"), (["D", "B", "D", "D", "B"], "D"), (["C", "E", "C", "E", "D"], "D"), (["B", "C", "E"], "B"), (["E", "C", "A", "D", "C"], "A"), (["D", "D", "D", "D", "C"], "D"), (["C", "C", "B", "B", "C"], "C"), (["E", "C", "C", "B", "E"], "C"), (["B", "A", "C", "B", "B"], "B"), (["C", "E", "C", "E", "B"], "E"), (["D", "E", "D", "C", "D"], "D"), (["B", "C", "D", "B", "B"], "B"), (["E", "E", "B", "C", "B"], "E"), (["D", "A", "A", "E", "A"], "D"), (["D", "D", "A", "A", "A"], "A"), (["E", "C", "E", "B", "C"], "E"), (["B", "B", "B", "B", "B"], "B"), (["E", "E", "E", "B", "E"], "E"), (["E", "B", "E", "E", "D"], "E")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 39, 8, 8), ((5, 4), 36, 8, 8), ((5, 5), 36, 2, 2)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 8/39, doğru 8 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 8/36, doğru 8 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 2/36, doğru 2 (%100)"]);
      expect(recommendSure(sc), (3, 3));
    }
    {
      final sc = sureScores([(["B", "E", "E"], "E"), (["E", "E", "D", "E", "C"], "D"), (["B", "B", "D", "D", "E"], "D"), (["D", "E", "D", "E", "A"], "D"), (["A", "D", "E", "E", "A"], "B"), (["D", "D", "C", "E", "D"], "D"), (["E", "B", "C", "B", "E"], "B"), (["A", "A", "B"], "A"), (["B", "B", "A", "D", "C"], "B"), (["C", "E", "C"], "C"), (["A", "C", "A", "D", "A"], "A"), (["B", "B", "B", "B", "D"], "B"), (["A", "D", "C"], "C"), (["D", "A", "A", "D", "D"], "D"), (["E", "E", "E", "E", "D"], "E"), (["D", "A", "A", "E", "E"], "E"), (["B", "A", "B", "B", "B"], "B"), (["E", "D", "E", "B", "E"], "E"), (["A", "A", "D", "A", "B"], "A"), (["D", "A", "A", "A", "A"], "A"), (["A", "D", "D", "D", "E"], "D"), (["D", "B", "D", "C", "A"], "D"), (["A", "A", "A", "B", "C"], "A"), (["D", "C", "E", "E", "C"], "C"), (["E", "B", "B", "B", "A"], "B"), (["D", "D", "B", "D", "A"], "D"), (["E", "C", "B", "C", "A"], "C"), (["A", "A", "A", "A", "A"], "A"), (["B", "D", "D", "B", "B"], "B"), (["E", "B", "B", "C", "A"], "C"), (["D", "E", "C", "A", "D"], "D"), (["C", "E", "C", "A", "A"], "A"), (["D", "D", "D", "B", "D"], "D"), (["C", "C", "E"], "C"), (["E", "C", "E", "D", "A"], "E"), (["D", "E", "D", "D", "C"], "D")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 36, 5, 5), ((5, 4), 31, 6, 6), ((5, 5), 31, 1, 1)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 5/36, doğru 5 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 6/31, doğru 6 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 1/31, doğru 1 (%100)"]);
      expect(recommendSure(sc), (5, 4));
    }
    {
      final sc = sureScores([(["D", "D", "D", "D", "A"], "C"), (["A", "A", "B", "A", "A"], "A"), (["D", "C", "A", "B", "A"], "A"), (["B", "B", "A", "B", "B"], "B"), (["C", "C", "C", "D", "A"], "C"), (["D", "E", "B", "E", "E"], "E")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 6, 2, 1), ((5, 4), 6, 3, 2), ((5, 5), 6, 0, 0)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 2/6, doğru 1 (%50)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 3/6, doğru 2 (%67)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 0/6, doğru 0 (%0)"]);
      expect(recommendSure(sc), null);
    }
    {
      final sc = sureScores([(["A", "D", "D", "D", "D"], "D"), (["A", "B", "A", "E", "B"], "A"), (["B", "B", "B", "B", "B"], "B"), (["B", "B", "B", "D", "D"], "B"), (["C", "C", "B", "C", "E"], "C"), (["E", "D", "E", "C", "C"], "E"), (["A", "A", "B", "D", "A"], "A"), (["B", "C", "A", "E", "A"], "C"), (["B", "E", "E", "B", "D"], "E"), (["C", "C", "C", "A", "C"], "C"), (["E", "A", "A", "C", "A"], "A"), (["E", "C", "E", "E", "E"], "E"), (["E", "A", "A", "A", "E"], "A"), (["D", "D", "C", "C", "C"], "C"), (["E", "E", "D", "E", "E"], "E"), (["C", "A", "A", "A", "E"], "A"), (["C", "C", "C", "C", "B"], "C"), (["E", "B", "A", "B", "A"], "A"), (["A", "E", "A", "E", "A"], "A")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 19, 4, 4), ((5, 4), 19, 6, 6), ((5, 5), 19, 1, 1)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 4/19, doğru 4 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 6/19, doğru 6 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 1/19, doğru 1 (%100)"]);
      expect(recommendSure(sc), (5, 4));
    }
    {
      final sc = sureScores([(["D", "D", "D", "D", "D"], "D"), (["D", "D", "D"], "D"), (["B", "B", "B"], "B"), (["C", "C", "C", "C", "C"], "C"), (["A", "A", "A", "A", "A"], "A"), (["E", "E", "E", "E", "E"], "E"), (["D", "D", "D", "D", "D"], "D"), (["B", "B", "B", "B", "B"], "B"), (["D", "D", "D", "D", "D"], "D"), (["C", "C", "C", "C", "C"], "C"), (["A", "A", "A", "A", "A"], "A"), (["B", "A", "A", "A", "A"], "A"), (["A", "A", "A", "A", "A"], "A")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 13, 12, 12), ((5, 4), 11, 11, 11), ((5, 5), 11, 10, 10)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 12/13, doğru 12 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 11/11, doğru 11 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 10/11, doğru 10 (%100)"]);
      expect(recommendSure(sc), (3, 3));
    }
    {
      final sc = sureScores([(["A", "D", "B", "E", "B"], "C"), (["D", "C", "E", "C", "D"], "D"), (["D", "E", "C", "B", "A"], "A"), (["A", "D", "B", "D", "E"], "D"), (["C", "B", "D", "E", "E"], "D"), (["E", "A", "B", "E", "E"], "A"), (["D", "C", "D", "C", "D"], "C"), (["D", "A", "E"], "C"), (["C", "E", "D", "D", "E"], "A"), (["D", "E", "E", "A", "E"], "E"), (["D", "C", "C", "A", "B"], "B"), (["A", "C", "D", "E", "C"], "A"), (["E", "C", "B", "B", "A"], "E"), (["C", "A", "A"], "A"), (["D", "A", "D", "B", "D"], "A"), (["D", "D", "B", "D", "E"], "C"), (["B", "B", "D", "E", "A"], "A"), (["B", "C", "C", "A", "E"], "E")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 18, 0, 0), ((5, 4), 16, 0, 0), ((5, 5), 16, 0, 0)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 0/18, doğru 0 (%0)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 0/16, doğru 0 (%0)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 0/16, doğru 0 (%0)"]);
      expect(recommendSure(sc), null);
    }
    {
      final sc = sureScores([(["E", "D", "E", "E", "E"], "E"), (["B", "B", "B", "B", "B"], "B"), (["D", "D", "D", "D", "D"], "D"), (["A", "D", "A", "A", "A"], "A"), (["E", "E", "E", "E", "E"], "E"), (["C", "C", "C", "C", "C"], "C"), (["D", "D", "D", "D", "D"], "D"), (["A", "E", "A", "A", "A"], "A"), (["C", "C", "E", "C", "C"], "C"), (["E", "E", "E", "A", "D"], "E"), (["A", "A", "A", "A", "A"], "A"), (["E", "C", "E"], "E"), (["C", "C", "C", "B", "C"], "C"), (["E", "E", "E", "E", "E"], "E"), (["D", "D", "D", "D", "D"], "D"), (["A", "A", "A", "A", "A"], "A"), (["E", "E", "E", "E", "E"], "E"), (["A", "E", "C", "C", "C"], "C"), (["E", "C", "E", "E", "E"], "E"), (["A", "A", "A", "A", "A"], "A"), (["B", "B", "B", "B", "B"], "B"), (["B", "B", "B", "B", "B"], "B"), (["E", "D", "D"], "D"), (["B", "B", "B", "B", "B"], "B"), (["B", "C", "C", "C", "C"], "C"), (["A", "A", "A", "A", "A"], "A"), (["C", "C", "C", "D", "C"], "C"), (["B", "B", "E", "B", "B"], "B"), (["A", "A", "A", "A", "B"], "A")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 29, 19, 19), ((5, 4), 27, 25, 25), ((5, 5), 27, 15, 15)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 19/29, doğru 19 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 25/27, doğru 25 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 15/27, doğru 15 (%100)"]);
      expect(recommendSure(sc), (5, 4));
    }
    {
      final sc = sureScores([(["E", "E", "E", "E", "D"], "E"), (["A", "A", "E"], "A"), (["D", "A", "B", "D", "B"], "B"), (["B", "B", "D", "D", "B"], "D"), (["C", "C", "E", "C", "E"], "C"), (["E", "E", "A", "D", "A"], "E"), (["A", "A", "D", "D", "B"], "D"), (["A", "A", "E", "A", "B"], "A"), (["E", "A", "C"], "C"), (["B", "C", "C", "C", "E"], "C"), (["D", "B", "D", "B", "B"], "B"), (["B", "E", "E", "C", "C"], "E"), (["E", "C", "A", "A", "E"], "B"), (["E", "B", "D", "C", "A"], "E"), (["E", "E", "D", "C", "D"], "B"), (["A", "A", "E", "E", "A"], "B"), (["B", "E", "A", "C", "B"], "B"), (["B", "E", "D", "C", "A"], "D"), (["B", "E", "D", "B", "D"], "B"), (["A", "C", "E", "B", "C"], "E"), (["E", "B", "D", "C", "D"], "D"), (["D", "E", "D", "D", "E"], "D"), (["A", "E", "D", "D", "D"], "C"), (["A", "B", "B", "E", "C"], "E"), (["E", "D", "A", "B", "C"], "A"), (["E", "D", "A", "E", "B"], "D"), (["E", "A", "B", "C", "D"], "E"), (["C", "C", "D", "B", "E"], "B")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 28, 1, 1), ((5, 4), 26, 1, 1), ((5, 5), 26, 0, 0)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 1/28, doğru 1 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 1/26, doğru 1 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 0/26, doğru 0 (%0)"]);
      expect(recommendSure(sc), null);
    }
    {
      final sc = sureScores([(["D", "C", "C", "C", "C"], "C"), (["D", "D", "D", "D", "B"], "D"), (["A", "A", "C", "B", "A"], "A"), (["D", "D", "D", "D", "D"], "D"), (["E", "E", "E", "E", "E"], "E"), (["C", "D", "C", "C", "D"], "C"), (["C", "C", "C", "C", "C"], "C"), (["A", "A", "A", "A", "D"], "A"), (["B", "B", "B", "B", "B"], "B"), (["A", "E", "A", "A", "A"], "A"), (["E", "E", "E", "E", "E"], "E"), (["A", "A", "A", "A", "A"], "A"), (["D", "C", "C", "C", "C"], "C"), (["C", "C", "C", "C", "A"], "C"), (["D", "C", "A", "D", "D"], "D"), (["D", "D", "D", "D", "D"], "D"), (["C", "C", "C", "C", "C"], "C"), (["A", "A", "A", "A", "D"], "A"), (["A", "B", "B", "B", "D"], "B"), (["E", "E", "E", "E", "C"], "E"), (["E", "E", "E", "E", "E"], "E"), (["D", "A", "E", "D", "D"], "D"), (["A", "A", "A", "A", "A"], "A")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 23, 15, 15), ((5, 4), 23, 18, 18), ((5, 5), 23, 10, 10)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 15/23, doğru 15 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 18/23, doğru 18 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 10/23, doğru 10 (%100)"]);
      expect(recommendSure(sc), (5, 4));
    }
    {
      final sc = sureScores([(["C", "A", "A", "E", "D"], "A"), (["B", "D", "D", "D", "A"], "D"), (["B", "C", "A", "C", "B"], "C"), (["E", "B", "A"], "A"), (["C", "B", "A", "E", "E"], "D"), (["A", "B", "E", "D", "C"], "D"), (["D", "D", "E", "E", "C"], "D"), (["C", "D", "E", "A", "E"], "E"), (["B", "C", "C", "B", "D"], "D"), (["D", "B", "C", "C", "B"], "D"), (["C", "C", "B", "B", "D"], "B"), (["D", "C", "A"], "C"), (["C", "C", "A", "A", "A"], "C"), (["B", "B", "D", "E", "C"], "A"), (["C", "A", "D", "A", "B"], "C"), (["D", "A", "E", "B", "D"], "D"), (["B", "E", "E", "C", "A"], "A"), (["A", "E", "B", "D", "C"], "A"), (["E", "D", "D", "D", "E"], "D")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 19, 0, 0), ((5, 4), 17, 0, 0), ((5, 5), 17, 0, 0)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 0/19, doğru 0 (%0)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 0/17, doğru 0 (%0)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 0/17, doğru 0 (%0)"]);
      expect(recommendSure(sc), null);
    }
    {
      final sc = sureScores([(["D", "B", "E", "C", "A"], "E"), (["C", "C", "A", "A", "E"], "C"), (["D", "B", "D", "E", "B"], "D"), (["E", "E", "D", "D", "E"], "E"), (["B", "E", "D", "A", "E"], "D"), (["B", "D", "A", "D", "B"], "D"), (["E", "B", "C"], "D"), (["A", "A", "C", "D", "B"], "D"), (["C", "C", "E", "B", "B"], "A"), (["A", "E", "A", "A", "B"], "A"), (["D", "B", "D", "C", "C"], "C"), (["B", "C", "D", "C", "E"], "A"), (["E", "D", "A", "D", "C"], "A"), (["D", "C", "C", "E", "E"], "E"), (["D", "C", "C", "C", "B"], "E"), (["A", "B", "C", "A", "E"], "A"), (["A", "D", "C", "E", "D"], "E"), (["C", "D", "B", "E", "E"], "C")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 18, 0, 0), ((5, 4), 17, 0, 0), ((5, 5), 17, 0, 0)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 0/18, doğru 0 (%0)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 0/17, doğru 0 (%0)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 0/17, doğru 0 (%0)"]);
      expect(recommendSure(sc), null);
    }
    {
      final sc = sureScores([(["C", "B", "A", "D", "E"], "C"), (["E", "B", "E", "C", "E"], "E"), (["D", "D", "A"], "D"), (["A", "C", "C", "A", "D"], "C"), (["E", "B", "B"], "B"), (["D", "A", "A", "A", "A"], "A"), (["E", "D", "A", "D", "D"], "D"), (["D", "D", "D", "D", "D"], "D"), (["C", "A", "C", "C", "E"], "C"), (["D", "D", "D", "D", "D"], "D"), (["E", "E", "D", "A", "E"], "E"), (["E", "E", "A", "D", "E"], "E"), (["B", "B", "D"], "D"), (["E", "E", "E", "E", "E"], "E"), (["B", "E", "B", "B", "B"], "B"), (["B", "B", "B", "B", "B"], "B"), (["E", "C", "C", "C", "C"], "C"), (["A", "A", "A", "A", "D"], "A"), (["C", "C", "C", "B", "B"], "B")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 19, 6, 5), ((5, 4), 16, 8, 8), ((5, 5), 16, 4, 4)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 6/19, doğru 5 (%83)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 8/16, doğru 8 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 4/16, doğru 4 (%100)"]);
      expect(recommendSure(sc), (5, 4));
    }
    {
      final sc = sureScores([(["D", "D", "D", "E", "D"], "D"), (["A", "A", "A", "E", "E"], "A"), (["C", "D", "D", "D", "D"], "D"), (["C", "C", "C", "C", "C"], "C"), (["D", "A", "D", "D", "B"], "D"), (["E", "E", "C", "D", "E"], "E"), (["A", "A", "A"], "A"), (["B", "B", "B", "A", "B"], "B"), (["A", "A", "A", "A", "B"], "A"), (["E", "E", "C", "E", "C"], "E"), (["C", "C", "C", "C", "C"], "C"), (["B", "C", "B", "B", "B"], "B"), (["E", "E", "E", "A", "E"], "E"), (["A", "B", "B", "B", "B"], "B"), (["B", "B", "A", "B", "B"], "B"), (["C", "C", "C", "E", "B"], "C"), (["E", "E", "B", "B", "E"], "E"), (["B", "B", "B", "B", "B"], "B"), (["E", "E", "E", "E", "E"], "E"), (["A", "A", "A"], "A"), (["A", "A", "A", "C", "A"], "A"), (["E", "E", "E", "E", "E"], "E"), (["D", "D", "D", "D", "D"], "D"), (["D", "D", "D", "D", "D"], "D"), (["B", "B", "A", "B", "B"], "B"), (["C", "C", "A", "C", "C"], "C")]);
      expect([for (final s in sc) (s.choice, s.total, s.answered, s.correct)], [((3, 3), 26, 16, 16), ((5, 4), 24, 18, 18), ((5, 5), 24, 7, 7)]);
      expect([for (final s in sc) sureScoreLine(s)], ["3 kez çöz, üçü de aynıysa cevapla: cevap verdiği 16/26, doğru 16 (%100)", "5 kez çöz, en az dördü aynıysa cevapla: cevap verdiği 18/24, doğru 18 (%100)", "5 kez çöz, beşi de aynıysa cevapla: cevap verdiği 7/24, doğru 7 (%100)"]);
      expect(recommendSure(sc), (5, 4));
    }
    expect(plainScoreLine(50, 31, 12.4), "50 sorudan 31 doğru (%62), soru başına 12 sn");
    expect(plainScoreLine(0, 0, 0.0), "0 sorudan 0 doğru (%0), soru başına 0 sn");
    expect(plainScoreLine(40, 27, 7.5), "40 sorudan 27 doğru (%68), soru başına 8 sn");
    expect(plainScoreLine(7, 7, 30.49), "7 sorudan 7 doğru (%100), soru başına 30 sn");
  });
}
