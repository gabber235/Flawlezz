import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/composition/authoring/calculator.dart';
import 'package:learner_ui/composition/authoring/collection.dart';
import 'package:learner_ui/composition/authoring/recipe.dart';
import 'package:learner_ui/composition/authoring/supervisor.dart';
import 'package:learner_ui/composition/authoring/vetting.dart';
import 'package:learner_ui/composition/engine.dart';

typedef Json = Map<String, Object?>;

Json q(num value, String unit) => {'value': value, 'unit': unit};

Json step(String name, String operation, Json takes) => {
  'name': name,
  'operation': operation,
  'takes': takes,
};

Json recipe(
  String name, {
  int version = 1,
  required Json inputs,
  List<Object?> steps = const [],
  required Json outputs,
  List<Object?> checks = const [],
}) => {
  'name': name,
  'version': version,
  'inputs': inputs,
  'steps': steps,
  'outputs': outputs,
  'checks': checks,
};

/// Lower notes for a larger current, the reverse of any existing mapping.
Json fallingPitch({List<Object?>? checks}) => recipe(
  'fallingPitch',
  inputs: {
    'reading': {'unit': 'A', 'min': 0, 'max': 100},
  },
  steps: [
    step('tone', 'rescale', {
      'of': 'reading',
      'fromLow': q(0, 'A'),
      'fromHigh': q(4, 'A'),
      'toLow': q(880, 'Hz'),
      'toHigh': q(220, 'Hz'),
    }),
  ],
  outputs: {
    'hz': {'of': 'tone', 'unit': 'Hz'},
  },
  checks:
      checks ??
      [
        {
          'given': {'reading': q(2, 'A')},
          'output': 'hz',
          'expect': q(550, 'Hz'),
          'within': 1e-9,
        },
      ],
);

Json pendulum() => recipe(
  'pendulum',
  inputs: {
    'string': {'unit': 'cm', 'min': 10, 'max': 500},
    'release': {'unit': 'deg', 'min': -170, 'max': 170},
    'time': {'unit': 's', 'min': 0, 'max': 86400},
  },
  steps: [
    for (final (name, operation) in [
      ('swing', 'pendulumAngle'),
      ('bob', 'pendulumSpeed'),
    ])
      step(name, operation, {
        'length': 'string',
        'release': 'release',
        'gravity': q(9.81, 'm/s2'),
        'time': 'time',
      }),
  ],
  outputs: {
    'angle': {'of': 'swing', 'unit': 'rad'},
    'speed': {'of': 'bob', 'unit': 'm/s'},
  },
);

Recipe parse(Json json) => Recipe.parse(jsonEncode(json));

Matcher rejected(String part) => throwsA(
  isA<RecipeRejected>().having((e) => e.message, 'message', contains(part)),
);

Matcher amount(num value, String unit, [double within = 1e-9]) =>
    isA<Quantity>()
        .having((q) => q.unit, 'unit', unit)
        .having((q) => q.value, 'value', closeTo(value, within));

void main() {
  group('a lesson-local recipe', () {
    const builtIn = <String, Map<String, Object Function(Read)>>{
      'value@1': {},
      'clock@1': {},
    };
    final clock = {
      'clock@1': Memory(
        initial: const {'time': Quantity(0, 's')},
        step: (read, elapsed) => {
          'time': Quantity(
            (read('time') as Quantity).value + elapsed.inMicroseconds / 1e6,
            's',
          ),
        },
      ),
    };

    test('joins a running scene and follows the learner', () {
      final session = SceneSession(builtIn, {
        'meter': Part('value@1', {'amps': const Quantity(2, 'A')}),
        'note': Part('value@1', {'text': 'It will drop.'}),
      });
      final ticket = session.prepare(bindings: {'meter'});
      final pitch = parse(fallingPitch());

      session.edit({
        'meter': Part('value@1', {'amps': const Quantity(1000, 'mA')}),
      });
      session.define(pitch.fixtureDefinitions(pitch.localKind));
      session.edit({
        'tone': Part(pitch.localKind, {'reading': const Ref('meter', 'amps')}),
      }, ticket: ticket);

      expect(pitch.localKind, 'local/fallingPitch@1');
      expect(session.read('tone', 'hz'), amount(715, 'Hz'));
      session.edit({
        'meter': Part('value@1', {'amps': const Quantity(50, 'A')}),
      });
      expect(session.read('tone', 'hz'), amount(220, 'Hz'));
      expect(session.read('note', 'text'), 'It will drop.');
    });

    test('silences only its own output when a reading does not fit', () {
      final pitch = parse(fallingPitch());
      final session = SceneSession(
        {...builtIn, ...pitch.fixtureDefinitions(pitch.localKind)},
        {
          'meter': Part('value@1', {'amps': const Quantity(2, 'A')}),
          'tone': Part(pitch.localKind, {
            'reading': const Ref('meter', 'amps'),
          }),
        },
      );
      for (final (wrong, why) in [
        (const Quantity(2, 'ohm'), 'needs a measurement in A'),
        (const Quantity(-1, 'A'), 'outside the range'),
        (const Quantity(double.maxFinite, 'A'), 'outside the range'),
        ('two', 'needs a measurement in A'),
      ]) {
        session.edit({
          'meter': Part('value@1', {'amps': wrong}),
        });
        expect(
          session.read('tone', 'hz'),
          isA<Problem>().having((p) => p.message, 'message', contains(why)),
        );
        expect(session.read('meter', 'amps'), wrong);
      }
    });

    test('runs a pendulum from the scene clock', () {
      final swing = parse(pendulum());
      final session = SceneSession(builtIn, {
        'clock': Part('clock@1', {}),
        'bob': Part('value@1', {'string': const Quantity(1, 'm')}),
      }, memories: clock);
      session.define(swing.fixtureDefinitions(swing.localKind));
      session.edit({
        'swing': Part(swing.localKind, {
          'string': const Ref('bob', 'string'),
          'release': const Quantity(30, 'deg'),
          'time': const Ref('clock', 'time'),
        }),
      }, ticket: session.prepare(bindings: {'clock', 'bob'}));

      expect(session.read('swing', 'angle'), amount(math.pi / 6, 'rad'));
      session.advance(const Duration(milliseconds: 1500));
      final (angle, speed) = integrate(1, math.pi / 6, 1.5);
      expect(session.read('swing', 'angle'), amount(angle, 'rad', 1e-8));
      expect(session.read('swing', 'speed'), amount(speed, 'm/s', 1e-8));
    });
  });

  group('the pendulum', () {
    final swing = parse(pendulum());
    Quantity at(String output, num degrees, num seconds, [num metres = 1]) =>
        swing.observe(output, {
          'string': Quantity(metres, 'm'),
          'release': Quantity(degrees, 'deg'),
          'time': Quantity(seconds, 's'),
        });

    test('agrees with an independent integration for a minute', () {
      for (final (degrees, metres) in [(5, 1.0), (-90, 0.4), (170, 2.5)]) {
        for (final seconds in [0.3, 1.0, 7.7, 60.0]) {
          final (angle, speed) = integrate(
            metres,
            degrees * math.pi / 180,
            seconds,
          );
          final why = '$degrees degrees, $metres m, after $seconds s';
          expect(
            at('angle', degrees, seconds, metres).value,
            closeTo(angle, 1e-6),
            reason: why,
          );
          expect(
            at('speed', degrees, seconds, metres).value,
            closeTo(speed, 1e-6),
            reason: why,
          );
        }
      }
    });

    test('keeps its energy through a whole day', () {
      const height = 1.0; // Metres of string.
      final start = 9.81 * height * (1 - math.cos(math.pi / 2));
      for (var second = 0; second <= 86400; second += 997) {
        final angle = at('angle', 90, second).value;
        final speed = at('speed', 90, second).value;
        expect(
          speed * speed / 2 + 9.81 * height * (1 - math.cos(angle)),
          closeTo(start, 1e-9),
        );
      }
    });

    test('hangs still when released from the bottom', () {
      expect(at('angle', 0, 12).value, 0);
      expect(at('speed', 0, 12).value, 0);
    });

    test('refuses a release it does not model', () {
      final json = pendulum();
      ((json['inputs']! as Json)['release']! as Json)['max'] = 180;
      expect(() => parse(json), rejected('175 degrees'));
    });

    test('refuses to run longer than it stays accurate', () {
      final json = pendulum();
      ((json['inputs']! as Json)['time']! as Json)['max'] = 1e12;
      expect(() => parse(json), rejected('more swings'));
    });
  });

  group('wiring', () {
    Json wired(
      List<Object?> steps, {
      String of = 'x',
      String unit = 'A',
      num min = 0,
    }) => recipe(
      'trial',
      inputs: {
        'amps': {'unit': 'A', 'min': min, 'max': 10},
        'volts': {'unit': 'V', 'min': 1, 'max': 10},
      },
      steps: steps,
      outputs: {
        'result': {'of': of, 'unit': unit},
      },
    );

    test('combines units', () {
      final power = parse(
        wired([
          step('x', 'multiply', {'a': 'amps', 'b': 'volts'}),
        ], unit: 'W'),
      );
      final given = {
        'amps': const Quantity(500, 'mA'),
        'volts': const Quantity(6, 'V'),
      };
      expect(power.observe('result', given), amount(3, 'W'));
    });

    test('is refused with a reason the author can use', () {
      final cases = <(String, Json)>[
        (
          'no input or earlier step',
          wired([
            step('x', 'add', {'a': 'amps', 'b': 'y'}),
            step('y', 'add', {'a': 'amps', 'b': 'x'}),
          ]),
        ),
        (
          'no input or earlier step',
          wired([
            step('x', 'add', {'a': 'x', 'b': 'amps'}),
          ]),
        ),
        (
          'measure different things',
          wired([
            step('x', 'add', {'a': 'amps', 'b': 'volts'}),
          ]),
        ),
        (
          'unknown operation',
          wired([
            step('x', 'readFile', {'path': '/etc/passwd'}),
          ]),
        ),
        (
          'missing "b"',
          wired([
            step('x', 'add', {'a': 'amps'}),
          ]),
        ),
        (
          'unknown "c"',
          wired([
            step('x', 'add', {'a': 'amps', 'b': 'amps', 'c': 'amps'}),
          ]),
        ),
        (
          'name that is taken',
          wired([
            step('amps', 'add', {'a': 'amps', 'b': 'amps'}),
          ]),
        ),
        ('refers to "nothing"', wired([], of: 'nothing')),
        ('not something measured in V', wired([], of: 'amps', unit: 'V')),
        ('unknown unit "furlong"', wired([], of: 'amps', unit: 'furlong')),
        (
          'can be zero',
          wired([
            step('x', 'divide', {'a': 'volts', 'b': 'amps'}),
          ], unit: 'ohm'),
        ),
        (
          'can be negative',
          wired(
            [
              step('y', 'multiply', {'a': 'amps', 'b': 'volts'}),
              step('z', 'divide', {'a': 'y', 'b': q(1, 'W')}),
              step('x', 'squareRoot', {'of': 'z'}),
            ],
            unit: '1',
            min: -1,
          ),
        ),
        (
          'no unit for its square root',
          wired([
            step('x', 'squareRoot', {'of': 'amps'}),
          ]),
        ),
      ];
      for (final (why, json) in cases) {
        expect(() => parse(json), rejected(why), reason: why);
      }
    });

    test('never takes rad/s for Hz', () {
      final json = recipe(
        'spin',
        inputs: {
          'rate': {'unit': 'rad/s', 'min': 0, 'max': 10},
        },
        outputs: {
          'hz': {'of': 'rate', 'unit': 'Hz'},
        },
      );
      expect(() => parse(json), rejected('not something measured in Hz'));
    });

    test('is refused when its own check is wrong', () {
      final json = fallingPitch(
        checks: [
          {
            'given': {'reading': q(1, 'A')},
            'output': 'hz',
            'expect': q(330, 'Hz'),
            'within': 1,
          },
        ],
      );
      expect(() => parse(json), rejected('should be 330.0 Hz but is 715.0'));
    });
  });

  group('limits', () {
    test('bound the size of a recipe', () {
      Json chain(int steps) => recipe(
        'chain',
        inputs: {
          'x': {'unit': '1', 'min': 0, 'max': 1},
        },
        steps: [
          for (var i = 0; i < steps; i++)
            step('s$i', 'add', {
              'a': i == 0 ? 'x' : 's${i - 1}',
              'b': i == 0 ? 'x' : 's${i - 1}',
            }),
        ],
        outputs: {
          'y': {'of': 's${steps - 1}', 'unit': '1'},
        },
      );
      final longest = parse(chain(Recipe.maxSteps));
      expect(
        longest.observe('y', {'x': const Quantity(1, '1')}),
        amount(4294967296, '1'),
      );
      expect(() => parse(chain(Recipe.maxSteps + 1)), rejected('at most 32'));
      expect(
        () => Recipe.parse('[' * (Recipe.maxCharacters + 1)),
        rejected('at most 16384 characters'),
      );
    });

    test('refuse growth past finite numbers', () {
      final json = recipe(
        'blowUp',
        inputs: {
          'x': {'unit': '1', 'min': 0, 'max': 1e200},
        },
        steps: [
          step('y', 'multiply', {'a': 'x', 'b': 'x'}),
        ],
        outputs: {
          'y2': {'of': 'y', 'unit': '1'},
        },
      );
      expect(() => parse(json), rejected('beyond what can be calculated'));
      expect(
        () => Recipe.parse(jsonEncode(json).replaceAll('1e+200', '1e999')),
        rejected('finite number'),
      );
    });

    test('refuse anything that is not a recipe', () {
      for (final source in [
        '',
        'null',
        '[]',
        '{}',
        '{"name":',
        "import 'dart:io'; void main() => exit(0);",
        '[' * 16000,
      ]) {
        expect(
          () => Recipe.parse(source),
          throwsA(isA<RecipeRejected>()),
          reason: source.length > 60 ? 'deep nesting' : source,
        );
      }
    });
  });

  group('vetting', () {
    final source = jsonEncode(fallingPitch());

    test('returns a working recipe from its own isolate', () async {
      final verdict = await Vetting.start(source).verdict;
      final accepted = (verdict as Done<Recipe>).value;
      expect(accepted.source, Recipe.parse(source).source);
      expect(
        accepted.observe('hz', {'reading': const Quantity(0, 'A')}),
        amount(880, 'Hz'),
      );
    });

    test('explains invalid input', () async {
      for (final (bad, why) in [
        ('{"name": 3}', 'missing'),
        ('x' * (Recipe.maxCharacters + 1), 'at most'),
      ]) {
        final verdict = await Vetting.start(bad).verdict as Refused;
        expect(verdict.why, Refusal.invalid);
        expect(verdict.message, contains(why));
      }
    });

    test('stops at its time limit', () async {
      final verdict = await Vetting.start(source, limit: Duration.zero).verdict;
      expect((verdict as Refused).why, Refusal.timedOut);
    });

    test('stops when cancelled, and an answer stays final', () async {
      final cancelled = Vetting.start(source)..cancel();
      expect((await cancelled.verdict as Refused).why, Refusal.cancelled);

      final finished = Vetting.start(source);
      await finished.verdict;
      finished.cancel();
      expect(await finished.verdict, isA<Done<Recipe>>());
    });
  });

  group('the supervisor', () {
    test('replaces an isolate that hangs and really stops it', () async {
      final worker = Supervisor(
        misbehave,
        limit: const Duration(milliseconds: 500),
      );
      addTearDown(worker.close);
      final beats = ReceivePort();
      addTearDown(beats.close);
      var heard = 0;
      beats.listen((_) => heard++);

      final hanging = worker.run(beats.sendPort);
      final next = worker.run('fine');
      expect(await hanging.result, refused(Refusal.timedOut));
      expect((await next.result as Done).value, 'fine');
      expect(heard, greaterThan(0));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final settled = heard;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(heard, settled);
    });

    test(
      'survives a crash, a lost isolate and an unsendable request',
      () async {
        final worker = Supervisor(misbehave);
        addTearDown(worker.close);
        for (final bad in ['crash', 'exit', ReceivePort()]) {
          expect(await worker.run(bad).result, refused(Refusal.failed));
          expect((await worker.run('fine').result as Done).value, 'fine');
          if (bad is ReceivePort) bad.close();
        }
      },
    );

    test('bounds its queue, cancels and closes', () async {
      final worker = Supervisor(misbehave, maxWaiting: 2);
      final first = worker.run('first');
      final second = worker.run('second');
      final third = worker.run('third');
      expect(await worker.run('fourth').result, refused(Refusal.busy));
      first.cancel();
      second.cancel();
      expect(await first.result, refused(Refusal.cancelled));
      expect(await second.result, refused(Refusal.cancelled));
      expect((await third.result as Done).value, 'third');

      final late = worker.run('late');
      worker.close();
      expect(await late.result, refused(Refusal.cancelled));
      expect(await worker.run('after').result, refused(Refusal.cancelled));
    });
  });

  group('isolated evaluation', () {
    const builtIn = <String, Map<String, Object Function(Read)>>{'value@1': {}};
    Part meter(num amps) => Part('value@1', {'amps': Quantity(amps, 'A')});
    const input = {'reading': Ref('meter', 'amps')};
    final pitch = parse(fallingPitch());
    final kind = pitch.localKind;

    (SceneSession, Calculator) lesson([Work work = evaluateRecipe]) {
      final session = SceneSession(builtIn, {
        'meter': meter(2),
        'note': Part('value@1', {'text': 'It will drop.'}),
      });
      final worker = Supervisor(work, limit: const Duration(milliseconds: 500));
      addTearDown(worker.close);
      return (
        session,
        Calculator(session, worker, RecordedRecipes())..define(kind, pitch),
      );
    }

    Future<Change> addTone(SceneSession session, Calculator calculator) async =>
        (await calculator.add('tone', kind, input, ticket: session.prepare())
                as Done<Change>)
            .value;

    test('adds a part with its result and follows the learner', () async {
      final (session, calculator) = lesson();
      await addTone(session, calculator);
      expect(session.read('tone', 'hz'), amount(550, 'Hz'));
      expect(session.read('tone', isCurrent), true);

      session.edit({'meter': meter(1)});
      expect(session.read('tone', 'hz'), amount(550, 'Hz'));
      expect(session.read('tone', isCurrent), false);
      expect(await calculator.settle(), isEmpty);
      expect(session.read('tone', 'hz'), amount(715, 'Hz'));
      expect(session.read('tone', isCurrent), true);
    });

    test('adds one part in one change, also with everything guarded', () async {
      final (session, calculator) = lesson();
      final adding = calculator.add(
        'tone',
        kind,
        input,
        ticket: session.prepareEverything(),
      );
      expect(await adding, isA<Done<Change>>());
      expect(session.revision, 1);
      expect(session.history, hasLength(1));
      expect(session.history.single.touched, {'tone'});
      expect(session.read('tone', 'hz'), amount(550, 'Hz'));

      final outdated = session.prepareEverything();
      session.edit({'note': null});
      final before = (session.revision, session.parts);
      expect(
        await calculator.add('second', kind, input, ticket: outdated),
        refused(Refusal.stale),
      );
      expect((session.revision, session.parts), before);
    });

    test('leaves parts of the learner alone, whatever their name', () async {
      final (session, calculator) = lesson();
      final mine = Part('value@1', {'text': 'My own result'});
      session.edit({'tone result': mine});
      final added = await addTone(session, calculator);
      session.edit({'meter': meter(1)});
      await calculator.settle();
      session.undo(added);
      await calculator.settle();
      expect(session.parts['tone result'], mine);
      expect(session.authorOf('tone result'), Author.learner);
      expect(session.parts.keys, ['meter', 'note', 'tone result']);
    });

    test('never stands in the way of undo', () async {
      final (session, calculator) = lesson();
      final added = await addTone(session, calculator);
      final turned = session.edit({'meter': meter(1)});
      await calculator.settle();
      expect(session.history, [added, turned]);

      session.undo(turned);
      expect(session.read('tone', isCurrent), false);
      await calculator.settle();
      expect(session.read('tone', 'hz'), amount(550, 'Hz'));
      session.undo(added);
      expect(session.parts.keys, ['meter', 'note']);
      await addTone(session, calculator);
      expect(session.read('tone', 'hz'), amount(550, 'Hz'));
    });

    test('lets the tutor edit a part after its result was refreshed', () async {
      final (session, calculator) = lesson();
      await addTone(session, calculator);
      final ticket = session.prepare(bindings: {'tone'});
      session.edit({'meter': meter(1)});
      await calculator.settle();
      final claim = session.prepare(claims: {const Ref('tone', 'hz')});
      session.edit({'meter': meter(3)});
      expect(
        () => session.edit({
          'note': Part('value@1', {'text': 'It is 715 Hz.'}),
        }, ticket: claim),
        throwsA(
          isA<SceneConflict>().having(
            (c) => c.reason,
            'reason',
            ConflictReason.stale,
          ),
        ),
      );
      session.edit({'tone': null}, ticket: ticket);
    });

    test('recalculates when an input moves before delivery', () async {
      final (session, calculator) = lesson();
      final adding = calculator.add(
        'tone',
        kind,
        input,
        ticket: session.prepare(bindings: {'meter'}),
      );
      session.edit({'meter': meter(4)});
      expect(await adding, isA<Done<Change>>());
      expect(session.read('tone', 'hz'), amount(220, 'Hz'));

      session.edit({'meter': meter(3)});
      final refreshing = calculator.refresh('tone');
      session.edit({'meter': meter(1)});
      await refreshing;
      expect(session.read('tone', 'hz'), amount(715, 'Hz'));
    });

    test('drops a proposal whose ticket no longer holds', () async {
      for (final spoil in <void Function(SceneSession)>[
        (session) => session.interrupt(),
        (session) => session.edit({'note': null}),
        (session) {
          session.edit({'meter': null});
          session.edit({'meter': meter(2)});
        },
      ]) {
        final (session, calculator) = lesson();
        final adding = calculator.add(
          'tone',
          kind,
          input,
          ticket: session.prepare(
            claims: {const Ref('note', 'text')},
            bindings: {'meter'},
          ),
        );
        spoil(session);
        final before = session.parts;
        expect(await adding, refused(Refusal.stale));
        expect(session.parts, before);
      }
    });

    test('waits for a gesture but can follow it without writing', () async {
      final (session, calculator) = lesson();
      await addTone(session, calculator);
      session.beginGesture();
      session.preview({'meter': meter(4)});
      final revision = session.revision;
      final shown = await calculator.shown('tone') as Done;
      expect((shown.value as Map)['hz'], amount(220, 'Hz'));

      final outrun = calculator.shown('tone');
      session.preview({'meter': meter(3)});
      expect(await outrun, refused(Refusal.stale));
      final older = calculator.shown('tone');
      final newer = calculator.shown('tone');
      expect(await older, refused(Refusal.cancelled));
      expect(await newer, isA<Done<Object?>>());

      expect(await calculator.refresh('tone'), refused(Refusal.held));
      final adding = calculator.add(
        'second',
        kind,
        input,
        ticket: session.prepare(),
      );
      expect(await adding, refused(Refusal.held));
      expect(session.revision, revision);
      session.endGesture();
      await calculator.settle();
      expect(session.read('tone', 'hz'), amount(385, 'Hz'));
    });

    test('keeps the last scene through hangs, crashes and nonsense', () async {
      final (session, calculator) = lesson(unreliable);
      await addTone(session, calculator);
      for (final (amps, why) in [
        (10, Refusal.timedOut),
        (11, Refusal.failed),
        (12, Refusal.failed),
        (13, Refusal.failed),
        (14, Refusal.failed),
      ]) {
        session.edit({'meter': meter(amps)});
        final revision = session.revision;
        expect(await calculator.settle(), {'tone': refused(why)});
        expect(session.revision, revision);
        expect(session.read('tone', 'hz'), amount(550, 'Hz'));
        expect(session.read('tone', isCurrent), false);
      }
      session.edit({'meter': meter(1)});
      expect(await calculator.settle(), isEmpty);
      expect(session.read('tone', 'hz'), amount(715, 'Hz'));
    });

    test('reports an input that does not fit at once', () async {
      final (session, calculator) = lesson();
      await addTone(session, calculator);
      session.edit({
        'meter': Part('value@1', {'amps': const Quantity(2, 'ohm')}),
      });
      expect(session.read('tone', 'hz'), isA<Problem>());
      expect(await calculator.refresh('tone'), refused(Refusal.unavailable));
      session.edit({'meter': null});
      expect(session.read('tone', 'hz'), isA<Problem>());
      expect(
        await calculator.add('b', kind, input, ticket: session.prepare()),
        refused(Refusal.unavailable),
      );
    });

    test('refuses wrong wiring and a name in use', () async {
      final (session, calculator) = lesson();
      for (final (id, asked, inputs) in [
        ('tone', 'local/other@1', input),
        ('tone', kind, const {'wrong': Ref('meter', 'amps')}),
        ('tone', kind, const {'reading': 'two'}),
        ('note', kind, input),
      ]) {
        expect(
          await calculator.add(id, asked, inputs, ticket: session.prepare()),
          refused(Refusal.invalid),
        );
      }
      expect(session.history, isEmpty);
    });

    test('settles recipes that follow each other', () async {
      final (session, calculator) = lesson();
      final slower = parse(
        recipe(
          'octaveDown',
          inputs: {
            'tone': {'unit': 'Hz', 'min': 0, 'max': 2000},
          },
          steps: [
            step('half', 'divide', {'a': 'tone', 'b': q(2, '1')}),
          ],
          outputs: {
            'hz': {'of': 'half', 'unit': 'Hz'},
          },
        ),
      );
      calculator.define(slower.localKind, slower);
      final ticket = session.prepare();
      await calculator.add('z', kind, input, ticket: ticket);
      await calculator.add('a', slower.localKind, {
        'tone': const Ref('z', 'hz'),
      }, ticket: ticket);
      expect(session.read('a', 'hz'), amount(275, 'Hz'));
      session.edit({'meter': meter(4)});
      expect(await calculator.settle(), isEmpty);
      expect(session.read('a', 'hz'), amount(110, 'Hz'));
    });

    test('cancels everything on request and works afterwards', () async {
      final (session, calculator) = lesson();
      final adding = addTone(session, calculator);
      final failing = expectLater(adding, throwsA(isA<TypeError>()));
      calculator.cancel();
      await failing;
      expect(session.history, isEmpty);
      await addTone(session, calculator);
    });

    test('shows a restored scene before evaluating anything', () async {
      final (session, calculator) = lesson();
      await addTone(session, calculator);
      final recorded = RecordedRecipes({kind: Recipe.parse(pitch.source)});
      final restored = SceneSession.restore(
        {...builtIn, ...recorded.definitions},
        session.save(),
        memories: recorded.memories,
      );
      expect(restored.readOnly, isFalse);
      expect(restored.read('tone', 'hz'), amount(550, 'Hz'));

      final worker = Supervisor(evaluateRecipe);
      addTearDown(worker.close);
      restored.edit({'meter': meter(1)});
      await Calculator(restored, worker, recorded).settle();
      expect(restored.read('tone', 'hz'), amount(715, 'Hz'));
    });
  });

  group('the shared collection', () {
    // Synthetic recipes: how long work takes, and how long a trip takes.
    Json ratio(
      String name,
      String output, {
      int version = 1,
      String total = 'total',
      String rate = 'rate',
      num extra = 0,
      bool pause = false,
      num most = 1000,
    }) => recipe(
      name,
      version: version,
      inputs: {
        total: {'unit': 'items', 'min': 0, 'max': most},
        rate: {'unit': 'items/s', 'min': 1, 'max': 100},
        if (pause) 'pause': {'unit': 's', 'min': 0, 'max': 60},
      },
      steps: [
        step('work', 'divide', {'a': total, 'b': rate}),
        step('all', 'add', {'a': 'work', 'b': pause ? 'pause' : q(extra, 's')}),
      ],
      outputs: {
        output: {'of': 'all', 'unit': 's'},
      },
    );

    Check known(
      String output,
      num expected, {
      String total = 'total',
      String rate = 'rate',
      num? pause,
    }) => (
      given: {
        total: const Quantity(100, 'items'),
        rate: const Quantity(4, 'items/s'),
        if (pause != null) 'pause': Quantity(pause, 's'),
      },
      output: output,
      expect: Quantity(expected, 's'),
      within: 1e-9,
    );

    const builtIn = <String, Map<String, Object Function(Read)>>{'value@1': {}};

    RetainedLesson lesson(
      String kind,
      String output, {
      String total = 'total',
      String rate = 'rate',
      num expected = 25,
      Map<String, Object?> more = const {},
    }) => RetainedLesson(
      'uses $kind',
      {
        'belt': Part('value@1', {'rate': const Quantity(4, 'items/s')}),
        'job': Part(kind, {
          total: const Quantity(100, 'items'),
          rate: const Ref('belt', 'rate'),
          ...more,
        }),
        'caption': Part('value@1', {'shown': Ref('job', output)}),
      },
      [
        (
          reading: const Ref('caption', 'shown'),
          value: Quantity(expected, 's'),
          within: 1e-9,
        ),
      ],
    );

    SharedCollection published(
      SharedCollection to,
      Candidate candidate,
      List<RetainedLesson> lessons,
    ) {
      final review = to.review(candidate, lessons: lessons, builtIn: builtIn);
      expect(review.problems, isEmpty);
      return to.publish(review);
    }

    final queue = Candidate(
      parse(ratio('queueTime', 'wait')),
      references: [known('wait', 25)],
    );
    final queueLesson = lesson('shared/queueTime@1', 'wait');
    late final one = published(SharedCollection.empty, queue, [queueLesson]);

    final transfer = Candidate(
      parse(ratio('transferTime', 'takes', total: 'packets', rate: 'link')),
      references: [known('takes', 25, total: 'packets', rate: 'link')],
    );
    final transferLesson = lesson(
      'shared/transferTime@1',
      'takes',
      total: 'packets',
      rate: 'link',
    );
    late final two = published(one, transfer, [transferLesson, queueLesson]);

    Replacement queueInto(
      String total,
      String rate,
      String output,
      num pause,
    ) => Replacement(
      'shared/queueTime@1',
      inputs: {'total': total, 'rate': rate},
      outputs: {'wait': output},
      fixed: {'pause': Quantity(pause, 's')},
    );

    test('publishes a new capability only with evidence', () {
      final review = SharedCollection.empty.review(
        Candidate(queue.recipe, references: const []),
        lessons: const [],
      );
      expect(review.problems, ['No reference result covers "wait"']);
      expect(SharedCollection.empty.review(queue, lessons: const []).problems, [
        'No retained lesson uses shared/queueTime@1',
      ]);
      final wrong = SharedCollection.empty.review(
        Candidate(queue.recipe, references: [known('wait', 24)]),
        lessons: [queueLesson],
        builtIn: builtIn,
      );
      expect(wrong.problems.single, contains('should be 24 s but is 25.0 s'));
      expect(() => SharedCollection.empty.publish(wrong), throwsStateError);
    });

    test('a later edit to a proposal cannot redirect an unreviewed alias', () {
      final mappings = <Replacement>[];
      final review = one.review(
        Candidate(
          transfer.recipe,
          references: transfer.references,
          replaces: mappings,
        ),
        lessons: [transferLesson, queueLesson],
        builtIn: builtIn,
      );
      expect(review.passed, isTrue);
      mappings.add(queueInto('packets', 'link', 'takes', 0));
      expect(review.candidate.replaces, isEmpty);
      expect(one.publish(review).find('queueTime'), same(queue.recipe));
    });

    test('refuses a copy under another name', () {
      final copy = Candidate(
        parse(ratio('waiting', 'wait')),
        references: [known('wait', 25)],
      );
      expect(
        one.review(copy, lessons: [queueLesson], builtIn: builtIn).problems,
        contains('shared/queueTime@1 already does exactly this'),
      );
    });

    test('extends a recipe and leaves saved scenes on their version', () {
      final extended = Candidate(
        parse(ratio('queueTime', 'wait', version: 2, pause: true)),
        references: [known('wait', 30, pause: 5)],
        replaces: [queueInto('total', 'rate', 'wait', 0)],
      );
      final saved = one.pin(queueLesson.parts.values);
      final next = published(one, extended, [queueLesson]);

      expect(next.find('queueTime')!.version, 2);
      expect(next.exact('shared/queueTime@1'), same(queue.recipe));
      expect(saved.keys, ['shared/queueTime@1']);
      // The saved bundle is enough, without any collection.
      final restored = restorePinned(
        (jsonDecode(jsonEncode(saved)) as Map).cast<String, String>(),
      );
      final session = SceneSession({
        ...builtIn,
        for (final e in restored.entries) ...e.value.fixtureDefinitions(e.key),
      }, queueLesson.parts);
      expect(session.read('caption', 'shown'), amount(25, 's'));
    });

    test('merges overlapping recipes under both names', () {
      final merged = Candidate(
        parse(ratio('workTime', 'time', pause: true)),
        references: [known('time', 30, pause: 5)],
        replaces: [
          queueInto('total', 'rate', 'time', 0),
          const Replacement(
            'shared/transferTime@1',
            inputs: {'packets': 'total', 'link': 'rate'},
            outputs: {'takes': 'time'},
            fixed: {'pause': Quantity(0, 's')},
          ),
        ],
      );
      expect(
        two.review(merged, lessons: [queueLesson], builtIn: builtIn).problems,
        ['No retained lesson uses shared/transferTime@1'],
      );
      final next = published(two, merged, [queueLesson, transferLesson]);
      for (final name in ['workTime', 'queueTime', 'transferTime']) {
        expect(next.find(name)!.sharedKind, 'shared/workTime@1');
      }
      expect(next.exact('shared/transferTime@1'), isNotNull);

      final revival = Candidate(
        parse(ratio('queueTime', 'wait', version: 2, extra: 1)),
        references: [known('wait', 26)],
      );
      expect(next.review(revival, lessons: const []).problems, [
        '"queueTime" was merged into "workTime"',
      ]);
    });

    test('refuses a replacement that changes earlier work', () {
      Iterable<String> problems(Json json, Replacement replacement) => one
          .review(
            Candidate(
              parse(json),
              references: [known('wait', 25, pause: 0)],
              replaces: [replacement],
            ),
            lessons: [queueLesson],
            builtIn: builtIn,
          )
          .problems;
      final next = ratio('queueTime', 'wait', version: 2, pause: true);

      expect(
        problems(next, queueInto('total', 'rate', 'wait', 1)).single,
        contains('"wait" differs from "wait" at total'),
      );
      expect(
        problems(next, queueInto('total', 'rate', 'wait', 61)).single,
        contains('does not suit "pause"'),
      );
      expect(
        problems(next, queueInto('rate', 'total', 'wait', 0)),
        contains(contains('measure different things')),
      );
      expect(
        problems(
          ratio('queueTime', 'wait', version: 2, pause: true, most: 500),
          queueInto('total', 'rate', 'wait', 0),
        ).single,
        contains('accepts less'),
      );
      expect(
        problems(
          ratio('queueTime', 'wait', version: 3, pause: true),
          queueInto('total', 'rate', 'wait', 0),
        ).single,
        'The next version of "queueTime" is 2',
      );
    });

    test('notices a retained lesson that no longer holds', () {
      final review = one.review(
        transfer,
        lessons: [
          transferLesson,
          lesson('shared/queueTime@1', 'wait', expected: 26),
        ],
        builtIn: builtIn,
      );
      expect(review.problems.single, contains('should be 26 s but is 25.0 s'));
    });

    test('only publishes onto the state that was reviewed', () {
      final review = SharedCollection.empty.review(
        transfer,
        lessons: [transferLesson],
        builtIn: builtIn,
      );
      expect(review.passed, isTrue);
      expect(() => one.publish(review), throwsStateError);
    });

    test('refuses a saved recipe stored under another version', () {
      expect(
        () => restorePinned({'shared/queueTime@2': queue.recipe.source}),
        rejected('holds shared/queueTime@1 instead'),
      );
    });
  });
}

Matcher refused(Refusal why) => isA<Refused>().having((r) => r.why, 'why', why);

Object? misbehave(Object? request) {
  switch (request) {
    case final SendPort heartbeat:
      while (true) {
        final wait = Stopwatch()..start();
        while (wait.elapsedMilliseconds < 5) {}
        heartbeat.send(null);
      }
    case 'crash':
      throw StateError('broken');
    case 'exit':
      Isolate.exit();
    default:
      return request;
  }
}

/// Fails in its own way for each current from 10 to 14 A.
Object? unreliable(Object? request) {
  final (_, given) = request! as (Recipe, Map<String, Quantity>);
  return switch (given['reading']!.value) {
    10 => () {
      while (true) {}
    }(),
    11 => throw StateError('broken'),
    12 => 'nonsense',
    13 => {'hz': const Quantity(5000, 'Hz')},
    14 => {'hz': const Quantity(double.nan, 'Hz')},
    _ => evaluateRecipe(request),
  };
}

/// A classic fourth order integration, unrelated to the closed form under
/// test. Returns the angle and the speed along the arc.
(double, double) integrate(double length, double release, double seconds) {
  const step = 1 / 4000;
  final count = (seconds / step).round();
  double pull(double angle) => -9.81 / length * math.sin(angle);
  var (angle, rate) = (release, 0.0);
  for (var i = 0; i < count; i++) {
    final (a1, r1) = (rate, pull(angle));
    final (a2, r2) = (rate + step / 2 * r1, pull(angle + step / 2 * a1));
    final (a3, r3) = (rate + step / 2 * r2, pull(angle + step / 2 * a2));
    final (a4, r4) = (rate + step * r3, pull(angle + step * a3));
    angle += step / 6 * (a1 + 2 * a2 + 2 * a3 + a4);
    rate += step / 6 * (r1 + 2 * r2 + 2 * r3 + r4);
  }
  return (angle, rate * length);
}
