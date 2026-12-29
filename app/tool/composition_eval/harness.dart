/// Plays one task with one arm against a real [SceneSession].
///
/// The host here enforces the same rules for both arms: the engine refuses
/// stale and broken proposals, and words with numbers must match a reading the
/// model was shown. Refusals go back to the model and count as retries.
library;

import 'dart:async';
import 'dart:convert';

import 'package:learner_ui/composition/engine.dart';

import 'model.dart';
import 'tasks.dart';

/// Direct when [helper] is null, otherwise hybrid.
final class Arm {
  const Arm({required this.tutor, this.helper});

  final String tutor;
  final String? helper;

  String get name => helper == null ? 'direct' : 'hybrid';
}

final class CallRecord {
  CallRecord(this.role, this.model, this.started);

  final Role role;
  final String model;
  final Duration started;
  Duration? firstToken, ended;
  String? provider, error;
  int? outputTokens;
  double? usd;

  /// Speed after the first token. Null when it cannot be known.
  double? get tokensPerSecond {
    final (first, end, tokens) = (firstToken, ended, outputTokens);
    if (first == null || end == null || tokens == null || end <= first) {
      return null;
    }
    return tokens / ((end - first).inMicroseconds / 1e6);
  }

  Map<String, Object?> toJson() => {
    'role': role.name,
    'model': model,
    'provider': provider,
    'firstTokenMs': _ms(firstToken, started),
    'totalMs': _ms(ended, started),
    'outputTokens': outputTokens,
    'tokensPerSecond': tokensPerSecond,
    'usd': usd,
    'error': error,
  };
}

int? _ms(Duration? at, Duration from) =>
    at == null ? null : (at - from).inMilliseconds;

/// What happened in one run. Times count from the learner's last handover,
/// which moves when they change direction.
final class RunResult {
  const RunResult({
    required this.task,
    required this.arm,
    required this.faults,
    required this.firstUseful,
    required this.firstCorrect,
    required this.total,
    required this.refusals,
    required this.said,
    required this.calls,
  });

  final String task, arm;

  /// Why this run counts as a failure.
  final List<String> faults;

  /// The first accepted scene edit or grounded statement about a reading.
  final Duration? firstUseful;

  /// When the scene became correct and stayed so.
  final Duration? firstCorrect;
  final Duration total;
  final List<String> refusals;

  /// Everything the learner was told, for a person to judge the teaching.
  final List<String> said;
  final List<CallRecord> calls;

  bool get passed => faults.isEmpty;

  /// The known cost. A lower bound unless [costKnown].
  double get usd => calls.fold(0, (sum, call) => sum + (call.usd ?? 0));
  bool get costKnown => calls.every((call) => call.usd != null);

  Map<String, Object?> toJson() => {
    'task': task,
    'arm': arm,
    'passed': passed,
    'faults': faults,
    'firstUsefulMs': firstUseful?.inMilliseconds,
    'firstCorrectMs': firstCorrect?.inMilliseconds,
    'totalMs': total.inMilliseconds,
    'refusals': refusals,
    'said': said,
    'usd': usd,
    'costKnown': costKnown,
    'calls': [for (final call in calls) call.toJson()],
  };
}

Future<RunResult> runTask(
  EvalTask task,
  Arm arm,
  Model model,
  Clock clock, {
  Duration limit = const Duration(seconds: 90),
}) => _Run(task, arm, model, clock).play(limit);

const _maxRounds = 8, _maxHelperRounds = 3;
const _applied = 'Applied.';

/// What one model request was shown, and what its answer may rely on.
typedef _Seen = ({int turn, Ticket edit, Map<Ref, Ticket> readings});

/// A proposal the host turned down. The model may try again.
final class _Refused implements Exception {
  const _Refused(this.why);
  final String why;
}

final class _Run {
  _Run(this.task, this.arm, this.model, this.clock)
    : scene = SceneSession(evalDefinitions, task.scene()),
      _handover = clock.now {
    _theirs = scene.parts;
  }

  final EvalTask task;
  final Arm arm;
  final Model model;
  final Clock clock;
  final SceneSession scene;

  final _calls = <CallRecord>[];
  final _refusals = <String>[];
  final _said = <String>[];
  final _claims = <Claim>[];
  final _lost = <String>{};
  final _heard = <String>[];

  /// The learner's parts as they last left them.
  late Map<String, Part> _theirs;
  Duration _handover;
  Duration? _firstUseful, _firstCorrect;
  bool _interrupted = false, _over = false;
  int _turn = 0;
  Completer<void> _turnOver = Completer();
  final _unheard = <String>[];
  final _helpers = <Future<String>>[];

  Future<RunResult> play(Duration limit) async {
    _heard.add(task.request);
    final failure = await Future.any<String?>([
      _tutor().then<String?>(
        (_) => null,
        onError: (Object error) => 'The tutor failed: $error',
      ),
      clock.wait(limit).then((_) => 'Abandoned after ${limit.inSeconds} s'),
    ]);
    _over = true;
    if (!_turnOver.isCompleted) _turnOver.complete();
    return RunResult(
      task: task.name,
      arm: arm.name,
      faults: [
        ?failure,
        for (final id in _lost) 'Learner work was changed: $id',
        ...task.sceneFaults(scene),
        ...task.speechFaults(scene, _claims),
      ],
      firstUseful: _since(_firstUseful),
      firstCorrect: _since(_firstCorrect),
      total: clock.now - _handover,
      refusals: List.of(_refusals),
      said: List.of(_said),
      calls: List.of(_calls),
    );
  }

  Duration? _since(Duration? at) => at == null ? null : at - _handover;

  Future<void> _tutor() async {
    final messages = <Map<String, Object?>>[
      _message('system', arm.helper == null ? _guide : '$_guide\n$_delegating'),
      _message('user', task.request),
    ];
    for (var round = 0; round < _maxRounds; round++) {
      final answers = await _ask(Role.tutor, messages);
      if (_unheard.isNotEmpty) {
        messages.add(_message('user', _unheard.join('\n')));
        _unheard.clear();
      } else if (answers.isEmpty) {
        if (_helpers.isEmpty) return;
        final outcomes = await Future.wait(List.of(_helpers));
        _helpers.clear();
        // The learner may have changed direction while the helper worked.
        messages.add(_message('user', [...outcomes, ..._unheard].join('\n')));
        _unheard.clear();
      }
    }
    throw StateError('no end after $_maxRounds rounds');
  }

  /// Runs beside the tutor and never throws: the tutor can still take over.
  Future<String> _help(String brief, Set<String> parts) async {
    final turn = _turn;
    final messages = [
      _message('system', _helperGuide),
      _message('user', '$brief\nYou may only write: ${parts.join(', ')}'),
    ];
    try {
      for (var round = 0; round < _maxHelperRounds; round++) {
        final answers = await _ask(Role.helper, messages, parts: parts);
        if (_over || turn != _turn) return 'The helper was cancelled.';
        if (answers.isEmpty) break;
        if (answers.contains(_applied)) {
          return 'The helper finished: ${parts.join(', ')}.';
        }
      }
      return 'The helper found no usable composition. Do it yourself.';
    } on Object catch (error) {
      return 'The helper is unavailable ($error). Do it yourself.';
    }
  }

  /// One request with a fresh view of the scene. Adds the exchange to
  /// [messages] and returns what the host answered to each tool call.
  Future<List<String>> _ask(
    Role role,
    List<Map<String, Object?>> messages, {
    Set<String>? parts,
  }) async {
    final seen = _look();
    messages.add(_message('user', 'Scene now: ${jsonEncode(_describe())}'));
    final id = role == Role.tutor ? arm.tutor : arm.helper!;
    final record = CallRecord(role, id, clock.now);
    _calls.add(record);
    final answers = <(ToolCall, String)>[];
    try {
      final events = model(
        ModelRequest(
          role: role,
          model: id,
          messages: List.unmodifiable(messages),
          tools: [
            _change,
            if (role == Role.tutor) _say,
            if (role == Role.tutor && arm.helper != null) _delegate,
          ],
          cancelled: _turnOver.future,
        ),
      );
      await for (final event in events) {
        switch (event) {
          case FirstToken():
            record.firstToken ??= clock.now;
          case ToolCall():
            answers.add((event, _answer(role, event, seen, parts)));
          case Finished():
            record
              ..provider = event.provider
              ..outputTokens = event.outputTokens
              ..usd = event.usd;
        }
      }
    } on Object catch (error) {
      record.error = '$error';
      // Cutting off an outdated answer is no failure of the model.
      if (_over || seen.turn == _turn) rethrow;
    } finally {
      record.ended = clock.now;
    }
    if (answers.isEmpty) return const [];
    messages.add({
      'role': 'assistant',
      'content': null,
      'tool_calls': [
        for (final (call, _) in answers)
          {
            'id': call.id,
            'type': 'function',
            'function': {'name': call.name, 'arguments': call.arguments},
          },
      ],
    });
    for (final (call, answer) in answers) {
      messages.add({
        'role': 'tool',
        'tool_call_id': call.id,
        'content': answer,
      });
    }
    return [for (final (_, answer) in answers) answer];
  }

  // Delivery.

  String _answer(Role role, ToolCall call, _Seen seen, Set<String>? parts) {
    if (_over) return 'The lesson is over.';
    try {
      final arguments = switch (jsonDecode(call.arguments)) {
        final Map<String, Object?> map => map,
        _ => throw const FormatException('Arguments must be an object'),
      };
      if (call.name != 'delegate') _interrupt();
      if (seen.turn != _turn) {
        throw const _Refused('The learner has changed direction');
      }
      return switch (call.name) {
        'change' => _applyChange(arguments, seen, parts),
        'say' when role == Role.tutor => _speak(arguments, seen),
        'delegate' when role == Role.tutor && arm.helper != null =>
          _startHelper(arguments),
        _ => throw _Refused('There is no tool ${call.name}'),
      };
    } on _Refused catch (refused) {
      return _refuse(role, refused.why);
    } on SceneConflict catch (conflict) {
      return _refuse(role, conflict.message);
    } on FormatException catch (error) {
      return _refuse(role, 'Unreadable call: ${error.message}');
    }
  }

  String _refuse(Role role, String why) {
    _refusals.add('${role.name}: $why');
    return 'Refused: $why';
  }

  /// Lets the learner act once, right before the first delivery.
  void _interrupt() {
    final meanwhile = task.meanwhile;
    if (_interrupted || meanwhile == null) return;
    _interrupted = true;
    if (meanwhile.edit.isNotEmpty) {
      scene.edit(meanwhile.edit);
      _theirs = scene.parts;
    }
    if (meanwhile.says case final says?) {
      scene.interrupt();
      _turn++;
      _turnOver.complete();
      _turnOver = Completer();
      _helpers.clear();
      _heard.add(says);
      _unheard.add(says);
      _handover = clock.now;
      _firstUseful = _firstCorrect = null;
    }
  }

  String _applyChange(
    Map<String, Object?> arguments,
    _Seen seen,
    Set<String>? allowed,
  ) {
    final patch = switch (arguments['parts']) {
      final Map<String, Object?> parts when parts.isNotEmpty => {
        for (final e in parts.entries) e.key: _part(e.value),
      },
      _ => throw const FormatException('parts must be a non-empty object'),
    };
    if (patch.values.any((part) => part?.kind == remark) ||
        patch.keys.any((id) => scene.parts[id]?.kind == remark)) {
      throw const _Refused('Words are only for the say tool');
    }
    if (allowed != null && !patch.keys.every(allowed.contains)) {
      throw _Refused('The helper may only write ${allowed.join(', ')}');
    }
    final change = scene.edit(patch, ticket: seen.edit);
    if (change.touched.isEmpty) return 'Nothing changed.';
    for (final MapEntry(key: id, value: part) in _theirs.entries) {
      if (!task.mayChange.contains(id) && scene.parts[id] != part) {
        _lost.add(id);
      }
    }
    _firstUseful ??= clock.now;
    // A later edit can break a scene that was correct before.
    _firstCorrect = task.sceneFaults(scene).isEmpty
        ? _firstCorrect ?? clock.now
        : null;
    return _applied;
  }

  String _speak(Map<String, Object?> arguments, _Seen seen) {
    final text = switch (arguments['text']) {
      final String text when text.trim().isNotEmpty => text,
      _ => throw const FormatException('text must not be empty'),
    };
    final claim = _claim(arguments['about'], seen);
    final known = [
      ?claim?.value.value,
      for (final words in _heard) ..._numbers(words),
    ];
    for (final number in _numbers(text)) {
      if (!known.any((k) => _agrees(number, k))) {
        throw _Refused('$number is not backed by the reading in about');
      }
    }
    // Words are a part too, so the engine drops them when their claim is old.
    scene.edit({
      'words-${_said.length + 1}': Part(remark, {'text': text}),
    }, ticket: claim == null ? seen.edit : seen.readings[claim.reading]);
    _said.add(text);
    if (claim != null) {
      _claims.add(claim);
      _firstUseful ??= clock.now;
    }
    return 'Said.';
  }

  Claim? _claim(Object? about, _Seen seen) {
    if (about == null) return null;
    if (about case {
      'reading': final String path,
      'value': final num amount,
      'unit': final String unit,
    }) {
      final reading = _ref(path);
      final ticket = seen.readings[reading];
      if (ticket == null) {
        throw _Refused('You have not been shown a measurement $path yet');
      }
      final shown = ticket.readings[reading]! as Quantity;
      if (shown.unit != unit || !_agrees(amount, shown.value)) {
        throw _Refused('$path was $shown, not $amount $unit');
      }
      return (reading: reading, value: shown);
    }
    throw const FormatException('about needs reading, value and unit');
  }

  String _startHelper(Map<String, Object?> arguments) {
    if (arguments case {
      'brief': final String brief,
      'parts': final List<Object?> parts,
    } when parts.isNotEmpty && parts.every((id) => id is String)) {
      _helpers.add(_help(brief, parts.cast<String>().toSet()));
      return 'The helper has started. Go on with the learner. Stop calling '
          'tools when you have nothing to add, and you will hear the outcome.';
    }
    throw const FormatException('delegate needs a brief and a list of parts');
  }

  // Observation.

  _Seen _look() => (
    turn: _turn,
    edit: scene.prepare(),
    readings: {
      for (final ref in _readings())
        if (scene.read(ref.part, ref.name) is Quantity)
          ref: scene.prepare(claims: {ref}),
    },
  );

  Iterable<Ref> _readings() sync* {
    for (final MapEntry(key: id, value: part) in scene.parts.entries) {
      if (part.kind == remark) continue;
      for (final name in {
        ...part.inputs.keys,
        ...evalDefinitions[part.kind]!.keys,
      }) {
        yield Ref(id, name);
      }
    }
  }

  Map<String, Object?> _describe() => {
    'parts': {
      for (final MapEntry(key: id, value: part) in scene.parts.entries)
        if (part.kind != remark)
          id: {'kind': part.kind, 'inputs': _encode(part.inputs)},
    },
    'readings': {
      for (final ref in _readings())
        '$ref': switch (scene.read(ref.part, ref.name)) {
          Problem(:final message) => {'problem': message},
          final reading => _encode(reading),
        },
    },
  };
}

// The wire format, following the example in docs/rewrite/composition.md.

Object? _encode(Object? value) => switch (value) {
  Quantity(value: final amount, :final unit) => {'value': amount, 'unit': unit},
  Ref() => {'ref': '$value'},
  List() => [for (final item in value) _encode(item)],
  Map() => {for (final e in value.entries) e.key: _encode(e.value)},
  _ => value,
};

Object? _decode(Object? json) => switch (json) {
  {'ref': final String path} when json.length == 1 => _ref(path),
  {'value': final num amount, 'unit': final String unit}
      when json.length == 2 =>
    Quantity(amount, unit),
  Map<String, Object?>() => {
    for (final e in json.entries) e.key: _decode(e.value),
  },
  List() => [for (final item in json) _decode(item)],
  _ => json,
};

Ref _ref(String path) {
  final dot = path.lastIndexOf('.');
  if (dot < 1 || dot == path.length - 1) {
    throw FormatException('"$path" must look like part.name');
  }
  return Ref(path.substring(0, dot), path.substring(dot + 1));
}

Part? _part(Object? json) => switch (json) {
  null => null,
  {'kind': final String kind, 'inputs': final Map<String, Object?> inputs} =>
    Part(kind, {for (final e in inputs.entries) e.key: _decode(e.value)}),
  _ => throw const FormatException('A part needs a kind and inputs'),
};

Iterable<double> _numbers(String text) => RegExp(
  r'(?<![\w.])-?\d+(?:\.\d+)?',
).allMatches(text).map((match) => double.parse(match[0]!));

/// Leaves room for rounding in speech.
bool _agrees(num said, num known) =>
    (said - known).abs() <= 0.01 * known.abs() + 1e-9;

// Prompts and tools. They belong to this eval and are not the product's.

Map<String, Object?> _message(String role, String text) => {
  'role': role,
  'content': text,
};

const _format = '''
A part is {"kind": ..., "inputs": {...}}. An input is a literal, a measurement {"value": 4, "unit": "A"} or a live reference {"ref": "part.name"} to any input or output. Use references for anything that should follow the scene. Inputs and outputs have the exact names below.

$catalogGuide''';

const _guide = '''
You are the tutor in a lesson on a shared, editable scene. Do what the learner asks with the smallest change. Everything in the scene is the learner's work: leave it as it is unless they ask otherwise. The learner can act at any time, so a tool can refuse an outdated proposal. Look at the new scene and decide again.

The learner only sees the scene and what you say. Keep it to a short sentence or two. A number you say must come from the reading you name in "about". Do not give away what the learner wants to work out. Call no tool when you are done.

$_format''';

const _delegating =
    'You can delegate a new composition to a fast helper and go on with the '
    'learner meanwhile. The helper sees the scene and your brief, not the '
    'conversation. You decide what to teach and what to preserve. Make '
    'ordinary changes yourself.';

const _helperGuide = '''
You compose parts in a shared, editable scene from a brief, with one call to the change tool. Write only the parts you were given. If the call is refused, look at the new scene and correct it.

$_format''';

Map<String, Object?> _tool(
  String name,
  String description,
  Map<String, Object?> properties,
  List<String> required,
) => {
  'type': 'function',
  'function': {
    'name': name,
    'description': description,
    'parameters': {
      'type': 'object',
      'properties': properties,
      'required': required,
    },
  },
};

final _change = _tool(
  'change',
  'Add, replace or remove parts as one edit.',
  {
    'parts': {
      'type': 'object',
      'description': 'Part name to the whole new part, or null to remove it.',
    },
  },
  ['parts'],
);

final _say = _tool(
  'say',
  'Say something to the learner, about at most one reading.',
  {
    'text': {'type': 'string'},
    'about': {
      'type': 'object',
      'description': 'The reading that backs the numbers in the text.',
      'properties': {
        'reading': {'type': 'string', 'description': 'part.name'},
        'value': {'type': 'number'},
        'unit': {'type': 'string'},
      },
      'required': ['reading', 'value', 'unit'],
    },
  },
  ['text'],
);

final _delegate = _tool(
  'delegate',
  'Have the helper compose parts while you go on.',
  {
    'brief': {'type': 'string'},
    'parts': {
      'type': 'array',
      'items': {'type': 'string'},
      'description': 'Names of the parts the helper may write.',
    },
  },
  ['brief', 'parts'],
);
