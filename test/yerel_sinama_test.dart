import 'package:egitim_asistani/rag/question_parser.dart';
import 'package:egitim_asistani/rag/sure_vote.dart';
import 'package:egitim_asistani/ui/model_test_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sınama soruları havuz satırlarından okunur; eşit aralıklı örnek', () {
    const raw = '{"course": "ALES Sayısal (özgün)", "answer": "B", "text": "1. 2 + 2 kaçtır?\\nA) 3\\nB) 4\\nC) 5\\nD) 6\\nE) 7"}\n'
        '{"course": "YDS", "answer": "c", "text": "The cat ---- on the mat.\\nA) sit\\nB) sitting\\nC) sits\\nD) to sit\\nE) sat down"}\n'
        '{"course": "YDS", "answer": "F", "text": "Bozuk\\nA) a\\nB) b"}\n'
        'bozuk satır\n'
        '{"course": "Açık", "answer": "A", "text": "Cevabı açık uçlu soru"}';
    final items = testItemsFrom(raw);
    expect(items.map((i) => (i.course, i.key)).toList(), [('ALES Sayısal (özgün)', 'B'), ('YDS', 'C')]);
    expect(items.first.text.startsWith('2 + 2'), isTrue, reason: 'baştaki soru numarası atılır');
    final many = [for (var i = 0; i < 100; i++) TestItem('x', 'q$i', 'A')];
    expect(spreadSample(many, 10).map((i) => i.text).toList(), [for (var i = 0; i < 10; i++) 'q${i * 10}']);
    expect(spreadSample(many.sublist(0, 5), 10).length, 5);
  });

  test('kaydırılmış soru doğru okunur ve cevap asıl harfe çevrilir', () {
    final q = parseQuestion('Türkiye\'nin başkenti neresidir?\nA) İstanbul\nB) Ankara\nC) İzmir\nD) Bursa\nE) Konya');
    final options = [for (final o in q.options) o.text];
    for (final order in voteOrders(options.length, 5)) {
      final p = parseQuestion(permutedText(q.stem, options, order));
      expect(p.options.length, 5);
      final letter = p.options.firstWhere((o) => o.text == 'Ankara').letter;
      expect(mapBack(order, letter), 'B');
    }
  });
}
