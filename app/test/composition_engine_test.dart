import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:learner_ui/composition/engine.dart';

Quantity _quantity(Object value, String unit) => switch (value) {
  Quantity() when value.unit == unit => value,
  _ => throw Problem('Expected $unit'),
};

final Definitions _definitions = {
  'value@1': {},
  'text@1': {'words': (read) => (read('text') as String).split(' ')},
  // Independent outputs, so it can feed the meter that feeds it.
  'load@1': {
    'resistance': (read) => read('setting'),
    'power': (read) =>
        Quantity(12 * _quantity(read('current'), 'A').value, 'W'),
  },
  'meter@1': {
    'amps': (read) {
      num total = 0;
      for (final branch in read('branches') as List) {
        final ohms = _quantity(branch as Object, 'ohm').value;
        if (ohms == 0) throw const Problem('A short circuit');
        total += 12 / ohms;
      }
      return Quantity(total, 'A');
    },
  },
  'tone@1': {
    'hz': (read) {
      final high = read('high') as Quantity;
      final input = _quantity(read('input'), high.unit);
      return Quantity(220 + 440 * input.value / high.value, 'Hz');
    },
  },
  'caught@1': {
    'state': (read) {
      try {
        return read('input');
      } on Problem {
        return 'silent';
      }
    },
  },
  'queue@1': {'shipped': (read) => 100 - (read('waiting') as num)},
  'recorder@1': {},
};

final Map<String, Memory> _memories = {
  'queue@1': Memory(
    initial: const {'waiting': 100},
    step: (read, elapsed) {
      final rate = _quantity(read('rate'), 'items/s').value;
      final seconds = elapsed.inMicroseconds / 1e6;
      return {
        'waiting': math.max<num>(0, (read('waiting') as num) - rate * seconds),
      };
    },
  ),
  'recorder@1': Memory(
    initial: const {'samples': <Object>[]},
    step: (read, elapsed) => {
      'samples': [...read('samples') as List, read('input')],
    },
  ),
};

Quantity _ohm(num value) => Quantity(value, 'ohm');
Part _knob(num ohms) => Part('value@1', {'r': _ohm(ohms)});
Object _savedKnob(num ohms) =>
    (jsonDecode(_session({'k': _knob(ohms)}).save())
            as Map)['scene']['parts']['k']
        as Object;
Part _meter(List<Object> branches) => Part('meter@1', {'branches': branches});
Part _tone(String part, String name, [String unit = 'A']) =>
    Part('tone@1', {'input': Ref(part, name), 'high': Quantity(4, unit)});
Part _text(String text) => Part('text@1', {'text': text});
Part _rate(num value) => Part('value@1', {'speed': Quantity(value, 'items/s')});
Part _queue() => Part('queue@1', {'rate': const Ref('rate', 'speed')});

SceneSession _session(Map<String, Part> parts) =>
    SceneSession(_definitions, parts, memories: _memories);

SceneSession _circuit() => _session({
  'knob': _knob(12),
  'meter': _meter([const Ref('knob', 'r')]),
  'note': _text('It will double'),
});

SceneSession _reopen(SceneSession session) =>
    SceneSession.restore(_definitions, session.save(), memories: _memories);

const _amps = Ref('meter', 'amps');

Matcher _refuses(ConflictReason reason) => throwsA(
  isA<SceneConflict>()
      .having((e) => e.reason, 'reason', reason)
      .having((e) => e.message, 'message', isNotEmpty),
);

Matcher _problem([String? containing]) => isA<Problem>().having(
  (p) => p.message,
  'message',
  contains(containing ?? ''),
);

void main() {
  group('readings', () {
    test('follow names, so mutual parts are fine and long chains resolve', () {
      final scene = _session({
        'knob': _knob(12),
        'load': Part('load@1', {
          'setting': const Ref('knob', 'r'),
          'current': _amps,
        }),
        'meter': _meter([const Ref('load', 'resistance')]),
        'n0': _knob(10),
        for (var i = 1; i <= 200; i++)
          'n$i': Part('value@1', {'r': Ref('n${i - 1}', 'r')}),
      });
      expect(scene.read('load', 'power'), const Quantity(12, 'W'));
      expect(scene.read('n200', 'r'), _ohm(10));
    });

    test('report a real loop for every member, whichever is read first', () {
      Map<String, Part> loop() => {
        'a': Part('caught@1', {'input': const Ref('b', 'state')}),
        'b': Part('caught@1', {'input': const Ref('a', 'state')}),
        'outside': Part('caught@1', {'input': const Ref('a', 'state')}),
      };
      for (final first in ['a', 'b', 'outside']) {
        final scene = _session(loop())..read(first, 'state');
        expect(scene.read('a', 'state'), _problem('depends on itself'));
        expect(scene.read('b', 'state'), _problem('depends on itself'));
        expect(scene.read('outside', 'state'), 'silent');
      }
    });

    test('resolve nested references and keep unlike problems local', () {
      final scene = _session({
        'knob': _knob(0),
        'meter': _meter([const Ref('knob', 'r')]),
        'tone': _tone('meter', 'amps'),
        'view': Part('value@1', {
          'layout': {
            'marks': [const Ref('knob', 'r'), 3],
          },
        }),
      });
      expect(scene.read('view', 'layout'), {
        'marks': [_ohm(0), 3],
      });
      expect(scene.read('meter', 'amps'), _problem('short circuit'));
      expect((scene.read('tone', 'hz') as Problem).source, _amps);
      expect(scene.read('nobody', 'home'), _problem('no part'));
      expect(scene.read('knob', 'colour'), _problem('colour'));
    });

    test('cannot be mutated, nor can the inputs they came from', () {
      final branches = <Object>[_ohm(6)];
      final scene = _session({'meter': _meter(branches), 'note': _text('a b')});
      branches.clear();
      expect(scene.read('meter', 'amps'), const Quantity(2, 'A'));
      expect(
        () => (scene.read('note', 'words') as List).clear(),
        throwsUnsupportedError,
      );
      expect(() => scene.parts.clear(), throwsUnsupportedError);
      expect(
        () => (scene.parts['meter']!.inputs['branches'] as List).clear(),
        throwsUnsupportedError,
      );
    });

    test('turn a crashing or malformed definition into a problem', () {
      final scene = SceneSession(
        {
          'odd@1': {
            'crash': (read) => (read('text') as num) + 1,
            'infinite': (_) => double.infinity,
            'foreign': (_) => DateTime(2026),
            'fine': (read) => read('text'),
          },
        },
        {
          'odd': Part('odd@1', {'text': 'hello'}),
        },
      );
      final crash = scene.read('odd', 'crash') as Problem;
      expect(crash.cause, isA<TypeError>());
      expect(scene.read('odd', 'infinite'), _problem('finite'));
      expect(scene.read('odd', 'foreign'), _problem('DateTime'));
      expect(scene.read('odd', 'fine'), 'hello');
    });
  });

  group('delivery', () {
    test('a live binding follows the knob, a claim about it is dropped', () {
      final scene = _circuit();
      final link = scene.prepare(bindings: {'meter'});
      final claim = scene.prepare(claims: {_amps});
      expect(claim.readings[_amps], const Quantity(1, 'A'));

      final turn = scene.edit({'knob': _knob(6)});
      void hint() => scene.edit({'hint': _text('One amp')}, ticket: claim);
      expect(hint, _refuses(ConflictReason.stale));
      scene.edit({'tone': _tone('meter', 'amps')}, ticket: link);
      expect(scene.read('tone', 'hz'), const Quantity(440, 'Hz'));

      scene.undo(turn);
      expect(scene.read('meter', 'amps'), const Quantity(1, 'A'));
      expect(hint, _refuses(ConflictReason.stale));
    });

    test('a claim survives an unrelated edit', () {
      final scene = _circuit();
      final claim = scene.prepare(claims: {_amps});
      scene.edit({'note': _text('I predict double')});
      scene.edit({'hint': _text('One amp')}, ticket: claim);
      expect(scene.authorOf('hint'), Author.tutor);
      expect(scene.authorOf('note'), Author.learner);
      expect(scene.authorOf('knob'), isNull);
    });

    test('a claim that something is absent or looped is guarded too', () {
      final scene = _session({
        'a': Part('value@1', {'r': const Ref('b', 'r')}),
        'b': Part('value@1', {'r': const Ref('a', 'r')}),
      });
      final absent = scene.prepare(claims: {const Ref('fuse', 'r')});
      final looped = scene.prepare(claims: {const Ref('b', 'r')});
      scene.edit({'fuse': _knob(1)});
      scene.edit({'a': _knob(2)});
      for (final ticket in [absent, looped]) {
        expect(
          () => scene.edit({'hint': _text('Look')}, ticket: ticket),
          _refuses(ConflictReason.stale),
        );
      }
    });

    test('a replaced part refuses old connections, even undeclared ones', () {
      final scene = _circuit();
      final declared = scene.prepare(bindings: {'meter'});
      final undeclared = scene.prepare();
      scene.edit({'meter': null});
      scene.edit({
        'meter': _meter([_ohm(3)]),
      });
      for (final ticket in [declared, undeclared]) {
        expect(
          () => scene.edit({'tone': _tone('meter', 'amps')}, ticket: ticket),
          _refuses(ConflictReason.stale),
        );
      }
    });

    test('the same tutor cannot overwrite with an older reply', () {
      final scene = _circuit();
      final ticket = scene.prepare();
      final older = scene.prepare();
      scene.edit({'example': _text('He run')}, ticket: ticket);
      for (final late in [ticket, older]) {
        expect(
          () => scene.edit({'example': _text('Old reply')}, ticket: late),
          _refuses(ConflictReason.stale),
        );
      }
      // A later step of the same reply may point at what it just added.
      scene.edit({
        'mark': Part('value@1', {'at': const Ref('example', 'text')}),
      }, ticket: ticket);
      expect(scene.read('mark', 'at'), 'He run');
    });

    test('interrupting ends the turn, and tickets stay in their session', () {
      final scene = _circuit();
      final before = scene.save();
      final interrupted = scene.prepare();
      scene.interrupt();
      final foreign = _circuit().prepare();
      for (final ticket in [interrupted, foreign]) {
        expect(
          () => scene.edit({'brake': _knob(5)}, ticket: ticket),
          _refuses(ConflictReason.stale),
        );
      }
      expect(scene.save(), before);
    });

    test('the whole revision can be guarded', () {
      final scene = _circuit();
      final ticket = scene.prepareEverything();
      scene.edit({'fuse': _knob(1)});
      expect(
        () => scene.edit({'hint': _text('Three parts')}, ticket: ticket),
        _refuses(ConflictReason.stale),
      );
    });

    test('a retry returns the first result, even after undo', () {
      final scene = _circuit();
      final ticket = scene.prepare();
      final patch = {'tone': _tone('meter', 'amps')};
      final first = scene.edit(patch, ticket: ticket, operationId: 'op');
      scene.interrupt();
      expect(scene.edit(patch, ticket: ticket, operationId: 'op'), first);
      scene.undo(first);
      expect(scene.edit(patch, ticket: ticket, operationId: 'op'), first);
      expect(scene.parts, isNot(contains('tone')));
      expect(
        () => scene.edit(
          {'tone': null},
          ticket: scene.prepare(),
          operationId: 'op',
        ),
        _refuses(ConflictReason.invalid),
      );
    });
  });

  group('validation', () {
    test('a tutor batch that breaks something has no effect at all', () {
      final scene = _circuit();
      final before = scene.save();
      final broken = <Map<String, Part?>>[
        {'ok': _text('Fine'), 'tone': _tone('meter', 'amps', 'V')},
        {'tone': _tone('meter', 'volts')},
        {'tone': _tone('gone', 'amps')},
        {'new': Part('unknown@1', {})},
        {
          'meter': Part('meter@1', {'branches': [], 'amps': 12}),
        },
        {
          'knob': Part('value@1', {'r': const Ref('knob', 'r')}),
        },
        {'knob': null, 'extra': _text('Oops')},
      ];
      for (final patch in broken) {
        expect(
          () => scene.edit(patch, ticket: scene.prepare()),
          _refuses(ConflictReason.invalid),
          reason: '$patch',
        );
      }
      expect(scene.save(), before);
    });

    test('a learner may make a mistake, but not a malformed part', () {
      final scene = _circuit();
      scene.edit({'knob': null});
      expect(scene.read('meter', 'amps'), _problem('no part'));
      expect(scene.read('note', 'words'), hasLength(3));
      expect(
        () => scene.edit({'x': Part('unknown@1', {})}),
        _refuses(ConflictReason.invalid),
      );
      expect(
        () => Part('value@1', {'when': DateTime(2026)}),
        _refuses(ConflictReason.invalid),
      );
      expect(
        () => Part('value@1', {'r': double.nan}),
        _refuses(ConflictReason.invalid),
      );
    });

    test('a tutor can annotate a setup that was already broken', () {
      final scene = _circuit();
      scene.edit({'knob': _knob(0)});
      scene.edit({
        'meter': Part('meter@1', {
          'branches': [const Ref('knob', 'r')],
          'label': 'Your meter',
        }),
        'tone': _tone('meter', 'amps'),
      }, ticket: scene.prepare());
      expect(scene.read('meter', 'label'), 'Your meter');
      expect(scene.read('tone', 'hz'), _problem('short circuit'));
      // It may not swap a working reading for one that is broken.
      scene.edit({
        'other': _tone('spare', 'amps'),
        'spare': _meter([_ohm(6)]),
      });
      expect(
        () => scene.edit({
          'other': _tone('meter', 'amps'),
        }, ticket: scene.prepare()),
        _refuses(ConflictReason.invalid),
      );
    });
  });

  group('undo', () {
    test('goes back step by step and restores authorship', () {
      final scene = _circuit();
      final tutor = scene.edit({'knob': _knob(6)}, ticket: scene.prepare());
      final learner = scene.edit({'knob': _knob(3)});
      final revision = scene.revision;
      expect(() => scene.undo(tutor), _refuses(ConflictReason.laterWork));
      scene.undo(learner);
      expect(scene.authorOf('knob'), Author.tutor);
      scene.undo(tutor);
      expect(scene.authorOf('knob'), isNull);
      expect(scene.read('knob', 'r'), _ohm(12));
      expect(scene.revision, revision + 2);
      expect(() => scene.undo(tutor), _refuses(ConflictReason.laterWork));
    });

    test('removes the sound and keeps later work', () {
      final scene = _circuit();
      final sound = scene.edit({
        'tone': _tone('meter', 'amps'),
      }, ticket: scene.prepare());
      scene.edit({'knob': _knob(6)});
      final plot = scene.edit({
        'plot': Part('value@1', {'sample': const Ref('tone', 'hz')}),
      });
      expect(() => scene.undo(sound), _refuses(ConflictReason.laterWork));
      expect(scene.read('plot', 'sample'), const Quantity(440, 'Hz'));
      scene.undo(plot);
      scene.undo(sound);
      expect(scene.parts, isNot(contains('tone')));
      expect(scene.read('meter', 'amps'), const Quantity(2, 'A'));
    });

    test('never deletes a sentence the learner corrected', () {
      final scene = _circuit();
      final prompt = scene.edit({
        'example': _text('He run'),
      }, ticket: scene.prepare());
      scene.edit({'example': _text('He runs')});
      expect(() => scene.undo(prompt), _refuses(ConflictReason.laterWork));
      expect(scene.read('example', 'text'), 'He runs');
    });

    test('can bring back an earlier mistake and a deleted part', () {
      final scene = _circuit();
      scene.edit({'knob': _knob(0)});
      final repair = scene.edit({'knob': _knob(6)});
      scene.undo(repair);
      expect(scene.read('meter', 'amps'), _problem('short circuit'));

      final link = scene.prepare(bindings: {'note'});
      final removal = scene.edit({'note': null});
      scene.undo(removal);
      expect(scene.read('note', 'text'), 'It will double');
      expect(
        () => scene.edit({
          'mark': Part('value@1', {'at': const Ref('note', 'text')}),
        }, ticket: link),
        _refuses(ConflictReason.stale),
      );
    });
  });

  group('gesture', () {
    test('previews coherently, holds other writes and commits once', () {
      final scene = _circuit();
      final sound = scene.edit({
        'tone': _tone('meter', 'amps'),
      }, ticket: scene.prepare());
      final live = scene.prepare(bindings: {'meter'});
      final before = scene.save();
      final revision = scene.revision;

      scene.beginGesture();
      scene.preview({'knob': _knob(4)});
      scene.preview({'knob': _knob(6)});
      expect(scene.dragging, isTrue);
      expect(scene.parts['knob'], _knob(6));
      expect(scene.read('meter', 'amps'), const Quantity(2, 'A'));
      expect(scene.read('tone', 'hz'), const Quantity(440, 'Hz'));
      expect(scene.save(), before);
      // The model must hear about the committed scene, never the draft.
      expect(
        scene.prepare(claims: {_amps}).readings[_amps],
        const Quantity(1, 'A'),
      );
      void deliver() =>
          scene.edit({'second': _tone('meter', 'amps')}, ticket: live);
      expect(deliver, _refuses(ConflictReason.held));
      expect(() => scene.undo(sound), _refuses(ConflictReason.held));

      final change = scene.endGesture()!;
      expect(change.touched, {'knob'});
      expect(scene.revision, revision + 1);
      deliver();
      expect(scene.read('second', 'hz'), const Quantity(440, 'Hz'));
    });

    test('leaves nothing behind when cancelled or unmoved', () {
      final scene = _circuit();
      final claim = scene.prepare(claims: {_amps});
      scene.beginGesture();
      scene.preview({'knob': _knob(6)});
      expect(scene.endGesture(cancel: true), isNull);
      scene.beginGesture();
      scene.preview({'knob': _knob(12)});
      expect(scene.endGesture(), isNull);
      expect(scene.endGesture(), isNull);
      expect(scene.revision, 0);
      scene.edit({'hint': _text('One amp')}, ticket: claim);
    });

    test('a stale reply is dropped rather than deferred', () {
      final scene = _circuit();
      final claim = scene.prepare(claims: {_amps});
      scene.edit({'knob': _knob(6)});
      scene.beginGesture();
      expect(
        () => scene.edit({'hint': _text('One amp')}, ticket: claim),
        _refuses(ConflictReason.stale),
      );
    });

    test('lets time pass underneath', () {
      final scene = _session({'rate': _rate(2), 'stock': _queue()});
      scene.beginGesture();
      scene.preview({'rate': _rate(5)});
      scene.advance(const Duration(seconds: 1));
      expect(scene.read('stock', 'waiting'), 98);
      expect(scene.read('rate', 'speed'), const Quantity(5, 'items/s'));
      scene.endGesture();
      scene.advance(const Duration(seconds: 1));
      expect(scene.read('stock', 'waiting'), 93);
    });
  });

  group('memory', () {
    test('elapsed time spares a claim about the rate, not about the stock', () {
      final scene = _session({'rate': _rate(2), 'stock': _queue()});
      final faster = scene.edit({'rate': _rate(5)});
      final rate = scene.prepare(claims: {const Ref('rate', 'speed')});
      final shipped = scene.prepare(claims: {const Ref('stock', 'shipped')});
      scene.advance(const Duration(seconds: 3));
      scene.edit({'hint': _text('Five per second')}, ticket: rate);
      expect(
        () => scene.edit({'other': _text('None shipped')}, ticket: shipped),
        _refuses(ConflictReason.stale),
      );
      scene.undo(faster);
      expect(scene.read('rate', 'speed'), const Quantity(2, 'items/s'));
      expect(scene.read('stock', 'waiting'), 85);
      expect(scene.time, const Duration(seconds: 3));
    });

    test('belongs to one part and starts from an explicit value', () {
      final scene = _session({
        'rate': _rate(2),
        'a': _queue(),
        'b': Part(
          'queue@1',
          {'rate': const Ref('rate', 'speed')},
          memory: {'waiting': 10},
        ),
      });
      scene.advance(const Duration(seconds: 1));
      // An edit made from an old copy keeps the running memory.
      scene.edit({
        'b': Part(
          'queue@1',
          {'rate': const Ref('rate', 'speed'), 'label': 'B'},
          memory: {'waiting': 10},
        ),
      });
      expect(scene.read('a', 'waiting'), 98);
      expect(scene.read('b', 'waiting'), 8);
      expect(
        () => scene.edit({
          'c': Part('queue@1', {}, memory: {'typo': 1}),
        }),
        _refuses(ConflictReason.invalid),
      );
    });

    test('a recorder samples each change of its input and nothing else', () {
      final scene = _circuit();
      scene.edit({
        'plot': Part('recorder@1', {'input': const Ref('knob', 'r')}),
      });
      scene.edit({'knob': _knob(3)});
      scene.edit({'note': _text('Unrelated')});
      scene.edit({'knob': _knob(5)});
      scene.edit({'knob': _knob(4)});
      expect(scene.read('plot', 'samples'), [
        _ohm(12),
        _ohm(3),
        _ohm(5),
        _ohm(4),
      ]);
    });

    test('a failed behavior stops alone until its cause is repaired', () {
      final scene = _session({
        'rate': _rate(2),
        'stock': _queue(),
        'other': _queue(),
        'spare': _rate(1),
      });
      scene.edit({
        'stock': Part('queue@1', {'rate': const Ref('spare', 'speed')}),
      });
      scene.edit({'spare': null});
      scene.advance(const Duration(seconds: 1));
      expect(scene.read('stock', 'shipped'), _problem('no part'));
      expect(scene.read('other', 'waiting'), 98);

      final reopened = _reopen(scene);
      for (final s in [scene, reopened]) {
        s.edit({'note': _text('Unrelated')});
        expect(s.read('stock', 'waiting'), _problem('no part'));
        s.edit({'spare': _rate(1)});
        s.advance(const Duration(seconds: 1));
        expect(s.read('stock', 'waiting'), 99);
      }
    });

    test('refuses to run backwards', () {
      expect(
        () => _circuit().advance(const Duration(seconds: -1)),
        _refuses(ConflictReason.invalid),
      );
    });
  });

  group('moments', () {
    test('stay readable while the live scene moves on', () {
      final scene = _circuit();
      final trial = scene.remember(
        context: {'view': 'platform', 'target': _amps},
      );
      scene.edit({'knob': _knob(6)});
      expect(trial.read('meter', 'amps'), const Quantity(1, 'A'));
      expect(trial.context['target'], _amps);
      expect(scene.read('meter', 'amps'), const Quantity(2, 'A'));
    });

    test('going back restores time, ends the turn and leaves a way back', () {
      final scene = _session({'rate': _rate(2), 'stock': _queue()});
      final start = scene.remember();
      final faster = scene.edit({'rate': _rate(5)});
      scene.advance(const Duration(seconds: 2));
      final pending = scene.prepare();
      final revision = scene.revision;

      final today = scene.returnTo(start);
      expect(scene.read('stock', 'waiting'), 100);
      expect(scene.time, Duration.zero);
      expect(scene.revision, greaterThan(revision));
      expect(
        () => scene.edit({'hint': _text('Late')}, ticket: pending),
        _refuses(ConflictReason.stale),
      );
      expect(() => scene.undo(faster), _refuses(ConflictReason.laterWork));

      scene.returnTo(today);
      expect(scene.read('stock', 'waiting'), 90);
      scene.undo(faster);
      expect(scene.read('rate', 'speed'), const Quantity(2, 'items/s'));
    });
  });

  group('restoring', () {
    test('keeps work, history, moments and retries', () {
      final scene = _session({
        'rate': _rate(2),
        'stock': _queue(),
        // Learner data that looks like the storage form of a reference.
        'odd': Part('value@1', {
          'data': {
            'ref': ['a', 'b'],
          },
        }),
      });
      scene.remember(context: {'view': 'start'});
      final patch = {'rate': _rate(5)};
      scene.edit(patch, operationId: 'faster');
      scene.advance(const Duration(milliseconds: 1500));
      final old = scene.prepare();

      final reopened = _reopen(scene);
      expect(reopened.save(), scene.save());
      expect(reopened.parts, scene.parts);
      expect(reopened.read('stock', 'waiting'), 92.5);
      expect(reopened.read('odd', 'data'), {
        'ref': ['a', 'b'],
      });
      expect(reopened.moments.single.read('stock', 'waiting'), 100);
      expect(reopened.moments.single.context, {'view': 'start'});

      final revision = reopened.revision;
      final retried = reopened.edit(patch, operationId: 'faster');
      expect(retried, reopened.history.single);
      expect(reopened.revision, revision);
      expect(
        () => reopened.edit({'hint': _text('Late')}, ticket: old),
        _refuses(ConflictReason.stale),
      );
      reopened.undo(retried);
      expect(reopened.read('rate', 'speed'), const Quantity(2, 'items/s'));
      expect(reopened.authorOf('rate'), isNull);
    });

    test('opens read only without the exact definitions', () {
      final saved = _circuit().save();
      final missing = {..._definitions}..remove('meter@1');
      final altered = {
        ..._definitions,
        'meter@1': {'volts': (Read read) => 12},
      };
      for (final definitions in [missing, altered]) {
        final scene = SceneSession.restore(definitions, saved);
        expect(scene.readOnly, isTrue);
        expect(scene.unavailable, {'meter@1'});
        expect(scene.read('meter', 'amps'), _problem('unavailable'));
        expect(scene.read('meter', 'volts'), isA<Problem>());
        expect(scene.read('note', 'text'), 'It will double');
        expect(
          () => scene.edit({'note': _text('Changed')}),
          _refuses(ConflictReason.readOnly),
        );
        expect(scene.beginGesture, _refuses(ConflictReason.readOnly));
        final again = SceneSession.restore(_definitions, scene.save());
        expect(again.read('meter', 'amps'), const Quantity(1, 'A'));
      }
      final late = SceneSession.restore(missing, saved)
        ..define({'meter@1': _definitions['meter@1']!});
      expect(late.readOnly, isFalse);
      expect(late.read('meter', 'amps'), const Quantity(1, 'A'));
    });

    test('refuses damaged text', () {
      final saved = jsonDecode(_circuit().save()) as Map<String, dynamic>;
      for (final text in [
        '',
        '[]',
        '{}',
        jsonEncode({...saved, 'format': 99}),
        jsonEncode({...saved, 'scene': 4}),
        jsonEncode({...saved}..remove('history')),
      ]) {
        expect(
          () => SceneSession.restore(_definitions, text),
          _refuses(ConflictReason.invalid),
          reason: text,
        );
      }
    });
  });

  group('a bounded save', () {
    const limit = 262144;
    int size(String text) => utf8.encode(text).length;
    SceneSession open(String saved) =>
        SceneSession.restore(_definitions, saved, memories: _memories);

    // Multibyte text, so characters and bytes differ.
    SceneSession long() {
      final scene = _session({
        'knob': _knob(1),
        'meter': _meter([const Ref('knob', 'r')]),
        'note': _text(''),
        'rate': _rate(2),
        'stock': _queue(),
      });
      scene.edit({'fuse': _text('é')});
      scene.edit({'fuse': null});
      scene.edit({'lamp': _knob(7)}, operationId: 'lamp-0001');
      scene.remember(context: {'view': 'é'});
      scene.advance(const Duration(seconds: 1));
      for (var i = 1; i <= 400; i++) {
        scene.edit({'note': _text('${'Ω' * 1000} $i')});
        scene.edit({'knob': _knob(i + 1)});
      }
      return scene;
    }

    test('fits, and keeps everything except older undo', () {
      final scene = long();
      final whole = scene.save();
      expect(size(whole), greaterThan(limit));
      final saved = scene.save(maxBytes: limit);
      expect(size(saved), inInclusiveRange(limit - 10000, limit));
      expect(scene.save(), whole, reason: 'saving changes nothing');

      final full = jsonDecode(whole) as Map<String, dynamic>;
      final small = jsonDecode(saved) as Map<String, dynamic>;
      for (final key in ['format', 'definitions', 'scene', 'moments']) {
        expect(small[key], full[key], reason: key);
      }
      final all = full['history'] as List;
      final kept = small['history'] as List;
      expect(kept.length, lessThan(all.length));
      // The identified change, then an unbroken run up to the newest one.
      expect(kept.first, all[2]);
      expect(kept.skip(1), all.skip(all.length - kept.length + 1));
      expect(open(saved).save(maxBytes: limit), saved);
    });

    test('still undoes step by step, and retries stay safe', () {
      final scene = open(long().save(maxBytes: limit));
      expect(scene.read('knob', 'r'), _ohm(401));
      final revision = scene.revision;
      final lamp = scene.edit({'lamp': _knob(7)}, operationId: 'lamp-0001');
      expect(scene.revision, revision);

      final recent = scene.history.skip(1).toList();
      for (final change in recent.reversed) {
        scene.undo(change);
      }
      final steps = recent.where((c) => c.touched.contains('knob')).length;
      expect(scene.read('knob', 'r'), _ohm(401 - steps));
      expect(scene.authorOf('knob'), Author.learner);
      scene.undo(lamp);
      expect(scene.parts, isNot(contains('lamp')));
      expect(scene.read('stock', 'waiting'), 98);
    });

    test('rolls on through many saves', () {
      var scene = _circuit();
      for (var round = 0; round < 12; round++) {
        for (var i = 0; i < 40; i++) {
          scene.edit({'note': _text('${'x' * 200} $round $i')});
        }
        final saved = scene.save(maxBytes: 20000);
        expect(size(saved), lessThanOrEqualTo(20000));
        scene = open(saved);
      }
      scene.undo(scene.history.last);
      expect(scene.read('note', 'text'), endsWith(' 11 38'));
    });

    test('keeps the pin of a kind that only older changes used', () {
      final scene = _circuit();
      scene.edit({'gauge': _tone('meter', 'amps')});
      scene.edit({'gauge': null});
      for (var i = 0; i < 20; i++) {
        scene.edit({'note': _text('${'x' * 500} $i')});
      }
      final saved = open(scene.save(maxBytes: 6000)).save(maxBytes: 6000);
      expect(jsonDecode(saved)['definitions'], contains('tone@1'));
    });

    test('drops one oversized change but not the scene it led to', () {
      final scene = _circuit();
      scene.edit({'note': _text('x' * 5000)});
      scene.edit({'note': _text('Short')});
      final reopened = open(scene.save(maxBytes: 4000));
      expect(reopened.read('note', 'text'), 'Short');
      expect(reopened.history, isEmpty);
      expect(reopened.revision, scene.revision);
    });

    test('is exact at the limit and refuses what cannot be dropped', () {
      final scene = _circuit();
      scene.edit({'note': _text('x' * 5000)}, operationId: 'big-00001');
      scene.edit({'note': _text('Short')});
      final needed = size(scene.save());
      expect(size(scene.save(maxBytes: needed + 1)), needed);
      for (final tooSmall in [0, 5000]) {
        expect(
          () => scene.save(maxBytes: tooSmall),
          _refuses(ConflictReason.tooLarge),
        );
      }
      final live = _circuit()..edit({'note': _text('é' * 3000)});
      expect(
        () => live.save(maxBytes: 5000),
        _refuses(ConflictReason.tooLarge),
      );
    });
  });

  test('damaged history is refused before it can undo to the wrong thing', () {
    final scene = _circuit();
    scene.edit({'knob': _knob(6)}, operationId: 'first-001');
    scene.edit({'knob': _knob(3)}, operationId: 'second-01');
    scene.edit({'note': _text('Changed')});
    scene.undo(scene.history.last);
    scene.remember();
    final saved = scene.save();
    expect(_reopen(scene).save(), saved);

    final damage = <String, void Function(Map<String, dynamic>, List)>{
      'inverse value': (_, h) => h[1]['inverse']['knob'] = _savedKnob(99),
      'patch value': (_, h) => h[1]['patch']['knob'] = _savedKnob(99),
      'live value': (d, _) => d['scene']['parts']['knob'] = _savedKnob(99),
      'moment value': (d, _) =>
          d['moments'][0]['state']['parts']['knob'] = _savedKnob(99),
      'author': (_, h) => h[1]['author'] = 'tutor',
      'missing owner': (_, h) => (h[1]['owners'] as Map).clear(),
      'missing inverse': (_, h) => (h[1]['inverse'] as Map).clear(),
      'extra inverse': (_, h) {
        h[1]['inverse']['meter'] = null;
        h[1]['owners']['meter'] = null;
      },
      'future owner': (_, h) => h[0]['owners']['knob'] = [2, 'learner'],
      'order': (_, h) => h.insert(0, h.removeAt(1)),
      'duplicate revision': (_, h) => h[1]['revision'] = 1,
      'duplicate operation': (_, h) => h[1]['operation'] = 'first-001',
      'revision behind history': (d, _) => d['scene']['revision'] = 2,
      'malformed part': (_, h) => h[0]['inverse']['knob']['memory'] = {
        'map': {'typo': 1},
      },
    };
    for (final MapEntry(key: name, value: apply) in damage.entries) {
      final data = jsonDecode(saved) as Map<String, dynamic>;
      apply(data, data['history'] as List);
      expect(
        () => SceneSession.restore(_definitions, jsonEncode(data)),
        _refuses(ConflictReason.invalid),
        reason: name,
      );
    }
  });

  test('new behavior joins a running lesson but never replaces a kind', () {
    final scene = _circuit();
    scene.define({
      'double@1': {'value': (read) => 2 * (read('input') as Quantity).value},
    });
    scene.edit({
      'twice': Part('double@1', {'input': _amps}),
    }, ticket: scene.prepare(bindings: {'meter'}));
    expect(scene.read('twice', 'value'), 2);
    expect(
      () => scene.define({'meter@1': {}}),
      _refuses(ConflictReason.invalid),
    );
  });
}
