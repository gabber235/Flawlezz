// Ranks queries against the library with the word search, for comparing
// search methods: reads a JSON list of {"query": ...} and writes, per
// query, the top entries with scores and the lookup time.
//
//   dart run bin/library_rank.dart eval/retrieval.json out.json

import 'dart:convert';
import 'dart:io';

import 'package:visual_script/src/search.dart';

void main(List<String> args) {
  final index = LibraryIndex.load('library/entries');
  final cases = (jsonDecode(File(args[0]).readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();
  // Warm up, so the first query does not pay for the JIT.
  for (var i = 0; i < 50; i++) {
    index.search('warm up query $i');
  }
  final out = [
    for (final c in cases)
      () {
        final sw = Stopwatch()..start();
        final hits = index.search(c['query'] as String, limit: 5, floor: 0);
        final ms = sw.elapsedMicroseconds / 1000;
        return {
          'query': c['query'],
          'ms': ms,
          'hits': [
            for (final h in hits) {'id': h.doc.id, 'score': h.score},
          ],
        };
      }(),
  ];
  File(args[1]).writeAsStringSync(jsonEncode(out));
}
