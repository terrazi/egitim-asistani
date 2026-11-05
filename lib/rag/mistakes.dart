/// Hata defteri: kullanıcının "Yanlış, düzelt" ile düzelttiği sorular.
///
/// Her düzeltme "Öğrettiklerin" belgesine soru, doğru cevap, verilen yanlış
/// cevap, soru türü ve nedeniyle birlikte yazılır. Aynı türden yeni bir soru
/// gelince en benzer düzeltme modele "daha önce yapılan hata" olarak
/// gösterilir; böylece asistan yalnızca aynı soruyu değil, aynı türden
/// hataları da tekrarlamamayı öğrenir. Hata defteri ekranında listelenir.
library;

import '../core/turkish_text.dart';
import 'exam_methods.dart';
import 'index_store.dart';
import 'question_parser.dart';

/// Düzeltme kaydının başlığı: "Düzeltme · enVocabulary · B" (tür ve verilen yanlış cevap).
String mistakeHeading(ExamType? type, String? wrong) =>
    ['Düzeltme', if (type != null) type.name, if (type != null && wrong != null) wrong].join(' · ');

class Mistake {
  const Mistake({
    required this.chunkId,
    required this.type,
    required this.question,
    required this.correct,
    required this.correctText,
    required this.wrong,
    required this.explanation,
  });

  final int chunkId;
  final ExamType? type;
  final String question;
  final String correct;
  final String correctText;
  final String? wrong;
  final String explanation;
}

final RegExp _note = RegExp(r'^Soru: (.*?) Doğru cevap: ([A-E])\) (.*?)\.(?: Açıklama: (.*))?$', dotAll: true);

/// Hata defterindeki bütün düzeltmeler (en yenisi başta).
List<Mistake> listMistakes(IndexStore store) {
  final notesId = store.notesDocumentIdIfExists;
  if (notesId == null) return const [];
  final out = <Mistake>[];
  for (final c in store.chunksOfDocument(notesId).reversed) {
    if (!c.heading.startsWith('Düzeltme')) continue;
    final m = _note.firstMatch(c.text);
    if (m == null) continue;
    final parts = c.heading.split(' · ');
    final type = parts.length > 1 ? ExamType.values.where((t) => t.name == parts[1]).firstOrNull : null;
    out.add(Mistake(
      chunkId: c.id,
      type: type,
      question: m.group(1)!.trim(),
      correct: m.group(2)!,
      correctText: m.group(3)!.trim(),
      wrong: parts.length > 2 ? parts[2] : null,
      explanation: (m.group(4) ?? '').trim(),
    ));
  }
  return out;
}

Set<String> _stems(String s) => trContentTokens(s).map(trStem).toSet();

/// Aynı türden, yeni soruya en çok benzeyen düzeltme (aynı soru değil).
Mistake? similarMistake(IndexStore store, ParsedQuestion q, ExamType type) {
  final qs = _stems(q.stem);
  Mistake? best;
  var bestScore = -1.0;
  for (final m in listMistakes(store)) {
    if (m.type != type) continue;
    final ms = _stems(m.question);
    final union = ms.union(qs).length;
    final j = union == 0 ? 0.0 : ms.intersection(qs).length / union;
    if (j >= 0.8) continue; // aynı soru: öğretilen cevap zaten doğrudan verilir
    if (j > bestScore) {
      bestScore = j;
      best = m;
    }
  }
  return best;
}

/// Modele gösterilecek ders: soru, verilen yanlış cevap, doğrusu ve nedeni.
String mistakeLesson(Mistake m, {required bool english}) {
  String cut(String s, int n) => s.length <= n ? s : '${s.substring(0, n)}…';
  final b = StringBuffer();
  if (english) {
    b.writeln('A PAST MISTAKE ON THE SAME KIND OF QUESTION (learn from it, do not repeat it):');
    b.writeln('Question: ${cut(m.question, 400)}');
    if (m.wrong != null) b.writeln('Wrong answer given before: ${m.wrong}');
    b.writeln('Correct answer: ${m.correct}) ${cut(m.correctText, 160)}');
    if (m.explanation.isNotEmpty) b.writeln('Why: ${cut(m.explanation, 400)}');
  } else {
    b.writeln('AYNI TÜRDEN BİR SORUDA DAHA ÖNCE YAPILAN HATA (bundan ders al, tekrarlama):');
    b.writeln('Soru: ${cut(m.question, 400)}');
    if (m.wrong != null) b.writeln('Daha önce verilen yanlış cevap: ${m.wrong}');
    b.writeln('Doğru cevap: ${m.correct}) ${cut(m.correctText, 160)}');
    if (m.explanation.isNotEmpty) b.writeln('Nedeni: ${cut(m.explanation, 400)}');
  }
  return b.toString().trim();
}

/// Hata defterinde gösterilen tür adı.
String examTypeLabel(ExamType? t) => switch (t) {
      ExamType.enVocabulary => 'YDS/YÖKDİL · kelime',
      ExamType.enGrammar => 'YDS/YÖKDİL · dil bilgisi',
      ExamType.enConnector => 'YDS/YÖKDİL · bağlaç',
      ExamType.enSentenceCompletion => 'YDS/YÖKDİL · cümle tamamlama',
      ExamType.enTranslation => 'YDS/YÖKDİL · çeviri / anlamca yakın',
      ExamType.enParagraphCompletion => 'YDS/YÖKDİL · paragraf tamamlama',
      ExamType.enIrrelevant => 'YDS/YÖKDİL · ilgisiz cümle',
      ExamType.enDialogue => 'YDS/YÖKDİL · diyalog',
      ExamType.enSituation => 'YDS/YÖKDİL · duruma uygun ifade',
      ExamType.enReading => 'YDS/YÖKDİL · okuma',
      ExamType.enOther => 'İngilizce',
      ExamType.trMainIdea => 'ALES sözel · ana düşünce',
      ExamType.trInference => 'ALES sözel · çıkarım',
      ExamType.trFlow => 'ALES sözel · akışı bozan cümle',
      ExamType.trCompletion => 'ALES sözel · boşluk tamamlama',
      ExamType.trWordMeaning => 'ALES sözel · sözcük anlamı',
      ExamType.trSplit => 'ALES sözel · paragraf bölme',
      ExamType.trOrder => 'ALES sözel · cümle sıralama',
      ExamType.trOther => 'ALES sözel · paragraf',
      ExamType.logic => 'ALES · sözel mantık',
      ExamType.mathCounting => 'ALES sayısal · sayma ve olasılık',
      ExamType.mathNumber => 'ALES sayısal · sayılar',
      ExamType.mathOperation => 'ALES sayısal · işlem ve fonksiyon',
      ExamType.mathGeometry => 'ALES sayısal · geometri',
      ExamType.mathRates => 'ALES sayısal · işçi, havuz, hız',
      ExamType.mathPercent => 'ALES sayısal · yüzde, kâr, karışım',
      ExamType.math => 'ALES sayısal · problem',
      ExamType.book => 'Ders kitabı',
      null => 'Diğer',
    };
