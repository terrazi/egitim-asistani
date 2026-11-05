/// Sözel mantık çözücü: model soruyu kısa bir koşul diline çevirir, bütün
/// yerleşimleri program dener (sayısal sorularda hesabı programın yapması
/// gibi). Küçük modeller koşulları yazmakta, olasılıkları akılda tutup
/// denemekten çok daha başarılıdır.
///
/// Biçim:
///   KİŞİLER: Ahmet, Bora, Cansu
///   DEĞERLER: 1-3            (sıra/kat/gün) ya da: elma, armut, kiraz
///   KOŞUL: Ahmet = Cansu - 1
///   KOŞUL: Bora != 1
///   KOŞUL: Ayşe = kiraz veya Ayşe = üzüm
///   SORU: Cansu              (Cansu'nun değeri) | SORU: 2 (2'deki kişi) | SORU: SEÇENEKLER
///   A: Bora = 3              (SORU: SEÇENEKLER ise her seçenek bir koşul)
library;

import '../core/turkish_text.dart';
import 'math_expr.dart';
import 'question_parser.dart';

class LogicPuzzle {
  LogicPuzzle(this.people, this.values, this.categorical, this.constraints, this.query, this.optionStatements);

  final List<String> people;

  /// Sayısal değerler (1..n) ya da kategoriler (sıra numarasıyla).
  final List<String> values;
  final bool categorical;
  final List<String> constraints;
  final String query;
  final Map<String, String> optionStatements;

  /// Modelin çıktısını okur; biçim bozuksa null.
  static LogicPuzzle? parse(String out) {
    String? line(String key) => RegExp('^$key:\\s*(.+)\$', multiLine: true).firstMatch(out)?.group(1)?.trim();
    final kis = line('KİŞİLER');
    final deg = line('DEĞERLER');
    final soru = line('SORU');
    if (kis == null || deg == null || soru == null) return null;
    final people = [for (final p in kis.split(',')) if (p.trim().isNotEmpty) p.trim()];
    if (people.length < 2 || people.length > 7) return null;
    List<String> values;
    var categorical = false;
    final range = RegExp(r'^(\d+)\s*[-–]\s*(\d+)$').firstMatch(deg);
    if (range != null) {
      final a = int.parse(range.group(1)!), b = int.parse(range.group(2)!);
      if (b < a || b - a > 9) return null;
      values = [for (var i = a; i <= b; i++) '$i'];
    } else {
      values = [for (final v in deg.split(',')) if (v.trim().isNotEmpty) v.trim()];
      categorical = values.any((v) => int.tryParse(v) == null);
    }
    if (values.length < people.length) return null;
    final constraints = [
      for (final m in RegExp(r'^KOŞUL:\s*(.+)$', multiLine: true).allMatches(out)) m.group(1)!.trim(),
    ];
    final options = <String, String>{
      for (final m in RegExp(r'^([A-E]):\s*(.+)$', multiLine: true).allMatches(out)) m.group(1)!: m.group(2)!.trim(),
    };
    return LogicPuzzle(people, values, categorical, constraints, soru, options);
  }

  /// Koşulları sağlayan bütün yerleşimler (kişi → değer sırası); en fazla 7 kişi.
  List<Map<String, int>>? solutions() {
    // Çok büyük aramayı reddet (telefonda saniyeler içinde bitmeli).
    var count = 1;
    for (var i = 0; i < people.length; i++) {
      count *= values.length - i;
    }
    if (count > 6000) return null;
    final checks = <bool Function(Map<String, int>)>[];
    for (final c in constraints) {
      final f = _compile(c);
      if (f == null) return null; // okunamayan koşul: sonuç güvenilmez
      checks.add(f);
    }
    final out = <Map<String, int>>[];
    void place(int i, Map<String, int> cur, Set<int> used) {
      if (i == people.length) {
        if (checks.every((f) => f(cur))) out.add(Map.of(cur));
        return;
      }
      for (var v = 0; v < values.length; v++) {
        if (used.contains(v)) continue;
        cur[people[i]] = v;
        used.add(v);
        place(i + 1, cur, used);
        used.remove(v);
        cur.remove(people[i]);
      }
    }

    place(0, {}, {});
    return out;
  }

  /// Değer olarak yazılan sayı (sıra) ya da kategori adının sırası.
  double _valueOf(int index) => categorical ? index.toDouble() : double.parse(values[index]);

  String _fold(String s) => trFold(s).replaceAll(RegExp(r"['’]\w*"), '').trim();

  /// "A = B - 1", "A != 3", "|A - B| = 1", "Ayşe = kiraz veya Ayşe = üzüm", "A > B ve B > C",
  /// "A = 1 ise B = 3" (A ⇒ B: ¬A ∨ B), "A = 1 ancak ve ancak B = 3" (iki yönlü).
  bool Function(Map<String, int>)? _compile(String statement) {
    final iff = RegExp(r'\s*(?:<=>|⇔)\s*|\s+ancak ve ancak\s+', caseSensitive: false).firstMatch(statement);
    if (iff != null) {
      final l = _compile(statement.substring(0, iff.start)), r = _compile(statement.substring(iff.end));
      if (l == null || r == null) return null;
      return (m) => l(m) == r(m);
    }
    final imp = RegExp(r'\s*(?:=>|⇒)\s*|\s+ise\s+', caseSensitive: false).firstMatch(statement);
    if (imp != null) {
      final l = _compile(statement.substring(0, imp.start)), r = _compile(statement.substring(imp.end));
      if (l == null || r == null) return null;
      return (m) => !l(m) || r(m);
    }
    final ors = statement.split(RegExp(r'\s+(?:veya|ya da|or)\s+', caseSensitive: false));
    final compiledOr = <List<bool Function(Map<String, int>)>>[];
    for (final o in ors) {
      final ands = <bool Function(Map<String, int>)>[];
      for (final a in o.split(RegExp(r'\s+(?:ve|and)\s+', caseSensitive: false))) {
        final f = _atom(a.trim());
        if (f == null) return null;
        ands.add(f);
      }
      compiledOr.add(ands);
    }
    return (m) => compiledOr.any((ands) => ands.every((f) => f(m)));
  }

  static final RegExp _cmp = RegExp(r'(!=|≠|<=|>=|=|<|>)');

  bool Function(Map<String, int>)? _atom(String s) {
    var text = s.replaceAll('≠', '!=');
    final not = RegExp(r'^(?:değil|not)\s+', caseSensitive: false).hasMatch(text);
    if (not) text = text.replaceFirst(RegExp(r'^\S+\s+'), '');
    final m = _cmp.firstMatch(text);
    if (m == null) return null;
    final op = m.group(1)!;
    final lhs = _term(text.substring(0, m.start));
    final rhs = _term(text.substring(m.end));
    if (lhs == null || rhs == null) return null;
    bool f(Map<String, int> a) {
      final l = lhs(a), r = rhs(a);
      if (l == null || r == null) return false;
      final res = switch (op) {
        '!=' => (l - r).abs() > 1e-9,
        '<=' => l <= r + 1e-9,
        '>=' => l >= r - 1e-9,
        '<' => l < r - 1e-9,
        '>' => l > r + 1e-9,
        _ => (l - r).abs() <= 1e-9,
      };
      return not ? !res : res;
    }

    return f;
  }

  /// Bir taraf: kişi adları ve kategori adları yerleştirilip hesaplanır.
  double? Function(Map<String, int>)? _term(String side) {
    final t = side.trim();
    if (t.isEmpty) return null;
    // Adları sırayla yer tutuculara çevir (uzun ad önce).
    final names = <String, ({bool person, int index})>{};
    for (var i = 0; i < people.length; i++) {
      names[_fold(people[i])] = (person: true, index: i);
    }
    if (categorical) {
      for (var i = 0; i < values.length; i++) {
        names.putIfAbsent(_fold(values[i]), () => (person: false, index: i));
      }
    }
    // İşlem işaretleri korunur; yalnızca harf dizileri (adlar) katlanıp aranır.
    final tokens = <({bool person, int index})>[];
    var unknown = false;
    final expr = t.replaceAllMapped(RegExp(r"[\p{L}][\p{L}'’]*", unicode: true), (m) {
      final key = _fold(m.group(0)!);
      final hit = names[key];
      if (hit == null) {
        unknown = true;
        return ' ';
      }
      tokens.add(hit);
      return ' (@${tokens.length - 1}) ';
    });
    if (unknown) return null; // tanınmayan ad
    return (assign) {
      final e = expr.replaceAllMapped(RegExp(r'@(\d+)'), (mm) {
        final tok = tokens[int.parse(mm.group(1)!)];
        if (tok.person) {
          final v = assign[people[tok.index]];
          return v == null ? 'nan' : _valueOf(v).toString();
        }
        return tok.index.toDouble().toString();
      });
      if (e.contains('nan')) return null;
      final fn = Equation.expression(e.trim());
      final v = fn?.call(0);
      return v == null || !v.isFinite ? null : v;
    };
  }

  /// Sorunun cevabı olan seçenek harfi (kesin değilse ve "belirlenemez"
  /// seçeneği varsa o); hesaplanamazsa null. [why] açıklamayı doldurur.
  String? answer(ParsedQuestion q, {StringBuffer? why}) {
    final sols = solutions();
    if (sols == null || sols.isEmpty) return null;
    String show(Map<String, int> s) {
      final order = s.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
      return order.map((e) => '${values[e.value]}: ${e.key}').join(', ');
    }

    why?.write(sols.length == 1
        ? 'Bütün yerleşimler denendi; koşulları sağlayan tek yerleşim: ${show(sols.first)}.'
        : 'Bütün yerleşimler denendi; koşulları sağlayan ${sols.length} yerleşim var (ör. ${show(sols.first)}).');
    final undetermined = q.options.where((o) => RegExp(r'belirlenemez|kesin olarak bilinemez').hasMatch(trFold(o.text))).firstOrNull;
    final asked = _fold(query);
    // SORU: SEÇENEKLER → her seçenek bir koşul.
    if (asked.startsWith('secenek') && optionStatements.isNotEmpty) {
      final f = trFold(q.stem);
      final mode = RegExp(r'kesinlikle yanlis|olamaz').hasMatch(f)
          ? 'none'
          : RegExp(r'yanlis olabilir|dogru olmayabilir|kesin degildir|kesin olarak dogru degildir').hasMatch(f)
              ? 'notall'
              : RegExp(r'olabilir').hasMatch(f)
                  ? 'some'
                  : 'all';
      final ok = <String>[];
      for (final e in optionStatements.entries) {
        final c = _compile(e.value);
        if (c == null) return null;
        final n = sols.where(c).length;
        final good = switch (mode) {
          'none' => n == 0,
          'some' => n > 0,
          'notall' => n < sols.length,
          _ => n == sols.length,
        };
        if (good) ok.add(e.key);
      }
      return ok.length == 1 ? ok.first : null;
    }
    // SORU: kişi adı → o kişinin değeri
    final pi = people.indexWhere((p) => _fold(p) == asked);
    if (pi >= 0) {
      final vals = sols.map((s) => s[people[pi]]!).toSet();
      if (vals.length != 1) return undetermined?.letter;
      final v = values[vals.first];
      return _optionFor(q, v);
    }
    // SORU: değer → o değerdeki kişi
    final vi = values.indexWhere((v) => _fold(v) == asked);
    if (vi >= 0) {
      final who = sols.map((s) => s.entries.where((e) => e.value == vi).map((e) => e.key).firstOrNull).toSet();
      if (who.length != 1 || who.first == null) return undetermined?.letter;
      return _optionFor(q, who.first!);
    }
    return null;
  }

  String? _optionFor(ParsedQuestion q, String text) {
    final t = _fold(text);
    final hits = [
      for (final o in q.options)
        if (_fold(o.text) == t || RegExp('(^|[^a-z0-9])${RegExp.escape(t)}([^a-z0-9]|\$)').hasMatch(_fold(o.text))) o.letter,
    ];
    return hits.length == 1 ? hits.first : null;
  }
}
