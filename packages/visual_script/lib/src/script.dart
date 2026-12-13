import 'package:dart_eval/dart_eval.dart';
import 'package:dart_eval/dart_eval_bridge.dart';
import 'package:visual_kit/board.dart' as b;

import 'bridge.dart';
import 'guard.dart';

/// Where tutor code lives when compiled.
const tutorLibrary = 'package:tutor/main.dart';

/// The only libraries tutor code may import. dart_eval already denies file,
/// network and process access at run time; this keeps those libraries out
/// of a visual entirely.
const allowedImports = {visualLibrary, 'dart:math'};

/// Something went wrong with tutor code, at [stage]: 'import', 'compile',
/// 'visual' (describing it) or 'frame' (building a step).
class ScriptError implements Exception {
  ScriptError(this.stage, this.message);
  final String stage, message;
  @override
  String toString() => '$stage: $message';
}

/// One compiler for the app: registering the bridge is part of every
/// compile, so it is set up once.
final Compiler _compiler = Compiler()..addPlugin(VisualPlugin());

/// Tutor code compiled and ready to run.
class Script {
  Script._(this.program)
    : _rt = Runtime.ofProgram(program)..addPlugin(VisualPlugin());

  /// Checks the imports, adds the runaway guard and compiles [source].
  /// Throws [ScriptError].
  factory Script.compile(String source) {
    for (final m in RegExp(
      r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    ).allMatches(source)) {
      if (!allowedImports.contains(m[1])) {
        throw ScriptError(
          'import',
          'A visual may only import ${allowedImports.join(' and ')}, not ${m[1]}.',
        );
      }
    }
    try {
      return Script._(
        _compiler.compile({
          'tutor': {'main.dart': instrument(source)},
        }),
      );
    } catch (e) {
      throw ScriptError('compile', _clean('$e'));
    }
  }

  final Program program;
  final Runtime _rt;

  T _call<T>(String stage, T Function() f) {
    Guard.enter();
    try {
      return f();
    } on VisualTimeout catch (e) {
      throw ScriptError(stage, '$e');
    } on ScriptError {
      rethrow;
    } catch (e) {
      throw ScriptError(stage, _clean('$e'));
    }
  }

  Object? _unwrap(Object? v) => v is $Value ? v.$reified : v;

  /// Calls the tutor's `visual()`.
  b.Visual describe() => _call('visual', () {
    final v = _unwrap(_rt.executeLib(tutorLibrary, 'visual'));
    if (v is! b.Visual) {
      throw ScriptError('visual', 'visual() must return a Visual, not $v.');
    }
    return v;
  });

  /// Calls the tutor's `frame(f)`.
  b.Scene frame(b.Frame f) => _call('frame', () {
    final v = _unwrap(
      _rt.executeLib(tutorLibrary, 'frame', arguments: {'f': wrapFrame(f)}),
    );
    if (v is! b.Scene) {
      throw ScriptError(
        'frame',
        'frame(f) must return a Scene, not ${v.runtimeType}.',
      );
    }
    return v;
  });

  /// The visual as a [b.Board] the kit can show, drawing its subjects from
  /// [library].
  b.Board board({b.Library? library}) =>
      b.Board(describe(), frame, library: library);
}

/// Keeps the useful part of an interpreter error, with a hint where the
/// cause is a known dart_eval gap.
String _clean(String e) {
  final list = RegExp(
    r"type 'List<dynamic>' is not a subtype of type 'List<(\w+)>'",
  ).firstMatch(e);
  if (list != null) {
    final t = list[1];
    return 'A list is built without its element type, so it is List<dynamic> where List<$t> '
        'is needed. Write the type on every list literal (<$t>[...]) and on '
        '.map(...).toList() results (List<$t>.from(...) or a for loop that adds '
        'to a <$t>[] list).';
  }
  var s = e
      .replaceAll('package:tutor/main.dart', 'your file')
      .replaceAll(RegExp(r'\n\s*\n'), '\n')
      .trim();
  if (s.length > 600) s = '${s.substring(0, 600)}...';
  return s;
}
