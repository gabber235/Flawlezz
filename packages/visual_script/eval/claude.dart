// One call to a model through the `claude` CLI, with images, for the eval
// tools (the look judge, the library builder). Runs outside the
// repository with no tools, so the model sees only what it is given.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

class ClaudeAnswer {
  ClaudeAnswer(this.text, this.ms, this.outputTokens, this.model);
  final String text;
  final int ms, outputTokens;
  final String model;
}

/// Asks [model] [text] with [images] (PNG paths) attached, and [system] as
/// the system prompt when given. With [mcpConfig] the model may call the
/// [allowedTools] of that MCP server. Throws a [StateError] if the CLI
/// fails.
Future<ClaudeAnswer> askClaude(
  String text, {
  required String model,
  String? system,
  List<String> images = const [],
  String? effort,
  int thinking = 0,
  Duration? timeout,
  String? mcpConfig,
  List<String> allowedTools = const [],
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
    {'type': 'text', 'text': text},
  ];
  final dir = await Directory.systemTemp.createTemp('visual-claude-');
  try {
    final p = await Process.start(
      'claude',
      [
        '-p',
        '--model',
        model,
        if (effort != null) ...['--effort', effort],
        '--tools',
        '',
        '--no-session-persistence',
        '--setting-sources',
        'project',
        '--strict-mcp-config',
        if (mcpConfig != null) ...['--mcp-config', mcpConfig],
        if (allowedTools.isNotEmpty) ...[
          '--allowedTools',
          allowedTools.join(','),
        ],
        if (system != null) ...['--system-prompt', system],
        '--input-format',
        'stream-json',
        '--output-format',
        'stream-json',
        '--verbose',
      ],
      workingDirectory: dir.path,
      environment: {'MAX_THINKING_TOKENS': '$thinking'},
    );
    p.stdin.writeln(
      jsonEncode({
        'type': 'user',
        'message': {'role': 'user', 'content': content},
      }),
    );
    await p.stdin.close();
    final timer = timeout == null ? null : Timer(timeout, p.kill);
    final err = p.stderr.transform(utf8.decoder).join();
    final out = await p.stdout.transform(utf8.decoder).join();
    final code = await p.exitCode;
    timer?.cancel();
    var result = '';
    var tokens = 0;
    var used = model;
    for (final line in const LineSplitter().convert(out)) {
      if (!line.startsWith('{')) continue;
      final j = jsonDecode(line) as Map<String, dynamic>;
      if (j['type'] == 'result') {
        result = (j['result'] as String?) ?? '';
        tokens = ((j['usage'] as Map?)?['output_tokens'] as num?)?.toInt() ?? 0;
        final models = (j['modelUsage'] as Map?)?.keys.toList() ?? [];
        if (models.isNotEmpty) used = models.join('+');
      }
    }
    if (code != 0 && result.isEmpty) {
      throw StateError('claude exited $code: ${await err}');
    }
    return ClaudeAnswer(result, sw.elapsedMilliseconds, tokens, used);
  } finally {
    await dir.delete(recursive: true);
  }
}
