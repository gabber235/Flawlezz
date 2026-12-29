/// Words that English has and the languages closest to it do not.
final _english = RegExp(
  r"\b(?:the|what|what's|and|you|your|how|why|this|that|does|when|with|from|its|it|are|which|where|if|then|can|let's|solve|suppose)\b",
  caseSensitive: false,
);
final _letters = RegExp(r'\p{L}{2,}', unicode: true);

/// Whether formulas between these words can be read out in English. A reply can
/// be in any language, and then symbols are the better choice.
bool readsAsEnglish(String prose) =>
    _english.hasMatch(prose) || !_letters.hasMatch(prose);

/// The TeX [source] as someone would say it: "x squared over 2".
///
/// What it cannot make out it says by name, so nothing goes missing. Null for
/// a formula too long or too deep to follow by ear.
String? speakFormula(String source) {
  if (source.length > 2000) return null;
  final words = _Speech(
    source
        .replaceAll('{,}', _mark)
        .replaceAll(RegExp(r'\\(?:begin|end)\s*\{[^}]*\}(?:\{[lcr|]*\})?'), ' ')
        .replaceAll(RegExp(r'\\(?:left|right)\s*\.'), ' ')
        .replaceAll(
          RegExp(
            r'\\(?:left|right|bigl?|bigr?|Bigl?|Bigr?|displaystyle|textstyle|limits|nolimits|boxed)(?![A-Za-z])',
          ),
          ' ',
        ),
  ).say();
  return words
      ?.replaceAll(_mark, ',')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'\s+,'), ',')
      .replaceAll(RegExp(r',(?:\s*,)+'), ',')
      .replaceAll(RegExp(r'^[\s,]+|[\s,]+$'), '');
}

/// A comma inside a number, which separates nothing.
const _mark = '\u{E000}';

const _named = {
  'times': 'times',
  'cdot': 'times',
  'ast': 'times',
  'div': 'divided by',
  'pm': 'plus or minus',
  'mp': 'minus or plus',
  'approx': 'is approximately',
  'sim': 'is similar to',
  'cong': 'is congruent to',
  'equiv': 'is equivalent to',
  'propto': 'is proportional to',
  'neq': 'is not equal to',
  'ne': 'is not equal to',
  'leq': 'is less than or equal to',
  'le': 'is less than or equal to',
  'geq': 'is greater than or equal to',
  'ge': 'is greater than or equal to',
  'lt': 'is less than',
  'gt': 'is greater than',
  'll': 'is much less than',
  'gg': 'is much greater than',
  'to': 'to',
  'rightarrow': 'to',
  'longrightarrow': 'to',
  'mapsto': 'maps to',
  'Rightarrow': 'implies',
  'implies': 'implies',
  'iff': 'if and only if',
  'Leftrightarrow': 'if and only if',
  'rightleftharpoons': 'in balance with',
  'in': 'in',
  'notin': 'not in',
  'subset': 'is a subset of',
  'subseteq': 'is a subset of',
  'cup': 'union',
  'cap': 'intersection',
  'setminus': 'without',
  'emptyset': 'the empty set',
  'varnothing': 'the empty set',
  'forall': 'for all',
  'exists': 'there exists',
  'neg': 'not',
  'lnot': 'not',
  'land': 'and',
  'wedge': 'and',
  'lor': 'or',
  'vee': 'or',
  'mid': 'given',
  'parallel': 'is parallel to',
  'perp': 'is perpendicular to',
  'angle': 'angle',
  'triangle': 'triangle',
  'infty': 'infinity',
  'partial': 'partial',
  'nabla': 'del',
  'circ': 'composed with',
  'degree': 'degrees',
  'dots': 'and so on',
  'ldots': 'and so on',
  'cdots': 'and so on',
  'vdots': 'and so on',
  'prime': 'prime',
  'ell': 'L',
  'hbar': 'H bar',
  'varepsilon': 'epsilon',
  'varphi': 'phi',
  'vartheta': 'theta',
  'sin': 'sine',
  'cos': 'cosine',
  'tan': 'tangent',
  'arcsin': 'inverse sine',
  'arccos': 'inverse cosine',
  'arctan': 'inverse tangent',
  'sinh': 'hyperbolic sine of',
  'cosh': 'hyperbolic cosine of',
  'tanh': 'hyperbolic tangent of',
  'sec': 'secant of',
  'csc': 'cosecant of',
  'cot': 'cotangent of',
  'arg': 'the argument of',
  'dim': 'the dimension of',
  'ker': 'the kernel of',
  'mod': 'mod',
  'bmod': 'mod',
  'pmod': 'mod',
  'ln': 'natural log of',
  'exp': 'the exponential of',
  'max': 'the maximum of',
  'min': 'the minimum of',
  'det': 'the determinant of',
  'gcd': 'the greatest common divisor of',
  'therefore': 'therefore',
  'quad': ',',
  'qquad': ',',
};

const _signs = {
  '+': 'plus',
  '-': 'minus',
  '−': 'minus',
  '=': 'equals',
  '==': 'equals',
  '<': 'is less than',
  '>': 'is greater than',
  '*': 'times',
  '×': 'times',
  '·': 'times',
  '÷': 'divided by',
  '±': 'plus or minus',
  '≈': 'is approximately',
  '≠': 'is not equal to',
  '≤': 'is less than or equal to',
  '≥': 'is greater than or equal to',
  '→': 'to',
  '/': 'over',
  '!': 'factorial',
  '%': 'percent',
  '°': 'degrees',
  '|': 'given',
  ':': 'to',
  '√': 'the square root of',
  '&': ',',
  '~': ' ',
  '[': ',',
  ']': ',',
  ';': ',',
  ',': ',',
};

const _big = {
  'sum': 'the sum',
  'prod': 'the product',
  'int': 'the integral',
  'iint': 'the double integral',
  'oint': 'the closed integral',
};
const _accents = {
  'vec': 'vector',
  'overrightarrow': 'vector',
  'hat': 'hat',
  'bar': 'bar',
  'overline': 'bar',
  'tilde': 'tilde',
  'dot': 'dot',
  'ddot': 'double dot',
};
const _plain = {
  'text',
  'textbf',
  'textit',
  'mathrm',
  'mathbf',
  'mathit',
  'operatorname',
};

final _token = RegExp(
  r'\\[A-Za-z]+|\\.|\d+(?:[.\u{E000}]\d+|,\d{3}(?!\d))*|={2,}|\s+|.',
  unicode: true,
  dotAll: true,
);
final _word = RegExp(r'^\\[A-Za-z]+$');
final _letter = RegExp(r'^\p{L}$', unicode: true);
final _number = RegExp(r'^\d');

/// Said of what follows, so nothing is multiplied yet.
final _awaiting = RegExp(r' of$|(?:sine|tangent)(?: squared| cubed)?$');

/// What stands above an ion.
final _charge = RegExp(r'^(?:\d+ )?(?:plus|minus)$');

/// Something that was said. A [whole] one needs nothing around it to stay
/// apart from what follows, as "x" and "3" do and "a plus b" does not.
typedef _Said = ({String words, bool whole});

class _Speech {
  _Speech(String source)
    : _tokens = [for (final m in _token.allMatches(source)) m[0]!];

  final List<String> _tokens;
  int _at = 0;

  String? get _next => _at < _tokens.length ? _tokens[_at] : null;

  void _space() {
    while (_next?.trim().isEmpty ?? false) {
      _at++;
    }
  }

  bool _take(String token) {
    _space();
    if (_next != token) return false;
    _at++;
    return true;
  }

  /// How many things the one being read is inside of.
  int _depth = 0;
  static const _deepest = 40;

  /// Null when it goes too deep.
  String? say() {
    final said = <String>[];
    while (_next != null) {
      said.add(_until(const {}).words);
      // A brace too many closes nothing.
      if (_next != null) _at++;
    }
    if (_lost) return null;
    return said.join(' ');
  }

  _Said _until(Set<String> ends) {
    final said = <String>[];
    var parts = 0;
    while (true) {
      _space();
      final next = _next;
      if (next == null || next == '}' || ends.contains(next)) break;
      final before = _at == 0 ? '' : _tokens[_at - 1];
      var term = _term().words;
      // A space.
      if (term.trim().isEmpty) continue;
      if (term == 'Omega' && _number.hasMatch(said.lastOrNull ?? '')) {
        term = 'ohms';
      }
      // Written side by side means multiplied, which has to be said here.
      if ((next == '(' || term.startsWith(_fractionOf)) &&
          said.isNotEmpty &&
          !_awaiting.hasMatch(said.last) &&
          (before == ')' ||
              // A Greek letter.
              _word.hasMatch(before) &&
                  !_named.containsKey(before.substring(1)) ||
              _letter.hasMatch(before) ||
              _number.hasMatch(before))) {
        said.add('times');
      }
      said.add(term);
      parts++;
    }
    return (words: said.join(' '), whole: parts <= 1);
  }

  /// What a command takes: a group in braces, or the one thing after it.
  _Said _argument() {
    if (_take('{')) {
      final said = _until(const {});
      _take('}');
      return said;
    }
    final next = _next;
    if (next == null) return _whole('');
    if (_number.hasMatch(next) && next.length > 1) {
      // Without braces, TeX takes a single digit.
      _tokens[_at] = next.substring(1);
      return _whole(next[0]);
    }
    return _atom();
  }

  String _raw() {
    if (!_take('{')) return _argument().words;
    final text = StringBuffer();
    var depth = 1;
    for (; _next != null; _at++) {
      if (_next == '{') depth++;
      if (_next == '}' && --depth == 0) {
        _at++;
        break;
      }
      text.write(_next);
    }
    return text.toString();
  }

  /// Something with what stands above, below and after it.
  _Said _term() {
    final base = _atom();
    var words = base.words;
    var scripts = false;
    // "The square root of x squared" would put the square under the root.
    final several = words.trim().contains(' ');
    while (true) {
      _space();
      if (_take('_')) {
        final text = _next == '{' && _plain.contains(_peekCommand());
        final below = _argument();
        words += text ? ' ${below.words}' : ' sub ${below.words}';
        if (!below.whole) words += ',';
      } else if (_take('^')) {
        final above = _argument();
        if (_charge.hasMatch(above.words)) {
          words += ', ${above.words}';
          scripts = true;
          continue;
        }
        if (several &&
            above.words != 'composed with' &&
            above.words != 'prime') {
          words += ', all';
        }
        words += switch (above.words) {
          '2' => ' squared',
          '3' => ' cubed',
          'composed with' => ' degrees',
          'prime' => ' ${above.words}',
          _ when above.whole => ' to the power ${above.words}',
          final power => ' to the power $power,',
        };
      } else if (_take("'")) {
        words += _take("'") ? ' double prime' : ' prime';
      } else {
        break;
      }
      scripts = true;
    }
    return (words: words, whole: base.whole && !scripts);
  }

  /// The command right behind an opening brace.
  String? _peekCommand() {
    final next = _at + 1 < _tokens.length ? _tokens[_at + 1] : null;
    return next != null && _word.hasMatch(next) ? next.substring(1) : null;
  }

  static _Said _whole(String words) => (words: words, whole: true);

  _Said _quantity(_Said inside) =>
      inside.whole ? inside : _whole('$_quantityOf ${inside.words},');

  static const _quantityOf = 'the quantity', _fractionOf = 'the fraction';

  bool _lost = false;

  _Said _atom() {
    if (_depth >= _deepest) {
      _lost = true;
      _at = _tokens.length;
      return _whole('');
    }
    _depth++;
    final said = _read();
    _depth--;
    return said;
  }

  _Said _read() {
    _space();
    final token = _next;
    if (token == null) return _whole('');
    _at++;
    if (_word.hasMatch(token)) return _command(token.substring(1));
    if (token == '{') {
      _at--;
      return _argument();
    }
    if (token == '(') return _bracket(')');
    if (token == r'\{') {
      final inside = _until(const {r'\}'});
      if (_next == r'\}') _at++;
      return _whole('the set ${inside.words},');
    }
    if (token == '|') return _bars('|');
    if (token == r'\|') return _bars(r'\|');
    if (token == r'\\') return _whole(',');
    if (token.startsWith(r'\')) {
      final sign = token.substring(1);
      return _whole(',;:! '.contains(sign) ? ' ' : _signs[sign] ?? sign);
    }
    // On its own, a reading voice takes "a" for the article.
    if (_letter.hasMatch(token)) return _name(token == 'a' ? 'A' : token);
    return _whole(_number.hasMatch(token) ? token : _signs[token] ?? token);
  }

  _Said _bracket(String end) {
    final inside = _until({end});
    if (_next == end) _at++;
    // A point or a list of arguments is no single quantity.
    return inside.words.contains(' ,')
        ? _whole('${inside.words},')
        : _quantity(inside);
  }

  /// Whether [bar] comes again before what it stands in ends.
  bool _closes(String bar) {
    var depth = 0;
    for (var i = _at; i < _tokens.length; i++) {
      final token = _tokens[i];
      if (depth == 0 && token == bar) return i > _at;
      if (token == '(' || token == '{') depth++;
      if ((token == ')' || token == '}') && --depth < 0) return false;
    }
    return false;
  }

  /// Two bars around something are its size. A single one is "given".
  _Said _bars(String bar) {
    if (!_closes(bar)) return _whole('given');
    final inside = _until({bar});
    if (_next == bar) _at++;
    final size = bar == '|' ? 'absolute value' : 'length';
    return _whole('the $size of ${inside.words}${inside.whole ? '' : ','}');
  }

  /// A letter by its [name], which is a function when something it can work on
  /// follows.
  _Said _name(String name) {
    final inverse = 'fgh'.contains(name) && _inverse();
    if (inverse) name = '$name inverse';
    var marks = 0;
    while (_take("'")) {
      marks++;
    }
    final said = switch (marks) {
      0 => name,
      1 => '$name prime',
      2 => '$name double prime',
      _ => '$name with $marks primes',
    };
    final works = marks > 0 || inverse || 'fghFGHP'.contains(name);
    if (_next != '(' || !works && !_isArgument()) return _whole(said);
    _at++;
    final inside = _bracket(')');
    if (name == 'P') {
      return _whole('P of ${inside.words.replaceFirst('$_quantityOf ', '')}');
    }
    return _whole('$said of ${inside.words}');
  }

  /// Whether the brackets that follow hold what a function is usually taken
  /// of, as in "v(t)". Otherwise they mean multiplied.
  bool _isArgument() {
    if (_at + 2 >= _tokens.length || _tokens[_at + 2] != ')') return false;
    final inside = _tokens[_at + 1];
    return const {'t', 'x', 'n', r'\theta'}.contains(inside) ||
        _number.hasMatch(inside);
  }

  _Said _command(String name) {
    if (_plain.contains(name)) return _whole(_raw());
    if (name.startsWith('math')) return _argument();
    if (_accents[name] case final accent?) {
      final under = _argument().words;
      return _whole(accent == 'vector' ? 'vector $under' : '$under $accent');
    }
    if (_big[name] case final sign?) return _over(sign);
    switch (name) {
      case 'frac' || 'dfrac' || 'tfrac' || 'cfrac':
        final top = _argument(), bottom = _argument();
        if (top.words == 'd' && _short(bottom)) {
          return _whole('d over ${bottom.words} of');
        }
        return _short(top) && _short(bottom)
            ? _whole('${top.words} over ${bottom.words},')
            : _whole('$_fractionOf ${top.words}, over ${bottom.words},');
      case 'binom':
        return _whole('${_argument().words} choose ${_argument().words}');
      case 'sqrt':
        var root = 'the square root of';
        if (_take('[')) {
          final degree = _until(const {']'}).words;
          _take(']');
          root = degree == '3'
              ? 'the cube root of'
              : 'the root of degree $degree of';
        }
        final under = _argument();
        return _whole('$root ${_quantity(under).words}');
      case 'log':
        final base = _take('_') ? ' base ${_argument().words}' : '';
        return _whole('log$base of');
      case 'lim':
        if (!_take('_')) return _whole('the limit of');
        final where = _argument().words.replaceFirst(' to ', ' approaches ');
        return _whole('the limit as $where, of');
      case 'sin' || 'cos' || 'tan' when _inverse():
        return _whole('inverse ${_named[name]} of');
      case 'sin' || 'cos' || 'tan':
        final squared = _next == '^';
        return _whole('${_named[name]}${squared ? '' : ' of'}');
    }
    return _named[name] == null ? _name(name) : _whole(_named[name]!);
  }

  /// Such as "t" and "d x", which cannot be taken apart by accident.
  static bool _short(_Said said) =>
      said.whole ||
      RegExp(r'^(?:d|[Dd]elta|partial) \S+$').hasMatch(said.words);

  bool _inverse() {
    const power = ['^', '{', '-', '1', '}'];
    for (final (i, token) in power.indexed) {
      if (_at + i >= _tokens.length || _tokens[_at + i] != token) return false;
    }
    _at += power.length;
    return true;
  }

  _Said _over(String sign) {
    String? from, to;
    while (true) {
      if (_take('_')) {
        from = _argument().words;
      } else if (_take('^')) {
        to = _argument().words;
      } else {
        break;
      }
    }
    return _whole(switch ((from, to)) {
      (null, null) => '$sign of',
      (final from?, final to?) => '$sign from $from to $to, of',
      (final from?, null) => '$sign over $from, of',
      (null, final to?) => '$sign up to $to, of',
    });
  }
}
