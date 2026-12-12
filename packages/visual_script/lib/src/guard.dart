// Runaway guard for interpreted tutor code, ported from the dart_eval spike
// (commit e67cca6, lib/fz/guard.dart). Tutor code runs on the UI isolate
// (the board calls it synchronously while drawing) and dart_eval has no
// instruction budget.
//
// Before compiling, [instrument] rewrites the tutor's source so every loop
// condition and every function body calls `vzTick()`. That native function
// measures how long the current synchronous burst of interpreted code has
// run; past [Guard.limit] it throws, and keeps throwing until the host
// resets the guard, so neither loops nor catch blocks can keep it alive.

import 'dart:async';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

class VisualTimeout extends Error {
  VisualTimeout(this.ms);
  final int ms;
  @override
  String toString() =>
      'The visual ran for more than $ms ms without returning and was stopped. '
      'Look for a loop that never ends or work that grows too fast.';
}

class Guard {
  Guard._();
  static int limitMs = 400;
  static final _clock = Stopwatch()..start();
  static int _ticks = 0;
  static int _burstStart = 0;
  static bool _inBurst = false;
  static VisualTimeout? tripped;

  /// Called from interpreted code. Cheap: one counter, a clock read every
  /// 256 ticks.
  static bool tick() {
    if (tripped != null) throw tripped!;
    if ((++_ticks & 255) != 0) return true;
    final now = _clock.elapsedMilliseconds;
    if (!_inBurst) {
      // A burst lasts until control returns to the event loop, which is
      // when microtasks run.
      _inBurst = true;
      _burstStart = now;
      scheduleMicrotask(() => _inBurst = false);
    } else if (now - _burstStart > limitMs) {
      throw tripped = VisualTimeout(limitMs);
    }
    return true;
  }

  /// The host calls this right before it calls into a visual itself
  /// (describe, frame), so each call gets the full budget even when the host
  /// makes many calls in one go, as the self check does.
  static void enter() {
    if (tripped != null) throw tripped!;
    _burstStart = _clock.elapsedMilliseconds;
    if (!_inBurst) {
      _inBurst = true;
      scheduleMicrotask(() => _inBurst = false);
    }
  }

  /// The host calls this after it has replaced or stopped a tripped visual.
  static void reset() {
    tripped = null;
    _inBurst = false;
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
