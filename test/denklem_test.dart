import 'package:egitim_asistani/rag/math_expr.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('denklem ayrıştırma ve seçenek denetimi', () {
    final e = Equation.parse('x + 6 = 3*(x/4 + 6)')!;
    expect(e.satisfiedBy(48), isTrue);
    expect(e.satisfiedBy(52), isFalse);
    expect(e.solve(), closeTo(48, 1e-9));
  });

  test('örtük çarpma, ondalık virgül, yüzde, üs ve Unicode işaretler', () {
    expect(Equation.parse('0,4x + 6 = 0,5(x + 6)')!.solve(), closeTo(30, 1e-9));
    expect(Equation.parse('40%*x + 6 = 50%*(x + 6)')!.solve(), closeTo(30, 1e-9));
    expect(Equation.parse('x = 800 × 0,75 × 1,1')!.solve(), closeTo(660, 1e-9));
    expect(Equation.parse('x − 2 = (x − 4)(1)')!.solve(), isNull); // çelişki: kök yok
    expect(Equation.parse('x^2 = 49')!.satisfiedBy(7), isTrue);
    expect(Equation.parse('2^3 + x = 10')!.solve(), closeTo(2, 1e-9));
    expect(Equation.parse('(x+1)(x-1) = 24')!.satisfiedBy(5), isTrue);
    expect(Equation.parse('X = 7·3')!.solve(), closeTo(21, 1e-9));
    expect(Equation.parse('-x + 10 = 4')!.solve(), closeTo(6, 1e-9));
  });

  test('doğrusal olmayan denklemin kökü sayısal aranır', () {
    // İş problemi: 1/12 + 1/6 = 1/x → 4 gün
    expect(Equation.parse('1/12 + 1/6 = 1/x')!.solve(), closeTo(4, 1e-6));
    // Ardışık çift sayılar: (x-4) + (x-2) + x = 78 → 28
    expect(Equation.parse('(x-4) + (x-2) + x = 78')!.solve(), closeTo(28, 1e-9));
    expect(Equation.parse('x*x = 2')!.solve()!.abs(), closeTo(1.41421356, 1e-6));
    // İkinci dereceden denklemde pozitif kök önce gelir (uzunluk): 3² + x² = 5² → 4
    expect(Equation.parse('3^2 + x^2 = 5^2')!.solve(), closeTo(4, 1e-9));
  });

  test('sayma, olasılık, EBOB-EKOK, kök, mutlak değer ve π', () {
    expect(Equation.parse('x = C(5,2)')!.solve(), closeTo(10, 1e-9));
    expect(Equation.parse('x = P(5, 2)')!.solve(), closeTo(20, 1e-9));
    expect(Equation.parse('x = 4!/(2!*2!)')!.solve(), closeTo(6, 1e-9));
    expect(Equation.parse('x = C(3,1)*C(4,1)/C(7,2)')!.solve(), closeTo(12 / 21, 1e-9));
    expect(Equation.parse('x = ebob(12,18) + ekok(4,6)')!.solve(), closeTo(18, 1e-9));
    expect(Equation.parse('x = mod(47, 5)')!.solve(), closeTo(2, 1e-9));
    expect(Equation.parse('x = 2√3 * √3')!.solve(), closeTo(6, 1e-9));
    expect(Equation.parse('x = sqrt(3^2 + 4^2)')!.solve(), closeTo(5, 1e-9));
    expect(Equation.parse('|x - 3| = 5')!.satisfiedBy(8), isTrue);
    expect(Equation.parse('|x - 3| = 5')!.satisfiedBy(-2), isTrue);
    expect(Equation.parse('x = π*2^2')!.solve(), closeTo(12.566370614, 1e-6));
    expect(Equation.parse('x = 2,5 * C(4,2)')!.solve(), closeTo(15, 1e-9));
  });

  test('geçersiz yazımlar reddedilir', () {
    expect(Equation.parse('x + 6'), isNull);
    expect(Equation.parse('x = y + 2'), isNull);
    expect(Equation.parse('x = (3 + 4'), isNull);
    expect(Equation.parse('= 5'), isNull);
    expect(Equation.parse('x = 1 = 2'), isNull);
  });
}
