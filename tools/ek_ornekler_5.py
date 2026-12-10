# -*- coding: utf-8 -*-
"""Özgün çözümlü örnekler, 5. parti: YDS / YÖKDİL Sosyal Bilimler (sözcük, dil bilgisi, bağlaç, cümle tamamlama, çeviri). Konular tarih,
toplum, ekonomi, siyaset ve eğitim. Hiçbiri çıkmış sınav ya da kitap sorusu değildir."""
import random

E = []


def add(tur, soru, siklar, dogru, neden):
    # Şıklar soru metnine bağlı sabit bir sırayla karıştırılır: doğru cevap hep A'da durmasın (örnek bankasında da)
    harf, dogru_metin = "ABCDE", siklar[dogru]
    siklar = list(siklar)
    random.Random(soru).shuffle(siklar)
    dogru = siklar.index(dogru_metin)
    metin = soru + "\n" + "\n".join("%s) %s" % (harf[i], s) for i, s in enumerate(siklar))
    E.append({"tur": tur, "soru": metin, "cozum": "Thinking: %s Answer: %s) %s" % (neden, harf[dogru], siklar[dogru])})


V, G, C, S, T = "enVocabulary", "enGrammar", "enConnector", "enSentenceCompletion", "enTranslation"
# ---------------- sözcük
add(V, "Rapid urbanisation has ---- the traditional ties that once bound rural communities together.",
    ["weakened", "nourished", "predicted", "reconciled", "attributed"], 0,
    "Moving to cities loosens old village ties: weakened. 'nourished' says the opposite; the others do not take 'ties' in this sense.")
add(V, "The new law was introduced to ---- discrimination against women in the workplace.",
    ["eliminate", "provoke", "enhance", "tolerate", "ascribe"], 0,
    "A law against discrimination aims to remove it: eliminate. 'provoke', 'enhance' and 'tolerate' contradict the purpose.")
add(V, "Historians remain ---- about the exact causes of the empire's collapse, offering several competing explanations.",
    ["divided", "unanimous", "obedient", "indifferent", "punctual"], 0,
    "'several competing explanations' shows disagreement: divided. 'unanimous' is the opposite.")
add(V, "In many societies, the elderly are held in high ----, and their advice is sought on important family matters.",
    ["esteem", "suspicion", "demand", "contempt", "account"], 0,
    "'be held in high esteem' = to be greatly respected; their advice being sought confirms respect.")
add(V, "The ---- of the printing press in the fifteenth century made books far cheaper and more widely available.",
    ["advent", "decline", "scarcity", "repetition", "absence"], 0,
    "Books became cheaper because the printing press appeared: advent (arrival). 'decline', 'scarcity' and 'absence' reverse the meaning.")
add(V, "Economists warned that the sudden rise in fuel prices would have a ---- effect on household budgets.",
    ["detrimental", "beneficial", "redundant", "tentative", "hypothetical"], 0,
    "One warns about harm: detrimental (harmful). 'beneficial' contradicts 'warned'.")
add(V, "The anthropologist spent two years living among the villagers in order to gain a ---- understanding of their customs.",
    ["thorough", "superficial", "reluctant", "temporary", "careless"], 0,
    "Two years of living among them aims at a deep understanding: thorough. 'superficial' contradicts the effort.")
add(V, "Despite repeated promises, the government has ---- to address the housing shortage in the capital.",
    ["failed", "afforded", "deserved", "volunteered", "amounted"], 0,
    "'Despite promises' signals a disappointing result: has failed to address. 'amounted' takes 'to + noun'; the others do not fit the contrast.")
add(V, "The museum's collection ---- more than ten thousand artefacts from the Bronze Age to the present day.",
    ["comprises", "consists", "belongs", "derives", "results"], 0,
    "'comprise' takes a direct object (= include). 'consists' would need 'of', 'belongs to', 'derives from' and 'results in' change the meaning.")
add(V, "Public opinion polls can be ---- if the sample does not represent the whole population.",
    ["misleading", "compulsory", "generous", "ambitious", "punctual"], 0,
    "A sample that does not represent the population gives a false picture: misleading.")
add(V, "The peace treaty was signed in 1923, ---- ending years of conflict in the region.",
    ["effectively", "hardly", "barely", "scarcely", "seldom"], 0,
    "Signing the treaty in practice ended the conflict: effectively. 'hardly / barely / scarcely / seldom' would deny the ending.")
add(V, "Migration from the countryside to the cities was ---- by the lack of employment opportunities in agriculture.",
    ["triggered", "prevented", "discouraged", "neglected", "postponed"], 0,
    "A lack of farm jobs pushes people to cities: the migration was triggered (caused) by it. 'prevented' and 'discouraged' reverse the cause.")
# ---------------- dil bilgisi
add(G, "By the end of the nineteenth century, most European countries ---- some form of compulsory primary education.",
    ["had introduced", "have introduced", "introduce", "will introduce", "are introducing"], 0,
    "'By the end of + past time' shows an action completed before a past point: past perfect: had introduced.")
add(G, "If the archives ---- earlier, historians would have revised their account of the war long ago.",
    ["had been opened", "were opened", "have been opened", "would be opened", "are opened"], 0,
    "Third conditional (would have revised) needs past perfect in the if-clause; archives are opened by people (passive): had been opened.")
add(G, "The policy is unlikely to succeed unless it ---- by the local communities it is meant to serve.",
    ["is supported", "will be supported", "supported", "has supported", "would support"], 0,
    "After 'unless' the present simple refers to the future; the policy is supported by communities (passive): is supported.")
add(G, "Not only ---- the population of the city doubled, but its economy has also grown rapidly.",
    ["has", "did", "is", "was", "does"], 0,
    "'Not only' at the start causes inversion; the second clause is present perfect (has also grown), so: has the population doubled.")
add(G, "Hardly ---- the election results been announced when protests broke out in the capital.",
    ["had", "have", "did", "were", "was"], 0,
    "'Hardly had + subject + past participle ... when + past simple' describes one past event immediately after another.")
add(G, "The survey, ---- was carried out in twelve countries, revealed striking differences in attitudes towards work.",
    ["which", "that", "who", "what", "whose"], 0,
    "A non-defining relative clause between commas about a thing takes 'which'; 'that' cannot be used after a comma.")
add(G, "It is essential that every citizen ---- access to basic health services.",
    ["have", "having", "to have", "had had", "will have had"], 0,
    "After 'It is essential that' the base form (subjunctive) is used: every citizen have access.")
add(G, "The reforms were designed ---- the bureaucracy more efficient.",
    ["to make", "making", "make", "made", "to making"], 0,
    "'be designed to + infinitive' expresses purpose: were designed to make the bureaucracy more efficient.")
add(G, "The professor suggested ---- the data again before drawing any conclusions.",
    ["analysing", "to analyse", "analysed", "to have analysed", "being analysed"], 0,
    "'suggest' is followed by a gerund (or a that-clause), not by 'to + infinitive': suggested analysing.")
add(G, "The more ---- a society is, the less it tends to rely on traditional forms of authority.",
    ["educated", "educating", "education", "educate", "educationally"], 0,
    "'The more + adjective + subject + be': an adjective describing the society is needed: educated.")
# ---------------- bağlaç
add(C, "---- the country has abundant natural resources, a large part of its population still lives in poverty.",
    ["Although", "Because", "Unless", "Once", "So that"], 0,
    "Rich resources and widespread poverty are in contrast: Although.")
add(C, "The project was abandoned ---- a lack of funding.",
    ["due to", "in spite of", "so as to", "whereas", "unless"], 0,
    "A noun phrase giving the reason: due to a lack of funding. 'whereas' and 'unless' need a clause; 'so as to' needs a verb.")
add(C, "Many villagers moved to the city; ----, the village school was closed for lack of pupils.",
    ["consequently", "nevertheless", "otherwise", "on the contrary", "likewise"], 0,
    "The school closed as a result of people leaving: consequently.")
add(C, "Some scholars see the reforms as a success, ---- others regard them as a missed opportunity.",
    ["whereas", "so that", "because", "as long as", "provided that"], 0,
    "Two opposing views are compared: whereas.")
add(C, "The ancient road network was so well built ---- parts of it are still in use today.",
    ["that", "as", "than", "which", "so"], 0,
    "'so + adjective / adverb + that' expresses result: so well built that parts are still in use.")
add(C, "---- having lived abroad for twenty years, the writer continued to publish only in his native language.",
    ["Despite", "Because of", "Thanks to", "In case of", "As a result of"], 0,
    "Living abroad and still writing only in the native language are in contrast: Despite + gerund.")
add(C, "Voter turnout was low, ---- in the rural districts, where polling stations were far apart.",
    ["particularly", "otherwise", "instead", "thus", "meanwhile"], 0,
    "The rural districts are singled out as the clearest case of low turnout: particularly.")
add(C, "The committee will approve the proposal ---- the budget is reduced by ten per cent.",
    ["provided that", "even though", "as though", "whereas", "no sooner"], 0,
    "Approval depends on a condition: provided that (= only if).")
# ---------------- cümle tamamlama
add(S, "Although the industrial revolution brought great wealth to some, ----.",
    ["it also created harsh working conditions for many factory workers", "it was supported by the growth of trade and banking",
     "new machines increased production in many sectors", "the wealthy invested their money in new factories",
     "it began in Britain in the late eighteenth century"], 0,
    "'Although ... wealth to some' needs a contrasting result for others: harsh conditions for many workers.")
add(S, "Unless governments invest in renewable energy, ----.",
    ["carbon emissions will continue to rise", "solar power has become cheaper in recent years",
     "many countries signed the climate agreement", "wind farms were built along the coast", "oil prices fell sharply last year"], 0,
    "'Unless + present' (a condition about the future) needs a future result: will continue to rise.")
add(S, "----, historians have to rely on archaeological evidence.",
    ["Since no written records survive from that period", "As soon as the documents were translated",
     "Even though the archives are open to the public", "While many letters from the period have been preserved",
     "So that the excavations can be completed on time"], 0,
    "Historians must use archaeology because there are no written sources: Since no written records survive.")
add(S, "The city council decided to build a new library so that ----.",
    ["residents would have better access to books and digital resources", "the old library had been closed for years",
     "many people prefer reading online nowadays", "the construction was completed ahead of schedule",
     "it was criticised for its high cost"], 0,
    "'so that' introduces the purpose of the decision: residents would have better access.")
add(S, "If more young people took part in elections, ----.",
    ["politicians might pay more attention to their concerns", "turnout among young voters has been falling",
     "the voting age was lowered to sixteen", "many of them had registered online", "the results will be announced tomorrow"], 0,
    "Second conditional (If + past simple) needs 'would / might + base form' in the main clause: might pay more attention.")
add(S, "While the population of the capital has grown rapidly, ----.",
    ["many small towns in the region have been losing residents", "it has also grown in the capital",
     "because housing prices have risen", "the city was founded in the twelfth century", "so that public transport could be improved"], 0,
    "'While' here contrasts two trends: the capital grows, small towns lose residents. C and E are not main clauses.")
# ---------------- çeviri
add(T, "The rapid growth of social media has fundamentally changed the way people obtain news.",
    ["Sosyal medyanın hızlı büyümesi, insanların haber edinme biçimini temelden değiştirmiştir.",
     "İnsanların haber edinme biçimi, sosyal medyanın hızlı büyümesine temel oluşturmuştur.",
     "Sosyal medya hızla büyüdükçe insanlar haberleri daha çok sosyal medyadan edinmeye başlamıştır.",
     "Sosyal medyanın hızlı büyümesi, insanların haberlere olan ilgisini temelden azaltmıştır.",
     "İnsanların haber edinme biçimleri değişmeseydi sosyal medya bu kadar hızlı büyümezdi."], 0,
    "Subject 'the rapid growth of social media', verb 'has fundamentally changed', object 'the way people obtain news': A keeps all three.")
add(T, "Many historians argue that the economic crisis was the main cause of the political instability.",
    ["Birçok tarihçi, siyasi istikrarsızlığın temel nedeninin ekonomik kriz olduğunu ileri sürmektedir.",
     "Birçok tarihçiye göre ekonomik kriz, siyasi istikrarsızlığın sonuçlarından biridir.",
     "Tarihçilerin çoğu, ekonomik krizin siyasi istikrarsızlıktan kaynaklandığını düşünmektedir.",
     "Bazı tarihçiler, ekonomik krizin siyasi istikrarsızlıkla bir ilgisi olmadığını savunmaktadır.",
     "Birçok tarihçi, ekonomik krizin siyasi istikrarsızlığı artırıp artırmadığını tartışmaktadır."], 0,
    "The crisis is the cause and instability the result; 'argue' = ileri sürmek. B and C reverse cause and result.")
add(T, "Eğitime yapılan yatırım, uzun vadede ekonomik büyümenin en önemli itici güçlerinden biridir.",
    ["Investment in education is one of the most important drivers of economic growth in the long term.",
     "Economic growth in the long term is the most important reason for investing in education.",
     "In the long term, investment in education may slow down economic growth.",
     "Investing in education is the only way to achieve economic growth in the short term.",
     "Education is important, but economic growth depends mainly on investment."], 0,
    "'en önemli itici güçlerinden biri' = one of the most important drivers; 'uzun vadede' = in the long term: A.")
add(T, "Kentlerdeki nüfus artışı, konut fiyatlarının hızla yükselmesine yol açmıştır.",
    ["Population growth in cities has led to a rapid rise in housing prices.",
     "The rapid rise in housing prices has caused population growth in cities.",
     "Housing prices in cities have risen despite a fall in population.",
     "Population growth in cities may lead to a rise in housing prices in the future.",
     "As housing prices rose rapidly, people began to move out of cities."], 0,
    "Cause (population growth in cities) and result (a rapid rise in housing prices) with 'yol açmıştır' = has led to: A.")
