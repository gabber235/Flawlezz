import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/visual_kit.dart';

const _spec = VisualSpec(
  title: 'three parts',
  inputs: [InputSpec('x', min: 0, max: 10, initial: 2, step: 1)],
  parts: [
    StepPart('one', seconds: 2),
    StepPart(
      'two',
      seconds: 2,
      inputs: {'x': 8},
      settle: 1,
      replayOnGrab: true,
    ),
    StepPart('three', seconds: 2),
  ],
);

SceneController _started({bool reduced = false}) {
  final c = SceneController(_spec, reducedMotion: reduced)..start();
  addTearDown(c.dispose);
  return c;
}

void _run(SceneController c, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += .05) {
    c.advance(.05);
  }
}

void main() {
  test('a part plays, then waits at its end', () {
    final c = _started();
    _run(c, 1);
    expect(c.partProgress, closeTo(.5, .01));
    expect(c.finished, isFalse);
    _run(c, 1.5);
    expect(c.finished, isTrue);
    expect(c.part, 0, reason: 'it must not move on by itself');
    expect(c.segmentFill(0), 1);
  });

  test(
    'next while a part plays runs it four times as fast to its end, then plays the next',
    () {
      final c = _started();
      _run(c, .4);
      c.next();
      expect(c.shownPart, 1, reason: 'the bar shows the chosen part at once');
      expect(c.part, 0, reason: 'the scene still finishes the old part');
      expect(c.catchingUp, isTrue);
      expect(c.segmentFill(0), 1, reason: 'a past segment is full');
      expect(c.segmentFill(1), 0);
      // 1.6 s were left; at 4x that takes 0.4 s.
      _run(c, .35);
      expect(c.part, 0);
      _run(c, .1);
      expect(c.part, 1);
      expect(c.catchingUp, isFalse);
      expect(
        c.partTime,
        lessThan(.1),
        reason: 'the chosen part plays from its start at normal speed',
      );
    },
  );

  test('previous runs quickly too, and goes back one part', () {
    final c = _started();
    _run(c, 2.1);
    c.next(); // finished, so it moves on at once
    expect(c.part, 1);
    _run(c, .5);
    c.previous();
    expect(c.shownPart, 0);
    expect(
      c.segmentFill(1),
      0,
      reason: 'segments after the shown part are empty',
    );
    _run(c, .4);
    expect(c.part, 0);
  });

  test('next when the part waits at its end plays the next at once', () {
    final c = _started();
    _run(c, 2.1);
    c.next();
    expect(c.part, 1);
    expect(c.catchingUp, isFalse);
  });

  test(
    'the main button pauses and resumes; time stands still while paused',
    () {
      final c = _started();
      _run(c, .5);
      c.playPause();
      expect(c.paused, isTrue);
      final t = c.partTime;
      _run(c, 1);
      expect(c.partTime, t);
      c.playPause();
      _run(c, .5);
      expect(c.partTime, closeTo(1, .01));
    },
  );

  test('next while paused resumes', () {
    final c = _started();
    _run(c, .5);
    c.playPause();
    c.next();
    expect(c.paused, isFalse);
  });

  test(
    'the main button plays the next part once a part waits, and starts over after the last',
    () {
      final c = _started();
      for (var i = 0; i < 3; i++) {
        _run(c, 2.1);
        expect(c.part, i);
        c.playPause();
      }
      expect(c.part, 0, reason: 'play again after the last part');
      expect(c.log.whereType<StepEvent>().last.cause, StepCause.playAgain);
    },
  );

  test('auto advance moves on after the hold', () {
    final c = _started()..auto = true;
    _run(c, 2.1);
    expect(c.part, 0);
    _run(c, SceneController.autoHold + .1);
    expect(c.part, 1);
    expect(c.log.whereType<StepEvent>().last.cause, StepCause.auto);
  });

  test('reduced motion: parts are short and next never runs fast', () {
    final c = _started(reduced: true);
    expect(c.partSeconds(0), SceneController.reducedPartSeconds);
    _run(c, .1);
    c.next();
    expect(c.part, 1);
    expect(c.catchingUp, isFalse);
    expect(c.input('x'), 8, reason: 'inputs jump to the part values');
  });

  test('time stands still while blocked by the turn sideways prompt', () {
    final c = _started();
    c.blocked = true;
    _run(c, 1);
    expect(c.partTime, 0);
    expect(c.time, 0);
  });

  test('a part glides its inputs to new values over its settle time', () {
    final c = _started();
    _run(c, 2.1);
    c.next();
    expect(c.input('x'), 2);
    _run(c, .5);
    expect(c.input('x'), allOf(greaterThan(2), lessThan(8)));
    _run(c, .6);
    expect(c.input('x'), 8);
  });

  test(
    'a grab overrides the glide, is reported, and replays the part with the new value',
    () {
      final c = _started();
      _run(c, 2.1);
      c.next();
      _run(c, 1.6);
      c.beginGrab('handle');
      c.setInput('x', 4.4);
      expect(c.input('x'), 4, reason: 'clamped and snapped to the step');
      c.setInput('x', 99);
      expect(c.input('x'), 10);
      c.endGrab();
      final grab = c.log.whereType<GrabEvent>().single;
      expect(grab.toJson(), {
        'type': 'grab',
        'at': grab.at,
        'grab': 'handle',
        'part': 1,
        'before': {'x': 8.0},
        'after': {'x': 10.0},
      });
      expect(c.partTime, 1, reason: 'replays from the end of the settle');
      expect(c.wasGrabbed('handle'), isTrue);
      _run(c, .5);
      expect(
        c.input('x'),
        10,
        reason: 'the part no longer glides once the learner set it',
      );
    },
  );

  test('unknown inputs fail with the declared ids', () {
    final c = _started();
    expect(
      () => c.input('y'),
      throwsA(
        isA<ArgumentError>().having(
          (e) => '$e',
          'message',
          contains('declared inputs: x'),
        ),
      ),
    );
  });

  test('events are streamed as they happen', () async {
    final c = SceneController(_spec);
    addTearDown(c.dispose);
    final seen = <String>[];
    c.events.listen((e) => seen.add(e.toJson()['type']! as String));
    c
      ..start()
      ..playPause()
      ..playPause()
      ..reportView(fullScreen: true);
    await pumpEventQueue();
    expect(seen, ['step', 'pause', 'play', 'open']);
  });
}
