// Test three meanings of undo against a small deterministic queue.
// Times are simulated. No rendering, model or timers are involved.
import 'dart:convert';
import 'dart:math' as math;

import 'probe.dart' show check;

typedef State = ({int ms, int waiting, int rate, int shipped});
typedef Input = ({int ms, int rate});

// Waiting and shipped use thousandths of an item (a continuous flow model).
State advance(State s, int until) {
  if (until < s.ms) throw ArgumentError('out of order');
  final moved = math.min(s.waiting, (until - s.ms) * s.rate);
  return (
    ms: until,
    waiting: s.waiting - moved,
    rate: s.rate,
    shipped: s.shipped + moved,
  );
}

({State end, List<int> samples}) run(
  State start,
  List<Input> inputs,
  int until,
) {
  var s = start;
  final samples = <int>[];
  for (final input in inputs) {
    final at = advance(s, input.ms);
    s = (ms: at.ms, waiting: at.waiting, rate: input.rate, shipped: at.shipped);
    samples.add(input.rate);
  }
  return (end: advance(s, until), samples: samples);
}

void main() {
  const start = (ms: 0, waiting: 20000, rate: 2, shipped: 0);
  final trial = run(start, [(ms: 0, rate: 0)], 5000).end;
  final undoNow = run(trial, [(ms: 5000, rate: 2)], 5000).end;
  final withoutPause = run(start, [], 5000).end;
  check(
    undoNow.waiting == 20000 && withoutPause.waiting == 10000 && start.ms == 0,
    'undo the setting now, simulate without the pause and revisit start give distinct results',
  );
  final inputs = [(ms: 1, rate: 3), (ms: 1, rate: 5), (ms: 1, rate: 4)];
  final once = run(start, inputs, 10000);
  final prefix = run(start, inputs.take(2).toList(), 1);
  final remaining = run(prefix.end, inputs.sublist(2), 10000);
  check(
    once.end == remaining.end &&
        once.end.shipped == 20000 &&
        [...prefix.samples, ...remaining.samples].join(',') == '3,5,4',
    'checkpoint plus ordered suffix retains three changes at one timestamp',
  );
  var many = start;
  for (var ms = 5; ms <= 15000; ms += 5) {
    many = advance(many, ms);
  }
  check(
    many == advance(start, 15000) && many.waiting == 0 && many.shipped == 20000,
    'one advance and 3000 smaller advances both conserve stock',
  );

  // A deterministic, bounded replay window for a 20 minute synthetic lesson.
  // Use indices as cursors, including when several inputs share a timestamp.
  const length = 1200000;
  final log = [
    for (var t = 0; t < length; t += 100) (ms: t, rate: (t ~/ 100) % 5),
  ];
  final checkpoints = <State>[];
  var current = (ms: 0, waiting: 4000000, rate: 2, shipped: 0);
  for (var i = 0; i < log.length; i += 100) {
    checkpoints.add(current);
    current = run(current, log.sublist(i, i + 100), log[i + 99].ms).end;
  }
  final fromStart = run(checkpoints.first, log, length);
  final tail = log.sublist((checkpoints.length - 1) * 100);
  final restored = run(checkpoints.last, tail, length);
  check(
    restored.end == fromStart.end && restored.end.shipped == 2400000,
    '20 min simulated, 12000 edits, last 100 replayed from checkpoint',
  );
  final bytes = utf8
      .encode(
        jsonEncode([
          for (final e in log) [e.ms, e.rate],
        ]),
      )
      .length;
  print(
    'Raw [time, rate] inputs only: $bytes bytes. Excludes attribution, checkpoints and assets.',
  );
}
