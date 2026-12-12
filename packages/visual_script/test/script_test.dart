import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/board.dart' as b;
import 'package:visual_script/visual_script.dart';

const _source = r'''
import 'package:visual/visual.dart';
import 'dart:math';

Visual visual() => Visual(
  title: 'Throwing a ball',
  steps: ['Aim', 'Fly'],
  inputs: [Input('angle', 'Launch angle', 45, min: 10, max: 80, unit: '°')],
);

Scene frame(Frame f) {
  final a = f.number('angle') * pi / 180;
  final pts = <P>[];
  for (var i = 0; i <= 20; i++) {
    final t = i / 20 * 2 * sin(a) * 20 / 9.8;
    pts.add(P(20 * cos(a) * t, 20 * sin(a) * t - 4.9 * t * t));
  }
  return Scene(
    caption: f.step == 0 ? 'Pick an angle.' : 'The ball flies.',
    parts: [
      Chart(
        x: Axis('Distance', 0, 45, unit: 'm'),
        y: Axis('Height', 0, 22, unit: 'm'),
        ground: true,
        lines: [if (f.step == 1) Line('path', pts, label: 'Path', dashed: true)],
        arrows: [Arrow('aim', P(0, 0), P(8 * cos(a), 8 * sin(a)), grab: 'angle')],
      ),
    ],
    values: [Value('Angle', f.integer('angle'), unit: '°')],
  );
}
''';

void main() {
  test('compiles, describes and builds every step', () {
    final s = Stopwatch()..start();
    final script = Script.compile(_source);
    final compiled = s.elapsedMilliseconds;
    final board = script.board();
    expect(board.visual.title, 'Throwing a ball');
    expect(board.visual.inputs.single.max, 80);
    final scene = board.sceneAt(1, board.defaults);
    final chart = scene.parts.single as b.Chart;
    expect(chart.lines.single.points, hasLength(21));
    expect(board.check(), isEmpty);
    // ignore: avoid_print
    print('compile $compiled ms, check ${s.elapsedMilliseconds - compiled} ms');
  });

  for (final guide in ['guide.md', 'guide_before.md']) {
    test('the example in eval/$guide passes the self check', () {
      final text = File('eval/$guide').readAsStringSync();
      final example = text.substring(text.indexOf('## Example'));
      final code = RegExp(r'```dart\n([\s\S]*?)```').firstMatch(example)![1]!;
      expect(Script.compile(code).board().check(), isEmpty);
    });
  }

  test('refuses imports outside the allowlist', () {
    expect(
      () => Script.compile("import 'dart:io';\n$_source"),
      throwsA(isA<ScriptError>().having((e) => e.stage, 'stage', 'import')),
    );
  });

  test('stops a loop that never ends', () {
    final script = Script.compile(
      _source.replaceFirst(
        'final a = ',
        'var n = 0; while (n >= 0) { n++; }\n  final a = ',
      ),
    );
    final board = script.board();
    final sw = Stopwatch()..start();
    final problems = board.check();
    expect(problems.first, contains('was stopped'));
    // Counted work, not time, stops it, and soon enough to keep the app
    // responsive.
    expect(problems.first, contains('loop turns'));
    expect(sw.elapsedMilliseconds, lessThan(1500));
    Guard.reset();
  });

  test('names a missing input id', () {
    final script = Script.compile(
      _source.replaceFirst("f.number('angle')", "f.number('angel')"),
    );
    expect(
      script.board().check().first,
      allOf(contains("'angel'"), contains("'angle'")),
    );
  });
}
