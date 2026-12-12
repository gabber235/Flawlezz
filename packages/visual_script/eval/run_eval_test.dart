// The visual eval: asks a model to write a visual for each request in
// requests.json against a guide, then compiles, self checks, lays out and
// renders each one, with one repair round on failure. Writes a report, the
// code, the renders and a contact sheet to eval/runs/<run>/.
//
// Run from packages/visual_script:
//   EVAL_RUN=after flutter test eval/run_eval_test.dart
// Settings (environment):
//   EVAL_RUN    name of the output folder (default: the guide's name)
//   EVAL_GUIDE  guide file in eval/ (default guide.md)
//   EVAL_MODEL  model alias for `claude -p` (default haiku)
//   EVAL_ONLY   comma separated request ids
//   EVAL_REPAIR 0 to skip the repair round
//   EVAL_EFFORT effort level for the model (default low)
//   EVAL_THINKING thinking token budget (default 0, no thinking)
//   EVAL_JUDGE  0 to skip the look judge (a vision model scores the
//               renders after the clock stops; see judge.dart)
//   EVAL_REPLAY  an earlier run's name: reuse its first answers instead of
//                asking the model, to measure kit changes on the same code

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/board.dart' as b;
import 'package:visual_kit/visual_kit.dart';
import 'package:visual_script/visual_script.dart';

import 'judge.dart';

final _env = Platform.environment;
final _guideFile = _env['EVAL_GUIDE'] ?? 'guide.md';
final _model = _env['EVAL_MODEL'] ?? 'haiku';
final _run = _env['EVAL_RUN'] ?? _guideFile.replaceAll('.md', '');
final _repair = _env['EVAL_REPAIR'] != '0';
final _effort = _env['EVAL_EFFORT'] ?? 'low';
final _thinking = _env['EVAL_THINKING'] ?? '0';
final _replay = _env['EVAL_REPLAY'];
final _judge = _env['EVAL_JUDGE'] != '0';
final _only = (_env['EVAL_ONLY'] ?? '')
    .split(',')
    .where((s) => s.isNotEmpty)
    .toSet();

const _size = Size(1280, 800);
final _stageKey = GlobalKey(debugLabel: 'eval stage');

String _system(String guide) =>
    'You are the tutor of a learning app and write its teaching visuals in '
    'Dart. Follow this guide exactly.\n\n$guide';

String _ask(String request) =>
    'Write a visual for: $request\n\n'
    'Reply with only the complete Dart file in one ```dart code block.';

String _askRepair(String request, String code, List<String> errors) =>
    'You wrote this visual for: $request\n\n```dart\n$code\n```\n\n'
    'The app rejected it:\n${errors.map((e) => '- $e').join('\n')}\n\n'
    'Fix every problem. Reply with only the complete corrected Dart file in '
    'one ```dart code block.';

class _Answer {
  _Answer(this.code, this.ms, this.model, this.outputTokens);
  final String code;
  final int ms;
  final String model;
  final int outputTokens;
}

Future<_Answer> _askModel(String system, String user) async {
  // Outside the repository, so the model sees only the guide.
  final dir = await Directory.systemTemp.createTemp('visual-eval');
  final sw = Stopwatch()..start();
  try {
    final r = await Process.run(
      'claude',
      [
        '-p',
        '--model',
        _model,
        '--effort',
        _effort,
        '--tools',
        '',
        '--no-session-persistence',
        '--setting-sources',
        'project',
        '--strict-mcp-config',
        '--system-prompt',
        system,
        '--output-format',
        'json',
        user,
      ],
      workingDirectory: dir.path,
      environment: {'MAX_THINKING_TOKENS': _thinking},
    );
    final ms = sw.elapsedMilliseconds;
    if (r.exitCode != 0) {
      throw StateError('claude exited ${r.exitCode}: ${r.stderr}');
    }
    final j = jsonDecode(r.stdout as String) as Map<String, dynamic>;
    final text = (j['result'] as String?) ?? '';
    final models =
        (j['modelUsage'] as Map<String, dynamic>?)?.keys.toList() ?? [];
    final usage = j['usage'] as Map<String, dynamic>?;
    final m = RegExp(r'```dart\s*\n([\s\S]*?)```').firstMatch(text);
    return _Answer(
      (m?[1] ?? text).trim(),
      ms,
      models.isEmpty ? _model : models.join('+'),
      (usage?['output_tokens'] as num?)?.toInt() ?? 0,
    );
  } finally {
    await dir.delete(recursive: true);
  }
}

class _Attempt {
  _Attempt(this.code, this.answer);
  final String code;
  final _Answer answer;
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
  data: const MediaQueryData(size: _size),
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
Future<_Attempt> _try(WidgetTester tester, _Answer answer) async {
  final a = _Attempt(answer.code, answer);
  final sw = Stopwatch()..start();
  b.Board board;
  try {
    final script = Script.compile(answer.code);
    a.compileMs = sw.elapsedMilliseconds;
    sw.reset();
    board = script.board();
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
    ..physicalSize = _size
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

Future<void> _render(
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

class _Result {
  _Result(this.id, this.subject, this.request);
  final String id, subject, request;
  final attempts = <_Attempt>[];
  LookScore? look;
  bool get firstTry => attempts.first.ok;
  bool get passed => attempts.last.ok;
  int get totalMs => attempts.fold(0, (t, a) => t + a.totalMs);
}

void main() {
  final requests =
      (jsonDecode(File('eval/requests.json').readAsStringSync()) as List)
          .cast<Map<String, dynamic>>()
          .where((r) => _only.isEmpty || _only.contains(r['id']))
          .toList();
  final guide = File('eval/$_guideFile').readAsStringSync();
  final out = Directory('eval/runs/$_run')..createSync(recursive: true);
  final results = <_Result>[];

  for (final req in requests) {
    final id = req['id'] as String;
    testWidgets(id, timeout: const Timeout(Duration(minutes: 6)), (
      tester,
    ) async {
      final res = _Result(
        id,
        req['subject'] as String,
        req['request'] as String,
      );
      results.add(res);
      final dir = Directory('${out.path}/$id')..createSync(recursive: true);
      _Answer? answer;
      if (_replay != null) {
        final old = File('eval/runs/$_replay/$id/attempt-1.dart');
        final json =
            jsonDecode(
                  File('eval/runs/$_replay/$id/result.json').readAsStringSync(),
                )
                as Map<String, dynamic>;
        final first = (json['attempts'] as List).first as Map<String, dynamic>;
        answer = _Answer(
          old.readAsStringSync(),
          (first['modelMs'] as num).toInt(),
          '${first['model']} (replayed)',
          0,
        );
      } else {
        await tester.runAsync(() async {
          answer = await _askModel(_system(guide), _ask(res.request));
        });
      }
      var a = await _try(tester, answer!);
      res.attempts.add(a);
      File('${dir.path}/attempt-1.dart').writeAsStringSync(a.code);
      if (!a.ok && _repair && _replay == null) {
        await tester.runAsync(() async {
          answer = await _askModel(
            _system(guide),
            _askRepair(res.request, a.code, a.errors.take(8).toList()),
          );
        });
        a = await _try(tester, answer!);
        res.attempts.add(a);
        File('${dir.path}/attempt-2.dart').writeAsStringSync(a.code);
      }
      final board = a.board;
      if (board != null) {
        // A failed attempt shows the first step that has a problem.
        final bad = RegExp(
          r'^Step (\d+)',
        ).firstMatch(a.errors.isEmpty ? '' : a.errors.first);
        final step = bad != null
            ? int.parse(bad.group(1)!) - 1
            : board.stepCount - 1;
        for (final (theme, p) in [
          ('night', StagePalette.night),
          ('day', StagePalette.day),
        ]) {
          try {
            await _render(tester, board, '${dir.path}/$theme.png', p, step);
          } catch (e) {
            a.errors.add('Rendering $theme failed: $e');
          }
        }
      }
      // The look judge runs after the clock stops: it is not part of the
      // tutor's path.
      if (_judge && File('${dir.path}/night.png').existsSync()) {
        await tester.runAsync(() async {
          res.look = await judgeLook([
            '${dir.path}/night.png',
            '${dir.path}/day.png',
          ], res.request);
        });
      }
      File('${dir.path}/result.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'id': id,
          'attempts': [for (final x in res.attempts) x.toJson()],
          if (res.look != null) 'look': res.look!.toJson(),
        }),
      );
      tester.view.reset();
    });
  }

  tearDownAll(() async {
    if (results.isEmpty) return;
    File('${out.path}/report.md').writeAsStringSync(_report(results, out.path));
    await _sheet(results, out.path);
  });
}

int _median(List<int> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  return s[s.length ~/ 2];
}

String _s(int ms) => (ms / 1000).toStringAsFixed(1);

String _report(List<_Result> rs, String dir) {
  final first = rs.where((r) => r.firstTry).length;
  final passed = rs.where((r) => r.passed).length;
  final times = [
    for (final r in rs)
      if (r.passed) r.totalMs,
  ];
  final allTimes = [for (final r in rs) r.totalMs];
  final lines = [for (final r in rs) r.attempts.last.lines];
  final looks = [
    for (final r in rs)
      if (r.look != null) r.look!.total,
  ];
  final models = {
    for (final r in rs)
      for (final a in r.attempts) a.answer.model,
  };
  final modelTimes = [
    for (final r in rs)
      for (final a in r.attempts) a.answer.ms,
  ];
  final buf = StringBuffer()
    ..writeln('# Visual eval: $_run')
    ..writeln()
    ..writeln(
      '- **Guide**: `$_guideFile`; **model**: ${models.join(', ')} (`claude -p --model $_model --effort $_effort`, thinking budget $_thinking)',
    )
    ..writeln('- **Passing first try**: $first of ${rs.length}')
    ..writeln('- **Passing after one repair**: $passed of ${rs.length}')
    ..writeln(
      '- **Time to first frame** (passing): median ${_s(_median(times))} s, worst ${times.isEmpty ? '-' : _s(times.reduce(math.max))} s; all requests: median ${_s(_median(allTimes))} s, worst ${_s(allTimes.reduce(math.max))} s',
    )
    ..writeln(
      '- **Model call**: median ${_s(_median(modelTimes))} s, worst ${_s(modelTimes.reduce(math.max))} s',
    )
    ..writeln('- **Lines written** (final attempt): median ${_median(lines)}')
    ..writeln(
      '- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median ${_median(looks)}, lowest ${looks.isEmpty ? '-' : looks.reduce(math.min)}, highest ${looks.isEmpty ? '-' : looks.reduce(math.max)}',
    )
    ..writeln()
    ..writeln(
      'Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.',
    )
    ..writeln()
    ..writeln('![Contact sheet](sheet.png)')
    ..writeln()
    ..writeln(
      '| Request | Subject | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |',
    )
    ..writeln('|---|---|---|---|---|---|---|---|---|---|---|---|');
  for (final r in rs) {
    buf.writeln(
      '| ${r.id} | ${r.subject} | ${r.firstTry ? 'pass' : 'fail'} | ${r.attempts.length > 1 ? (r.passed ? 'pass' : 'fail') : '-'} | ${r.look?.total ?? '-'} | '
      '${r.attempts.map((x) => _s(x.answer.ms)).join(' + ')} | ${r.attempts.map((x) => x.compileMs).join(' + ')} | '
      '${r.attempts.map((x) => x.checkMs).join(' + ')} | ${r.attempts.map((x) => x.layoutMs).join(' + ')} | '
      '${r.attempts.map((x) => x.frameMs).join(' + ')} | ${_s(r.totalMs)} | ${r.attempts.map((x) => x.lines).join(' / ')} |',
    );
  }
  if (looks.isNotEmpty) {
    buf
      ..writeln()
      ..writeln('## Look')
      ..writeln()
      ..writeln(
        '| Request | Look | ${lookCriteria.keys.join(' | ')} | Weakest point |',
      )
      ..writeln('|---|---|${'---|' * lookCriteria.length}---|');
    for (final r in rs) {
      final l = r.look;
      if (l == null) continue;
      buf.writeln(
        '| ${r.id} | ${l.total} | ${lookCriteria.keys.map((k) => l.scores[k] ?? '-').join(' | ')} | ${l.note} |',
      );
    }
  }
  buf
    ..writeln()
    ..writeln('## Failures')
    ..writeln();
  for (final r in rs) {
    for (final (i, a) in r.attempts.indexed) {
      if (a.ok) continue;
      buf.writeln('- **${r.id}**, attempt ${i + 1}:');
      for (final e in a.errors.take(5)) {
        buf.writeln('  - ${e.replaceAll('\n', ' ')}');
      }
    }
  }
  return buf.toString();
}

/// One image with every render, night and day side by side, so a person can
/// judge them at a glance.
Future<void> _sheet(List<_Result> rs, String dir) async {
  const tileW = 320.0, tileH = 200.0, gap = 14.0, cols = 4;
  const cellW = tileW * 2 + gap * 2, cellH = tileH + 46;
  final rows = (rs.length / cols).ceil();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = Size(cols * cellW + gap, rows * cellH + gap);
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0E0D26));
  for (final (i, r) in rs.indexed) {
    final x = gap + (i % cols) * cellW, y = gap + (i ~/ cols) * cellH;
    for (final (k, theme) in ['night', 'day'].indexed) {
      final f = File('$dir/${r.id}/$theme.png');
      final rect = Rect.fromLTWH(x + k * (tileW + 4), y, tileW, tileH);
      if (f.existsSync()) {
        final codec = await ui.instantiateImageCodec(f.readAsBytesSync());
        final frame = await codec.getNextFrame();
        canvas.drawImageRect(
          frame.image,
          Offset.zero &
              Size(frame.image.width.toDouble(), frame.image.height.toDouble()),
          rect,
          Paint()..filterQuality = FilterQuality.medium,
        );
      } else {
        canvas.drawRect(rect, Paint()..color = const Color(0xFF2A1830));
      }
    }
    final status = r.firstTry
        ? 'first try'
        : r.passed
        ? 'after repair'
        : 'failed';
    final pb =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              fontFamily: 'packages/visual_kit/Lexend',
              fontSize: 15,
            ),
          )
          ..pushStyle(
            ui.TextStyle(
              color: r.passed
                  ? const Color(0xFFE9E7FF)
                  : const Color(0xFFFF9F8A),
            ),
          )
          ..addText(
            '${r.id}: $status, ${_s(r.totalMs)} s, ${r.attempts.last.lines} lines${r.look == null ? '' : ', look ${r.look!.total}'}',
          );
    final para = pb.build()
      ..layout(const ui.ParagraphConstraints(width: cellW));
    canvas.drawParagraph(para, Offset(x, y + tileH + 8));
  }
  final image = await recorder.endRecording().toImage(
    size.width.ceil(),
    size.height.ceil(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$dir/sheet.png').writeAsBytesSync(data!.buffer.asUint8List());
}
