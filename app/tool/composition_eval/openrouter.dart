/// The optional live model, through OpenRouter's streaming chat API.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'model.dart';

final _url = Uri.parse('https://openrouter.ai/api/v1/chat/completions');

/// Sends requests with [client], which the caller owns and closes.
Model openRouter(http.Client client, String key) => (request) async* {
  final response = await client.send(
    http.AbortableRequest('POST', _url, abortTrigger: request.cancelled)
      ..headers.addAll({
        'authorization': 'Bearer $key',
        'content-type': 'application/json',
      })
      ..body = jsonEncode({
        'model': request.model,
        'messages': request.messages,
        'tools': request.tools,
        'stream': true,
        'max_tokens': 8000,
        'usage': {'include': true},
      }),
  );
  if (response.statusCode != 200) {
    final body = await response.stream.bytesToString();
    throw StateError('OpenRouter ${response.statusCode}: ${_short(body)}');
  }

  final calls =
      <int, ({StringBuffer id, StringBuffer name, StringBuffer text})>{};
  var sent = 0;
  var started = false;
  String? provider, finish;
  int? outputTokens;
  double? usd;

  // Calls arrive one after another, so one is complete when the next begins.
  Iterable<ToolCall> completed({required bool all}) sync* {
    final ready = calls.values.toList();
    while (sent < ready.length - (all ? 0 : 1)) {
      final call = ready[sent++];
      yield ToolCall('${call.id}', '${call.name}', '${call.text}');
    }
  }

  await for (final line
      in response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
    if (!line.startsWith('data: ')) continue;
    final data = line.substring(6).trim();
    if (data == '[DONE]') break;
    final chunk = jsonDecode(data) as Map<String, dynamic>;
    if (chunk['error'] case final error?) {
      throw StateError('OpenRouter: ${_short('$error')}');
    }
    provider = chunk['provider'] as String? ?? provider;
    if (chunk['usage'] case final Map<String, dynamic> usage) {
      outputTokens = (usage['completion_tokens'] as num?)?.toInt();
      usd = (usage['cost'] as num?)?.toDouble();
    }
    for (final choice in chunk['choices'] as List? ?? const []) {
      final delta = (choice as Map)['delta'] as Map? ?? const {};
      final toolCalls = delta['tool_calls'] as List? ?? const [];
      if (!started &&
          (toolCalls.isNotEmpty ||
              '${delta['content'] ?? ''}${delta['reasoning'] ?? ''}'
                  .isNotEmpty)) {
        started = true;
        yield const FirstToken();
      }
      for (final part in toolCalls.cast<Map<String, dynamic>>()) {
        final call = calls.putIfAbsent(
          (part['index'] as num?)?.toInt() ?? 0,
          () =>
              (id: StringBuffer(), name: StringBuffer(), text: StringBuffer()),
        );
        final function = part['function'] as Map? ?? const {};
        // Some providers repeat the identity with every piece.
        if (call.id.isEmpty) call.id.write(part['id'] ?? '');
        if (call.name.isEmpty) call.name.write(function['name'] ?? '');
        call.text.write(function['arguments'] ?? '');
      }
      yield* Stream.fromIterable(completed(all: false));
      finish = choice['finish_reason'] as String? ?? finish;
      if (finish == 'stop' || finish == 'tool_calls') {
        yield* Stream.fromIterable(completed(all: true));
      }
    }
  }
  // A cut off reply must not pass for a finished one.
  if (finish != 'stop' && finish != 'tool_calls') {
    throw StateError('The reply ended early (${finish ?? 'connection lost'})');
  }
  yield Finished(provider: provider, outputTokens: outputTokens, usd: usd);
};

String _short(String text) =>
    text.length <= 300 ? text : '${text.substring(0, 300)}...';
