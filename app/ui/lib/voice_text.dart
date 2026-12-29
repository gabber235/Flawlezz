import 'equations.dart';
import 'formula_speech.dart';
import 'sources.dart';

/// [text] without markup: formulas become symbols instead of TeX.
///
/// With [aloud] they become words, because a reading voice skips a minus or a
/// fraction bar. [saysFormulas] tells whether the message is in a language for
/// which that works.
String spokenText(String text, {bool aloud = false}) => SourcedText(text).text
    .replaceAllMapped(tutorFormula, (match) {
      final source = (match[1] ?? match[2]!).trim();
      return (aloud ? speakFormula(source) : null) ?? _formula(source);
    })
    .replaceAll(r'\$', r'$')
    .trim();

bool saysFormulas(String message) =>
    readsAsEnglish(message.replaceAll(tutorFormula, ' '));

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
