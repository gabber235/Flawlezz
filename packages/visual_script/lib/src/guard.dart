// Runaway guard for interpreted tutor code, ported from the dart_eval spike
// (commit e67cca6, lib/fz/guard.dart). Tutor code runs on the UI isolate
// (the board calls it synchronously while drawing) and dart_eval has no
// instruction budget.
//
// Before compiling, [instrument] rewrites the tutor's source so every loop
// condition and every function body calls `vzTick()`. Each call into the
// visual gets a budget of ticks: counting work instead of time means a busy
// machine or a garbage collection pause never stops correct code. A wall
// clock limit stays as a backstop for work between ticks. Once tripped, the
// guard keeps throwing until the host resets it, so neither loops nor catch
// blocks can keep a runaway alive.

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

class VisualTimeout extends Error {
  VisualTimeout(this.reason);
  final String reason;
  @override
  String toString() =>
      'The visual $reason and was stopped. Look for a loop that never ends '
      'or work that grows too fast.';
}

class Guard {
  Guard._();

  /// Loop turns and function calls one call into the visual may make. A
  /// rich frame uses a few thousand; an endless loop reaches this in well
  /// under a second.
  static int limitTicks = 200000;

  /// The backstop: wall time for one call into the visual.
  static int limitMs = 2000;

  static final _clock = Stopwatch()..start();
  static int _ticks = 0;
  static int _start = 0;
  static VisualTimeout? tripped;

  /// Ticks used by the current call so far; for tests and measurements.
  static int get ticks => _ticks;

  /// Called from interpreted code. Cheap: one counter, a clock read every
  /// 1024 ticks.
  static bool tick() {
    if (tripped != null) throw tripped!;
    if (++_ticks > limitTicks) {
      throw tripped = VisualTimeout('did more than $limitTicks loop turns');
    }
    if ((_ticks & 1023) == 0 &&
        _clock.elapsedMilliseconds - _start > limitMs) {
      throw tripped = VisualTimeout('ran for more than $limitMs ms');
    }
    return true;
  }

  /// The host calls this right before it calls into a visual itself
  /// (describe, frame), so each call gets the full budget even when the host
  /// makes many calls in one go, as the self check does.
  static void enter() {
    if (tripped != null) throw tripped!;
    _ticks = 0;
    _start = _clock.elapsedMilliseconds;
  }

  /// The host calls this after it has replaced or stopped a tripped visual.
  static void reset() {
    tripped = null;
    _ticks = 0;
  }
}

/// Rewrites [source] so loops and functions call `vzTick()`.
String instrument(String source) {
  final unit = parseString(content: source, throwIfDiagnostics: false).unit;
  final edits = <(int, int, String)>[]; // offset, length to replace, text
  unit.accept(_Instrumenter(edits));
  edits.sort((a, b) => b.$1.compareTo(a.$1));
  var out = source;
  for (final (offset, length, text) in edits) {
    out = out.replaceRange(offset, offset + length, text);
  }
  return out;
}

class _Instrumenter extends RecursiveAstVisitor<void> {
  _Instrumenter(this.edits);
  final List<(int, int, String)> edits;

  void _guardCondition(Expression? cond, int emptyAt) {
    if (cond == null) {
      edits.add((emptyAt, 0, 'vzTick()'));
    } else {
      edits.add((cond.offset, 0, 'vzTick() && ('));
      edits.add((cond.end, 0, ')'));
    }
  }

  @override
  void visitForPartsWithDeclarations(ForPartsWithDeclarations node) {
    _guardCondition(node.condition, node.leftSeparator.end);
    super.visitForPartsWithDeclarations(node);
  }

  @override
  void visitForPartsWithExpression(ForPartsWithExpression node) {
    _guardCondition(node.condition, node.leftSeparator.end);
    super.visitForPartsWithExpression(node);
  }

  @override
  void visitForPartsWithPattern(ForPartsWithPattern node) {
    _guardCondition(node.condition, node.leftSeparator.end);
    super.visitForPartsWithPattern(node);
  }

  @override
  void visitWhileStatement(WhileStatement node) {
    _guardCondition(node.condition, node.leftParenthesis.end);
    super.visitWhileStatement(node);
  }

  @override
  void visitDoStatement(DoStatement node) {
    _guardCondition(node.condition, node.leftParenthesis.end);
    super.visitDoStatement(node);
  }

  @override
  void visitExpressionFunctionBody(ExpressionFunctionBody node) {
    // `=> e` becomes `=> vzPass(e)`: the tick runs as each call returns,
    // which is enough for runaway trees of calls; endless depth is already
    // stopped by dart_eval's call depth limit.
    edits.add((node.expression.offset, 0, 'vzPass('));
    edits.add((node.expression.end, 0, ')'));
    super.visitExpressionFunctionBody(node);
  }

  @override
  void visitBlockFunctionBody(BlockFunctionBody node) {
    // Catches runaway recursion that stays shallow, such as a naive fib(60).
    edits.add((node.block.leftBracket.end, 0, ' vzTick();'));
    super.visitBlockFunctionBody(node);
  }
}
