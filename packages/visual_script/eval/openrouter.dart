// One model call through OpenRouter's chat API, streamed so the time spent
// thinking and the time spent writing are known apart. Tools the model may
// call (search_library) run in this process.
//
// The key is read from OPENROUTER_API_KEY only (inject it with secretspec);
// it is never written anywhere.

import 'dart:convert';
import 'dart:io';

/// A tool the model may call: its OpenAI style schema and what it does.
class ModelTool {
  ModelTool(this.name, this.description, this.parameters, this.run);
  final String name, description;
  final Map<String, Object?> parameters;
  final Future<String> Function(Map<String, Object?> args) run;

  Map<String, Object?> toJson() => {
    'type': 'function',
    'function': {
      'name': name,
      'description': description,
      'parameters': parameters,
    },
  };
}

/// What a call cost in time and tokens, summed over its tool turns.
class ModelReply {
  ModelReply({
    required this.text,
    required this.model,
    required this.ms,
    required this.thinkMs,
    required this.outputTokens,
    required this.reasoningTokens,
    required this.promptTokens,
    required this.cachedTokens,
    required this.turns,
  });
  final String text, model;

  /// Wall time of the whole call, tool turns included.
  final int ms;

  /// Time from sending each turn until its first written token, summed:
  /// the waiting a person sees before anything appears.
  final int thinkMs;
  final int outputTokens, reasoningTokens, promptTokens, cachedTokens, turns;
}

const _url = 'https://openrouter.ai/api/v1/chat/completions';

/// flutter_test replaces HttpClient with one that answers every request with
/// 400; the eval runs inside widget tests, so it asks for the real one.
class _RealHttp extends HttpOverrides {}

/// Asks [model] with [system] and [text] plus [images] (PNG paths), letting
/// it call [tools]. [effort] sets the reasoning effort (low, medium, high).
/// Throws a [StateError] when the API fails or no key is set.
Future<ModelReply> askOpenRouter(
  String text, {
  required String model,
  required String system,
  List<String> images = const [],
  String effort = 'low',
  List<ModelTool> tools = const [],
  int maxTurns = 3,
  Duration timeout = const Duration(minutes: 3),
}) async {
  final key = Platform.environment['OPENROUTER_API_KEY'];
  if (key == null || key.isEmpty) {
    throw StateError('OPENROUTER_API_KEY is not set; run through secretspec');
  }
  final messages = <Map<String, Object?>>[
    {
      'role': 'system',
      // The guide is the same on every call, so it is cached.
      'content': [
        {
          'type': 'text',
          'text': system,
          'cache_control': {'type': 'ephemeral'},
        },
      ],
    },
    {
      'role': 'user',
      'content': [
        for (final path in images)
          {
            'type': 'image_url',
            'image_url': {
              'url':
                  'data:image/png;base64,${base64Encode(File(path).readAsBytesSync())}',
            },
          },
        {'type': 'text', 'text': text},
      ],
    },
  ];
  final client = HttpOverrides.runWithHttpOverrides(
    HttpClient.new,
    _RealHttp(),
  );
  final sw = Stopwatch()..start();
  var thinkMs = 0, out = 0, reasoning = 0, prompt = 0, cached = 0, turns = 0;
  var used = model;
  try {
    while (true) {
      turns++;
      final turnStart = sw.elapsedMilliseconds;
      int? firstWritten;
      final req = await client.postUrl(Uri.parse(_url));
      req.headers
        ..set('authorization', 'Bearer $key')
        ..contentType = ContentType.json;
      req.add(
        utf8.encode(
          jsonEncode({
            'model': model,
            'stream': true,
            'reasoning': {'effort': effort},
            'usage': {'include': true},
            'messages': messages,
            if (tools.isNotEmpty && turns <= maxTurns)
              'tools': [for (final t in tools) t.toJson()],
          }),
        ),
      );
      final res = await req.close().timeout(timeout);
      if (res.statusCode != 200) {
        final body = await res.transform(utf8.decoder).join();
        throw StateError('OpenRouter ${res.statusCode}: $body');
      }
      final content = StringBuffer();
      final calls = <int, Map<String, Object?>>{};
      String? finish;
      await for (final line
          in res
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .timeout(timeout)) {
        if (!line.startsWith('data: ')) continue;
        final data = line.substring(6).trim();
        if (data == '[DONE]') break;
        final j = jsonDecode(data) as Map<String, dynamic>;
        if (j['error'] != null) throw StateError('OpenRouter: ${j['error']}');
        used = j['model'] as String? ?? used;
        final usage = j['usage'] as Map<String, dynamic>?;
        if (usage != null) {
          out += (usage['completion_tokens'] as num?)?.toInt() ?? 0;
          prompt += (usage['prompt_tokens'] as num?)?.toInt() ?? 0;
          reasoning +=
              ((usage['completion_tokens_details'] as Map?)?['reasoning_tokens']
                      as num?)
                  ?.toInt() ??
              0;
          cached +=
              ((usage['prompt_tokens_details'] as Map?)?['cached_tokens']
                      as num?)
                  ?.toInt() ??
              0;
        }
        for (final c in (j['choices'] as List? ?? const [])) {
          final choice = c as Map<String, dynamic>;
          finish = choice['finish_reason'] as String? ?? finish;
          final delta = choice['delta'] as Map<String, dynamic>? ?? const {};
          final piece = delta['content'] as String?;
          final toolDelta = delta['tool_calls'] as List?;
          if ((piece != null && piece.isNotEmpty) || toolDelta != null) {
            firstWritten ??= sw.elapsedMilliseconds;
          }
          if (piece != null) content.write(piece);
          for (final t in toolDelta ?? const []) {
            final m = t as Map<String, dynamic>;
            final call = calls.putIfAbsent(
              (m['index'] as num?)?.toInt() ?? 0,
              () => {'id': '', 'name': '', 'args': StringBuffer()},
            );
            if (m['id'] != null) call['id'] = m['id'];
            final f = m['function'] as Map<String, dynamic>?;
            if (f?['name'] != null) call['name'] = f!['name'];
            if (f?['arguments'] != null) {
              (call['args'] as StringBuffer).write(f!['arguments']);
            }
          }
        }
      }
      thinkMs += (firstWritten ?? sw.elapsedMilliseconds) - turnStart;
      if (calls.isEmpty || finish != 'tool_calls' && content.isNotEmpty) {
        return ModelReply(
          text: content.toString(),
          model: used,
          ms: sw.elapsedMilliseconds,
          thinkMs: thinkMs,
          outputTokens: out,
          reasoningTokens: reasoning,
          promptTokens: prompt,
          cachedTokens: cached,
          turns: turns,
        );
      }
      messages.add({
        'role': 'assistant',
        'content': content.isEmpty ? null : content.toString(),
        'tool_calls': [
          for (final c in calls.values)
            {
              'id': c['id'],
              'type': 'function',
              'function': {
                'name': c['name'],
                'arguments': c['args'].toString(),
              },
            },
        ],
      });
      for (final c in calls.values) {
        final tool = tools.where((t) => t.name == c['name']).firstOrNull;
        final argText = c['args'].toString();
        final args = argText.isEmpty
            ? <String, Object?>{}
            : jsonDecode(argText) as Map<String, Object?>;
        messages.add({
          'role': 'tool',
          'tool_call_id': c['id'],
          'content': tool == null
              ? 'There is no tool named ${c['name']}.'
              : await tool.run(args),
        });
      }
    }
  } finally {
    client.close(force: true);
  }
}
