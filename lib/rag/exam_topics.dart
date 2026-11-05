/// Konu anlatımları: sorunun alt konusu (ör. koşul cümleleri, devrik yapı,
/// ilgi zamirleri) bulunur ve modele o konunun kısa anlatımı verilir — bir
/// öğrencinin soruyu çözmeden önce konu özetine bakması gibi.
library;

import '../core/turkish_text.dart';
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
- "Kesinlikle doğru" = her olası yerleşimde doğru; "olabilir" = en az bir yerleşimde doğru; "kesinlikle yanlış" = hiçbir yerleşimde doğru değil; "kesin değildir / yanlış olabilir" = en az bir yerleşimde yanlış.
- Sıra formülleri (p = sıra numarası): hemen önünde p(B) = p(A) + 1; yan yana |p(A) − p(B)| = 1; yan yana değil |p(A) − p(B)| ≥ 2; aralarında tam k kişi |p(A) − p(B)| = k + 1; en az k kişi ≥ k + 1.
- "A ise B" (A ⇒ B): A olursa B kesin olur; B olmazsa A da olmaz (karşıt-ters). Ama B oldu diye A olmuş sayılmaz. "A ancak B ise olur" da A ⇒ B demektir; "ancak ve ancak" iki yönlüdür.
- Değilleme: "ikisi birlikte değil" = en az biri değil; "ikisi de değil" = her biri değil. "Her A B'dir"in değili "en az bir A B değildir"; "ya A ya B" tam biri demektir (soruda belirtilmişse).
- Hiçbir yerleşim bütün koşulları sağlamıyorsa koşullar çelişkilidir; tek bir olası yerleşimi kesin sonuç sanma.''');

// ------------------------------------------------------------ ALES sayısal formülleri

const _fNumbers = Topic('f-sayilar', 'Sayılar', '''
FORMÜLLER (sayılar):
- 1'den n'ye kadar sayıların toplamı n(n+1)/2; ilk n çift sayının toplamı n(n+1); ilk n tek sayının toplamı n^2.
- Ardışık sayılarda terim sayısı = (son − ilk)/artış + 1; toplam = (ilk + son)*terim sayısı/2.
- Bölünebilme: 2 (son basamak çift), 3 (rakamlar toplamı 3'ün katı), 4 (son iki basamak 4'ün katı), 5 (son basamak 0 ya da 5), 6 (2 ve 3), 8 (son üç basamak), 9 (rakamlar toplamı 9'un katı), 10 (son basamak 0), 11 (sağdan + − + − toplamı 11'in katı).
- a*b = ebob(a,b)*ekok(a,b). Asal çarpanlar n = 2^a*3^b*5^c ise pozitif bölen sayısı (a+1)(b+1)(c+1).
- Basamak: ab = 10a + b, abc = 100a + 10b + c; ab + ba = 11(a + b), ab − ba = 9(a − b).
- Bölünen = bölen*bölüm + kalan (kalan < bölen). Kalanlar toplanır ve çarpılır: (a + b) mod n = (a mod n + b mod n) mod n; bölmede bu kural geçmez.
- Kareler toplamı 1^2 + ... + n^2 = n(n+1)(2n+1)/6; küpler toplamı 1^3 + ... + n^3 = (n(n+1)/2)^2.
- Aritmetik dizi: a_n = a_1 + (n − 1)d, toplam n(a_1 + a_n)/2. Geometrik dizi: a_n = a_1*r^(n−1), toplam a_1(1 − r^n)/(1 − r) (r ≠ 1).''');

const _fPowers = Topic('f-uslu', 'Üslü, köklü sayılar ve mutlak değer', '''
FORMÜLLER (üslü, köklü, mutlak değer):
- a^m*a^n = a^(m+n); a^m/a^n = a^(m−n); (a^m)^n = a^(m*n); a^0 = 1 (a ≠ 0); a^(−n) = 1/a^n; (a*b)^n = a^n*b^n.
- sqrt(a*b) = sqrt(a)*sqrt(b); sqrt(a^2) = |a|; a*sqrt(b) + c*sqrt(b) = (a + c)*sqrt(b); 1/sqrt(a) = sqrt(a)/a.
- |x| = x (x ≥ 0), −x (x < 0); |x − a| = b ise x = a + b ya da x = a − b.
- |x| < a ise −a < x < a; |x| > a ise x < −a ya da x > a; |x| = a (a < 0) çözümsüz.
- Eşitsizlikte iki taraf negatif sayıyla çarpılırsa ya da bölünürse yön değişir.
- Sık hata: sqrt(a + b) ≠ sqrt(a) + sqrt(b); (a + b)^2 ≠ a^2 + b^2.''');

const _fAlgebra = Topic('f-cebir', 'Özdeşlikler ve denklemler', '''
FORMÜLLER (özdeşlik, ikinci derece denklem):
- a^2 − b^2 = (a − b)(a + b); (a ± b)^2 = a^2 ± 2ab + b^2; a^3 ± b^3 = (a ± b)(a^2 ∓ ab + b^2); (a + b)^3 = a^3 + 3a^2*b + 3a*b^2 + b^3.
- a*x^2 + b*x + c = 0: Δ = b^2 − 4ac; kökler (−b ± sqrt(Δ))/(2a). Δ > 0 iki kök, Δ = 0 tek (çift) kök, Δ < 0 reel kök yok.
- Kökler toplamı −b/a, kökler çarpımı c/a (kökleri bulmadan sorulursa doğrudan kullan).
- İki bilinmeyenli sistemde bir denklemden bir bilinmeyeni çekip ötekine koy; payda ve kök içi için tanım koşullarını denetle.''');

const _fGeneral = Topic('f-genel', 'Oran, ortalama, kümeler', '''
FORMÜLLER (oran, ortalama, kümeler):
- Doğru orantı: a/b = k (biri artınca öteki artar). Ters orantı: a*b = k (işçi sayısı ile süre gibi).
- a:b:c = 2:3:5 ise a = 2k, b = 3k, c = 5k.
- Aritmetik ortalama = toplam / adet; toplam = ortalama*adet. Geometrik ortalama sqrt(a*b).
- Kümeler: s(A∪B) = s(A) + s(B) − s(A∩B); s(A∪B∪C) = s(A) + s(B) + s(C) − s(A∩B) − s(A∩C) − s(B∩C) + s(A∩B∩C). n elemanlı kümenin alt küme sayısı 2^n.
- Yaş: iki kişinin yaş farkı hiç değişmez; t yıl sonra herkes t yaş büyür, n kişinin yaş toplamı n*t artar.
- Kesir problemi: bir şeyin a/b'si; "kalanın" kesri, kalan miktar üzerinden alınır.
- Paylaştırma: T, a:b oranında bölünürse paylar T*a/(a + b) ve T*b/(a + b). a/b = m/n ve b/c = p/q ise a/c = (m/n)*(p/q).
- Medyan: sıralı listenin ortası (çift sayıda ise ortadaki ikisinin ortalaması); açıklık = en büyük − en küçük; ağırlıklı ortalama = Σ(ağırlık*değer)/Σağırlık. Geçmişteki yaş negatif olamaz.''');

const _fRates = Topic('f-hiz', 'Hız, işçi, havuz', '''
FORMÜLLER (hız, işçi, havuz):
- Yol = hız*zaman. Karşılaşma: zaman = aradaki yol/(v1 + v2). Yetişme: zaman = aradaki fark/(v2 − v1).
- Ortalama hız = toplam yol / toplam zaman (gidiş-dönüşte eşit yol için 2*v1*v2/(v1 + v2); hızların ortalaması değil).
- Akıntı: akıntı yönünde v + a, akıntıya karşı v − a. Tren köprüyü geçerken yol = köprü + tren boyu.
- İş: a günde biten işte günlük iş 1/a; birlikte 1/a + 1/b = 1/t; boşaltan musluk −1/c. n işçi t günde bitiriyorsa toplam iş n*t işçi-gün.
- İki işçinin birlikte süresi a*b/(a + b). Verim %r artarsa süre = eski süre/(1 + r/100).
- Birim: km/sa → m/sn için ×1000/3600 (72 km/sa = 20 m/sn). Dakikayı saate çevirmek için /60.
- Saat: akrep ile yelkovan arasındaki açı |30*saat − 5,5*dakika|.''');

const _fPercent = Topic('f-yuzde', 'Yüzde, kâr-zarar, faiz, karışım', '''
FORMÜLLER (yüzde, kâr-zarar, faiz, karışım):
- A'nın %p'si = A*p/100. "A, B'nin yüzde kaçı?" = A/B*100. Yüzde değişim = (yeni − eski)/eski*100.
- %p artış ×(1 + p/100), %p indirim ×(1 − p/100); art arda değişimler çarpılır.
- Satış = maliyet*(1 + kâr%/100); zarar: maliyet*(1 − zarar%/100). Kâr ve zarar yüzdesi maliyet üzerinden.
- Basit faiz = anapara*oran*süre/100 (süre yıl; ay ise /1200). Bileşik: anapara*(1 + oran/100)^yıl.
- Eski değer: %p artış sonrası yeni ise eski = yeni/(1 + p/100); %p indirim sonrası eski = yeni/(1 − p/100). %20 artış sonra %20 indirim = %4 kayıp (1,2*0,8 = 0,96).
- Kâr oranı maliyete göre (kâr/maliyet*100), kâr marjı satışa göre (kâr/satış*100); soruda hangisi istendiğine bak.
- Karışım: madde miktarı = toplam*yüzde/100; yeni yüzde = toplam madde / toplam karışım*100. Su eklemek madde miktarını değiştirmez, buharlaştırmak da.
- İki karışım (düşük L, yüksek H, hedef T): düşük/yüksek miktar oranı = (H − T)/(T − L).''');

const _fCounting = Topic('f-sayma', 'Sayma ve olasılık', '''
FORMÜLLER (sayma ve olasılık):
- n farklı nesnenin sıralanışı n!; n'den r tanesinin sıralanışı P(n,r) = n!/(n − r)!; seçimi C(n,r) = n!/(r!*(n − r)!).
- Tekrarlı harfler: n!/(a!*b!*...). Yuvarlak masa (dairesel): (n − 1)!. Belirli iki kişi yan yana: 2*(n − 1)!.
- Çarpma kuralı: art arda yapılan seçimler çarpılır; ayrık durumlar toplanır. "En az bir" = tümü − hiç olmayan.
- Olasılık = istenen/tüm. P(A veya B) = P(A) + P(B) − P(A ve B). Bağımsız olaylarda P(A ve B) = P(A)*P(B). P(olmaması) = 1 − P(olması).
- İki zar: 36 durum; toplamın 7 olması 6 durum. Madeni para n atış: 2^n durum.
- Koşullu olasılık P(A|B) = P(A ve B)/P(B). k kişi yan yana (blok): (n − k + 1)!*k!. A'nın B'den önce olduğu sıralar n!/2.
- Kafeste yalnız sağa (r adım) ve aşağı (d adım) giden yol sayısı C(r + d, r). Güvercin yuvası: n nesne m kutuya, n > k*m ise bir kutuda en az k + 1 nesne.''');

const _fFunction = Topic('f-fonksiyon', 'Fonksiyon ve işlem', '''
FORMÜLLER (fonksiyon ve tanımlı işlem):
- f(x) verildiyse f(a) için x yerine a yazılır. Bileşke: (f∘g)(x) = f(g(x)); önce içteki hesaplanır.
- Ters fonksiyon: f(x) = a*x + b ise f^(−1)(x) = (x − b)/a; f(a) = b ise f^(−1)(b) = a.
- Tanımlı işlemde ("a ∆ b = ...") harflerin yerine sayılar yazılır; iç içe işlemde parantez önce.
- Değişme özelliği a ∆ b = b ∆ a; birim eleman e: a ∆ e = a; ters eleman a ∆ a' = e.''');

const _fTriangle = Topic('f-ucgen', 'Üçgenler', '''
FORMÜLLER (üçgen):
- İç açılar toplamı 180; bir dış açı, kendisine komşu olmayan iki iç açının toplamı. Büyük açı karşısında büyük kenar.
- Alan = taban*yükseklik/2. Dik üçgen: a^2 + b^2 = c^2 (3-4-5, 5-12-13, 6-8-10, 8-15-17, 7-24-25); alan = dik kenarların çarpımı/2; hipotenüse ait yükseklik = a*b/c.
- 30-60-90 üçgeni kenarları 1 : sqrt(3) : 2; 45-45-90 üçgeni 1 : 1 : sqrt(2).
- Eşkenar üçgen: yükseklik a*sqrt(3)/2, alan a^2*sqrt(3)/4. İkizkenarda tepe açıortayı tabanı ortalar.
- Benzer üçgenlerde kenar oranı k ise alan oranı k^2. Üçgen eşitsizliği: |b − c| < a < b + c.
- Açıortay: A açısının iç açıortayı BC'yi D'de kesiyorsa BD/DC = AB/AC. Heron: alan = sqrt(s(s − a)(s − b)(s − c)), s = (a + b + c)/2.
- Alan = a*b*sin(C)/2; kosinüs teoremi c^2 = a^2 + b^2 − 2ab*cos(C) (açılar derece: sin(30) = 0,5).
- Şekil ölçekli değildir: dik açı, paralellik, eşitlik yalnızca soruda verilmişse ya da kesin çıkıyorsa kullanılır.''');

const _fPolygon = Topic('f-dortgen', 'Dörtgenler ve çokgenler', '''
FORMÜLLER (dörtgen ve çokgen):
- Kare: alan a^2, çevre 4a, köşegen a*sqrt(2). Dikdörtgen: alan a*b, çevre 2(a + b), köşegen sqrt(a^2 + b^2).
- Paralelkenar: alan taban*yükseklik. Eşkenar dörtgen: alan köşegenler çarpımı/2. Yamuk: alan (alt + üst)*yükseklik/2.
- n kenarlı çokgen: iç açılar toplamı (n − 2)*180; düzgün çokgende bir dış açı 360/n; köşegen sayısı n(n − 3)/2.''');

const _fCircle = Topic('f-cember', 'Çember, daire ve katı cisimler', '''
FORMÜLLER (çember, daire, katı cisimler):
- Çember çevresi 2*pi*r; daire alanı pi*r^2. Yay uzunluğu 2*pi*r*α/360; daire dilimi alanı pi*r^2*α/360.
- Çevre açı, gördüğü yayın merkez açısının yarısıdır; çapı gören çevre açı 90. Teğet, değme noktasındaki yarıçapa diktir. Merkezden d uzaklıktaki kirişin yarısı sqrt(r^2 − d^2).
- Küp: hacim a^3, yüzey 6a^2. Dikdörtgenler prizması: hacim a*b*c, yüzey 2(ab + bc + ac).
- Silindir: hacim pi*r^2*h. Koni: pi*r^2*h/3. Küre: hacim 4*pi*r^3/3, yüzey 4*pi*r^2.
- Koordinat: iki nokta arası uzaklık sqrt((x2 − x1)^2 + (y2 − y1)^2); orta nokta ((x1 + x2)/2, (y1 + y2)/2); eğim (y2 − y1)/(x2 − x1); paralel doğrularda eğimler eşit, dik doğrularda m1*m2 = −1.''');

Topic? _mathTopic(ParsedQuestion q, ExamType type) {
  final f = trFold(q.raw);
  switch (type) {
    case ExamType.mathGeometry:
      if (RegExp(r'cember|daire|yay|kure|silindir|koni|kup|prizma|hacim|koordinat|egim|nokta').hasMatch(f)) return _fCircle;
      if (RegExp(r'kare|dikdortgen|paralelkenar|eskenar dortgen|yamuk|cokgen|kosegen|dortgen').hasMatch(f)) return _fPolygon;
      return _fTriangle;
    case ExamType.mathNumber:
      if (RegExp(r'uslu|koklu|karekok|mutlak|esitsizlik|√|\^').hasMatch('$f ${q.raw}')) return _fPowers;
      return _fNumbers;
    case ExamType.mathRates:
      return _fRates;
    case ExamType.mathPercent:
      return _fPercent;
    case ExamType.mathCounting:
      return _fCounting;
    case ExamType.mathOperation:
      return _fFunction;
    case ExamType.math:
      if (RegExp(r'ozdeslik|carpanlar|ikinci derece|diskriminant|kokler (toplami|carpimi)|denkleminin kok').hasMatch(f) ||
          RegExp(r'x\^2|x²|x2 ').hasMatch(q.raw)) {
        return _fAlgebra;
      }
      if (RegExp(r'uslu|koklu|karekok|mutlak|esitsizlik').hasMatch(f) || RegExp(r'√|\^').hasMatch(q.raw)) return _fPowers;
      if (RegExp(r'ardisik|toplami|basamak|rakam|dizi|terim').hasMatch(f)) return _fNumbers;
      return _fGeneral;
    default:
      return null;
  }
}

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
    case ExamType.math ||
          ExamType.mathCounting ||
          ExamType.mathNumber ||
          ExamType.mathOperation ||
          ExamType.mathGeometry ||
          ExamType.mathRates ||
          ExamType.mathPercent:
      return _mathTopic(q, type);
    default:
      return null;
  }
}
