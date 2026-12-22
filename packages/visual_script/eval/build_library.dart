// The offline library builder: a strong model plans and draws library
// entries with no time limit. It is seeded from kinds of topic and the
// gallery concepts only; it never sees the eval requests.
//
// Run from packages/visual_script:
//   dart run eval/build_library.dart plan            # writes library/plan.json
//   dart run eval/build_library.dart build [ids]     # new candidates
//   dart run eval/build_library.dart repair [ids]    # redo failed candidates
// then check them with eval/library_check_test.dart.
// Settings (environment):
//   LIB_MODEL  model alias (default opus)
//   LIB_JOBS   calls at once (default 6)

import 'dart:convert';
import 'dart:io';

import 'claude.dart';

final _env = Platform.environment;
final _model = _env['LIB_MODEL'] ?? 'opus';
final _jobs = int.parse(_env['LIB_JOBS'] ?? '6');
const _cand = 'library/candidates';

const kinds = [
  'cycles and processes',
  'anatomy and structure',
  'mechanisms and motion',
  'networks and flows',
  'charts and distributions',
  'timelines and journeys',
  'maps',
  'molecules',
  'algorithms',
  'language structure',
  'sound',
];

/// Style references from the gallery concepts (the bar for the look).
const _gallery = [
  'eval/gallery/mitochondrion-night.png',
  'eval/gallery/printing-press-day.png',
];

const _style = '''
The look to reach is in the two reference images (gallery concepts of the
app): illustrated, warm and calm, not a diagram. For a subject:
- Big readable masses first, detail second; it must read at phone size.
- Depth: every main mass has a gradient (light from the top left), a darker
  shaded side or rim, a soft highlight, and where it fits a soft glow or
  inner light. No flat single colour blobs, no hairlines (strokes 2 or more
  box units), no text inside the drawing.
- Friendly, rounded, hand-made shapes; 40 to 200 shapes is usual.
- Colours: harmonious and specific to the subject; each palette colour has a
  day version (on a pale sky) and a night version (on a deep indigo sky,
  slightly deeper and more saturated; lit parts glow).
- 3 to 8 named parts a lesson would point at, with label points on them; a
  few anchors where links attach (inputs, outputs, ends); params only where
  a lesson would change something (a level, an opening, a phase).
- One or two gentle motions where life helps (a pulse, a flicker, a sway).
For a layout: an arrangement that makes a whole scene for a kind of lesson,
with one hero slot; its example uses subjects or props in the slots.
The example visual (3 to 5 steps) shows the entry as the hero of a real
lesson in a fitting setting (look), pointing out different parts per step.
''';

String _read(String p) => File(p).readAsStringSync();

Future<void> main(List<String> args) async {
  final mode = args.isEmpty ? 'build' : args.first;
  final ids = args.skip(1).toSet();
  Directory(_cand).createSync(recursive: true);
  switch (mode) {
    case 'plan':
      await _plan();
    case 'build':
      await _build(ids, repair: false);
    case 'repair':
      await _build(ids, repair: true);
    default:
      stderr.writeln('mode must be plan, build or repair');
      exitCode = 2;
  }
}

Future<void> _plan() async {
  final a = await askClaude(
    '''
You plan a shared library of illustrated building blocks for the visuals of
a learning app for adults. A fast model will later search this library and
compose a lesson's visual from it within seconds, for topics nobody knows
in advance. Plan entries that together cover these kinds of topic, each
useful for MANY different lessons, and varied so scenes do not all look
alike:
${kinds.map((k) => '- $k').join('\n')}

Per kind plan 4 or 5 subjects (illustrated things a learner recognises at a
glance, that can be the hero of a scene, with parts worth pointing at) and
1 layout (an arrangement for that kind of lesson). Do not plan plain icons
the app already draws small (laptop, server, person, tree, sun, cloud, coin,
flask, gear, car, ship). Spread across science, technology, history,
geography, languages, music and everyday life.

The entry format, for reference:
${_read('library/README.md')}

Answer with only a JSON list in one ```json block, each item:
{"id": "kebab-case", "kind": "subject" or "layout", "kinds": ["..."],
 "title": "...", "brief": "what to draw: shape, parts, params, which lessons
 it serves, 2 to 4 sentences"}
''',
    model: _model,
    effort: 'medium',
    thinking: 4000,
    timeout: const Duration(minutes: 20),
  );
  final m = RegExp(r'```json\s*([\s\S]*?)```').firstMatch(a.text);
  final list = jsonDecode((m?[1] ?? a.text).trim()) as List;
  File('library/plan.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(list),
  );
  stdout.writeln('planned ${list.length} entries in ${a.ms ~/ 1000} s');
}

String _system() =>
    '''
You draw entries for the visual library of a learning app. An entry is
JSON; its example is a visual in the tutor's Dart language. Follow both
documents exactly.

# Library format
${_read('library/README.md')}

# The tutor's language (for "example" and "usage")
${_read('eval/guide.md')}

# A complete entry, as a worked example
```json
${_read('library/entries/hot-air-balloon.json')}
```

# Style
$_style
''';

Future<void> _build(Set<String> ids, {required bool repair}) async {
  final plan = (jsonDecode(_read('library/plan.json')) as List)
      .cast<Map<String, dynamic>>();
  final todo = <Map<String, dynamic>>[];
  for (final p in plan) {
    final id = p['id'] as String;
    if (ids.isNotEmpty && !ids.contains(id)) continue;
    final cand = File('$_cand/$id.json');
    final check = File('$_cand/$id.check.json');
    if (File('library/entries/$id.json').existsSync()) continue;
    if (!repair && cand.existsSync()) continue;
    if (repair) {
      if (!cand.existsSync() || !check.existsSync()) continue;
      if ((jsonDecode(check.readAsStringSync()) as Map)['joins'] == true) {
        continue;
      }
    }
    todo.add(p);
  }
  // Layouts after subjects, so they can use the subjects that joined.
  todo.sort(
    (a, b) => (a['kind'] == 'layout' ? 1 : 0) - (b['kind'] == 'layout' ? 1 : 0),
  );
  stdout.writeln('${repair ? 'repairing' : 'building'} ${todo.length}');
  final system = _system();
  var next = 0;
  Future<void> worker() async {
    while (next < todo.length) {
      final p = todo[next++];
      final id = p['id'] as String;
      try {
        await _one(p, system, repair: repair);
        stdout.writeln('done $id');
      } catch (e) {
        stdout.writeln('failed $id: $e');
      }
    }
  }

  await Future.wait([for (var i = 0; i < _jobs; i++) worker()]);
}

String _subjects() {
  final d = Directory('library/entries');
  final out = <String>[];
  for (final f in d.listSync().whereType<File>()) {
    if (!f.path.endsWith('.json')) continue;
    final j = jsonDecode(f.readAsStringSync()) as Map;
    if (j['kind'] == 'subject') out.add('- ${j['id']}: ${j['usage']}');
  }
  return out.join('\n');
}

Future<void> _one(
  Map<String, dynamic> p,
  String system, {
  required bool repair,
}) async {
  final id = p['id'] as String;
  final images = <String>[..._gallery];
  final String ask;
  if (!repair) {
    ask =
        '''
Build this library entry. The two images are the style reference.

${const JsonEncoder.withIndent('  ').convert(p)}

${p['kind'] == 'layout' ? 'Subjects already in the library you may use in the example:\n${_subjects()}\n' : ''}
Set "origin" to {"by": "builder", "model": "$_model", "seed": "kind: ${(p['kinds'] as List).join(', ')}"},
"version" to 1, "renders" and "checks" to {}.
Reply with only the complete entry JSON in one ```json block.
''';
  } else {
    final check =
        jsonDecode(_read('$_cand/$id.check.json')) as Map<String, dynamic>;
    final old = _read('$_cand/$id.json');
    final errs = (check['errors'] as List).cast<String>();
    final look = check['look'] as Map<String, dynamic>?;
    for (final t in ['night', 'day']) {
      if (File('$_cand/$id-$t.png').existsSync()) images.add('$_cand/$id-$t.png');
    }
    ask =
        '''
This library entry did not pass its checks. The first two images are the
style reference; the others are its example rendered at night and by day.

```json
$old
```

${errs.isEmpty ? '' : 'Errors:\n${errs.take(8).map((e) => '- $e').join('\n')}\n'}
${look == null ? '' : 'Look score ${look['total']} of 100 (needs 50; scores 1 to 5: ${jsonEncode(look['scores'])}). Weakest point: ${look['note']}\n'}
Fix every error and improve the weakest points of the look: richer depth,
the subject filling its scene, readable at phone size. Keep the id. Reply
with only the complete corrected entry JSON in one ```json block.
''';
  }
  final a = await askClaude(
    ask,
    model: _model,
    system: system,
    images: images,
    effort: 'medium',
    thinking: 6000,
    timeout: const Duration(minutes: 25),
  );
  final m = RegExp(r'```json\s*([\s\S]*?)```').firstMatch(a.text);
  final text = (m?[1] ?? a.text).trim();
  final j = jsonDecode(text) as Map<String, dynamic>;
  j['id'] = id;
  if (repair) {
    final hist = ((j['history'] as List?) ?? []).toList();
    j['version'] = (j['version'] as num? ?? 1).toInt();
    hist.add({'version': j['version'], 'change': 'repaired after checks'});
    j['history'] = hist;
  }
  File('$_cand/$id.json').writeAsStringSync(
    const JsonEncoder.withIndent(' ').convert(j),
  );
  File('$_cand/$id.build.json').writeAsStringSync(
    jsonEncode({'ms': a.ms, 'tokens': a.outputTokens, 'model': a.model}),
  );
}
