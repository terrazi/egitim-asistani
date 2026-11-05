/// Soru türüne göre çözüm yöntemi: deneyimli bir öğretmenin o tür soruyu
/// hangi adımlarla çözdüğü ve kısa, çözülmüş bir örnek. Küçük dil modelleri
/// yöntemi ve örneği taklit ederek çok daha isabetli çözüyor; yöntem her
/// soruda yalnızca o türünkiyle verilir (bağlam penceresi küçük).
library;

import '../core/turkish_text.dart';
import 'exam_domain.dart';
import 'question_parser.dart';

enum ExamType {
  enVocabulary,
  enGrammar,
  enConnector,
  enSentenceCompletion,
  enTranslation,
  enParagraphCompletion,
  enIrrelevant,
  enDialogue,
  enSituation,
  enReading,
  enOther,
  trMainIdea,
  trInference,
  trFlow,
  trCompletion,
  trWordMeaning,
  trSplit,
  trOrder,
  trOther,
  logic,
  mathCounting,
  mathNumber,
  mathOperation,
  mathGeometry,
  mathRates,
  mathPercent,
  math,
  book,
}

const Set<String> _connectors = {
  'however', 'therefore', 'moreover', 'furthermore', 'nevertheless', 'nonetheless', 'thus', 'hence', 'consequently',
  'although', 'though', 'even though', 'despite', 'in spite of', 'because', 'because of', 'since', 'as', 'while',
  'whereas', 'unless', 'if', 'provided that', 'as long as', 'so that', 'in order to', 'for instance', 'for example',
  'in other words', 'likewise', 'similarly', 'otherwise', 'instead', 'in addition', 'besides', 'as a result',
  'due to', 'owing to', 'on the other hand', 'in contrast', 'yet', 'so', 'once', 'until', 'unlike', 'regardless of',
  'in case', 'even if', 'whether', 'meanwhile', 'accordingly', 'rather than', 'as if', 'as though', 'given that',
};

const Set<String> _functionWords = {
  'which', 'whose', 'where', 'that', 'what', 'whom', 'who', 'when', 'whereby', 'whatever', 'whichever', 'whoever',
  'why', 'how', 'whether', 'much', 'many', 'few', 'a few', 'little', 'a little', 'any', 'some', 'each', 'every',
  'either', 'neither', 'both', 'all', 'none', 'no', 'the', 'a', 'an', 'in', 'on', 'at', 'by', 'with', 'for', 'of', 'to',
  'from', 'into', 'onto', 'upon', 'about', 'against', 'through', 'over', 'under', 'within', 'without', 'among',
  'between', 'during', 'towards', 'toward', 'beyond', 'throughout', 'it', 'there', 'one', 'ones', 'other', 'others',
  'another', 'such', 'so', 'too', 'enough', 'as', 'than', 'than that', 'more', 'most', 'less', 'least',
};

final RegExp _aux = RegExp(
  r"\b(would|will|had|has|have|been|being|was|were|is|are|am|do|does|did|could|should|might|must|can|may|shall)\b|\bto \w+|\w+ing\b|\w+ed\b",
  caseSensitive: false,
);

int _words(String s) => s.trim().isEmpty ? 0 : s.trim().split(RegExp(r'\s+')).length;

/// Sorunun türü (yöntem seçmek için).
ExamType examType(ParsedQuestion q, ExamDomain domain) {
  switch (domain) {
    case ExamDomain.matematik:
      final f = trFold(q.raw);
      if ((RegExp(r'[∆∇⊕⊗⊙□■◊△▲★*#]').hasMatch(q.stem) && RegExp(r'islem|tanimlan|olduguna gore').hasMatch(f)) ||
          RegExp(r'\bf\s*\(|fonksiyon').hasMatch(q.raw.toLowerCase())) {
        return ExamType.mathOperation;
      }
      if (RegExp(r'olasilik|kac farkli|kac degisik|kac yolla|kac sekilde|secilme|secilecek|kombinasyon|permutasyon|zar|kura|torba')
          .hasMatch(f)) {
        return ExamType.mathCounting;
      }
      if (RegExp(r'ucgen|\baci(si|sinin|lari|larinin|nin|ya|yi)?\b|kenar|yaricap|\bcap|daire|cember|\bkare(nin|si)?\b|dikdortgen|\balan|\bcevre|hacim|\bkup|prizma|silindir|kosegen|hipotenus')
          .hasMatch(f)) {
        return ExamType.mathGeometry;
      }
      if (RegExp(r'ebob|ekok|kalan|bolunebil|basamak|rakam|asal|bolen|tam bolen|kati').hasMatch(f)) return ExamType.mathNumber;
      if (RegExp(r'isci|havuz|musluk|hiz|km|saatte|dakikada|birlikte').hasMatch(f)) return ExamType.mathRates;
      if (RegExp(r'%|yuzde|kar|zarar|indirim|zam|faiz|karisim|tuz|maliyet|etiket').hasMatch(q.raw.contains('%') ? '% $f' : f)) {
        return ExamType.mathPercent;
      }
      return ExamType.math;
    case ExamDomain.mantik:
      return ExamType.logic;
    case ExamDomain.kitap:
      return ExamType.book;
    case ExamDomain.paragraf:
      final f = trFold(q.raw);
      if (RegExp(r'akisini bozan|akisini bozmaktadir|butunlugunu bozan|butunlugunu bozmaktadir').hasMatch(f)) {
        return ExamType.trFlow;
      }
      if (RegExp(r'ikinci paragraf|iki paragrafa|paragrafa ayril').hasMatch(f)) return ExamType.trSplit;
      if (RegExp(r'siralandiginda|siralanirsa|siralanmasi|siralamasi').hasMatch(f)) return ExamType.trOrder;
      if (RegExp(r'(soz|sozu|sozcugu|sozcuguyle|sozuyle|deyimiyle|ifadesiyle) .*anlatilmak istenen|anlaminda kullanil').hasMatch(f)) {
        return ExamType.trWordMeaning;
      }
      if (RegExp(r'cikarilabilir|cikarilamaz|ulasilabilir|ulasilamaz|deginilmemistir|soylenemez|yer verilmemistir|soylenebilir')
          .hasMatch(f)) {
        return ExamType.trInference;
      }
      if (RegExp(r'tamamlanirsa|tamamlanabilir|bos birakilan|getirilmelidir|getirilebilir').hasMatch(f)) {
        return ExamType.trCompletion;
      }
      if (RegExp(r'ana dusunce|ana fikr|asil anlatilmak istenen|vurgulanmak istenen|ozetleyen|asil anlatilan').hasMatch(f)) {
        return ExamType.trMainIdea;
      }
      return ExamType.trOther;
    case ExamDomain.ingilizce:
      break;
  }
  final raw = q.raw;
  final low = raw.toLowerCase();
  final folded = trFold(raw);
  final opts = [for (final o in q.options) o.text.trim()];
  final stem = q.kind == QuestionKind.oncullu ? '${q.context} ${q.statements.join(' ')}' : q.stem;
  if (RegExp(r'irrelevant|unity|break[s]? the (flow|unity)|out of place|anlam butunlugunu|akisini bozan').hasMatch('$low $folded')) {
    return ExamType.enIrrelevant;
  }
  final englishOpts = opts.where((o) => englishRatio(o) >= 0.12 || isEnglishSentence(o)).length;
  final turkishOpts = opts.where((o) => RegExp('[çğıöşüÇĞİÖŞÜ]').hasMatch(o) && englishRatio(o) < 0.05).length;
  if (RegExp(r'karsiligi|en yakin|closest in meaning|equivalent|translation|anlamca').hasMatch('$low $folded') ||
      (opts.isNotEmpty && turkishOpts >= opts.length - 1)) {
    return ExamType.enTranslation;
  }
  if (RegExp(r'^\s*[A-Z][a-z]+\s*:', multiLine: true).allMatches(raw).length >= 2 || low.contains('dialogue')) {
    return ExamType.enDialogue;
  }
  if (RegExp(r'(would|might) (most )?(likely|probably)? ?say|in this situation|appropriate (thing|response|expression) to say|what (would|should) you say')
      .hasMatch(low)) {
    return ExamType.enSituation;
  }
  final avgOpt = opts.isEmpty ? 0 : opts.map(_words).reduce((a, b) => a + b) / opts.length;
  if (RegExp(r'complete[sd]? the (paragraph|passage)|missing sentence|fill in the blank in the (paragraph|passage)|bos birakilan yere')
          .hasMatch('$low $folded') &&
      avgOpt >= 5) {
    return ExamType.enParagraphCompletion;
  }
  if (opts.isNotEmpty && opts.where((o) => _connectors.contains(o.toLowerCase().replaceAll(RegExp(r'[,.;]'), '').trim())).length >= opts.length - 1) {
    return ExamType.enConnector;
  }
  final hasBlank = raw.contains('--') || raw.contains('…') || raw.contains('___');
  if (RegExp(r'according to the passage|the passage|the author|it can be inferred|the text|the writer|it is stated|the main idea')
          .hasMatch(low) &&
      _words(stem) > 45) {
    return ExamType.enReading;
  }
  if (hasBlank && opts.isNotEmpty) {
    // "had arrived / were", "to / of": iki boşluklu sorular dil bilgisidir.
    if (opts.where((o) => o.contains('/')).length >= opts.length - 1) return ExamType.enGrammar;
    // which / whose / where, much / few, edatlar: dil bilgisi.
    if (opts.every((o) => _functionWords.contains(o.toLowerCase().replaceAll(RegExp(r'[,.;]'), '').trim()))) {
      return ExamType.enGrammar;
    }
    if (avgOpt < 4.5 && opts.where(_aux.hasMatch).length >= 3 && avgOpt > 1.4) return ExamType.enGrammar;
    if (avgOpt <= 3.5) return ExamType.enVocabulary;
    return ExamType.enSentenceCompletion;
  }
  if (hasBlank && englishOpts >= 3) return ExamType.enSentenceCompletion;
  return ExamType.enOther;
}

/// Türün çözüm yöntemi (boşsa yöntem verilmez).
String examMethod(ExamType t) => switch (t) {
      ExamType.enVocabulary => '''
METHOD (how an expert solves vocabulary questions):
1. Read the whole sentence (in a passage, also the sentences before and after the blank). Find the signal words (although, despite, because, so, therefore, while, unlike, not) and the words the blank must agree with.
2. Before reading the options, decide what the blank must mean: positive, negative, neutral or technical, and which idea (for example "careful", "increase", "unexpected").
3. Check the exact meaning and collocation of each option (does it go naturally with the words around it?). Keep the one with exactly that meaning; reject words that are only related to the topic. If two near-synonyms remain, compare their scope and usual partners.
Example: "Although the new policy was intended to reduce traffic, it has ---- the problem by encouraging more people to drive."
Thinking: "Although ... intended to reduce" means contrast: the result is the opposite of the aim, so the problem became worse. aggravated = made worse: fits. alleviated = made better: no contrast. resolved = solved: no contrast. Answer: aggravated.''',
      ExamType.enGrammar => '''
METHOD (how an expert solves grammar questions):
1. Decide what the blank needs: which word class (noun, verb, adjective, adverb, preposition, connector) and, for a verb, subject-verb agreement with the real subject (ignore phrases between them). Find the time expressions (ago, since, for, by the time, already, yet, next year, now, today) and the tense of the other clause.
2. Identify the structure: conditional type (mixed conditional: past condition + present result "would + V1"), passive or active (does the subject do the action?), gerund or infinitive after the verb, subject-verb agreement, relative clause, reported speech, modal meaning.
3. Test every option against these rules; an option that breaks even one rule is wrong.
Example: "By the time the rescue team arrived, the fire ---- most of the building."
Thinking: "By the time" + past simple "arrived": the burning was completed before that past moment, so past perfect. had destroyed: fits. destroyed: loses the "before" meaning. has destroyed: present perfect, wrong time. Answer: had destroyed.''',
      ExamType.enConnector => '''
METHOD (how an expert solves connector questions):
1. First the structure after the blank (a full clause, a noun/-ing, or a new sentence after ";"), then the relation between the parts: contrast (also expectation vs reality), cause, result, condition, addition, example, time or purpose.
2. Check the grammar: although / while / whereas / because / since / unless / if + a full clause; despite / in spite of / because of / due to + a noun or -ing; however / therefore / moreover / nevertheless start a new sentence or come after ";" and take a comma.
3. Choose the option that has both the right meaning and the right grammar.
Example: "Electric cars produce no exhaust gases; ----, they are often described as environmentally friendly."
Thinking: no exhaust gases is the reason, being called environmentally friendly is the result: relation = result. After ";" and before a comma we need a sentence adverb. therefore = result adverb: fits. however = contrast: wrong relation. because needs a clause after it, not a comma. Answer: therefore.''',
      ExamType.enSentenceCompletion => '''
METHOD (how an expert solves sentence-completion questions):
1. Look at the given part: is it a main clause or a subordinate clause (starting with although, when, if, because, which...)? The option must complete the structure: a subordinate clause needs a main clause and a main clause needs a subordinate clause or phrase.
2. Check tense harmony between the two parts (would ↔ past, will ↔ present, had + V3 ↔ would have + V3). With before / after / by the time / until / when the two tenses must fit the same time line (past ↔ past or past perfect; present or future ↔ present).
3. Check the logical relation: with although, even though, despite, while, whereas the two halves are opposite (+/−) or the second is unexpected after the first; with because, since, as, therefore, thus the second half follows naturally from the first (usually the same direction). Then check that subjects and pronouns refer to the right things.
Example: "If the bridge had been inspected regularly, ----."
Thinking: "If + had been inspected" is a past (third) conditional, so the main clause needs "would / could / might have + V3". the accident might have been prevented: right tense and logical: fits. it will be much safer: wrong tense. it had collapsed: not a conditional result. Answer: the "might have been prevented" option.''',
      ExamType.enTranslation => '''
METHOD (how an expert solves translation / closest-meaning questions):
1. First the main verb: find the main verb of the original (its tense, modality — can, must, may, should, used to — and negation) and keep only the options whose main verb (in Turkish at the end of the sentence) says exactly the same.
2. Then the subject: among those, keep the options whose subject has the same meaning with all its adjectives and modifiers.
3. Last, decide between the remaining options with the connector (although, because, if, so that, unless...), condition, cause, time and the key qualifiers (only, even, not, almost, mostly, also, hardly, more than). Watch for changes such as some → all, may → must, often → always, can → will, not all → none: they change the meaning. The correct option keeps every part, even if the word order and the wording are different; using the same words does not mean the same meaning.
Example: "Only a small number of the participants were able to complete the task within the given time."
Thinking: qualifier = "only a small number" ("yalnızca az bir kısmı"); modality = "were able to" ("-ebildi"); time limit = "within the given time" ("verilen süre içinde"). "Katılımcıların çoğu görevi tamamladı" changes the quantity: wrong. "...tamamlamak istedi" changes the modality: wrong. "Katılımcıların yalnızca az bir kısmı görevi verilen süre içinde tamamlayabildi" keeps every part: correct.''',
      ExamType.enParagraphCompletion => '''
METHOD (how an expert solves paragraph-completion questions):
1. Backward link: the missing sentence must connect to a person, idea or event in the sentence before. Forward link: the next sentence must continue naturally from it. Global link: it must fit the main idea and the order of the paragraph.
2. Check references: pronouns (this, these, they, such, it), connectors (however, for example, as a result, in addition) and repeated key words must point to something that exists in the paragraph (sometimes earlier than the previous sentence).
3. Reject options that are true in general but start a new topic or change the focus.''',
      ExamType.enIrrelevant => '''
METHOD (how an expert finds the irrelevant sentence):
1. Find the main topic and focus of the paragraph from the first sentences.
2. For each sentence ask: does it talk about the same topic with the same focus, and is it connected to the sentences before and after it?
3. The answer is the sentence that changes the focus (a different aspect, person or period, or a general fact), even if it repeats key words of the topic.''',
      ExamType.enDialogue => '''
METHOD (how an expert completes a dialogue):
1. Identify the speakers, the topic and the function of the line before the blank (question, explanation, objection, offer, advice).
2. The missing line must answer it directly and must be answered or continued by the next line.
3. Check tenses and pronouns (I, you, we, it) between the lines.''',
      ExamType.enSituation => '''
METHOD (how an expert finds the expression that suits a situation):
1. Who is in the situation, and who is he or she speaking to?
2. What is the purpose: warning, suggestion, apology, persuasion, complaint, thanks, refusal, request?
3. Check the register (formal or friendly). Reject options that do not fit the purpose, are too certain or too strong, or have the wrong level of politeness.''',
      ExamType.enReading => '''
METHOD (how an expert answers reading questions):
1. Find the sentence or sentences of the passage that the question is about.
2. Choose the option that says the same thing as the passage in other words (a paraphrase with synonyms); do not add your own interpretation. Reject options with information that is not in the passage, the opposite meaning, or extreme words (always, never, only, all) that the passage does not use.
3. Typical wrong options: over-generalisation (a limited result applied to everything), a relation turned into a cause, a changed direction (increase ↔ decrease, cause ↔ result), a changed scope (one group → everyone), possibility turned into certainty, or true general knowledge that the passage does not support. For "inferred" questions the answer must follow directly from the passage. The chosen option must have its evidence in the passage.''',
      ExamType.enOther => '',
      ExamType.trMainIdea => '''
YÖNTEM (deneyimli bir öğretmen ana düşünce sorusunu böyle çözer):
1. Parçanın konusunu bul: ne hakkında?
2. Yazarın bu konuda vardığı yargıyı bul. Yargı sıklıkla ilk iki ya da son iki cümlededir (her zaman değil); ortadaki cümleler genellikle örnek ve ayrıntıdır. Yazarın aktardığı başkalarının görüşünü ("bazı araştırmacılara göre") yazarın kendi görüşü sanma. Yazar bir görüşü anlattıktan sonra "ama, ancak, fakat, oysa, ne var ki, aslında, bu nedenle, kısacası" diyorsa asıl söylemek istediği bu sözcüklerden sonra gelir.
3. Bu yargıyı en iyi karşılayan seçeneği seç. Parçada geçen ama yalnızca bir ayrıntı olan ya da parçanın ötesine giden seçenekleri ele.''',
      ExamType.trInference => '''
YÖNTEM (deneyimli bir öğretmen "çıkarılabilir / çıkarılamaz" sorusunu böyle çözer):
1. Her seçeneği parçadaki ilgili cümleyle tek tek karşılaştır.
2. Parçada açıkça söylenen ya da ondan kesin olarak çıkan seçenek çıkarılabilir. Parçada hiç yer almayan, abartılı ("her zaman, hiçbir, yalnızca, tüm") ya da parçayla çelişen seçenek çıkarılamaz.
3. Genel bilgine göre doğru olsa bile parçada dayanağı olmayan yargı çıkarılamaz. Bir yargının kesin olup olmadığını sınamak için onu yanlış yapan bir karşı örnek ara; karşı örnek varsa yargı kesin değildir.
4. Niceleyicilere dikkat: "en az üç" tam üç demek değildir; "bazı" en az bir, "her" hepsi, "hiçbiri" sıfır, "yalnızca" başkalarını dışarıda bırakır.''',
      ExamType.trFlow => '''
YÖNTEM (deneyimli bir öğretmen akışı bozan cümleyi böyle bulur):
1. Parçanın konusunu ve odağını ilk cümlelerden belirle.
2. Her cümle için sor: aynı konuyu aynı açıdan mı anlatıyor, önceki ve sonraki cümleye bağlanıyor mu?
3. Konunun sözcüklerini içerse bile odağı değiştiren (başka bir yön, başka bir kişi ya da dönem, düşünce gelişimine hizmet etmeyen genel bir bilgi) cümle akışı bozar. Bir cümle yalnızca daha dar ya da daha geniş kapsamlı olduğu için akışı bozmuş sayılmaz.
4. Çıkarma sınaması: cümleyi çıkarınca önceki ve sonraki cümleler daha iyi bağlanıyor ve o cümle düşüncenin gelişimine bir şey katmıyorsa akışı bozan odur.
5. Gönderme sözcüklerini denetle: "Bu durum, böylece, bunun için, onların" ile başlayan cümlenin karşılığı hemen önceki cümlede bulunmalıdır; bulunmuyorsa önceki cümle akışı bozan olabilir.
Örnek: Parça kitap okumanın çocukların dil gelişimine katkısını anlatıyor; "Türkiye'de en çok satan kitaplar genellikle romanlardır." cümlesi kitapla ilgili olsa da çocukların gelişiminden söz etmez: akışı bozan cümle odur.''',
      ExamType.trCompletion => '''
YÖNTEM (deneyimli bir öğretmen boşluk tamamlama sorusunu böyle çözer):
1. Boşluğun önündeki ve sonundaki cümleyi oku: boşluk öncekini sürdürmeli, sonrakine zemin hazırlamalı.
2. Bağlaçlara dikkat et: "ama, ancak, oysa" karşıtlık; "bu yüzden, dolayısıyla" sonuç; "örneğin" örnek; "üstelik" ekleme ister.
3. Gönderme sözcükleri (bu, bunlar, böyle, o) seçenekte karşılık bulmalı; yeni bir konu açan seçeneği ele.''',
      ExamType.trWordMeaning => '''
YÖNTEM (deneyimli bir öğretmen sözcük anlamı sorusunu böyle çözer):
1. Sözün cümledeki anlamını bağlamdan çıkar: gerçek, mecaz ya da deyim anlamı mı?
2. Anlamı önce kendi cümlenle söyle, sonra seçeneklerle karşılaştır.
3. Cümlede mecaz anlam varsa sözcüğün gerçek (somut) anlamını veren seçeneği ele.
Örnek: "Proje, bütçe yetersizliği yüzünden suya düştü." Burada "suya düşmek" gerçekten suya düşmek değil, mecazdır: "gerçekleşmemek, boşa çıkmak".''',
      ExamType.trSplit => '''
YÖNTEM (paragrafı ikiye bölme):
1. Her cümlenin konusunu ve bakış açısını kısaca belirle.
2. Konunun ya da bakış açısının değiştiği ilk cümle ikinci paragrafı başlatır; "ancak, öte yandan, bunun yanında" gibi geçişler çoğu zaman yeni paragrafın işaretidir.
3. Önceki cümleye gönderme yapan (bu, böyle, onun gibi) cümle yeni paragraf başlatamaz.''',
      ExamType.trOrder => '''
YÖNTEM (cümle sıralama):
1. Giriş cümlesini bul: gönderme sözcüğüyle (bu, o, böyle, ayrıca, çünkü, bu nedenle) başlamayan, genel bir yargı. Tanıtılmadan kullanılan kişi ya da kavram giriş cümlesinde olamaz.
2. Gönderme sözcükleri, bağlaçlar, zaman sırası ve "genel açıklama → ayrıntı → örnek → sonuç" düzeniyle cümleleri ikişer ikişer birbirine bağla.
3. Bu bağlantıları bozmayan sıralamayı seç; ilk ve son cümleyi kontrol ederek seçenekleri ele.''',
      ExamType.trOther => '''
YÖNTEM: Her seçeneği yalnızca verilen metne dayanarak değerlendir; metinde dayanağı olmayan, abartılı ya da metinle çelişen seçeneği ele.''',
      ExamType.logic => '''
YÖNTEM (deneyimli bir öğretmen sözel mantık sorusunu böyle çözer):
1. Önce kesin bilgileri yerleştir (en solda, en sağda, ilk sırada, en alt rafta). Sonra "hemen sağında, hemen üstünde" gibi bitişik koşulları iki kişilik blok olarak yerleştir.
2. Tablo kur: sabit olanlar (sıralar, katlar, günler, aylar, saatler) tablonun başlığıdır; kişiler ve nesneler değişkendir, tablonun içine yerleşir. "Ya A ya B" gibi ihtimalli bilgileri ayrı not et; boş yerleri varsayımla doldurma.
3. Birden çok olasılık varsa ayrı senaryolar kur, her birine bütün koşulları uygula, çelişeni ele. Tek bir yerleşime bakıp kesin sonuç çıkarma. "Kesinlikle doğrudur" kalan bütün senaryolarda doğru olmalı; "olabilir" en az birinde; "olamaz / kesinlikle yanlıştır" hiçbirinde. "En az" alt sınır, "en çok" üst sınır, "tam olarak" kesin sayıdır.
Örnek: Dört yarışmacı (K, L, M, N) 1'den 4'e sıralanmıştır. N sonuncudur; K, L'nin hemen önündedir; M birinci değildir. Koşullar: N = 4, K = L - 1, M != 1. Tablo: 4 N. K-L bloğu 1-2 ya da 2-3 olabilir. 2-3 olursa birinci M olur, bu koşula aykırı. O hâlde 1 K, 2 L, 3 M, 4 N.''',
      ExamType.mathCounting => '''
YÖNTEM (sayma ve olasılık):
1. Sıra önemliyse permütasyon P(n,k), önemli değilse kombinasyon C(n,k) kullan. n farklı nesnenin sıralanışı n!; tekrarlı nesnelerde n!/(a!*b!).
2. "ve" ile bağlanan adımları çarp, ayrık durumları ("veya") topla. "En az bir" için: tüm durumlar − hiç olmayan durumlar.
3. Olasılık = istenen durum sayısı / tüm durum sayısı; koşullu olasılıkta tüm durumlar verilen koşula göre daraltılır. Tekrar serbest mi, olaylar ayrık mı, kontrol et. Olasılık 0 ile 1 arasında olmalıdır.
Örnek: Torbada 3 kırmızı, 5 mavi top var; rastgele 2 top çekiliyor. İkisinin de kırmızı olma olasılığı: istenen C(3,2), tüm C(8,2).
DENKLEM: x = C(3,2)/C(8,2)  (sonuç 3/28)''',
      ExamType.mathNumber => '''
YÖNTEM (sayılar, bölünebilme, EBOB-EKOK):
1. "Eşit ve en büyük parçalara ayırma" → ebob; "birlikte yeniden, en az kaç günde bir" → ekok.
2. a'nın b ile bölümünden kalan mod(a,b). "Bölüm q, kalan r" ise bölünen = bölen*q + r.
3. İki basamaklı ab sayısı 10a + b; üç basamaklı abc sayısı 100a + 10b + c. Rakamlar 0-9 arasıdır, ilk basamak 0 olamaz.
4. Tek-çift durumunu, bölünebilme kurallarını ve sonucun tam sayı olması gerektiğini denetle; rakamlarla sayının kendisini ayrı düşün.
5. Bölen sayısı: sayıyı asal çarpanlarına ayır (n = 2^a * 3^b * 5^c); pozitif bölen sayısı (a+1)*(b+1)*(c+1). Asal bölenler yalnızca 2, 3, 5 gibi asal çarpanlardır.
Örnek: 24 m ve 36 m'lik iki ip eşit ve olabildiğince uzun parçalara ayrılıyor; toplam parça sayısı:
DENKLEM: x = 24/ebob(24,36) + 36/ebob(24,36)  (sonuç 5)''',
      ExamType.mathOperation => '''
YÖNTEM (tanımlı işlem ve fonksiyon):
1. Tanımı harfiyen uygula: "a ∆ b = 2a − b" ise 3 ∆ 5 için a yerine 3, b yerine 5 koy: 2*3 − 5.
2. İç içe işlemde önce parantezin içini hesapla, sonucu dıştaki işleme koy.
3. f(x) verilmişse x yerine sayıyı koy; "f(a) = b" verilmişse bilinmeyen için denklem kur.
Örnek: a ∆ b = a*b − a + b ise (2 ∆ 3) ∆ 1: önce 2 ∆ 3 = 2*3 − 2 + 3 = 7, sonra 7 ∆ 1 = 7*1 − 7 + 1.
DENKLEM: x = (2*3 - 2 + 3)*1 - (2*3 - 2 + 3) + 1  (sonuç 1)''',
      ExamType.mathGeometry => '''
YÖNTEM (geometri):
1. Şekli kafanda çiz ve verilenleri yerine koy.
2. Formüller: üçgen alanı = taban*yükseklik/2; dik üçgende a^2 + b^2 = c^2 (3-4-5, 5-12-13, 6-8-10); üçgenin iç açıları toplamı 180, n kenarlı çokgeninki (n−2)*180; kare alanı a^2, dikdörtgen alanı a*b, çevresi 2*(a+b); daire alanı pi*r^2, çevresi 2*pi*r; küp hacmi a^3, dikdörtgenler prizması a*b*c; benzer şekillerde alanların oranı kenar oranının karesidir.
3. Şeklin ölçekli olduğunu varsayma; teoremin koşulunu (dik açı, paralellik, eşitlik) kontrol et. İsteneni x yap ve formülü denklem olarak yaz (karekök için sqrt, π için pi); sonucun geometrik olarak mümkün olduğunu (uzunluk pozitif) denetle.
Örnek: Dik kenarları 6 ve 8 olan dik üçgende hipotenüse ait yükseklik: hipotenüs 10; alan iki yoldan yazılır.
DENKLEM: 6*8/2 = 10*x/2  (sonuç 4,8)''',
      ExamType.mathRates => '''
YÖNTEM (işçi, havuz, hız):
1. Bir işi a günde bitiren günde işin 1/a'sını yapar; birlikte çalışanların hızları toplanır: 1/a + 1/b = 1/x (süreler toplanmaz). Boşaltan musluk eksi yazılır.
2. Yol = hız*zaman. Karşılıklı gelenlerde hızlar toplanır, aynı yöne gidenlerde farkı alınır. Ortalama hız = toplam yol / toplam zaman.
3. Birimleri eşitle (dakika ↔ saat, metre ↔ km).
Örnek: Havuzu A musluğu 6 saatte dolduruyor, B musluğu 9 saatte boşaltıyor; ikisi birlikte açılırsa:
DENKLEM: 1/6 - 1/9 = 1/x  (sonuç 18)''',
      ExamType.mathPercent => '''
YÖNTEM (yüzde, kâr-zarar, faiz, karışım):
1. Yüzde a artış ×(1 + a/100), yüzde a azalış ×(1 − a/100). Art arda değişimler çarpılır, toplanmaz (%20 artış ve ardından %20 azalış başa döndürmez). "A, B'nin yüzde kaçıdır?" sorusunda payda B'dir; yüzde değişimin hangi değere göre hesaplandığına bak.
2. Kâr = satış − maliyet; kâr ve zarar yüzdesi maliyet üzerinden hesaplanır. Basit faiz = anapara*oran*süre/100.
3. Karışımda madde miktarı = karışım miktarı*yüzde/100; karıştırınca madde miktarları ve toplam miktarlar ayrı ayrı toplanır.
Örnek: Maliyeti 250 TL olan bir ürün %40 kârla satılıyor; satış fiyatı:
DENKLEM: x = 250*(1 + 40/100)  (sonuç 350)''',
      ExamType.math => '''
YÖNTEM (sayı ve denklem problemleri):
1. En kolay bilinmeyene x de; öteki bilinmeyenleri x cinsinden yaz. Sorulan değer x değilse İSTENEN satırına x cinsinden yaz.
   İki denklem verilmişse (a + b = 12, a − b = 2) birinden b'yi x cinsinden çek (b = 12 − x), ötekine koy.
2. Yaş farkı hiç değişmez; t yıl sonra herkes t yaş büyür. Ortalama = toplam / adet. Kümelerde s(A∪B) = s(A) + s(B) − s(A∩B).
3. Pozitiflik, tam sayı olma ve sıfırdan farklılık koşullarına dikkat et; bulduğun değeri soruya yerleştirip kontrol et.
4. Sık hatalar: başka soru tipinin formülü, verilmeyen bir varsayım (eşit hız, bağımsızlık), negatifle bölünce eşitsizlik yönü, sıfır payda, birim (dakika-saat, yüzde-ondalık).''',
      ExamType.book => '''
YÖNTEM: Her seçenekteki iddiayı BİLGİLER'deki ilgili cümleyle karşılaştır. Ad, tarih, sayı, eser adı gibi ayrıntılar birebir aynı olmalı; tek bir ayrıntı farklıysa seçenek yanlıştır. "Yalnızca, ilk, en" gibi sözcüklerin bilgilerde de geçtiğini kontrol et.''',
    };
