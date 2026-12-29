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
    r'(a+b)^2': 'the quantity A plus b, squared',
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
