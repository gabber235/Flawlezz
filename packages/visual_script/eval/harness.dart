// The steps every visual goes through in the eval tools: compile, self
// check, show every step and run the layout check, then render.

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/board.dart' as b;
import 'package:visual_kit/visual_kit.dart';
import 'package:visual_script/visual_script.dart';

const stageSize = Size(1280, 800);
final _stageKey = GlobalKey(debugLabel: 'eval stage');

class Answer {
  Answer(
    this.code,
    this.ms,
    this.model,
    this.outputTokens, {
    this.reasoningTokens = 0,
    this.thinkMs = 0,
    this.turns = 1,
  });
  final String code;
  final int ms;
  final String model;

  /// Output tokens, thinking included, and the thinking alone.
  final int outputTokens, reasoningTokens;

  /// Time before the first written token: the model thinking.
  final int thinkMs;

  /// Model turns, more than one when it called a tool.
  final int turns;
}

class Attempt {
  Attempt(this.code, this.answer);
  final String code;
  final Answer answer;
  int compileMs = 0, checkMs = 0, layoutMs = 0, frameMs = 0;
  final errors = <String>[];
  b.Board? board;

  int get lines => code.split('\n').where((l) => l.trim().isNotEmpty).length;
  int get totalMs => answer.ms + compileMs + checkMs + layoutMs + frameMs;
  bool get ok => errors.isEmpty;

  Map<String, Object?> toJson() => {
    'ok': ok,
    'model': answer.model,
    'modelMs': answer.ms,
    'outputTokens': answer.outputTokens,
    'reasoningTokens': answer.reasoningTokens,
    'thinkMs': answer.thinkMs,
    'turns': answer.turns,
    'compileMs': compileMs,
    'checkMs': checkMs,
    'layoutMs': layoutMs,
    'firstFrameMs': frameMs,
    'totalMs': totalMs,
    'lines': lines,
    'errors': errors,
  };
}

Widget _player(SceneController c, b.Board board, StagePalette p) => MediaQuery(
  data: const MediaQueryData(size: stageSize),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: StageTheme(
      palette: p,
      child: ColoredBox(
        color: p.isNight ? const Color(0xFF12112E) : const Color(0xFFF6F4FF),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: RepaintBoundary(
            key: _stageKey,
            child: VisualPlayer(controller: c, scene: board.build),
          ),
        ),
      ),
    ),
  ),
);

RenderBox _stageBox(WidgetTester tester) => tester.renderObject<RenderBox>(
  find
      .descendant(
        of: find.byType(Stage),
        matching: find.byType(RepaintBoundary),
      )
      .first,
);

void _advance(SceneController c, double seconds) {
  var left = seconds;
  while (left > 0) {
    final dt = math.min(left, 1 / 30);
    c.advance(dt);
    left -= dt;
  }
}

/// Compiles, self checks, shows and layout checks [code] at every step.
Future<Attempt> tryVisual(
  WidgetTester tester,
  Answer answer, {
  b.Library? library,
}) async {
  final a = Attempt(answer.code, answer);
  final sw = Stopwatch()..start();
  b.Board board;
  try {
    final script = Script.compile(answer.code);
    a.compileMs = sw.elapsedMilliseconds;
    sw.reset();
    board = script.board(library: library);
  } on ScriptError catch (e) {
    a.compileMs = sw.elapsedMilliseconds;
    a.errors.add('$e');
    Guard.reset();
    return a;
  }
  a.board = board;
  a.errors.addAll(board.check());
  a.checkMs = sw.elapsedMilliseconds;
  Guard.reset();
  if (a.errors.isNotEmpty) return a;

  tester.view
    ..physicalSize = stageSize
    ..devicePixelRatio = 1;
  final c = SceneController(board.spec);
  sw.reset();
  try {
    await tester.pumpWidget(_player(c, board, StagePalette.night));
    c.start();
    await tester.pump();
    a.frameMs = sw.elapsedMilliseconds;
    final first = tester.takeException();
    if (first != null) {
      a.errors.add('Step 1: drawing failed: $first');
      return a;
    }
    // Every step at its end, in the night theme; the last also by day.
    sw.reset();
    final seen = <String>{};
    for (var s = 0; s < board.stepCount; s++) {
      if (s > 0) c.seek(s);
      _advance(c, b.Board.stepSeconds + .1);
      await tester.pump();
      final err = tester.takeException();
      if (err != null) {
        a.errors.add('Step ${s + 1}: drawing failed: $err');
        break;
      }
      late LayoutReport r;
      await tester.runAsync(() async {
        r = await checkLayout(_stageBox(tester));
      });
      for (final p in r.problems) {
        if (seen.add(p.message)) a.errors.add('Step ${s + 1}: ${p.message}');
      }
    }
    a.layoutMs = sw.elapsedMilliseconds;
  } catch (e) {
    a.errors.add('Drawing failed: $e');
  } finally {
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    Guard.reset();
  }
  return a;
}

Future<void> renderBoard(
  WidgetTester tester,
  b.Board board,
  String path,
  StagePalette p,
  int step,
) async {
  final c = SceneController(board.spec);
  await tester.pumpWidget(_player(c, board, p));
  c.start();
  if (step > 0) c.seek(step);
  _advance(c, b.Board.stepSeconds + .1);
  await tester.pump();
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_stageKey),
    );
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
  });
  await tester.pumpWidget(const SizedBox());
  c.dispose();
}
