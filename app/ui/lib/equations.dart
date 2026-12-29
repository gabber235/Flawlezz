import 'package:flutter_math_fork/flutter_math.dart';
import 'package:material_ui/material_ui.dart';

import 'formula_speech.dart';

/// The tutor uses single dollars inline and doubles for a displayed formula.
/// A price followed by a space is not the closing delimiter of another price.
final tutorFormula = RegExp(
  r'(?<![\\$])(?:\$\$([^$]+)\$\$|\$(?![\s$])([^$\n]*?\S)(?<!\\)\$(?![\d$]))',
);

InlineSpan tutorSpan(String text, TextStyle style, {bool compact = false}) {
  final matches = tutorFormula.allMatches(text);
  if (matches.isEmpty) return TextSpan(text: text, style: style);
  final children = <InlineSpan>[];
  var cursor = 0;
  for (final match in matches) {
    final display = !compact && match[1] != null;
    final source = (match[1] ?? match[2]!).trim();
    if (source.isEmpty || source.length > 2000) continue;
    if (match.start > cursor) {
      children.add(TextSpan(text: text.substring(cursor, match.start)));
    }
    final equation = Math.tex(
      source,
      mathStyle: display ? MathStyle.display : MathStyle.text,
      textStyle: TextStyle(
        color: style.color,
        fontSize: style.fontSize,
        fontWeight: FontWeight.normal,
      ),
      settings: const TexParserSettings(maxExpand: 200),
      onErrorFallback: (_) => Text(source, style: style),
    );
    final line = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      primary: false,
      child: Semantics(
        label: speakFormula(source) ?? source,
        excludeSemantics: true,
        child: equation,
      ),
    );
    children.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: display
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: line,
                ),
              )
            : line,
      ),
    );
    cursor = match.end;
  }
  if (cursor < text.length) {
    children.add(TextSpan(text: text.substring(cursor)));
  }
  return TextSpan(style: style, children: children);
}
