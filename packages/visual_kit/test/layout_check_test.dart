import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/scenes/projectile.dart';
import 'package:visual_kit/scenes/tcp_slow_start.dart';
import 'package:visual_kit/visual_kit.dart';

import 'harness.dart';

const _still = VisualSpec(title: 'sample', big: false);

/// Renders [scene] on a plain full stage (no step bar) and checks it.
Future<LayoutReport> _check(
  WidgetTester tester,
  SceneBuilder scene, {
  StagePalette palette = StagePalette.night,
  bool debugOverflow = false,
}) async {
  await pumpPlayer(
    tester,
    spec: _still,
    scene: scene,
    size: const Size(900, 600),
    palette: palette,
  );
  // Debug builds also report an overflowing flex as a framework error; the
  // check must find it without that (release builds have none).
  if (debugOverflow) expect(tester.takeException(), isFlutterError);
  late LayoutReport report;
  await tester.runAsync(() async {
    report = await checkLayout(stageBox(tester));
  });
  return report;
}

Widget _sky(List<Widget> children) =>
    Stack(children: [const Landscape(horizon: 400), ...children]);

void main() {
  testWidgets('a clean sample passes', (tester) async {
    final r = await _check(
      tester,
      (v) => _sky([
        SceneText(
          'A caption across the top',
          x: v.layout.width / 2,
          y: 30,
          anchor: Alignment.topCenter,
          role: TextRole.caption,
        ),
        const SceneText('a label', x: 120, y: 200),
      ]),
    );
    expect(r.ok, isTrue, reason: '$r');
    expect(r.texts, 2);
  });

  testWidgets('catches text off the stage', (tester) async {
    final r = await _check(
      tester,
      (v) => _sky([
        SceneText(
          'runs off the right edge',
          x: v.layout.width - 30,
          y: 100,
          anchor: Alignment.centerLeft,
        ),
      ]),
    );
    expect(r.of(LayoutProblemKind.offStage), hasLength(1));
    expect('$r', contains('Text "runs off the right edge" runs'));
    expect(
      '$r',
      contains('past the right edge of the stage. Move it left or shorten it.'),
    );
  });

  testWidgets('catches overlapping labels', (tester) async {
    final r = await _check(
      tester,
      (v) => _sky(const [
        SceneText('first label', x: 200, y: 200),
        SceneText('second label', x: 215, y: 204),
      ]),
    );
    expect(r.of(LayoutProblemKind.overlap), hasLength(1));
    expect(
      '$r',
      contains('Text "first label" and text "second label" overlap'),
    );
  });

  testWidgets('catches a row that overflows', (tester) async {
    final r = await _check(
      tester,
      debugOverflow: true,
      (v) => _sky([
        const Place(
          x: 100,
          y: 100,
          anchor: Alignment.topLeft,
          child: SizedBox(
            width: 120,
            child: Row(
              children: [
                SizedBox(width: 90, child: Text('ninety')),
                SizedBox(width: 90, child: Text('more')),
              ],
            ),
          ),
        ),
      ]),
    );
    expect(r.of(LayoutProblemKind.overflow), hasLength(1));
    expect(
      '$r',
      contains('A Row overflows by 60 units (it holds "ninety", "more")'),
    );
  });

  testWidgets('catches text cut off by its line limit and by a clipping box', (
    tester,
  ) async {
    final r = await _check(
      tester,
      (v) => _sky([
        const SceneText(
          'a long sentence that cannot fit in one narrow line',
          x: 300,
          y: 100,
          maxWidth: 120,
        ),
        const Place(
          x: 300,
          y: 250,
          child: ClipRect(
            child: SizedBox(
              width: 40,
              height: 20,
              child: OverflowBox(
                maxWidth: 300,
                alignment: Alignment.centerLeft,
                child: Text('clipped words'),
              ),
            ),
          ),
        ),
      ]),
    );
    final clipped = r
        .of(LayoutProblemKind.clipped)
        .map((p) => p.message)
        .toList();
    expect(clipped, hasLength(2), reason: '$r');
    expect(clipped.first, contains('is cut off: it needs more than 1 line'));
    expect(
      clipped.last,
      contains('Text "clipped words" is partly hidden by a clipping box'),
    );
  });

  testWidgets('catches a label covered by an object drawn over it', (
    tester,
  ) async {
    final r = await _check(
      tester,
      (v) => _sky([
        const SceneText('hidden label', x: 300, y: 200),
        Sketch([
          Shape.box(
            Rect.fromCenter(
              center: const Offset(300, 200),
              width: 160,
              height: 50,
            ),
            radius: 8,
            fill: const Fill.solid(Color(0xFF4B47D6)),
          ),
        ]),
      ]),
    );
    expect(r.of(LayoutProblemKind.hidden), hasLength(1), reason: '$r');
    expect(
      '$r',
      contains('Text "hidden label" is covered by something drawn over it'),
    );
  });

  testWidgets('catches low contrast text', (tester) async {
    final r = await _check(
      tester,
      (v) => _sky(const [
        SceneText('dim label', x: 300, y: 200, color: Color(0xFF3A3790)),
      ]),
    );
    expect(r.of(LayoutProblemKind.lowContrast), hasLength(1), reason: '$r');
    expect('$r', contains('Text "dim label" has a contrast of'));
    expect('$r', contains('it needs 4.5:1'));
  });

  testWidgets('catches text too small to read', (tester) async {
    final r = await _check(
      tester,
      (v) => _sky(const [SceneText('tiny', x: 300, y: 200, size: 7)]),
    );
    expect(r.of(LayoutProblemKind.tooSmall), hasLength(1), reason: '$r');
    expect('$r', contains('under the 10 px minimum'));
  });

  testWidgets('catches text under the step bar', (tester) async {
    await pumpPlayer(
      tester,
      spec: _still,
      scene: (v) =>
          _sky([SceneText('too low', x: 300, y: v.layout.height - 20)]),
      size: const Size(900, 600),
      palette: StagePalette.night,
    );
    late LayoutReport r;
    await tester.runAsync(() async {
      r = await checkLayout(stageBox(tester), controlsHeight: 100);
    });
    expect(r.of(LayoutProblemKind.underControls), hasLength(1), reason: '$r');
    expect('$r', contains('Keep content above layout.contentBottom'));
  });

  group('the scenes pass the check', () {
    final scenes = {
      'tcp slow start': (tcpSlowStart, tcpSlowStartScene),
      'projectile': (projectile, projectileScene),
    };
    for (final MapEntry(key: name, value: (spec, scene)) in scenes.entries) {
      for (final palette in [StagePalette.night, StagePalette.day]) {
        for (final size in [phoneLandscape, desktop]) {
          testWidgets(
            '$name, ${palette.light.name}, ${size.width.round()} wide, every part',
            (tester) async {
              final c = await pumpPlayer(
                tester,
                spec: spec,
                scene: scene,
                size: size,
                palette: palette,
              );
              final problems = <String>[];
              for (var part = 0; part < spec.parts.length; part++) {
                c.seek(part);
                await play(tester, c, .01);
                // Mid part and at its end.
                for (final at in [.55, 1.0]) {
                  await play(tester, c, c.partSeconds(part) * at - c.partTime);
                  late LayoutReport r;
                  final bar = StepBar.heightFor(
                    dense: size.height < 500 || size.width < 700,
                  );
                  await tester.runAsync(() async {
                    r = await checkLayout(
                      stageBox(tester),
                      controlsHeight: bar + 8,
                    );
                  });
                  if (!r.ok) {
                    problems.add(
                      'part ${part + 1} at ${(at * 100).round()}%:\n$r',
                    );
                  }
                }
              }
              expect(problems, isEmpty, reason: problems.join('\n'));
            },
          );
        }
      }
    }
  });
}
