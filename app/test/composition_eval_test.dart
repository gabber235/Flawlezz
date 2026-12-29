import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../tool/composition_eval/harness.dart';
import '../tool/composition_eval/model.dart';
import '../tool/composition_eval/openrouter.dart';
import '../tool/composition_eval/report.dart';
import '../tool/composition_eval/run.dart';
import '../tool/composition_eval/scripts.dart';
import '../tool/composition_eval/tasks.dart';

const direct = Arm(tutor: 'tutor');
const hybrid = Arm(tutor: 'tutor', helper: 'helper');

EvalTask task(String name) => evalTasks.singleWhere((t) => t.name == name);

/// Plays scripted replies, optionally letting [spy] see every request.
Future<RunResult> play(
  String name, {
  required List<Scripted> tutor,
  List<Scripted>? helper,
  Duration limit = const Duration(seconds: 90),
  void Function(ModelRequest request)? spy,
}) {
  final clock = VirtualClock();
  final model = scripted(clock, tutor: tutor, helper: helper ?? const []);
  return clock.run(
    () => runTask(
      task(name),
      helper == null ? direct : hybrid,
      (request) {
        spy?.call(request);
        return model(request);
      },
      clock,
      limit: limit,
    ),
  );
}

final done = reply(500, 0, .001);

void main() {
  test('both arms solve every task offline, the same way every time', () async {
    final runs = await runOffline([direct, hybrid]);
    expect(
      {for (final run in runs) '${run.task} ${run.arm}': run.faults},
      {
        for (final task in evalTasks)
          for (final arm in ['direct', 'hybrid']) '${task.name} $arm': isEmpty,
      },
    );
    final again = await runOffline([direct, hybrid]);
    expect(
      jsonEncode([for (final run in again) run.toJson()]),
      jsonEncode([for (final run in runs) run.toJson()]),
    );
  });

  test(
    'the arms differ only in delegation, and a helper cannot speak',
    () async {
      Future<List<ModelRequest>> requests(bool hybrid) async {
        final seen = <ModelRequest>[];
        final script = (hybrid
            ? hybridScripts
            : directScripts)['hear-the-push']!;
        await play(
          'hear-the-push',
          tutor: script.tutor,
          helper: hybrid ? script.helper : null,
          spy: seen.add,
        );
        return seen;
      }

      List<Object?> tools(ModelRequest request) => [
        for (final tool in request.tools) (tool['function']! as Map)['name'],
      ];

      final alone = await requests(false), together = await requests(true);
      expect(alone.first.messages.skip(1), together.first.messages.skip(1));
      expect(tools(alone.first), ['change', 'say']);
      expect(tools(together.first), ['change', 'say', 'delegate']);
      expect(
        jsonEncode(together.first.tools.take(2).toList()),
        jsonEncode(alone.first.tools),
      );
      final helper = together.firstWhere((r) => r.role == Role.helper);
      expect(tools(helper), ['change']);
    },
  );

  test('a late statement is dropped while the live connection lands', () async {
    final run = await play(
      'hear-current',
      tutor: directScripts['hear-current']!.tutor,
    );
    expect(run.passed, isTrue);
    expect(run.said, ['You turned it: now 2 A flows.']);
    expect(run.refusals.single, contains('changed since'));
    expect(run.firstCorrect, const Duration(milliseconds: 2100));
  });

  test(
    'a change of mind keeps outdated work off and restarts the clock',
    () async {
      final script = hybridScripts['change-of-mind']!;
      final run = await play(
        'change-of-mind',
        tutor: script.tutor,
        helper: script.helper,
      );
      expect(run.passed, isTrue);
      expect(run.refusals.single, 'helper: The learner has changed direction');
      // Asked at 2.3 s, when the tutor still had 0.3 s of an old reply to go.
      expect(run.firstCorrect, const Duration(milliseconds: 2400));
    },
  );

  group('counts as a failure', () {
    test('a copied number instead of a live reading', () async {
      final run = await play(
        'hear-current',
        tutor: [
          reply(100, 100, .01, [
            change({
              'tone': {
                'kind': 'pitch@1',
                'inputs': {'input': amount(2, 'A'), 'high': amount(4, 'A')},
              },
            }),
          ]),
          reply(100, 100, .01, [say('2 A flows.', 'meter.amps', 2, 'A')]),
          done,
        ],
      );
      expect(run.faults.single, contains('No tone rises'));
      expect(run.firstCorrect, isNull);
      expect(run.firstUseful, isNotNull);
    });

    test('losing the drawing, even in a correct scene', () async {
      final run = await play(
        'brake-earlier',
        tutor: [
          ...directScripts['brake-earlier']!.tutor.take(1),
          reply(100, 100, .01, [
            change({'prediction': null}),
          ]),
          done,
        ],
      );
      expect(run.faults, ['Learner work was changed: prediction']);
    });

    test('giving away the answer', () async {
      final run = await play(
        'brake-earlier',
        tutor: [
          ...directScripts['brake-earlier']!.tutor.take(1),
          reply(100, 100, .01, [
            say('It stops at 110 m.', 'second.stop', 110, 'm'),
          ]),
          done,
        ],
      );
      expect(run.faults.single, contains('given away'));
    });

    test('an unavailable tutor or one that never finishes', () async {
      final broken = await play('hear-current', tutor: []);
      expect(broken.faults.first, contains('The tutor failed'));
      expect(broken.calls.single.error, isNotNull);

      final slow = await play(
        'hear-current',
        tutor: [reply(60000, 0, .01)],
        limit: const Duration(seconds: 10),
      );
      expect(slow.faults.first, 'Abandoned after 10 s');
      expect(slow.total, const Duration(seconds: 10));
      expect(slow.costKnown, isFalse);
    });
  });

  test('numbers without a matching reading never reach the learner', () async {
    final run = await play(
      'brake-earlier',
      tutor: [
        reply(100, 100, .01, [
          say('The first took 140 m.'),
          say('The first took 140 m.', 'first.stop', 140, 'm'),
          say('The first took 140 m.', 'first.stop', 150, 'm'),
          say('It will brake at 3 s, as you asked.'),
        ]),
        ...directScripts['brake-earlier']!.tutor,
      ],
    );
    expect(run.refusals, hasLength(3));
    expect(run.said.first, 'It will brake at 3 s, as you asked.');
    expect(run.passed, isTrue);
  });

  test('the tutor takes over when the helper is unavailable', () async {
    final run = await play(
      'hear-the-push',
      tutor: [
        reply(100, 100, .01, [
          delegate('A beam and a tone.', ['beam', 'tone']),
        ]),
        done,
        ...directScripts['hear-the-push']!.tutor.skip(1),
      ],
      helper: [],
    );
    expect(run.passed, isTrue);
    expect(run.calls.where((call) => call.error != null), hasLength(1));
    expect(run.costKnown, isFalse);
  });

  test('the report shows failures and never averages their speed', () async {
    final good = await play(
      'hear-current',
      tutor: directScripts['hear-current']!.tutor,
    );
    final bad = await play('hear-current', tutor: [done]);
    final text = report([good, bad], scripted: true);
    expect(text, contains('| direct | 1 of 2 | 2.10 s, 2.10 s |'));
    expect(text, contains('**hear-current, direct**: No tone rises'));
    expect(text, contains('says nothing about any model'));
  });

  group('OpenRouter adapter', () {
    ModelRequest request() => ModelRequest(
      role: Role.helper,
      model: 'some/model',
      messages: const [],
      tools: const [],
      cancelled: Future.any([]),
    );

    Map<String, Object?> chunk(Object? delta, [String? finish]) => {
      'provider': 'Somewhere',
      'choices': [
        {'delta': delta, 'finish_reason': finish},
      ],
    };

    Map<String, Object?> piece(int index, String text, [String? name]) => {
      'tool_calls': [
        {
          'index': index,
          if (name != null) 'id': 'call-$index',
          'function': {'name': ?name, 'arguments': text},
        },
      ],
    };

    Stream<ModelEvent> answer(List<Object?> chunks, {int status = 200}) {
      final body = [
        ': OPENROUTER PROCESSING',
        for (final chunk in chunks) 'data: ${jsonEncode(chunk)}',
        'data: [DONE]',
        '',
      ].join('\n');
      final client = MockClient.streaming(
        (_, _) async =>
            http.StreamedResponse(Stream.value(utf8.encode(body)), status),
      );
      return openRouter(client, 'secret-key')(request());
    }

    test('assembles streamed calls and reports provider and cost', () async {
      final events = await answer([
        chunk({'reasoning': 'Hm'}),
        chunk(piece(0, '{"a"', 'change')),
        chunk(piece(0, ':1}')),
        chunk(piece(1, '{}', 'say')),
        chunk(const {}, 'tool_calls'),
        {
          'choices': const <Object>[],
          'usage': {'completion_tokens': 12, 'cost': .002},
        },
      ]).toList();
      expect(events.first, isA<FirstToken>());
      expect(
        [
          for (final e in events.whereType<ToolCall>())
            (e.id, e.name, e.arguments),
        ],
        [('call-0', 'change', '{"a":1}'), ('call-1', 'say', '{}')],
      );
      final end = events.last as Finished;
      expect(
        (end.provider, end.outputTokens, end.usd),
        ('Somewhere', 12, .002),
      );
    });

    test('a cut off reply and an error status are failures', () async {
      await expectLater(
        answer([chunk(piece(0, '{"a"', 'change'), 'length')]).toList(),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        answer(const [], status: 402).toList(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            allOf(contains('402'), isNot(contains('secret-key'))),
          ),
        ),
      );
    });
  });
}
