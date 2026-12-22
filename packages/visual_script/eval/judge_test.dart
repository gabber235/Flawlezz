// Scores the look of renders already on disk, without running the eval:
//   JUDGE_RUN=after-4 flutter test eval/judge_test.dart     # a run folder
//   JUDGE_RUN=gallery flutter test eval/judge_test.dart     # the concepts
// A run folder needs its night.png and day.png per request; the gallery
// renders live in eval/gallery/ (see the README for how they are made).
// Writes look.json per request and look.md with the totals.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'judge.dart';

const _galleryTopics = {
  'mitochondrion': 'cellular respiration in a mitochondrion',
  'printing-press': 'how the printing press spread across Europe',
  'projectile': 'projectile motion: launch angle and range',
  'tcp-slow-start': 'TCP slow start: the congestion window grows',
};

void main() {
  final run = Platform.environment['JUDGE_RUN'] ?? 'after-4';
  test('judge $run', timeout: const Timeout(Duration(minutes: 20)), () async {
    final items = <(String, List<String>, String, String)>[];
    if (run == 'gallery') {
      for (final e in _galleryTopics.entries) {
        items.add((
          e.key,
          ['eval/gallery/${e.key}-night.png', 'eval/gallery/${e.key}-day.png'],
          e.value,
          'eval/gallery/${e.key}-look.json',
        ));
      }
    } else {
      final requests =
          (jsonDecode(File('eval/requests.json').readAsStringSync()) as List)
              .cast<Map<String, dynamic>>();
      for (final r in requests) {
        final dir = 'eval/runs/$run/${r['id']}';
        if (!File('$dir/night.png').existsSync()) continue;
        items.add((
          r['id'] as String,
          ['$dir/night.png', '$dir/day.png'],
          r['request'] as String,
          '$dir/look.json',
        ));
      }
    }
    final scores = <String, LookScore>{};
    for (var i = 0; i < items.length; i += 4) {
      await Future.wait([
        for (final (id, images, topic, out) in items.skip(i).take(4))
          judgeLook(images, topic).then((s) {
            scores[id] = s;
            File(out).writeAsStringSync(
              const JsonEncoder.withIndent('  ').convert(s.toJson()),
            );
          }),
      ]);
    }
    final ids = [for (final it in items) it.$1];
    final totals = [for (final id in ids) scores[id]!.total]..sort();
    final md = StringBuffer()
      ..writeln('# Look scores: $run')
      ..writeln()
      ..writeln(
        '- **Median**: ${totals[totals.length ~/ 2]} of 100; '
        'lowest ${totals.first}, highest ${totals.last}',
      )
      ..writeln()
      ..writeln(
        '| Visual | Look | ${lookCriteria.keys.join(' | ')} | Weakest point |',
      )
      ..writeln('|---|---|${'---|' * lookCriteria.length}---|');
    for (final id in ids) {
      final s = scores[id]!;
      md.writeln(
        '| $id | ${s.total} | '
        '${lookCriteria.keys.map((k) => s.scores[k] ?? '-').join(' | ')} | '
        '${s.note} |',
      );
    }
    final path = run == 'gallery'
        ? 'eval/gallery/look.md'
        : 'eval/runs/$run/look.md';
    File(path).writeAsStringSync(md.toString());
    // ignore: avoid_print
    print(md);
  });
}
