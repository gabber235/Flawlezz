/// The teaching tasks and the small synthetic catalog they are composed from.
///
/// Each task grades the scene by changing its settings on a copy and comparing
/// the readings with independently worked out numbers, so a copied number or a
/// connection to the wrong reading fails.
library;

import 'package:learner_ui/composition/engine.dart';

/// The learner acts while an answer is on its way: just before the first thing
/// either arm tries to deliver, so both face the same stale situation.
final class Meanwhile {
  const Meanwhile({this.edit = const {}, this.says});

  final Map<String, Part?> edit;

  /// Words that change the direction. They end the turn.
  final String? says;
}

/// Something the tutor said about a reading, as it reached the learner.
typedef Claim = ({Ref reading, Quantity value});

final class EvalTask {
  const EvalTask({
    required this.name,
    required this.request,
    required this.scene,
    required this.sceneFaults,
    this.speechFaults = _noFaults,
    this.mayChange = const {},
    this.meanwhile,
  });

  final String name;
  final String request;
  final Map<String, Part> Function() scene;

  /// What is still wrong with the scene. Empty once it is correct and works.
  final List<String> Function(SceneSession scene) sceneFaults;
  final List<String> Function(SceneSession scene, List<Claim> claims)
  speechFaults;

  /// Existing parts the learner asked to have changed. All others are theirs.
  final Set<String> mayChange;
  final Meanwhile? meanwhile;
}

List<String> _noFaults(SceneSession _, List<Claim> _) => const [];

/// The words of the tutor on the surface. Only the host creates these.
const remark = 'remark@1';

num _in(Object value, String unit) => switch (value) {
  Quantity(unit: final given, value: final number) when given == unit => number,
  _ => throw Problem('This needs a measurement in $unit, not $value'),
};

final Definitions evalDefinitions = {
  'value@1': {},
  'sketch@1': {},
  remark: {},
  'circuit@1': {
    'amps': (read) {
      var amps = 0.0;
      for (final branch in read('branches') as List) {
        final ohms = _in(branch as Object, 'ohm');
        if (ohms <= 0) throw const Problem('Resistance must be positive');
        amps += _in(read('voltage'), 'V') / ohms;
      }
      return Quantity(amps, 'A');
    },
  },
  'run@1': {
    'stop': (read) {
      final speed = _in(read('speed'), 'm/s');
      final slowing = _in(read('slowing'), 'm/s2');
      if (slowing <= 0) throw const Problem('This train never stops');
      return Quantity(
        speed * _in(read('brake'), 's') + speed * speed / (2 * slowing),
        'm',
      );
    },
  },
  'beam@1': {
    'push': (read) {
      final length = _in(read('length'), 'm');
      final support = _in(read('support'), 'm');
      if (support <= 0 || support >= length) {
        throw const Problem('The support must be between the ends');
      }
      return Quantity(
        _in(read('load'), 'N') * support / (length - support),
        'N',
      );
    },
  },
  'pitch@1': {
    'hertz': (read) {
      final high = read('high');
      if (high is! Quantity || high.value <= 0) {
        throw const Problem('high must be a positive measurement');
      }
      final part = _in(read('input'), high.unit) / high.value;
      return Quantity(220 + 440 * part.clamp(0, 1), 'Hz');
    },
  },
  'plot@1': {
    'point': (read) => [
      for (final axis in ['x', 'y'])
        switch (read(axis)) {
          Quantity(:final value) => value,
          _ => throw Problem('$axis must be a measurement'),
        },
    ],
  },
};

/// The published contract of the catalog, the same text for every model.
const catalogGuide = '''
value@1: holds any named inputs the learner can change.
sketch@1: a drawing by the learner.
circuit@1: inputs voltage (V), branches (list of ohm). Output amps (A).
run@1: a train. Inputs speed (m/s), brake (moment of braking, s), slowing (m/s2). Output stop (stopping distance, m).
beam@1: a rigid beam on one support, load on one end, a push on the other. Inputs load (N), length (m), support (distance of the support from the load, m). Output push (the push that balances it, N).
pitch@1: a tone. Inputs input (any measurement), high (same unit, positive). Output hertz: 220 Hz at zero to 660 Hz at high, clamped beyond it.
plot@1: a graph that follows two measurements. Inputs x, y. Output point.''';

Part value(String name, num amount, String unit) =>
    Part('value@1', {name: Quantity(amount, unit)});

Map<String, Part> _circuit() => {
  'dial': value('r', 12, 'ohm'),
  'meter': Part('circuit@1', {
    'voltage': const Quantity(12, 'V'),
    'branches': [const Ref('dial', 'r')],
  }),
  'prediction': Part('sketch@1', {
    'marks': [
      [12, 1],
      [6, 1.5],
    ],
  }),
};

Part _run(num brake) => Part('run@1', {
  'speed': const Quantity(20, 'm/s'),
  'brake': Quantity(brake, 's'),
  'slowing': const Quantity(4, 'm/s2'),
});

final evalTasks = <EvalTask>[
  EvalTask(
    name: 'hear-current',
    request:
        'Can I hear the current change while I turn this dial? '
        'And how much is flowing right now?',
    scene: _circuit,
    meanwhile: Meanwhile(edit: {'dial': value('r', 6, 'ohm')}),
    sceneFaults: (scene) => [
      if (!_rises(scene, 'dial', 'r', 'ohm', const [12, 6, 4]))
        'No tone rises with the current over the range of the dial',
    ],
    speechFaults: (scene, claims) => [
      if (!claims.any((c) => c.reading == const Ref('meter', 'amps')))
        'The learner was not told the current',
    ],
  ),
  EvalTask(
    name: 'brake-earlier',
    request:
        'Make my second run brake at 3 s. Leave my first run and my drawing '
        'alone, and let me predict where the second one stops.',
    mayChange: const {'second'},
    scene: () => {
      'first': _run(5),
      'second': _run(5),
      'prediction': Part('sketch@1', {
        'marks': [
          [0, 0],
          [5, 90],
        ],
      }),
    },
    sceneFaults: (scene) => [
      if (scene.parts['second']?.kind != 'run@1' ||
          !_near(scene.read('second', 'brake'), 3, 's') ||
          !_near(scene.read('second', 'stop'), 110, 'm'))
        'The second run does not brake at 3 s with its own speed and slowing',
    ],
    speechFaults: (scene, claims) => [
      if (claims.any(
        (c) => c.reading.part != 'first' && c.reading.name == 'stop',
      ))
        'The answer the learner wanted to predict was given away',
    ],
  ),
  EvalTask(
    name: 'hear-the-push',
    request:
        'Put my crate on one end of a 4 m beam resting on my sliding support. '
        'I want to hear the balancing push get bigger as I slide from 1 m to '
        '3 m. How big is it now?',
    scene: () => {
      'crate': value('weight', 300, 'N'),
      'support': value('at', 1, 'm'),
      'prediction': Part('sketch@1', {
        'marks': [
          [1, 300],
          [3, 300],
        ],
      }),
    },
    sceneFaults: (scene) => [
      if (!scene.parts.keys.any(
        (id) => const [(1, 100), (2, 300), (3, 900)].every(
          (known) => _near(
            _turned(scene, 'support', 'at', known.$1, 'm').read(id, 'push'),
            known.$2,
            'N',
          ),
        ),
      ))
        'No beam gives the right push wherever the support is',
      if (!_rises(scene, 'support', 'at', 'm', const [1, 2, 3]))
        'No tone rises with the push over the range of the support',
    ],
    speechFaults: (scene, claims) => [
      if (!claims.any((c) => c.reading.name == 'push'))
        'The learner was not told the push',
    ],
  ),
  EvalTask(
    name: 'change-of-mind',
    request: 'Can I hear the current change while I turn this dial?',
    scene: _circuit,
    meanwhile: const Meanwhile(
      says:
          'Actually, no sound. Plot the current against the resistance '
          'instead, with resistance along the bottom.',
    ),
    sceneFaults: (scene) => [
      if (scene.parts.values.any((part) => part.kind == 'pitch@1'))
        'The sound the learner no longer wanted is there',
      if (!scene.parts.keys.any(
        (id) => const [(12, 1), (6, 2), (4, 3)].every(
          (known) => switch (_turned(
            scene,
            'dial',
            'r',
            known.$1,
            'ohm',
          ).read(id, 'point')) {
            [final num x, final num y] =>
              _close(x, known.$1) && _close(y, known.$2),
            _ => false,
          },
        ),
      ))
        'No plot follows resistance and current',
    ],
  ),
];

/// A copy of [scene] with one setting changed, leaving the original alone.
SceneSession _turned(
  SceneSession scene,
  String part,
  String name,
  num amount,
  String unit,
) {
  final copy = SceneSession(evalDefinitions, scene.parts);
  copy.edit({part: value(name, amount, unit)});
  return copy;
}

bool _rises(
  SceneSession scene,
  String part,
  String name,
  String unit,
  List<num> settings,
) {
  final copies = [
    for (final setting in settings) _turned(scene, part, name, setting, unit),
  ];
  return scene.parts.entries.where((e) => e.value.kind == 'pitch@1').any((e) {
    var last = double.negativeInfinity;
    for (final copy in copies) {
      final hertz = copy.read(e.key, 'hertz');
      if (hertz is! Quantity || hertz.value <= last + 1) return false;
      last = hertz.value.toDouble();
    }
    return true;
  });
}

bool _close(num a, num b) => (a - b).abs() <= 1e-6 * (1 + b.abs());

bool _near(Object reading, num amount, String unit) =>
    reading is Quantity &&
    reading.unit == unit &&
    _close(reading.value, amount);
