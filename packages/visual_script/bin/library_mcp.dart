// The search_library tool as a stdio MCP server, so a model run through
// `claude -p` can search the visual library. In the product the same
// search runs behind the tutor's tool.
//
//   dart compile exe bin/library_mcp.dart -o <exe>
//   <exe> <library/entries dir> [log file]
//
// Each search is appended to the log file as a JSON line with its time.

import 'dart:convert';
import 'dart:io';

import 'package:visual_script/src/search.dart';

void main(List<String> args) {
  final sw = Stopwatch()..start();
  final index = LibraryIndex.load(args.isEmpty ? 'library/entries' : args[0]);
  final loadMs = sw.elapsedMilliseconds;
  final log = args.length > 1 ? File(args[1]) : null;

  void send(Object? id, Map<String, Object?> result) => stdout.writeln(
    jsonEncode({'jsonrpc': '2.0', 'id': id, 'result': result}),
  );

  stdin.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
    if (line.trim().isEmpty) return;
    final msg = jsonDecode(line) as Map<String, Object?>;
    final id = msg['id'];
    switch (msg['method']) {
      case 'initialize':
        send(id, {
          'protocolVersion':
              (msg['params'] as Map?)?['protocolVersion'] ?? '2025-06-18',
          'capabilities': {'tools': {}},
          'serverInfo': {'name': 'library', 'version': '1'},
        });
      case 'tools/list':
        send(id, {
          'tools': [
            {
              'name': 'search_library',
              'description':
                  'Search the shared library of illustrated subjects and '
                  'scene layouts for a visual. Give a few words: the main '
                  'thing to draw and its field (for example "heart blood '
                  'anatomy" or "orbit planet"). Returns the best entries with '
                  'their parts and usage code.',
              'inputSchema': {
                'type': 'object',
                'properties': {
                  'query': {'type': 'string'},
                },
                'required': ['query'],
              },
            },
          ],
        });
      case 'tools/call':
        final p = (msg['params'] as Map).cast<String, Object?>();
        final query = ((p['arguments'] as Map?)?['query'] as String?) ?? '';
        final t = Stopwatch()..start();
        final text = index.answer(query);
        final ms = t.elapsedMicroseconds / 1000;
        log?.writeAsStringSync(
          '${jsonEncode({'query': query, 'ms': ms, 'loadMs': loadMs, 'hits': index.search(query).map((h) => h.doc.id).toList()})}\n',
          mode: FileMode.append,
        );
        send(id, {
          'content': [
            {'type': 'text', 'text': text},
          ],
        });
      case 'ping':
        send(id, {});
      default:
        if (id != null) {
          stdout.writeln(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': id,
              'error': {'code': -32601, 'message': 'unknown method'},
            }),
          );
        }
    }
  });
}
