/// Konu anlatımları: sorunun alt konusu (ör. koşul cümleleri, devrik yapı,
/// ilgi zamirleri) bulunur ve modele o konunun kısa anlatımı verilir — bir
/// öğrencinin soruyu çözmeden önce konu özetine bakması gibi.
library;

import 'exam_methods.dart';
import 'question_parser.dart';

class Topic {
  const Topic(this.id, this.title, this.text);
  final String id;
  final String title;
  final String text;
}

const _tenses = Topic('tenses', 'Tenses and time expressions', '''
TOPIC NOTES (tenses and time expressions):
- Present perfect (has/have + V3): "since 2010", "for three years", "so far", "already", "yet", "recently"; action continues up to now or result is important now. Present perfect continuous for duration up to now ("have been studying for two decades").
- Past simple: a finished time ("in 1998", "two years ago", "last week", "when he was young").
- Past perfect (had + V3): the earlier of two past actions ("By the time the police arrived, the thief had escaped"; "before / after / when" + past).
- Future perfect (will have + V3): completed before a future moment ("By the end of next year, they will have finished").
- "used to + V1" past habit; "be used to + V-ing" being accustomed.
- In time clauses (when, as soon as, until, before, after, by the time) use present tense for the future, not "will".''');

const _conditionals = Topic('conditionals', 'Conditionals and wishes', '''
TOPIC NOTES (conditionals):
- Type 1: If + present, will/can + V1 (real future).
- Type 2: If + past (were), would/could + V1 (unreal present).
- Type 3: If + had + V3, would/could/might have + V3 (unreal past). Inverted: "Had they known, they would have..." = "If they had known".
- Mixed: If + had + V3 (past condition), would + V1 + now/today (present result). Inverted: "Had the government invested..., the country would not depend... today".
- "Unless" = if ... not. "Provided that / as long as" = only if. "Otherwise" = if not.
- Wish: "I wish + past" (present), "I wish + had + V3" (past regret); "If only" works the same way.''');

const _modals = Topic('modals', 'Modals of deduction and past modals', '''
TOPIC NOTES (modal verbs):
- Deduction about the past: must have + V3 (almost certain), can't / couldn't have + V3 (impossible), may / might / could have + V3 (possible).
- Criticism or regret about the past: should have + V3 (it was right but not done), shouldn't have + V3 (it was done but wrong), needn't have + V3 (done but unnecessary).
- Passive past modal: must have been + V3 ("The city must have been destroyed").
- Ability: could (past general), was able to (past single success).''');

const _passive = Topic('passive', 'Passive voice and participles', '''
TOPIC NOTES (passive voice and participle clauses):
- Passive = be + V3; use it when the subject receives the action ("The bridge was built in 1990"). Check the tense of "be": is/are being built, has been built, had been built, will be built, must have been built.
- Reduced relative clauses: "The vaccine, developed in record time, ..." (= which was developed, passive meaning) and "Students living on campus ..." (= who live, active meaning).
- Participle clauses: "Having finished the report, she left" (completed before); "Built in 1890, the station ..." (passive).''');

const _relatives = Topic('relatives', 'Relative clauses and noun clauses', '''
TOPIC NOTES (relative clauses):
- who (people, subject), whom (people, object), which (things; after a comma or a preposition), that (people or things, never after a comma or a preposition), whose (possession), where (place), when (time), why (reason).
- After a comma (non-defining clause) "that" cannot be used: "The novel, which was published in 1847, ...".
- Preposition + which/whom: "the method by which", "the person to whom".
- Noun clauses: "what" = the thing that ("What surprised me was..."); "whether" = if (yes/no) and is used before "or not" and after prepositions.''');

const _gerundInf = Topic('gerund', 'Gerunds and infinitives', '''
TOPIC NOTES (gerund or infinitive):
- V-ing after: avoid, enjoy, consider, suggest, deny, risk, mind, finish, keep, postpone, admit, look forward to, be used to, object to, insist on, prepositions in general.
- to + V1 after: decide, plan, hope, manage, fail, refuse, afford, agree, promise, tend, seem, be able to, in order to.
- Meaning changes: remember/forget/stop/try + to V1 (purpose, future) vs + V-ing (past action, process); "stop to smoke" (to start smoking) vs "stop smoking".
- Passive forms: being + V3, to be + V3; perfect forms: having + V3, to have + V3.''');

const _inversion = Topic('inversion', 'Inversion and emphasis', '''
TOPIC NOTES (inversion):
- After negative or limiting words at the start of a sentence the auxiliary comes before the subject: Not only did they finish..., but they also...; Hardly / Scarcely had I arrived when...; No sooner had I arrived than...; Rarely / Seldom do we see...; Never before has...; Only after the test did they...; Under no circumstances should you...; Little did he know...
- Not only ... but also: inversion only in the "not only" part at the start.
- Conditional inversion: Had I known (= If I had known), Should you need (= If you need), Were it not for (= If it were not for).''');

const _comparison = Topic('comparison', 'Comparatives and quantifiers', '''
TOPIC NOTES (comparisons and quantifiers):
- "The more ..., the more / the less ..." = as one increases the other increases/decreases.
- as + adjective + as (equality); not as/so ... as (less); far / much / considerably + comparative (strong difference).
- Countable: many, few, a few, a number of, fewer; uncountable: much, little, a little, an amount of, less.
- both ... and (two, plural verb), either ... or / neither ... nor (verb agrees with the nearer subject), each / every + singular noun.''');

const _prepositions = Topic('prepositions', 'Prepositions and fixed phrases', '''
TOPIC NOTES (prepositions and collocations):
- depend on, rely on, focus on, insist on, take part in, participate in, result in (cause) / result from (be caused by), consist of, be aware of, regardless of, in spite of, apply to (be relevant for) / apply for (request), contribute to, lead to, respond to, compared with/to, in charge of, be responsible for, in terms of, on behalf of, at risk of, in accordance with, with regard to, as a result of.
- Check BOTH blanks in two-blank questions; one wrong preposition makes the option wrong.''');

const _connectorTable = Topic('connectors', 'Connectors', '''
TOPIC NOTES (connector table):
- Contrast with a clause: although, though, even though, while, whereas; with a noun or V-ing: despite, in spite of; sentence adverbs (after "." or ";" + comma): however, nevertheless, nonetheless, on the other hand, in contrast.
- Cause with a clause: because, since, as, now that; with a noun: because of, due to, owing to, on account of.
- Result: therefore, thus, hence, consequently, as a result, accordingly (sentence adverbs); so (joins clauses); so ... that / such ... that.
- Purpose: so that + clause, in order to / so as to + V1. Condition: if, unless, provided that, as long as, in case.
- Addition: moreover, furthermore, in addition, besides. Example: for example, for instance, such as (+ noun).''');

const _translationTips = Topic('translation', 'Translation tips', '''
TOPIC NOTES (translation and restatement):
- although / even though = "-mesine rağmen, -se de"; whereas / while = "-iken, oysa"; unless = "-medikçe"; provided that = "-mesi koşuluyla"; so that = "-sin diye, -mesi için"; the more ... the more = "ne kadar ... o kadar".
- "It was not until X that Y" = "Y ancak X'te oldu". "Not only ... but also" = "yalnızca ... değil, aynı zamanda".
- may/might = "-ebilir" (olasılık), must = "-meli / -iyor olmalı", be able to = "-ebilmek", used to = "eskiden -erdi".
- Quantity words must match exactly: few = "az", a few = "birkaç", most = "çoğu", hardly any = "neredeyse hiç".''');

const _turkishMeaning = Topic('tr-meaning', 'Anlam ilişkileri', '''
KONU NOTU (anlam ilişkileri):
- Neden-sonuç: "-dığı için, -den dolayı, bu yüzden, bu nedenle". Amaç-sonuç: "-mek için, -sin diye".
- Karşıtlık: "ama, ancak, fakat, oysa, buna karşın, -e rağmen". Koşul: "-se, -dikçe, -mek şartıyla".
- Genelleme ("her, hiçbir, tüm, daima") ve kesinlik bildiren seçenekler parçada aynı kesinlikle geçmiyorsa çıkarılamaz.
- Ana düşünce yazarın vardığı yargıdır; örnekler ve ayrıntılar yardımcı düşüncedir.''');

const _logicTable = Topic('logic', 'Sözel mantık', '''
KONU NOTU (sözel mantık teknikleri):
- "Hemen sağında / hemen üstünde" bitişik demektir: iki kişi blok olarak taşınır. "Sağında / üstünde" ise herhangi bir uzaklık olabilir.
- Eşleştirme sorularında satırlar kişiler, sütunlar seçenekler olan bir tablo düşün; her "değil" bilgisi bir hücreyi kapatır, tek açık hücre kalan satır kesinleşir.
- "Kesinlikle doğru" = her olası yerleşimde doğru; "olabilir" = en az bir yerleşimde doğru; "kesinlikle yanlış" = hiçbir yerleşimde doğru değil.''');

final RegExp _modalPerfect = RegExp(r"\b(must|can't|cannot|couldn't|could|may|might|should|shouldn't|needn't) have\b", caseSensitive: false);
final RegExp _inversionCue = RegExp(
    r'\b(not only|hardly|scarcely|no sooner|rarely|seldom|never before|only after|only when|only if|under no circumstances|little did|not until)\b',
    caseSensitive: false);
final RegExp _conditionalCue = RegExp(r'\b(if|unless|had|were it|should you|provided that|as long as|wish|if only|otherwise)\b',
    caseSensitive: false);
final RegExp _timeCue =
    RegExp(r'\b(since|for over|for the past|by the time|already|yet|ago|so far|recently|by the end|next year|last|until)\b', caseSensitive: false);

/// Sorunun alt konusunun anlatımı (yoksa null).
Topic? topicFor(ParsedQuestion q, ExamType type) {
  final stem = q.kind == QuestionKind.oncullu ? q.context : q.stem;
  final opts = q.options.map((o) => o.text).join(' | ');
  switch (type) {
    case ExamType.enConnector:
      return _connectorTable;
    case ExamType.enTranslation:
      return _translationTips;
    case ExamType.enGrammar:
    case ExamType.enSentenceCompletion:
      if (_inversionCue.hasMatch(stem)) return _inversion;
      if (_modalPerfect.hasMatch(opts)) return _modals;
      if (RegExp(r'\b(would|could|might) (not )?have\b|\bwould (not )?\w+\b', caseSensitive: false).hasMatch(opts) &&
          _conditionalCue.hasMatch(stem)) {
        return _conditionals;
      }
      if (_conditionalCue.hasMatch(stem) && RegExp(r'^(had|were|should)\b', caseSensitive: false).hasMatch(stem.trim())) {
        return _conditionals;
      }
      if (q.options.isNotEmpty &&
          q.options.every((o) => RegExp(r'^(who|whom|which|that|whose|where|when|why|what|whether|how)\b', caseSensitive: false)
              .hasMatch(o.text.trim()))) {
        return _relatives;
      }
      if (q.options.where((o) => o.text.contains('/')).length >= 3 &&
          q.options.every((o) => o.text.split(RegExp(r'\s*/\s*')).every((p) => p.trim().split(' ').length <= 2))) {
        return _prepositions;
      }
      if (RegExp(r'\b(the more|the less|as \w+ as|than)\b', caseSensitive: false).hasMatch(stem)) return _comparison;
      if (RegExp(r'\bbeing \w+ed\b|\bto be \w+ed\b|\b\w+ing\b.*\bto \w+', caseSensitive: false).hasMatch(opts) &&
          q.options.where((o) => RegExp(r'\w+ing\b|\bto \w+').hasMatch(o.text)).length >= 3) {
        return _gerundInf;
      }
      if (RegExp(r'\b(been|being) \w+(ed|en)\b|\b(was|were|is|are) \w+(ed|en)\b', caseSensitive: false).hasMatch(opts) ||
          RegExp(r'^\s*\w+(ed|en)\b').hasMatch(opts)) {
        return _passive;
      }
      if (_timeCue.hasMatch(stem) || RegExp(r'\b(had|has|have|will have)\b', caseSensitive: false).hasMatch(opts)) {
        return _tenses;
      }
      if (_conditionalCue.hasMatch(stem)) return _conditionals;
      return null;
    case ExamType.trMainIdea:
    case ExamType.trInference:
    case ExamType.trCompletion:
    case ExamType.trOther:
      return _turkishMeaning;
    case ExamType.logic:
      return _logicTable;
    default:
      return null;
  }
}
