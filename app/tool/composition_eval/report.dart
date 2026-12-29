/// Turns runs into a comparison that keeps failures in view.
library;

import 'harness.dart';

/// A Markdown report. Times cover passed runs only, next to how many passed,
/// so a fast wrong answer never improves an arm.
String report(List<RunResult> runs, {required bool scripted}) {
  final out = StringBuffer('# Direct and hybrid composition\n\n');
  if (scripted) {
    out.writeln(
      'Scripted replies with invented timings and costs. This checks the '
      'harness and says nothing about any model.\n',
    );
  }
  out
    ..writeln(
      '| Arm | Passed | First useful | First correct | Done | '
      'Refusals | Calls | Cost of all runs | Cost per pass |',
    )
    ..writeln('| --- | --- | --- | --- | --- | --- | --- | --- | --- |');
  for (final MapEntry(key: arm, value: all) in _by(runs, (r) => r.arm)) {
    final passed = [
      for (final run in all)
        if (run.passed) run,
    ];
    final usd = all.fold(0.0, (sum, run) => sum + run.usd);
    // Never let a provider that hides its price look cheap.
    final bound = all.every((run) => run.costKnown) ? '' : 'at least ';
    out.writeln(
      '| $arm | ${passed.length} of ${all.length} '
      '| ${_spread([for (final r in passed) ?r.firstUseful])} '
      '| ${_spread([for (final r in passed) ?r.firstCorrect])} '
      '| ${_spread([for (final r in passed) r.total])} '
      '| ${_sum(all, (r) => r.refusals.length)} '
      '| ${_sum(all, (r) => r.calls.length)} '
      '| $bound\$${usd.toStringAsFixed(4)} '
      '| ${passed.isEmpty ? 'none passed' : '$bound\$${(usd / passed.length).toStringAsFixed(4)}'} |',
    );
  }
  out.writeln('\nTimes are the median and the slowest of the passed runs.\n');

  out
    ..writeln('| Task | Arm | Passed | First useful | First correct |')
    ..writeln('| --- | --- | --- | --- | --- |');
  for (final MapEntry(key: task, value: ofTask) in _by(runs, (r) => r.task)) {
    for (final MapEntry(key: arm, value: all) in _by(ofTask, (r) => r.arm)) {
      final passed = all.where((run) => run.passed);
      out.writeln(
        '| $task | $arm | ${passed.length} of ${all.length} '
        '| ${_spread([for (final r in passed) ?r.firstUseful])} '
        '| ${_spread([for (final r in passed) ?r.firstCorrect])} |',
      );
    }
  }

  out.writeln('\n## Failures\n');
  final failed = runs.where((run) => !run.passed);
  if (failed.isEmpty) out.writeln('None.');
  for (final run in failed) {
    out.writeln('- **${run.task}, ${run.arm}**: ${run.faults.join('; ')}');
  }
  return '$out';
}

Iterable<MapEntry<String, List<RunResult>>> _by(
  Iterable<RunResult> runs,
  String Function(RunResult) key,
) {
  final groups = <String, List<RunResult>>{};
  for (final run in runs) {
    groups.putIfAbsent(key(run), () => []).add(run);
  }
  return groups.entries;
}

int _sum(List<RunResult> runs, int Function(RunResult) count) =>
    runs.fold(0, (sum, run) => sum + count(run));

String _spread(List<Duration> times) {
  if (times.isEmpty) return 'none';
  final sorted = [for (final t in times) t.inMilliseconds]..sort();
  final middle = sorted.length ~/ 2;
  final median = sorted.length.isOdd
      ? sorted[middle]
      : (sorted[middle - 1] + sorted[middle]) / 2;
  String seconds(num ms) => (ms / 1000).toStringAsFixed(2);
  return '${seconds(median)} s, ${seconds(sorted.last)} s';
}
