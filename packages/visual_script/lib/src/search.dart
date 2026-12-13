// Search over the visual library, for the tutor's search_library tool.
// Plain Dart (no Flutter), so it runs in a small tool process or a server.
//
// Ranking is BM25 over an entry's words, with its id, title and tags
// counting more than its description. Words are lower cased and reduced to
// a rough stem, so "cells", "cell" and "cellular" meet.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

/// What search needs from an entry: its words and how to use it.
class SearchDoc {
  SearchDoc({
    required this.id,
    required this.kind,
    required this.title,
    required this.description,
    required this.tags,
    required this.usage,
    this.example = '',
    this.look,
    this.parts = const [],
    this.anchors = const [],
    this.params = const [],
  });

  factory SearchDoc.fromJson(Map<String, Object?> j) {
    final art = j['art'] as Map<String, Object?>?;
    List<String> keys(String k) =>
        ((art?[k] as Map?)?.keys ?? const []).cast<String>().toList();
    return SearchDoc(
      id: j['id'] as String,
      kind: j['kind'] as String,
      title: j['title'] as String,
      description: j['description'] as String,
      tags: ((j['tags'] as List?) ?? const []).cast<String>(),
      usage: j['usage'] as String? ?? '',
      example: j['example'] as String? ?? '',
      look: ((j['checks'] as Map?)?['look'] as num?)?.toInt(),
      parts: keys('parts'),
      anchors: keys('anchors'),
      params: keys('params'),
    );
  }

  final String id, kind, title, description, usage;

  /// A complete checked scene built around this entry, the starting code a
  /// writer adapts to a request.
  final String example;
  final List<String> tags, parts, anchors, params;
  final int? look;
}

/// One search hit.
class Hit {
  Hit(this.doc, this.score);
  final SearchDoc doc;
  final double score;
}

String _stem(String w) {
  for (final end in ['ular', 'ing', 'ies', 'es', 'ed', 's']) {
    if (w.length > end.length + 3 && w.endsWith(end)) {
      return w.substring(0, w.length - end.length);
    }
  }
  return w;
}

const _stop = {
  'a',
  'an',
  'the',
  'of',
  'and',
  'or',
  'to',
  'in',
  'on',
  'for',
  'with',
  'how',
  'what',
  'is',
  'are',
  'it',
  'its',
  'by',
  'from',
  'that',
  'this',
  'as',
  'at',
  'be',
  'one',
  'each',
  'show',
  'step',
  'steps',
  'learner',
};

List<String> words(String text) => [
  for (final w in text.toLowerCase().split(RegExp(r'[^a-z0-9]+')))
    if (w.length > 1 && !_stop.contains(w)) _stem(w),
];

/// A searchable library.
class LibraryIndex {
  LibraryIndex(this.docs) {
    for (final d in docs) {
      final tf = <String, double>{};
      void add(String text, double weight) {
        for (final w in words(text)) {
          tf[w] = (tf[w] ?? 0) + weight;
        }
      }

      add(d.id.replaceAll('-', ' '), 3);
      add(d.title, 3);
      add(d.tags.join(' '), 3);
      add(d.description, 1);
      add(d.parts.join(' '), .5);
      _tf.add(tf);
      _len.add(tf.values.fold(0.0, (a, b) => a + b));
      for (final w in tf.keys) {
        _df[w] = (_df[w] ?? 0) + 1;
      }
    }
    _avg = _len.isEmpty ? 1 : _len.reduce((a, b) => a + b) / _len.length;
  }

  /// Reads every entry in [dir].
  factory LibraryIndex.load(String dir) {
    final d = Directory(dir);
    if (!d.existsSync()) return LibraryIndex(const []);
    return LibraryIndex([
      for (final f in d.listSync().whereType<File>())
        if (f.path.endsWith('.json'))
          SearchDoc.fromJson(
            (jsonDecode(f.readAsStringSync()) as Map).cast<String, Object?>(),
          ),
    ]);
  }

  final List<SearchDoc> docs;
  final _tf = <Map<String, double>>[];
  final _len = <double>[];
  final _df = <String, int>{};
  late final double _avg;

  /// The best entries for [query], best first, at most [limit], each
  /// scoring at least [floor].
  List<Hit> search(String query, {int limit = 4, double floor = 1.5}) {
    final q = words(query).toSet();
    final n = docs.length;
    final hits = <Hit>[];
    for (var i = 0; i < n; i++) {
      var score = 0.0;
      for (final w in q) {
        final f = _tf[i][w];
        if (f == null) continue;
        final idf = math.log(1 + (n - _df[w]! + .5) / (_df[w]! + .5));
        const k1 = 1.2, b = .75;
        score += idf * f * (k1 + 1) / (f + k1 * (1 - b + b * _len[i] / _avg));
      }
      if (score >= floor) hits.add(Hit(docs[i], score));
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.take(limit).toList();
  }

  /// The tool's answer for [query]: each hit with how to use it, or what
  /// to do when nothing fits.
  String answer(String query) {
    final hits = search(query);
    if (hits.isEmpty) {
      return 'Nothing in the library fits "$query". Try other words (the '
          'thing itself, its field), or build the scene from Prop, Node, '
          'Blob, Atom, Chart, Bars and Timeline as the guide shows.';
    }
    return [for (final h in hits) entryCard(h.doc)].join('\n\n');
  }
}

/// How an entry is shown to the model: what it draws, its parts, anchors
/// and params, and a usage line. Shared by the search tool and the lookup
/// the harness does before the model writes.
String entryCard(SearchDoc d) {
  final out = StringBuffer()
    ..writeln('## ${d.id} (${d.kind})')
    ..writeln('${d.title}: ${d.description}');
  if (d.kind == 'subject') {
    if (d.parts.isNotEmpty) out.writeln('parts: ${d.parts.join(', ')}');
    if (d.anchors.isNotEmpty) out.writeln('anchors: ${d.anchors.join(', ')}');
    if (d.params.isNotEmpty) out.writeln('params: ${d.params.join(', ')}');
  }
  out.write('```dart\n${d.usage.trim()}\n```');
  return out.toString();
}
