// The visual eval: asks a model to write a visual for each request in
// requests.json against a guide, then compiles, self checks, lays out and
// renders each one, with one repair round on failure. Writes a report, the
// code, the renders and a contact sheet to eval/runs/<run>/.
//
// Run from packages/visual_script:
//   EVAL_RUN=after flutter test eval/run_eval_test.dart
// Settings (environment):
//   EVAL_RUN    name of the output folder (default: the guide's name)
//   EVAL_GUIDE  guide file in eval/ (default guide.md)
//   EVAL_MODEL  OpenRouter model id (default anthropic/claude-haiku-5.5);
//               needs OPENROUTER_API_KEY, injected with secretspec
//   EVAL_ONLY   comma separated request ids
//   EVAL_REPAIR 0 to skip the repair round
//   EVAL_EFFORT reasoning effort for the model (default low)
//   EVAL_JUDGE  0 to skip the look judge (a vision model scores the
//               renders after the clock stops; see judge.dart)
//   EVAL_REPLAY  an earlier run's name: reuse its first answers instead of
//                asking the model, to measure kit changes on the same code
//   EVAL_LIBRARY 0 to run without the visual library and its search tool
//   EVAL_SET     seen (requests.json), held-out (requests_held_out.json)
//                or all (default)
//   EVAL_LOOKUP_MODELS  folder holding embeddinggemma-300m-ONNX: turns on the
//                lookup before the model writes (lookup.dart). The dev shell
//                sets it; `lookup-model` downloads the model there
//   EVAL_LOOKUP_PYTHON  python with numpy, onnxruntime and tokenizers
//                (default python3, which the dev shell provides)
//   EVAL_LOOKUP=0 to run without the lookup
//   EVAL_LOOKUP_IMAGES  1 to attach the night render of each entry found
//                (library/renders, made by library_render_test.dart)

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visual_kit/board.dart' as b;
import 'package:visual_kit/library_io.dart';
import 'package:visual_kit/visual_kit.dart';

import 'package:visual_script/src/search.dart';

import 'harness.dart';
import 'judge.dart';
import 'lookup.dart';
import 'openrouter.dart';

final _env = Platform.environment;
final _guideFile = _env['EVAL_GUIDE'] ?? 'guide.md';
final _model = _env['EVAL_MODEL'] ?? 'anthropic/claude-haiku-5.5';
final _run = _env['EVAL_RUN'] ?? _guideFile.replaceAll('.md', '');
final _repair = _env['EVAL_REPAIR'] != '0';
final _effort = _env['EVAL_EFFORT'] ?? 'low';
final _replay = _env['EVAL_REPLAY'];
final _judge = _env['EVAL_JUDGE'] != '0';
final _useLibrary = _env['EVAL_LIBRARY'] != '0';
final _library = _useLibrary ? loadLibrary('library/entries') : b.Library.empty;
final _set = _env['EVAL_SET'] ?? 'all';
final _lookupModels = _useLibrary && _env['EVAL_LOOKUP'] != '0'
    ? _env['EVAL_LOOKUP_MODELS']
    : null;
final _hedge = int.parse(_env['EVAL_HEDGE'] ?? '1');
final _lookupImages = _env['EVAL_LOOKUP_IMAGES'] == '1';
final _cards = {
  for (final f in Directory('library/entries').listSync().whereType<File>())
    if (f.path.endsWith('.json'))
      for (final d in [
        SearchDoc.fromJson(
          jsonDecode(f.readAsStringSync()) as Map<String, Object?>,
        ),
      ])
        d.id: d,
};
Lookup? _lookup;
final _only = (_env['EVAL_ONLY'] ?? '')
    .split(',')
    .where((s) => s.isNotEmpty)
    .toSet();

String _system(String guide) =>
    'You are the tutor of a learning app and write its teaching visuals in '
    'Dart. Follow this guide exactly.\n\n$guide';

String _ask(String request, LookupResult? found) {
  final write =
      'Write a visual for: $request\n\n'
      'Reply with only the complete Dart file in one ```dart code block.';
  if (!_useLibrary) return write;
  if (found == null) {
    return 'First call search_library once, with 2 to 4 words naming the main thing to draw. If a result shows that thing or something close that can carry the lesson (a tuning fork for pitch, a balance for a lever, a globe for a voyage), make it the hero Subject and build the scene around it. Then w${write.substring(1)}';
  }
  if (found.hits.isEmpty) {
    return 'No library subject fits this request, so build it from the basic '
        'parts. Call search_library only if the scene needs one specific '
        'object drawn well.\n\n$write';
  }
  final cards = found.hits.map((h) => entryCard(_cards[h.id]!)).join('\n\n');
  return 'The library has these drawn subjects for this request, best '
      'first${_lookupImages ? ' (their pictures are attached in the same order)' : ''}:\n\n'
      '$cards\n\n'
      'Make the one that best carries the lesson the hero Subject and build '
      'the scene around it, using its parts, anchors and params. You do not '
      'need search_library unless the scene needs something else drawn.'
      '\n\n$write';
}

final _index = LibraryIndex.load('library/entries');

/// The search_library tool, run in process; each call is appended to [log].
ModelTool _searchTool(File log) => ModelTool(
  'search_library',
  'Search the shared library of illustrated subjects and scene layouts for '
      'a visual. Give a few words: the main thing to draw and its field (for '
      'example "heart blood anatomy" or "orbit planet"). Returns the best '
      'entries with their parts and usage code.',
  {
    'type': 'object',
    'properties': {
      'query': {'type': 'string'},
    },
    'required': ['query'],
  },
  (args) async {
    final query = args['query'] as String? ?? '';
    final t = Stopwatch()..start();
    final text = _index.answer(query);
    final ms = t.elapsedMicroseconds / 1000;
    log.writeAsStringSync(
      '${jsonEncode({
        'query': query,
        'ms': ms,
        'hits': [for (final h in _index.search(query)) h.doc.id],
      })}\n',
      mode: FileMode.append,
    );
    return text;
  },
);

String _askRepair(String request, String code, List<String> errors) =>
    'You wrote this visual for: $request\n\n```dart\n$code\n```\n\n'
    'The app rejected it:\n${errors.map((e) => '- $e').join('\n')}\n\n'
    'Fix every problem. Reply with only the complete corrected Dart file in '
    'one ```dart code block.';

Future<Answer> _askModel(
  String system,
  String user, {
  required File searchLog,
  List<String> images = const [],
}) async {
  final r = await askOpenRouter(
    user,
    model: _model,
    system: system,
    images: images,
    effort: _effort,
    tools: [if (_useLibrary) _searchTool(searchLog)],
  );
  final m = RegExp(r'```dart\s*\n([\s\S]*?)```').firstMatch(r.text);
  return Answer(
    (m?[1] ?? r.text).trim(),
    r.ms,
    r.model,
    r.outputTokens,
    reasoningTokens: r.reasoningTokens,
    thinkMs: r.thinkMs,
    turns: r.turns,
  );
}

/// Waits for the first of [pending] to arrive, and takes it out.
Future<Answer> _next(List<Future<Answer>> pending) async {
  final (f, a) = await Future.any([
    for (final f in pending) f.then((a) => (f, a)),
  ]);
  pending.remove(f);
  return a;
}

class _Result {
  _Result(this.id, this.subject, this.request, this.set);
  final String id, subject, request, set;
  final attempts = <Attempt>[];

  /// Each search_library call: query, milliseconds, ids found.
  final searches = <Map<String, dynamic>>[];

  /// What the lookup found before the model wrote, if it ran.
  LookupResult? found;
  int get lookupMs => found?.ms ?? 0;
  double get searchMs =>
      searches.fold(0.0, (t, s) => t + (s['ms'] as num).toDouble());

  /// Whether the final code draws a library subject (otherwise it fell
  /// back to the basic parts).
  bool get usesLibrary => attempts.last.code.contains('Subject(');
  LookScore? look;

  /// How many attempts came before any repair (more than one when hedged).
  int firstRound = 1;
  bool get firstTry => attempts.take(firstRound).any((a) => a.ok);
  bool get repaired => attempts.length > firstRound;
  bool get passed => attempts.last.ok;

  /// Wall time from the lookup to the accepted visual, when answers were
  /// asked for at once and so overlap; otherwise the parts add up.
  int? wallMs;
  int get totalMs => wallMs ?? attempts.fold(lookupMs, (t, a) => t + a.totalMs);
}

void main() {
  List<Map<String, dynamic>> read(String file, String set) =>
      (jsonDecode(File(file).readAsStringSync()) as List)
          .cast<Map<String, dynamic>>()
          .map((r) => {...r, 'set': set})
          .toList();
  final requests = [
    if (_set != 'held-out') ...read('eval/requests.json', 'seen'),
    if (_set != 'seen') ...read('eval/requests_held_out.json', 'held-out'),
  ].where((r) => _only.isEmpty || _only.contains(r['id'])).toList();
  final guide = File('eval/$_guideFile').readAsStringSync();
  final out = Directory('eval/runs/$_run')..createSync(recursive: true);
  final results = <_Result>[];

  setUpAll(() async {
    final models = _lookupModels;
    if (models == null) return;
    _lookup = await Lookup.start(
      python: _env['EVAL_LOOKUP_PYTHON'] ?? 'python3',
      models: models,
      entries: 'library/entries',
    );
  });

  for (final req in requests) {
    final id = req['id'] as String;
    testWidgets(id, timeout: const Timeout(Duration(minutes: 6)), (
      tester,
    ) async {
      final res = _Result(
        id,
        req['subject'] as String,
        req['request'] as String,
        req['set'] as String,
      );
      results.add(res);
      final dir = Directory('${out.path}/$id')..createSync(recursive: true);
      final searchLog = File('${dir.path}/search.jsonl');
      if (searchLog.existsSync()) searchLog.deleteSync();
      Answer? answer;
      final wall = Stopwatch()..start();
      final pending = <Future<Answer>>[];
      if (_replay != null) {
        final old = File('eval/runs/$_replay/$id/attempt-1.dart');
        final json =
            jsonDecode(
                  File('eval/runs/$_replay/$id/result.json').readAsStringSync(),
                )
                as Map<String, dynamic>;
        final first = (json['attempts'] as List).first as Map<String, dynamic>;
        answer = Answer(
          old.readAsStringSync(),
          (first['modelMs'] as num).toInt(),
          '${first['model']} (replayed)',
          0,
        );
      } else {
        await tester.runAsync(() async {
          res.found = await _lookup?.find(res.request);
          pending.addAll([
            for (var i = 0; i < _hedge; i++)
              _askModel(
                _system(guide),
                _ask(res.request, res.found),
                searchLog: searchLog,
                images: [
                  if (_lookupImages)
                    for (final h in res.found?.hits ?? const <LookupHit>[])
                      'library/renders/${h.id}-night.png',
                ],
              ),
          ]);
          answer = await _next(pending);
        });
      }
      var a = await tryVisual(tester, answer!, library: _library);
      res.attempts.add(a);
      File('${dir.path}/attempt-1.dart').writeAsStringSync(a.code);
      while (!a.ok && pending.isNotEmpty) {
        await tester.runAsync(() async => answer = await _next(pending));
        a = await tryVisual(tester, answer!, library: _library);
        res.attempts.add(a);
        res.firstRound++;
        File(
          '${dir.path}/attempt-${res.attempts.length}.dart',
        ).writeAsStringSync(a.code);
      }
      if (!a.ok && _repair && _replay == null) {
        await tester.runAsync(() async {
          answer = await _askModel(
            _system(guide),
            _askRepair(res.request, a.code, a.errors.take(8).toList()),
            searchLog: searchLog,
          );
        });
        a = await tryVisual(tester, answer!, library: _library);
        res.attempts.add(a);
        File(
          '${dir.path}/attempt-${res.attempts.length}.dart',
        ).writeAsStringSync(a.code);
      }
      if (_hedge > 1) res.wallMs = wall.elapsedMilliseconds;
      // Answers not needed still run to the end; wait for them after the
      // clock stops so they do not slow the next request.
      if (pending.isNotEmpty) {
        await tester.runAsync(() => Future.wait(pending));
      }
      if (searchLog.existsSync()) {
        res.searches.addAll([
          for (final l in searchLog.readAsLinesSync())
            if (l.trim().isNotEmpty) jsonDecode(l) as Map<String, dynamic>,
        ]);
      }
      final board = a.board;
      if (board != null) {
        // A failed attempt shows the first step that has a problem.
        final bad = RegExp(
          r'^Step (\d+)',
        ).firstMatch(a.errors.isEmpty ? '' : a.errors.first);
        final step = bad != null
            ? int.parse(bad.group(1)!) - 1
            : board.stepCount - 1;
        for (final (theme, p) in [
          ('night', StagePalette.night),
          ('day', StagePalette.day),
        ]) {
          try {
            await renderBoard(tester, board, '${dir.path}/$theme.png', p, step);
          } catch (e) {
            a.errors.add('Rendering $theme failed: $e');
          }
        }
      }
      // The look judge runs after the clock stops: it is not part of the
      // tutor's path.
      if (_judge && File('${dir.path}/night.png').existsSync()) {
        await tester.runAsync(() async {
          res.look = await judgeLook([
            '${dir.path}/night.png',
            '${dir.path}/day.png',
          ], res.request);
        });
      }
      File('${dir.path}/result.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'id': id,
          'set': res.set,
          'usesLibrary': res.usesLibrary,
          if (res.found != null)
            'lookup': {
              'ms': res.found!.ms,
              'hits': [for (final h in res.found!.hits) h.toJson()],
            },
          'searches': res.searches,
          'attempts': [for (final x in res.attempts) x.toJson()],
          if (res.look != null) 'look': res.look!.toJson(),
        }),
      );
      tester.view.reset();
    });
  }

  tearDownAll(() async {
    await _lookup?.close();
    if (results.isEmpty) return;
    File('${out.path}/report.md').writeAsStringSync(_report(results, out.path));
    for (final set in ['seen', 'held-out']) {
      final rs = [
        for (final r in results)
          if (r.set == set) r,
      ];
      if (rs.isNotEmpty) await _sheet(rs, out.path, 'sheet-$set.png');
    }
  });
}

int _median(List<int> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  return s[s.length ~/ 2];
}

String _s(int ms) => (ms / 1000).toStringAsFixed(1);

String _summary(List<_Result> rs) {
  final first = rs.where((r) => r.firstTry).length;
  final passed = rs.where((r) => r.passed).length;
  final times = [
    for (final r in rs)
      if (r.passed) r.totalMs,
  ];
  final allTimes = [for (final r in rs) r.totalMs];
  final lines = [for (final r in rs) r.attempts.last.lines];
  final looks = [
    for (final r in rs)
      if (r.look != null) r.look!.total,
  ];
  final modelTimes = [
    for (final r in rs)
      for (final a in r.attempts) a.answer.ms,
  ];
  final answers = [
    for (final r in rs)
      for (final a in r.attempts) a.answer,
  ];
  final thinkMs = [for (final a in answers) a.thinkMs];
  final writeMs = [for (final a in answers) a.ms - a.thinkMs];
  final outTokens = [for (final a in answers) a.outputTokens];
  final thinkTokens = [for (final a in answers) a.reasoningTokens];
  String worst(List<int> v) => v.isEmpty ? '-' : '${v.reduce(math.max)}';
  final searched = rs.where((r) => r.searches.isNotEmpty).toList();
  final searchMs = [for (final r in searched) r.searchMs];
  final lib = rs.where((r) => r.usesLibrary).toList();
  final looked = rs.where((r) => r.found != null).toList();
  final offered = looked.where((r) => r.found!.hits.isNotEmpty).toList();
  final lookupMs = [for (final r in looked) r.lookupMs];
  final fallback = rs.where((r) => !r.usesLibrary).toList();
  String lookOf(List<_Result> x) {
    final l = [
      for (final r in x)
        if (r.look != null) r.look!.total,
    ];
    return l.isEmpty ? '-' : 'median ${_median(l)}';
  }

  String range(List<int> v) => v.isEmpty
      ? '-'
      : 'median ${_median(v)}, lowest ${v.reduce(math.min)}, highest ${v.reduce(math.max)}';
  return [
    '- **Passing first try**: $first of ${rs.length}',
    '- **Passing after one repair**: $passed of ${rs.length}',
    '- **Time to first frame**, search included (passing): median ${_s(_median(times))} s, worst ${times.isEmpty ? '-' : _s(times.reduce(math.max))} s; all requests: median ${_s(_median(allTimes))} s, worst ${allTimes.isEmpty ? '-' : _s(allTimes.reduce(math.max))} s',
    '- **Model call** (with its search turns): median ${_s(_median(modelTimes))} s, worst ${modelTimes.isEmpty ? '-' : _s(modelTimes.reduce(math.max))} s',
    '- **Model stages** (every answer): thinking median ${_s(_median(thinkMs))} s, worst ${thinkMs.isEmpty ? '-' : _s(thinkMs.reduce(math.max))} s; writing median ${_s(_median(writeMs))} s, worst ${writeMs.isEmpty ? '-' : _s(writeMs.reduce(math.max))} s; output tokens median ${_median(outTokens)}, worst ${worst(outTokens)}, of which thinking median ${_median(thinkTokens)}, worst ${worst(thinkTokens)}',
    if (looked.isNotEmpty)
      '- **Lookup** before the model (EmbeddingGemma): entries offered for ${offered.length} of ${rs.length}, used in ${offered.where((r) => r.usesLibrary).length} of those; ${_median(lookupMs)} ms median, ${lookupMs.reduce(math.max)} ms worst',
    if (_useLibrary)
      '- **Search**: ${searched.length} of ${rs.length} searched, ${searched.fold(0, (t, r) => t + r.searches.length)} searches; search tool time per request ${searchMs.isEmpty ? '-' : '${searchMs.reduce(math.max).toStringAsFixed(2)} ms at most'}',
    if (_useLibrary)
      '- **Library used** in the final visual: ${lib.length} of ${rs.length} (look ${lookOf(lib)}); fallback to basic parts: ${fallback.length} (look ${lookOf(fallback)})',
    '- **Lines written** (final attempt): median ${_median(lines)}',
    '- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): ${range(looks)}',
  ].join('\n');
}

String _report(List<_Result> rs, String dir) {
  final looks = [
    for (final r in rs)
      if (r.look != null) r.look!.total,
  ];
  final models = {
    for (final r in rs)
      for (final a in r.attempts) a.answer.model,
  };
  final sets = [
    for (final set in ['seen', 'held-out'])
      if (rs.any((r) => r.set == set)) set,
  ];
  final buf = StringBuffer()
    ..writeln('# Visual eval: $_run')
    ..writeln()
    ..writeln(
      '- **Guide**: `$_guideFile`; **model**: ${models.join(', ')} (OpenRouter, reasoning effort $_effort)${_hedge > 1 ? '; $_hedge first answers asked for at once, times are wall time' : ''}',
    )
    ..writeln(
      '- **Library**: ${_useLibrary ? '${_library.entries.length} entries, ${_lookupModels != null ? 'looked up before the model writes (EmbeddingGemma${_lookupImages ? ', with pictures' : ', text only'}), and ' : ''}searched with the search_library tool' : 'off'}',
    )
    ..writeln();
  for (final set in sets) {
    buf
      ..writeln(
        set == 'seen'
            ? '## Seen kinds (`requests.json`)'
            : '## Held out topics (`requests_held_out.json`)',
      )
      ..writeln()
      ..writeln(
        _summary([
          for (final r in rs)
            if (r.set == set) r,
        ]),
      )
      ..writeln()
      ..writeln('![Contact sheet](sheet-$set.png)')
      ..writeln();
  }
  buf
    ..writeln(
      'Time to first frame adds the lookup, the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.',
    )
    ..writeln()
    ..writeln('## Requests')
    ..writeln()
    ..writeln(
      '| Request | Set | Library | Lookup | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |',
    )
    ..writeln('|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|');
  for (final r in rs) {
    buf.writeln(
      '| ${r.id} | ${r.set} | ${r.usesLibrary ? 'yes' : 'no'} | ${r.found == null ? '-' : '${r.found!.hits.map((h) => '${h.id} ${h.score.toStringAsFixed(2)}').join(', ')} (${r.found!.ms} ms)'} | ${r.searches.map((q) => '"${q['query']}" (${(q['hits'] as List).take(2).join(', ')})').join('; ')} | ${r.firstTry ? 'pass' : 'fail'} | ${r.repaired ? (r.passed ? 'pass' : 'fail') : '-'} | ${r.look?.total ?? '-'} | '
      '${r.attempts.map((x) => _s(x.answer.ms)).join(' + ')} | ${r.attempts.map((x) => x.compileMs).join(' + ')} | '
      '${r.attempts.map((x) => x.checkMs).join(' + ')} | ${r.attempts.map((x) => x.layoutMs).join(' + ')} | '
      '${r.attempts.map((x) => x.frameMs).join(' + ')} | ${_s(r.totalMs)} | ${r.attempts.map((x) => x.lines).join(' / ')} |',
    );
  }
  if (looks.isNotEmpty) {
    buf
      ..writeln()
      ..writeln('## Look')
      ..writeln()
      ..writeln(
        '| Request | Look | ${lookCriteria.keys.join(' | ')} | Weakest point |',
      )
      ..writeln('|---|---|${'---|' * lookCriteria.length}---|');
    for (final r in rs) {
      final l = r.look;
      if (l == null) continue;
      buf.writeln(
        '| ${r.id} | ${l.total} | ${lookCriteria.keys.map((k) => l.scores[k] ?? '-').join(' | ')} | ${l.note} |',
      );
    }
  }
  buf
    ..writeln()
    ..writeln('## Failures')
    ..writeln();
  for (final r in rs) {
    for (final (i, a) in r.attempts.indexed) {
      if (a.ok) continue;
      buf.writeln('- **${r.id}**, attempt ${i + 1}:');
      for (final e in a.errors.take(5)) {
        buf.writeln('  - ${e.replaceAll('\n', ' ')}');
      }
    }
  }
  return buf.toString();
}

/// One image with every render, night and day side by side, so a person can
/// judge them at a glance.
Future<void> _sheet(List<_Result> rs, String dir, String name) async {
  const tileW = 320.0, tileH = 200.0, gap = 14.0, cols = 4;
  const cellW = tileW * 2 + gap * 2, cellH = tileH + 46;
  final rows = (rs.length / cols).ceil();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = Size(cols * cellW + gap, rows * cellH + gap);
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0E0D26));
  for (final (i, r) in rs.indexed) {
    final x = gap + (i % cols) * cellW, y = gap + (i ~/ cols) * cellH;
    for (final (k, theme) in ['night', 'day'].indexed) {
      final f = File('$dir/${r.id}/$theme.png');
      final rect = Rect.fromLTWH(x + k * (tileW + 4), y, tileW, tileH);
      if (f.existsSync()) {
        final codec = await ui.instantiateImageCodec(f.readAsBytesSync());
        final frame = await codec.getNextFrame();
        canvas.drawImageRect(
          frame.image,
          Offset.zero &
              Size(frame.image.width.toDouble(), frame.image.height.toDouble()),
          rect,
          Paint()..filterQuality = FilterQuality.medium,
        );
      } else {
        canvas.drawRect(rect, Paint()..color = const Color(0xFF2A1830));
      }
    }
    final status = r.firstTry
        ? 'first try'
        : r.passed
        ? 'after repair'
        : 'failed';
    final pb =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              fontFamily: 'packages/visual_kit/Lexend',
              fontSize: 15,
            ),
          )
          ..pushStyle(
            ui.TextStyle(
              color: r.passed
                  ? const Color(0xFFE9E7FF)
                  : const Color(0xFFFF9F8A),
            ),
          )
          ..addText(
            '${r.id}: $status, ${_s(r.totalMs)} s, ${r.attempts.last.lines} lines${r.look == null ? '' : ', look ${r.look!.total}'}${_useLibrary ? (r.usesLibrary ? ', library' : ', fallback') : ''}',
          );
    final para = pb.build()
      ..layout(const ui.ParagraphConstraints(width: cellW));
    canvas.drawParagraph(para, Offset(x, y + tileH + 8));
  }
  final image = await recorder.endRecording().toImage(
    size.width.ceil(),
    size.height.ceil(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$dir/$name').writeAsBytesSync(data!.buffer.asUint8List());
}
