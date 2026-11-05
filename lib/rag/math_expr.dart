/// Küçük denklem ayrıştırıcı: yapay zeka sayısal soruyu "x + 6 = 3*(x/4 + 6)"
/// gibi tek bilinmeyenli bir denkleme çevirir; hesabı kod yapar. Küçük dil
/// modelleri denklem kurmakta, hesaplamaktan çok daha başarılıdır.
library;

import 'dart:math' as math;

typedef _Fn = double Function(double x);

/// İki taraflı denklem.
class Equation {
  Equation._(this._lhs, this._rhs, this.text);

  final _Fn _lhs, _rhs;

  /// Ayrıştırılan (sadeleştirilmiş) yazım.
  final String text;

  /// "x + 6 = 3(x/4 + 6)", "0,4x + 6 = 0,5·(x + 6)", "x = 800 × 0,75 × 1,1".
  /// Ayrıştırılamazsa null.
  static Equation? parse(String input) {
    final parts = _normalize(input).split('=');
    if (parts.length != 2 || parts[0].trim().isEmpty || parts[1].trim().isEmpty) return null;
    try {
      final l = _Parser(parts[0]).parseAll();
      final r = _Parser(parts[1]).parseAll();
      return Equation._(l, r, '${parts[0].trim()} = ${parts[1].trim()}');
    } on FormatException {
      return null;
    }
  }

  /// Tek bir ifade ("x + 4", "C(5,2)/C(9,2)"); ayrıştırılamazsa null.
  static double Function(double x)? expression(String input) {
    var t = input.trim();
    final eq = t.indexOf('=');
    if (eq >= 0) t = t.substring(eq + 1); // "x = ..." yazıldıysa sağ taraf
    t = _normalize(t);
    if (t.trim().isEmpty) return null;
    try {
      return _Parser(t).parseAll();
    } on FormatException {
      return null;
    }
  }

  /// [x] denklemi sağlıyor mu (yuvarlama payıyla)?
  bool satisfiedBy(double x) {
    final l = _lhs(x), r = _rhs(x);
    if (!l.isFinite || !r.isFinite) return false;
    return (l - r).abs() <= 1e-6 * (1 + l.abs() + r.abs());
  }

  double _f(double x) => _lhs(x) - _rhs(x);

  /// Denklemin kökü: doğrusal ise kesin, değilse sayısal arama (bulunamazsa null).
  double? solve() {
    final f0 = _f(0), f1 = _f(1), f2 = _f(2);
    if (f0.isFinite && f1.isFinite && f2.isFinite) {
      final slope = f1 - f0;
      // Doğrusal: üç noktada eğim aynı.
      if (slope.abs() > 1e-12 && ((f2 - f1) - slope).abs() <= 1e-9 * (1 + slope.abs())) {
        final x = -f0 / slope;
        if (satisfiedBy(x)) return x;
      }
    }
    // Doğrusal değil (ör. 1/12 + 1/6 = 1/x): işaret değişimini tara, ikiye bölerek daralt.
    const points = <double>[0.001, 0.01, 0.1, 0.5, 1, 2, 3, 5, 8, 10, 15, 20, 30, 50, 75, 100, 200, 500, 1000, 5000, 1e4, 1e5, 1e6];
    // Önce pozitif kökler aranır (uzunluk, sayı, süre çoğunlukla pozitiftir), sonra negatifler.
    final pairs = [
      for (var i = 0; i + 1 < points.length; i++) (points[i], points[i + 1]),
      for (var i = 0; i + 1 < points.length; i++) (-points[i + 1], -points[i]),
      (-points.first, points.first),
    ];
    for (final (lo, hi) in pairs) {
      var a = lo, b = hi;
      var fa = _f(a), fb = _f(b);
      if (!fa.isFinite || !fb.isFinite) continue;
      if (fa == 0) return a;
      if (fa.sign == fb.sign) continue;
      for (var k = 0; k < 200; k++) {
        final m = (a + b) / 2;
        final fm = _f(m);
        if (!fm.isFinite) break;
        if (fa.sign == fm.sign) {
          a = m;
          fa = fm;
        } else {
          b = m;
        }
      }
      final x = (a + b) / 2;
      if (satisfiedBy(x)) return x;
    }
    return null;
  }

  static String _normalize(String s) {
    var t = s
        .replaceAll('−', '-')
        .replaceAll('–', '-')
        .replaceAll('×', '*')
        .replaceAll('·', '*')
        .replaceAll('⋅', '*')
        .replaceAll('÷', '/')
        .replaceAll('X', 'x');
    // İşlev bağımsız değişkenleri: "C(5,2)", "ebob(12, 18)" → noktalı virgül (ondalık virgülle karışmasın)
    t = t.replaceAllMapped(RegExp(r'([A-Za-zçğıöşüÇĞİÖŞÜ]+)\(\s*([^(),]+?)\s*,\s*([^(),]+?)\s*\)'), (m) => '${m[1]}(${m[2]};${m[3]})');
    // Ondalık virgül: "0,75" → "0.75"
    t = t.replaceAllMapped(RegExp(r'(\d),(\d)'), (m) => '${m[1]}.${m[2]}');
    t = t.replaceAll('π', 'pi').replaceAll('√', 'sqrt');
    // "sqrt3" → "sqrt(3)"
    t = t.replaceAllMapped(RegExp(r'sqrt(\d+(?:\.\d+)?|x)'), (m) => 'sqrt(${m[1]})');
    return t;
  }
}

class _Parser {
  _Parser(String s) : _s = s.replaceAll(' ', '');
  final String _s;
  int _i = 0;

  _Fn parseAll() {
    final e = _expr();
    if (_i != _s.length) throw const FormatException('fazla karakter');
    return e;
  }

  String? get _c => _i < _s.length ? _s[_i] : null;

  // expr := term (('+'|'-') term)*
  _Fn _expr() {
    var left = _term();
    while (_c == '+' || _c == '-') {
      final op = _s[_i++];
      final a = left, b = _term();
      left = op == '+' ? (x) => a(x) + b(x) : (x) => a(x) - b(x);
    }
    return left;
  }

  // term := power (('*'|'/'|örtük çarpma) power)*
  _Fn _term() {
    var left = _unary();
    while (true) {
      final c = _c;
      if (c == '*' || c == '/') {
        _i++;
        final a = left, b = _unary();
        left = c == '*' ? (x) => a(x) * b(x) : (x) => a(x) / b(x);
      } else if (c != null && (c == '(' || c == 'x' || _digit(c) || _letter(c))) {
        // "3x", "3(x+1)", "(x+1)(x-1)", "x(x+2)"
        final a = left, b = _power();
        left = (x) => a(x) * b(x);
      } else {
        return left;
      }
    }
  }

  _Fn _unary() {
    if (_c == '-') {
      _i++;
      final a = _unary();
      return (x) => -a(x);
    }
    if (_c == '+') {
      _i++;
      return _unary();
    }
    return _power();
  }

  // power := atom ('^' unary)?  ve yüzde: "40%" → 0,4
  _Fn _power() {
    var base = _atom();
    while (_c == '%' || _c == '!') {
      final op = _s[_i++];
      final a = base;
      base = op == '%' ? (x) => a(x) / 100 : (x) => _factorial(a(x));
    }
    if (_c == '^') {
      _i++;
      final a = base, e = _unary();
      return (x) => math.pow(a(x), e(x)).toDouble();
    }
    return base;
  }

  _Fn _atom() {
    final c = _c;
    if (c == null) throw const FormatException('eksik');
    if (c == '(') {
      _i++;
      final e = _expr();
      if (_c != ')') throw const FormatException('parantez');
      _i++;
      return e;
    }
    if (c == '|') {
      _i++;
      final e = _expr();
      if (_c != '|') throw const FormatException('mutlak değer');
      _i++;
      return (x) => e(x).abs();
    }
    if (_letter(c)) {
      final start = _i;
      while (_c != null && _letter(_c!)) {
        _i++;
      }
      final name = _s.substring(start, _i).toLowerCase();
      if (name == 'x') return (x) => x;
      if (name == 'pi') return (_) => math.pi;
      if (_c != '(') throw FormatException('bilinmeyen ad: $name');
      _i++;
      final args = <_Fn>[_expr()];
      while (_c == ';' || _c == ',') {
        _i++;
        args.add(_expr());
      }
      if (_c != ')') throw const FormatException('parantez');
      _i++;
      return _function(name, args);
    }
    if (_digit(c) || c == '.') {
      final start = _i;
      while (_c != null && (_digit(_c!) || _c == '.')) {
        _i++;
      }
      final v = double.tryParse(_s.substring(start, _i));
      if (v == null) throw const FormatException('sayı');
      return (_) => v;
    }
    throw FormatException('beklenmeyen: $c');
  }

  static bool _digit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;
  static bool _letter(String c) => RegExp('[A-Za-zçğıöşüÇĞİÖŞÜ]').hasMatch(c);

  static double _factorial(double n) {
    if (n < 0 || n > 170 || n != n.roundToDouble()) return double.nan;
    var r = 1.0;
    for (var i = 2; i <= n; i++) {
      r *= i;
    }
    return r;
  }

  static double _comb(double n, double k) {
    if (k < 0 || k > n || n != n.roundToDouble() || k != k.roundToDouble()) return k > n ? 0 : double.nan;
    var r = 1.0;
    for (var i = 0; i < k; i++) {
      r = r * (n - i) / (i + 1);
    }
    return r.roundToDouble();
  }

  static double _gcd(double a, double b) {
    var x = a.abs().round(), y = b.abs().round();
    while (y != 0) {
      final t = x % y;
      x = y;
      y = t;
    }
    return x.toDouble();
  }

  /// C(n,k), P(n,k), sqrt / kok, abs, ebob / gcd, ekok / lcm, mod.
  static _Fn _function(String name, List<_Fn> a) {
    _Fn one(double Function(double v) f) {
      if (a.length != 1) throw FormatException('$name tek değer alır');
      final g = a[0];
      return (x) => f(g(x));
    }

    _Fn two(double Function(double p, double q) f) {
      if (a.length != 2) throw FormatException('$name iki değer alır');
      final g = a[0], h = a[1];
      return (x) => f(g(x), h(x));
    }

    return switch (name) {
      'c' || 'kombinasyon' => two(_comb),
      'p' || 'permutasyon' || 'permütasyon' => two((n, k) => _comb(n, k) * _factorial(k)),
      'sqrt' || 'kok' || 'kök' => one((v) => v < 0 ? double.nan : math.sqrt(v)),
      'abs' => one((v) => v.abs()),
      // Açılar derece cinsinden (sınavlardaki gibi).
      'sin' => one((v) => math.sin(v * math.pi / 180)),
      'cos' => one((v) => math.cos(v * math.pi / 180)),
      'tan' => one((v) => (v % 180 - 90).abs() < 1e-9 ? double.nan : math.tan(v * math.pi / 180)),
      'ebob' || 'gcd' => two(_gcd),
      'ekok' || 'lcm' => two((p, q) => p == 0 || q == 0 ? 0 : (p * q).abs() / _gcd(p, q)),
      'mod' => two((p, q) => q == 0 ? double.nan : p - q * (p / q).floorToDouble()),
      _ => throw FormatException('bilinmeyen işlev: $name'),
    };
  }
}
