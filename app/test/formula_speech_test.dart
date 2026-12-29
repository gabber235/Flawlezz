import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/formula_speech.dart';
import 'package:learner_ui/tutor_reply.dart';
import 'package:learner_ui/voice_text.dart';

void main() {
  const said = {
    r'5 - 3': '5 minus 3',
    r'v = \frac{\Delta x}{t^{2}}': 'v equals Delta x over t squared',
    r'\frac{1}{2}mv^2': '1 over 2, m v squared',
    r'\frac{a+b}{c}': 'the fraction A plus b, over c',
    r'(a+b)^2': 'the quantity A plus b, all squared',
    r'2(x+3)': '2 times the quantity x plus 3',
    r"f'(x) = 2x": 'f prime of x equals 2 x',
    r'x \leq 1{,}000': 'x is less than or equal to 1,000',
    r'x_1 + v_{\text{max}}': 'x sub 1 plus v max',
    r'e^{-x}': 'e to the power minus x',
    r'\sqrt[3]{8} \times 90^\circ': 'the cube root of 8 times 90 degrees',
    r'|x-3| < 5': 'the absolute value of x minus 3, is less than 5',
    r'P(A|B)': 'P of A given B',
    r'\log_2 8': 'log base 2 of 8',
    r'\sum_{i=1}^{n} i': 'the sum from i equals 1 to n, of i',
    r'\lim_{x\to 0} x': 'the limit as x approaches 0, of x',
    r'\frac12 mv^2': '1 over 2, m v squared',
    r'\sqrt{x}+1': 'the square root of x plus 1',
    r'\sqrt{x+1}': 'the square root of the quantity x plus 1',
    r'\sqrt{x}^2': 'the square root of x, all squared',
    r'x(x+1)^2': 'x times the quantity x plus 1, all squared',
    r'v(t) = a(b)': 'v of t equals A times b',
    r'\text{Ca}^{2+}': 'Ca, 2 plus',
    r'(f \circ g)': 'the quantity f composed with g',
    r'\frac{d}{dx} x^2': 'd over d x of x squared',
    r'2(3) = \sin^2(x)': '2 times 3 equals sine squared x',
    r'f^{-1}(x)': 'f inverse of x',
    r'\gamma(a+b)': 'gamma times the quantity A plus b',
    r'50\,\Omega': '50 ohms',
    r'\int_0^1 x\,dx': 'the integral from 0 to 1, of x d x',
  };
  for (final MapEntry(key: source, value: words) in said.entries) {
    test('$source is said in words', () => expect(speakFormula(source), words));
  }

  test('a broken formula is still said, and ends', () {
    for (final source in [r'\frac{a', 'x^', 'a}b{', '((', '|', r'\', '', '_']) {
      expect(speakFormula(source), isNot(contains(r'\')), reason: source);
    }
    expect(speakFormula(r'\foo{x} - 1'), 'foo x minus 1');
  });

  test('a formula too deep to follow is given up at once', () {
    final watch = Stopwatch()..start();
    expect(speakFormula('${'x(' * 30}a+b${')' * 30}'), isNotNull);
    for (final deep in ['(' * 1900, 'x(' * 900, r'\sqrt' * 380, 'x' * 3000]) {
      expect(speakFormula(deep), isNull);
    }
    speakFormula('x|(' * 600);
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('only the voice gets words, and only in English', () {
    const english = r'What is $5 - x$?';
    expect(spokenReply(english, aloud: true), 'What is 5 minus x?');
    expect(spokenReply(english), 'What is 5 - x?');
    expect(spokenText(english), 'What is 5 - x?');
    expect(
      spokenReply(r'Hoeveel is $5 - x$ dan?', aloud: true),
      'Hoeveel is 5 - x dan?',
    );
  });
}
