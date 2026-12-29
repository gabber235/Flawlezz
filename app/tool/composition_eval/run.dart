/// Compares direct and hybrid composition. See README.md in this directory.
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'harness.dart';
import 'model.dart';
import 'openrouter.dart';
import 'report.dart';
import 'scripts.dart';
import 'tasks.dart';

const _usage = '''
Usage: dart run tool/composition_eval/run.dart [options]
Runs offline with scripted replies unless --live is given.

  --live              Call real models with OPENROUTER_API_KEY. Costs money.
  --tutor=MODEL       Default anthropic/claude-sonnet-5.5
  --helper=MODEL      Default deepseek/deepseek-v4.1-flash-1214
  --repeat=N          Live runs of each task and arm. Default 3
  --max-usd=N         Start no new live run once this much is spent. Default 1
  --out=FILE          Also write every run as JSON
''';

Future<void> main(List<String> arguments) async {
  final options = {
    'tutor': 'anthropic/claude-sonnet-5.5',
    'helper': 'deepseek/deepseek-v4.1-flash-1214',
    'repeat': '3',
    'max-usd': '1',
  };
  var live = false;
  for (final argument in arguments) {
    if (argument == '--live') {
      live = true;
    } else if (RegExp(
          r'^--(tutor|helper|repeat|max-usd|out)=(.+)$',
        ).firstMatch(argument)
        case final match?) {
      options[match[1]!] = match[2]!;
    } else {
      stderr.write(_usage);
      exit(64);
    }
  }
  final repeat = int.tryParse(options['repeat']!);
  final maxUsd = double.tryParse(options['max-usd']!);
  if (repeat == null || repeat < 1 || maxUsd == null || !(maxUsd > 0)) {
    stderr.write(_usage);
    exit(64);
  }

  final arms = [
    Arm(tutor: options['tutor']!),
    Arm(tutor: options['tutor']!, helper: options['helper']!),
  ];
  final runs = live
      ? await _live(arms, repeat, maxUsd)
      : await runOffline(arms);
  stdout.write(report(runs, scripted: !live));
  if (options['out'] case final path?) {
    File(path).writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'mode': live ? 'live' : 'scripted',
        'at': DateTime.now().toUtc().toIso8601String(),
        'tutor': options['tutor'],
        'helper': options['helper'],
        'runs': [for (final run in runs) run.toJson()],
      }),
    );
  }
  await stdout.flush();
  // The time limit of a finished live run would keep the process waiting.
  exit(0);
}

/// Every task with both arms and the scripted replies.
Future<List<RunResult>> runOffline(List<Arm> arms) async {
  final runs = <RunResult>[];
  for (final task in evalTasks) {
    for (final arm in arms) {
      final script = (arm.helper == null
          ? directScripts
          : hybridScripts)[task.name]!;
      final clock = VirtualClock();
      final model = scripted(clock, tutor: script.tutor, helper: script.helper);
      runs.add(await clock.run(() => runTask(task, arm, model, clock)));
    }
  }
  return runs;
}

Future<List<RunResult>> _live(List<Arm> arms, int repeat, double maxUsd) async {
  final key = Platform.environment['OPENROUTER_API_KEY'];
  if (key == null || key.isEmpty) {
    stderr.writeln('OPENROUTER_API_KEY is not set. Run through secretspec.');
    exit(78);
  }
  final client = http.Client();
  final clock = RealClock();
  final runs = <RunResult>[];
  try {
    for (var round = 0; round < repeat; round++) {
      for (final task in evalTasks) {
        // Alternate who goes first, so warm caches favor neither.
        for (final arm in round.isEven ? arms : arms.reversed) {
          final spent = runs.fold(0.0, (sum, run) => sum + run.usd);
          if (spent >= maxUsd) {
            stderr.writeln('Stopped early: \$$spent of \$$maxUsd is spent.');
            return runs;
          }
          runs.add(await runTask(task, arm, openRouter(client, key), clock));
          final run = runs.last;
          stderr.writeln(
            '${run.task} ${run.arm} ${run.passed ? 'passed' : 'failed'}',
          );
        }
      }
    }
  } finally {
    client.close();
  }
  return runs;
}
