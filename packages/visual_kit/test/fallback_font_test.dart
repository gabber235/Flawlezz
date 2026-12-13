import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/visual_kit.dart';

/// Width of [text] in the caption style.
double _width(String text) {
  final p = TextPainter(
    text: TextSpan(text: text, style: StageType.caption),
    textDirection: TextDirection.ltr,
  )..layout();
  return p.width;
}

void main() {
  test('symbols and Korean draw real glyphs, not boxes', () {
    // A missing glyph draws as the same box for every character; U+E000 is
    // a private use point no bundled font has.
    final box = _width('');
    for (final s in ['Ω', 'δ', '∑', '→', '≤', '한', '글']) {
      expect(_width(s), isNot(closeTo(box, .01)), reason: s);
    }
    expect(_width('한'), isNot(closeTo(_width('Ω'), .01)));
  });
}
