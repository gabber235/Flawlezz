import 'equations.dart';
import 'sources.dart';

/// [text] for a reading voice: formulas become symbols instead of TeX.
String spokenText(String text) => SourcedText(text).text
    .replaceAllMapped(
      tutorFormula,
      (match) => _formula((match[1] ?? match[2]!).trim()),
    )
    .replaceAll(r'\$', r'$')
    .trim();

const _symbols = {
  'times': '×',
  'cdot': '×',
  'div': '÷',
  'pm': '±',
  'approx': '≈',
  'neq': '≠',
  'ne': '≠',
  'leq': '≤',
  'le': '≤',
  'geq': '≥',
  'ge': '≥',
  'circ': '°',
  'degree': '°',
  'left': '',
  'right': '',
  'quad': ' ',
  'qquad': ' ',
};

final _fraction = RegExp(r'\\[dt]?frac\s*\{([^{}]*)\}\s*\{([^{}]*)\}');
final _root = RegExp(r'\\sqrt\s*\{([^{}]*)\}');
final _words = RegExp(r'\\(?:text|mathrm|mathbf|operatorname)\s*\{([^{}]*)\}');
final _script = RegExp(r'([\^_])\{([^{}]*)\}');
final _simple = RegExp(r'^[\p{L}\p{N}.,^]*$', unicode: true);

String _group(String part) =>
    _simple.hasMatch(part.trim()) ? part.trim() : '(${part.trim()})';

String _formula(String source) {
  var text = source.replaceAll(r'^{\circ}', '°');
  // Each pass resolves the innermost braces, so nesting unwinds outwards.
  for (var before = ''; before != text;) {
    before = text;
    text = text
        .replaceAllMapped(_words, (m) => m[1]!)
        .replaceAllMapped(_script, (m) => '${m[1]}${_group(m[2]!)}')
        .replaceAllMapped(_root, (m) => '√${_group(m[1]!)}')
        .replaceAllMapped(
          _fraction,
          (m) => '${_group(m[1]!)} / ${_group(m[2]!)}',
        );
  }
  return text
      .replaceAllMapped(
        RegExp(r'\\([A-Za-z]+)'),
        (m) => _symbols[m[1]] ?? m[1]!,
      )
      .replaceAll(RegExp(r'\\[,;:! ]'), ' ')
      .replaceAll('^°', '°')
      .replaceAll(RegExp(r'\^2(?!\d)'), '²')
      .replaceAll(RegExp(r'\^3(?!\d)'), '³')
      .replaceAll(RegExp(r'[{}\\]'), '')
      .replaceAll('_', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
