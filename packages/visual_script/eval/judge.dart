// The look judge: a vision model scores the night and day render of one
// visual against a rubric taken from the gallery concepts in
// docs/rewrite/design/. Eval only; it never runs in the tutor's 30 s path.

import 'dart:convert';
import 'dart:io';

/// What the judge looks for, each scored 1 to 5.
const lookCriteria = {
  'fill':
      'The scene fills the stage. 5: the subject and its setting use '
      'most of the stage, like a full illustration. 1: small marks in the '
      'middle of a mostly empty stage.',
  'focus':
      'There is one clear focal subject the eye goes to first. 5: an '
      'obvious hero object. 1: everything has the same small weight.',
  'depth':
      'Depth and light: shading, glow, layers, soft shadows, a sense of '
      'space. 5: rich and dimensional. 1: flat thin outlines.',
  'type':
      'Text is readable on a phone held sideways (the image is the whole '
      'phone screen). 5: labels comfortably large and few. 1: tiny or '
      'cramped text.',
  'fit':
      'The scene is illustrated for its topic: a reader recognises the '
      'subject (an organ, a molecule, a map, a machine) from the picture '
      'itself. 5: a real illustration of the topic. 1: generic boxes, dots '
      'and lines that could be any topic.',
  'setting':
      'The background suits this topic (space for planets, inside a '
      'body for organs, a map table for routes, a bench for experiments) '
      'and stays calm behind the content. 5: a fitting, atmospheric '
      'setting. 1: a generic backdrop unrelated to the topic, or a busy one.',
  'polish':
      'Nothing crude: no overlaps, stray or clipped marks, clumsy '
      'shapes, awkward gaps or misaligned parts. 5: refined. 1: clearly '
      'broken or crude.',
};

const _rubric = '''
You judge the look of teaching visuals for an app. Each visual is an
animated scene on a stage, shown full screen on a phone held sideways, and
the app has a night theme and a day theme. You get the night render and the
day render of the same visual, and the topic it teaches.

The bar is a gallery of hand made concepts: a mitochondrion drawn as a large
glowing organelle with folded membranes inside a dim cell, a map of Europe
with rivers and mountains for the spread of printing, a cannon on a hill at
night with a moon for projectile motion. Those score 5 on almost everything.
Plain diagrams of small dots, thin lines and tiny text on a generic backdrop
score 1 or 2.

Score each criterion from 1 to 5 over both renders together (judge the
weaker one where they differ):
''';

class LookScore {
  LookScore(this.scores, this.note, this.ms);
  final Map<String, int> scores;
  final String note;
  final int ms;

  /// 0 to 100: the mean score mapped from 1..5.
  int get total {
    if (scores.isEmpty) return 0;
    final mean = scores.values.reduce((a, b) => a + b) / scores.length;
    return ((mean - 1) / 4 * 100).round();
  }

  Map<String, Object?> toJson() => {
    'total': total,
    'scores': scores,
    'note': note,
    'ms': ms,
  };
}

/// Scores [images] (night and day) of a visual about [topic].
Future<LookScore> judgeLook(
  List<String> images,
  String topic, {
  String model = 'sonnet',
}) async {
  final sw = Stopwatch()..start();
  final content = <Map<String, Object?>>[
    for (final path in images)
      {
        'type': 'image',
        'source': {
          'type': 'base64',
          'media_type': 'image/png',
          'data': base64Encode(File(path).readAsBytesSync()),
        },
      },
    {
      'type': 'text',
      'text':
          '$_rubric\n'
          '${lookCriteria.entries.map((e) => '- ${e.key}: ${e.value}').join('\n')}\n\n'
          'Topic: $topic\n\n'
          'Answer with only a JSON object: {"scores": {"fill": n, "focus": n, '
          '"depth": n, "type": n, "fit": n, "setting": n, "polish": n}, '
          '"note": "one sentence on the weakest point"}',
    },
  ];
  final input = jsonEncode({
    'type': 'user',
    'message': {'role': 'user', 'content': content},
  });
  final dir = await Directory.systemTemp.createTemp('look-judge-');
  try {
    final p = await Process.start(
      'claude',
      [
        '-p',
        '--model',
        model,
        '--tools',
        '',
        '--no-session-persistence',
        '--setting-sources',
        'project',
        '--strict-mcp-config',
        '--input-format',
        'stream-json',
        '--output-format',
        'stream-json',
        '--verbose',
      ],
      workingDirectory: dir.path,
      environment: {'MAX_THINKING_TOKENS': '0'},
    );
    p.stdin.writeln(input);
    await p.stdin.close();
    final out = await p.stdout.transform(utf8.decoder).join();
    await p.exitCode;
    String result = '';
    for (final line in const LineSplitter().convert(out)) {
      if (!line.startsWith('{')) continue;
      final j = jsonDecode(line) as Map<String, dynamic>;
      if (j['type'] == 'result') result = (j['result'] as String?) ?? '';
    }
    final m = RegExp(r'\{[\s\S]*\}').firstMatch(result);
    if (m == null) {
      return LookScore({}, 'no answer: $result', sw.elapsedMilliseconds);
    }
    final j = jsonDecode(m[0]!) as Map<String, dynamic>;
    final s = (j['scores'] as Map<String, dynamic>? ?? {});
    return LookScore(
      {
        for (final k in lookCriteria.keys)
          if (s[k] is num) k: (s[k] as num).round().clamp(1, 5),
      },
      (j['note'] as String?) ?? '',
      sw.elapsedMilliseconds,
    );
  } finally {
    await dir.delete(recursive: true);
  }
}
