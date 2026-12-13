// The library lookup the harness does before the model writes: a resident
// EmbeddingGemma process (lookup_server.py) that finds the entries fitting a
// request, so the model sees them in its first message instead of spending a
// turn on search_library.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// One fitting entry and its similarity to the request.
class LookupHit {
  LookupHit(this.id, this.score);
  final String id;
  final double score;
  Map<String, Object> toJson() => {'id': id, 'score': score};
}

class LookupResult {
  LookupResult(this.hits, this.ms);
  final List<LookupHit> hits;

  /// Wall time of the lookup as the harness sees it, round trip included.
  final int ms;
}

/// The lookup process. Start once with [start], ask with [find], and
/// [close] when done.
class Lookup {
  Lookup._(this._process, this._lines, this.loadMs);

  final Process _process;
  final StreamIterator<String> _lines;

  /// How long the model and the entry embeddings took to load.
  final int loadMs;

  /// Starts `python eval/lookup_server.py models entries` and waits until it
  /// has embedded every entry. Throws a [StateError] if it does not start.
  static Future<Lookup> start({
    required String python,
    required String models,
    required String entries,
  }) async {
    final p = await Process.start(python, [
      'eval/lookup_server.py',
      models,
      entries,
    ]);
    final err = p.stderr.transform(utf8.decoder).join();
    final lines = StreamIterator(
      p.stdout.transform(utf8.decoder).transform(const LineSplitter()),
    );
    if (!await lines.moveNext()) {
      throw StateError('the lookup did not start: ${await err}');
    }
    final ready = jsonDecode(lines.current) as Map<String, dynamic>;
    return Lookup._(p, lines, (ready['loadMs'] as num).toInt());
  }

  /// The entries that fit [query], best first; empty when nothing fits.
  Future<LookupResult> find(String query, {int limit = 3}) async {
    final sw = Stopwatch()..start();
    _process.stdin.writeln(jsonEncode({'query': query, 'limit': limit}));
    await _process.stdin.flush();
    if (!await _lines.moveNext()) {
      throw StateError('the lookup process stopped');
    }
    final j = jsonDecode(_lines.current) as Map<String, dynamic>;
    return LookupResult([
      for (final h in (j['hits'] as List).cast<Map<String, dynamic>>())
        LookupHit(h['id'] as String, (h['score'] as num).toDouble()),
    ], sw.elapsedMilliseconds);
  }

  Future<void> close() async {
    await _process.stdin.close();
    await _process.exitCode;
  }
}
