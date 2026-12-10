import 'package:egitim_asistani/rag/question_import.dart';
import 'package:flutter_test/flutter_test.dart';

const _doc = '''
AÇIKÖĞRETİM FAKÜLTESİ - A KİTAPÇIĞI
1. Aşağıdakilerden hangisi sigortanın temel
ilkelerinden biri değildir?
A) Azami iyi niyet
B) Sigortalanabilir menfaat
C) Tazminat
D) Kâr paylaşımı
E) Halefiyet

2. 1. Dünya Savaşı sonrasında kurulan ilk ulusal
banka hangisidir?
A) Ziraat Bankası
B) İş Bankası
C) Osmanlı Bankası
D) Sümerbank
E) Etibank
Sayfa 1
3. Aşağıdakilerden hangileri bankaların pasif
işlemleri arasındadır?
I. Vadesiz mevduat
II. Tahvil ihracı
III. Ticari kredi
A) Yalnız I
B) Yalnız II
C) I ve II
D) II ve III
E) I, II ve III
''';

void main() {
  test('numara, kök, şıklar ve sondaki cevap anahtarı ayrıştırılır', () {
    final qs = parseQuestionText('$_doc\nCEVAP ANAHTARI\n1-D 2-B 3-C\n');
    expect(qs.length, 3);
    expect(qs.map((q) => q.answer).toList(), ['D', 'B', 'C']);
    expect(qs[0].stem, 'Aşağıdakilerden hangisi sigortanın temel ilkelerinden biri değildir?');
    expect(qs[1].stem, '1. Dünya Savaşı sonrasında kurulan ilk ulusal banka hangisidir?',
        reason: 'kökteki "1. Dünya Savaşı" yeni soru sayılmaz');
    expect(qs[1].options['E'], 'Etibank', reason: 'sayfa numarası şıkka karışmaz');
    expect(qs[2].stem, contains('III. Ticari kredi'));
    expect(qs[2].options['A'], 'Yalnız I');
    expect(qs.every((q) => q.options.keys.join() == 'ABCDE'), isTrue);
    expect(importQuality(qs), isTrue);
  });

  test('"Cevap: X" satırı ve tek satırdaki şıklar okunur', () {
    final qs = parseQuestionText('1. Aşağıdakilerden hangisi bir bankacılık terimidir?\n'
        'A) Mevduat   B) Poliçe   C) Hasar   D) Prim   E) Acente\nDoğru Cevap: A\n'
        '2. İkinci soru kökü burada yer alır mı?\nA) Evet\nB) Hayır\nC) Belki\nD) Bazen\nE) Asla\nYANIT: b\n');
    expect(qs.length, 2);
    expect(qs[0].options, {'A': 'Mevduat', 'B': 'Poliçe', 'C': 'Hasar', 'D': 'Prim', 'E': 'Acente'});
    expect(qs.map((q) => q.answer).toList(), ['A', 'B']);
  });

  test('cevap anahtarı biçimleri', () {
    expect(findAnswerKey('Cevaplar: 1.A 2.B'), {1: 'A', 2: 'B'});
    expect(findAnswerKey('metin\n1-C 2-A 3-E 4-B\n'), {1: 'C', 2: 'A', 3: 'E', 4: 'B'});
    expect(findAnswerKey('1. Aşağıdaki soru\nA) bir\n'), isEmpty);
  });

  test('yapay zekanın biçimi sorulara çevrilir', () {
    final r = parseAiQuestions('### 1\nİlk soru kökü nedir?\nA) Bir\nB) İki\nC) Üç\nD) Dört\nE) Beş\nCEVAP: ?\n'
        '### 2\nHangileri doğrudur?\nI. Birinci\nII. İkinci\nA) Yalnız I\nB) Yalnız II\nC) I ve II\nD) Hiçbiri\nCEVAP: C\n'
        'ANAHTAR: 1-D\n');
    expect(r.questions.length, 2);
    expect(r.questions[0].answer, '');
    expect(r.questions[1].answer, 'C');
    expect(r.questions[1].stem, 'Hangileri doğrudur?\nI. Birinci\nII. İkinci');
    expect(r.key, {1: 'D'});
  });

  test('anahtarsız sorular yapay zekaya çözdürülür ve işaretlenir', () async {
    final prompts = <String>[];
    final report = await importQuestions(_doc, ask: (prompt, system) async {
      prompts.add(system);
      return system == solveSystem ? '1: D\n2: B\n3) C' : null;
    });
    expect(report.usedAi, isFalse, reason: 'düzgün metin yapay zekaya düzenletilmez');
    expect(prompts, [solveSystem]);
    expect(report.questions.map((q) => q.answer).toList(), ['D', 'B', 'C']);
    expect(report.questions.every((q) => q.byAi), isTrue);
    expect(report.solved, 3);
    expect(report.fromKey, 0);
  });

  test('yapay zeka yokken anahtarsız sorular cevapsız kalır', () async {
    final report = await importQuestions(_doc);
    expect(report.found, 3);
    expect(report.unanswered, 3);
  });

  test('düzeni bozuk metin yapay zekayla düzenlenir', () async {
    final report = await importQuestions('soru bir hangisi A bir B iki\nkarışık satırlar', ask: (prompt, system) async {
      if (system == importSystem) {
        return '### 1\nSoru bir hangisidir?\nA) Bir\nB) İki\nC) Üç\nD) Dört\nCEVAP: B';
      }
      return null;
    });
    expect(report.usedAi, isTrue);
    expect(report.questions.single.answer, 'B');
    expect(report.questions.single.byAi, isFalse);
  });

  test('setler kaydedilir, aynı adla yenilenir ve silinir', () async {
    expect(questionSetName('Bankacılık_Deneme 1.pdf'), 'Bankacılık Deneme 1');
    final a = (await importQuestions('$_doc\nCEVAP ANAHTARI\n1-D 2-B 3-C\n')).questions;
    var store = mergeUserQuestions('', 'Deneme', a);
    expect(userQuestionSets(store), {'Deneme': 3});
    // Aynı soru iki sette birden tutulmaz (mükerrer ayıklama): "Başka" setine Deneme'de kalmayan üçüncü soru konur
    store = mergeUserQuestions(store, 'Deneme', a.take(2).toList());
    store = mergeUserQuestions(store, 'Başka', a.skip(2).toList());
    expect(userQuestionSets(mergeUserQuestions(store, 'Üçüncü', a.take(1).toList())), {'Başka': 1, 'Deneme': 2});
    expect(userQuestionSets(store), {'Başka': 1, 'Deneme': 2});
    expect(store, contains('"answer":"D"'));
    expect(userQuestionSets(removeUserQuestionSet(store, 'Deneme')), {'Başka': 1});
  });

  test('bölüm yönergesi, çizgi satırları ve ortak parçalı (boşluk doldurma) sorular (Windows ile aynı)', () {
    const text = '''DENEME KİTABI - BÖLÜM 1: KELİME - TEST 1
==========================================

1.-2. sorularda, cümlede boş bırakılan yerlere uygun düşen sözcüğü bulunuz.

------------------------------------------
SORULAR
------------------------------------------

1. Rivers carry sediment ---- to the sea.
A) gradually
B) loudly
C) bravely
D) politely
E) sadly

2. The museum ---- its doors to visitors in 1990.
A) opened
B) ate
C) slept
D) laughed
E) cried

3.-4. sorularda, aşağıdaki parçada numaralanmış yerlere uygun düşen sözcüğü bulunuz.

Bees (3)---- nectar from flowers and (4)---- it into honey.

3. A) collect
B) collects
C) collecting
D) collected
E) to collect

4. A) turn
B) turns
C) turning
D) turned
E) to turn

------------------------------------------
CEVAP ANAHTARI
------------------------------------------
1. A
2. A
3. A
4. A
''';
    final qs = parseQuestionText(text);
    expect(qs.map((q) => q.no).toList(), [1, 2, 3, 4]);
    expect(qs.map((q) => q.answer).toList(), ['A', 'A', 'A', 'A']);
    expect(qs[0].stem, 'Rivers carry sediment ---- to the sea.');
    expect(qs[1].stem.startsWith('The museum'), isTrue);
    expect(qs[2].stem, 'Bees (3)---- nectar from flowers and (4)---- it into honey. (3) numaralı boşluk');
    expect(qs[3].stem.endsWith('(4) numaralı boşluk'), isTrue);
    expect(qs[2].options['E'], 'to collect');
    expect(qs[3].options['A'], 'turn');
  });
}
