/// Scripted replies for offline runs. All timings and costs are invented: they
/// exercise the harness and say nothing about any model.
library;

import 'dart:convert';

import 'model.dart';

typedef Scripted = ({
  Duration thinks,
  Duration perCall,
  List<(String, Map<String, Object?>)> calls,
  double usd,
});

Scripted reply(
  int thinksMs,
  int perCallMs,
  double usd, [
  List<(String, Map<String, Object?>)> calls = const [],
]) => (
  thinks: Duration(milliseconds: thinksMs),
  perCall: Duration(milliseconds: perCallMs),
  calls: calls,
  usd: usd,
);

/// Plays [tutor] and [helper] in order. Running out of lines is an error, so a
/// script cannot hide an extra request.
Model scripted(
  Clock clock, {
  required List<Scripted> tutor,
  List<Scripted> helper = const [],
}) {
  final next = {Role.tutor: 0, Role.helper: 0};
  return (request) async* {
    final lines = request.role == Role.tutor ? tutor : helper;
    final index = next[request.role]!;
    next[request.role] = index + 1;
    if (index >= lines.length) {
      throw StateError('No scripted ${request.role.name} reply ${index + 1}');
    }
    final line = lines[index];
    await clock.wait(line.thinks);
    yield const FirstToken();
    for (final (i, (name, arguments)) in line.calls.indexed) {
      await clock.wait(line.perCall);
      yield ToolCall(
        '${request.role.name}-$index-$i',
        name,
        jsonEncode(arguments),
      );
    }
    yield Finished(provider: 'scripted', usd: line.usd);
  };
}

(String, Map<String, Object?>) change(Map<String, Object?> parts) =>
    ('change', {'parts': parts});

(String, Map<String, Object?>) say(
  String text, [
  String? reading,
  num? value,
  String? unit,
]) => (
  'say',
  {
    'text': text,
    if (reading != null)
      'about': {'reading': reading, 'value': value, 'unit': unit},
  },
);

(String, Map<String, Object?>) delegate(String brief, List<String> parts) =>
    ('delegate', {'brief': brief, 'parts': parts});

Map<String, Object?> amount(num value, String unit) => {
  'value': value,
  'unit': unit,
};

Map<String, Object?> pitch(String input, num high, String unit) => {
  'kind': 'pitch@1',
  'inputs': {
    'input': {'ref': input},
    'high': amount(high, unit),
  },
};

final _beam = {
  'kind': 'beam@1',
  'inputs': {
    'load': {'ref': 'crate.weight'},
    'length': amount(4, 'm'),
    'support': {'ref': 'support.at'},
  },
};

final _brake = change({
  'second': {
    'kind': 'run@1',
    'inputs': {
      'speed': amount(20, 'm/s'),
      'brake': amount(3, 's'),
      'slowing': amount(4, 'm/s2'),
    },
  },
});

final _plot = change({
  'plot': {
    'kind': 'plot@1',
    'inputs': {
      'x': {'ref': 'dial.r'},
      'y': {'ref': 'meter.amps'},
    },
  },
});

/// Tutor and helper lines for every task, by task name.
typedef Script = ({List<Scripted> tutor, List<Scripted> helper});

final directScripts = <String, Script>{
  'hear-current': (
    tutor: [
      reply(1500, 600, .01, [
        change({'tone': pitch('meter.amps', 4, 'A')}),
        say('Right now 1 A flows.', 'meter.amps', 1, 'A'),
      ]),
      reply(1200, 400, .008, [
        say('You turned it: now 2 A flows.', 'meter.amps', 2, 'A'),
      ]),
      reply(800, 0, .005),
    ],
    helper: [],
  ),
  'brake-earlier': (
    tutor: [
      reply(1400, 500, .01, [
        _brake,
        say(
          'Your first run took 150 m. Where will this one stop?',
          'first.stop',
          150,
          'm',
        ),
      ]),
      reply(800, 0, .005),
    ],
    helper: [],
  ),
  'hear-the-push': (
    tutor: [
      reply(2500, 1200, .02, [
        change({'beam': _beam, 'tone': pitch('beam.push', 900, 'm')}),
      ]),
      reply(1500, 1200, .015, [
        change({'beam': _beam, 'tone': pitch('beam.push', 900, 'N')}),
      ]),
      reply(1000, 400, .008, [
        say('It takes 100 N now.', 'beam.push', 100, 'N'),
      ]),
      reply(800, 0, .005),
    ],
    helper: [],
  ),
  'change-of-mind': (
    tutor: [
      reply(1500, 600, .01, [
        change({'tone': pitch('meter.amps', 4, 'A')}),
      ]),
      reply(1500, 600, .01, [_plot]),
      reply(800, 0, .005),
    ],
    helper: [],
  ),
};

final hybridScripts = <String, Script>{
  'hear-current': (
    tutor: [
      reply(1500, 300, .01, [
        delegate('A tone that follows meter.amps, full at 4 A.', ['tone']),
        say('Right now 1 A flows.', 'meter.amps', 1, 'A'),
      ]),
      reply(1200, 400, .008, [
        say('You turned it: now 2 A flows.', 'meter.amps', 2, 'A'),
      ]),
      reply(800, 0, .005),
      reply(800, 0, .005),
    ],
    helper: [
      reply(300, 200, .0004, [
        change({'tone': pitch('meter.amps', 4, 'A')}),
      ]),
    ],
  ),
  // An ordinary change, so the tutor does not delegate.
  'brake-earlier': directScripts['brake-earlier']!,
  'hear-the-push': (
    tutor: [
      reply(2000, 400, .015, [
        delegate(
          'A 4 m beam with crate.weight on support.at, and a tone that '
          'follows its push, full at 900 N.',
          ['beam', 'tone'],
        ),
        say('Your crate weighs 300 N.', 'crate.weight', 300, 'N'),
      ]),
      reply(800, 0, .005),
      reply(1000, 400, .008, [
        say('It takes 100 N now.', 'beam.push', 100, 'N'),
      ]),
      reply(800, 0, .005),
    ],
    helper: [
      reply(400, 500, .0006, [
        change({'beam': _beam, 'tone': pitch('beam.push', 900, 'm')}),
      ]),
      reply(400, 500, .0006, [
        change({'beam': _beam, 'tone': pitch('beam.push', 900, 'N')}),
      ]),
    ],
  ),
  'change-of-mind': (
    tutor: [
      reply(1500, 300, .01, [
        delegate('A tone that follows meter.amps, full at 4 A.', ['tone']),
      ]),
      // Cut off when the learner changes direction.
      reply(800, 0, .005),
      reply(1500, 600, .01, [_plot]),
      reply(800, 0, .005),
    ],
    helper: [
      reply(300, 200, .0004, [
        change({'tone': pitch('meter.amps', 4, 'A')}),
      ]),
    ],
  ),
};
