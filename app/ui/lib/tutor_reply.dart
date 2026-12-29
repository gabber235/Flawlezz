import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'equations.dart';
import 'home_palette.dart';
import 'study.dart';
import 'sources.dart';
import 'voice_text.dart';

/// A tutor message with light markup.
///
/// Blank lines separate thoughts. Headings, quoted lines, bullets and numbered
/// steps work both in conversation and in a :::card[label], :::aside or
/// :::more[label] block. An unindented ::: closes a block. Inline emphasis,
/// equations, short labels, handwritten notes and replies share one timeline.
/// Anything else, HTML included, is shown as the text it is.
///
/// A reply button passes exactly its visible label to [send]. Buttons show
/// only on the [latest] finished message, and are disabled without [send].
/// While [streaming], a construct that has not fully arrived never shows its
/// markers. Text alignment follows the surrounding [DefaultTextStyle].
///
/// A message that first appears [latest] or [streaming] arrives phrase by
/// phrase in reading order, and so does anything added to it later. Older
/// messages, and all messages without animations, are in place at once. Layout
/// and semantics always hold the full text.
class TutorReply extends StatefulWidget {
  const TutorReply({
    super.key,
    required this.text,
    required this.streaming,
    required this.latest,
    required this.send,
  });
  final String text;
  final bool streaming;
  final bool latest;
  final ValueChanged<String>? send;

  @override
  State<TutorReply> createState() => _TutorReplyState();
}

class _TutorReplyState extends State<TutorReply>
    with SingleTickerProviderStateMixin {
  final _reveal = _Reveal();
  late final Ticker _ticker = createTicker(_tick);
  late List<_Block> _blocks;
  late SourcedText _sources;
  bool _planned = false;

  /// The time of [_reveal] when the ticker last started.
  double _base = 0;

  bool get _actions => widget.latest && !widget.streaming;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (!_planned) {
      _planned = true;
      _plan(settled: still || !widget.latest && !widget.streaming);
    } else if (still) {
      _plan(settled: true);
    }
  }

  @override
  void didUpdateWidget(TutorReply old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text &&
        old.streaming == widget.streaming &&
        old.latest == widget.latest) {
      return;
    }
    _plan(settled: MediaQuery.disableAnimationsOf(context));
  }

  @override
  void dispose() {
    _ticker.dispose();
    _reveal.dispose();
    super.dispose();
  }

  void _plan({required bool settled}) {
    _sources = SourcedText(widget.text, streaming: widget.streaming);
    _blocks = _parse(
      _sources.text.replaceAll('\r\n', '\n'),
      open: widget.streaming,
    );
    _reveal.plan(
      _blocks,
      open: widget.streaming,
      actions: _actions,
      settled: settled,
    );
    if (_reveal.done) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _base = _reveal.now;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    _reveal.now = _base + elapsed.inMicroseconds / 1e6;
    if (_reveal.done) _ticker.stop();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: _sources.withSources(
      _Blocks(
        _blocks,
        size: MediaQuery.sizeOf(context).width >= 700 ? 19 : 17,
        actions: _actions,
        send: widget.send,
        reveal: _reveal,
      ),
    ),
  );
}

/// The visible prose of a finished tutor message, for a reading voice.
///
/// Collapsed details stay out, because opening them is up to the learner.
/// Reply buttons are the learner's words, so the tutor does not say them.
/// With [aloud] formulas are in words where the language allows it.
String spokenReply(String text, {bool aloud = false}) {
  final words = aloud && saysFormulas(text);
  Iterable<String> say(List<_Block> blocks) sync* {
    for (final block in blocks) {
      switch (block) {
        case _Prose(:final runs, :final marker):
          final number = marker?.endsWith('.') == true ? '$marker ' : '';
          yield '$number${spokenText([for (final run in runs) run.text].join(), aloud: words)}';
        case _Panel(kind: _PanelKind.more) || _Replies():
          break;
        case _Panel(:final title, :final body):
          if (title.isNotEmpty) {
            yield spokenText(
              [for (final run in title) run.text].join(),
              aloud: words,
            );
          }
          yield* say(body);
      }
    }
  }

  return say(
    _parse(SourcedText(text).text.replaceAll('\r\n', '\n'), open: false),
  ).join('\n\n');
}

// Reading the markup.

sealed class _Block {
  const _Block();
}

class _Prose extends _Block {
  const _Prose(this.runs, {this.level = 0, this.marker});
  final String? marker;
  final List<_Run> runs;

  /// The number of `#` signs, or 0 for a paragraph.
  final int level;
}

class _Replies extends _Block {
  _Replies(this.labels);
  final List<String> labels;
}

enum _PanelKind { card, aside, more }

class _Panel extends _Block {
  const _Panel(this.kind, this.title, this.body);
  final _PanelKind kind;
  final List<_Run> title;
  final List<_Block> body;
}

enum _Tone { plain, term, mint, coral, sky, hand, kick, pill, soft }

typedef _Look = ({bool strong, _Tone tone});
typedef _Run = ({String text, _Look look});

const _Look _plain = (strong: false, tone: _Tone.plain);
const _button = ':button[';
const _openers = {
  ':::more[': _PanelKind.more,
  ':::card[': _PanelKind.card,
  ':::aside': _PanelKind.aside,
};

final _heading = RegExp(r'^(#{1,6})\s+(\S.*)$');
final _marked = RegExp(r'^(>|-|\d{1,2}\.)\s+(\S.*)$');
final _partialLine = RegExp(r'^(?:#{1,6}|-|>|\d{1,2}\.)$');
final _wordy = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _latin = RegExp('[A-Za-z0-9]');
final _space = RegExp(r'\s');
final _tones = [
  for (final tone in _Tone.values)
    if (tone != _Tone.plain && tone != _Tone.term) tone.name,
];
final _tag = RegExp(
  ':(${_tones.join('|')})'
  r'\[',
);
final _tags = [_button, for (final name in _tones) ':$name['];

/// A formula still arriving. A digit after the dollar is more likely a price.
final _partialFormula = RegExp(
  r'(?<![\\$])(?:\$\$[^$]*\$?|\$(?![\s\d$])[^$\n]{0,200})$',
);

/// With [open], the end of [text] may still be cut off mid construct.
List<_Block> _parse(
  String text, {
  required bool open,
  bool allowPanels = true,
}) {
  final blocks = <_Block>[];
  final prose = <String>[];
  void flush({bool open = false}) {
    final joined = prose.join('\n').replaceAll(RegExp(r'^\n+|\n+$'), '');
    prose.clear();
    if (joined.trim().isEmpty) return;
    final runs = _runs(joined, open: open);
    if (runs.isNotEmpty) blocks.add(_Prose(runs));
  }

  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    final trimmed = line.trim();
    final partial = open && i == lines.length - 1;

    if (trimmed == ':::' || trimmed == '---') {
      flush();
      continue;
    }
    if (partial &&
        (_partialLine.hasMatch(trimmed) ||
            trimmed == '--' ||
            (trimmed.isNotEmpty &&
                _openers.keys.any((opener) => opener.startsWith(trimmed))))) {
      continue;
    }
    if (allowPanels) {
      final opener = _openers.keys.where(trimmed.startsWith).firstOrNull;
      if (opener != null) {
        final kind = _openers[opener]!;
        final aside = kind == _PanelKind.aside;
        final end = aside
            ? opener.length - 1
            : _bracket(trimmed, opener.length);
        if (end == null && partial) continue;
        if (end != null) {
          flush();
          final close = lines.indexWhere((l) => l.trim() == ':::', i + 1);
          final stop = close < 0 ? lines.length : close;
          final rest = trimmed.substring(end + 1).trim();
          final title = aside
              ? ''
              : trimmed.substring(opener.length, end).trim();
          blocks.add(
            _Panel(
              kind,
              _runs(
                title.isEmpty && kind == _PanelKind.more ? 'More' : title,
                open: false,
              ),
              _parse(
                [
                  if (rest.isNotEmpty) rest,
                  ...lines.sublist(i + 1, stop),
                ].join('\n'),
                open: open && close < 0,
                allowPanels: false,
              ),
            ),
          );
          i = stop;
          continue;
        }
      }
    }

    final labels = <String>[];
    var at = line.indexOf(_button);
    while (at >= 0) {
      final end = _bracket(line, at + _button.length);
      if (end == null) {
        if (partial) line = line.substring(0, at);
        break;
      }
      final label = line.substring(at + _button.length, end).trim();
      if (label.isNotEmpty) labels.add(label);
      final before = line.substring(0, at).trimRight();
      line = '$before ${line.substring(end + 1).trimLeft()}'.trimRight();
      at = line.indexOf(_button);
    }
    // A list marker or comma that only served the buttons goes with them.
    if (labels.isNotEmpty && !_wordy.hasMatch(line)) line = '';

    if (_heading.firstMatch(line.trim()) case final match?) {
      flush();
      final runs = _runs(match[2]!, open: partial);
      if (runs.isNotEmpty) {
        blocks.add(_Prose(runs, level: match[1]!.length));
      }
    } else if (_marked.firstMatch(line.trim()) case final match?) {
      flush();
      final runs = _runs(match[2]!, open: partial);
      if (runs.isNotEmpty) blocks.add(_Prose(runs, marker: match[1]!));
    } else if (line.trim().isEmpty && !_insideFormula(prose)) {
      flush();
    } else {
      prose.add(line);
    }
    if (labels.isEmpty) continue;
    flush();
    if (blocks.lastOrNull case final _Replies replies) {
      replies.labels.addAll(labels);
    } else {
      blocks.add(_Replies(labels));
    }
  }
  flush(open: open);
  return blocks;
}

/// Whether [lines] end inside a display formula, which may hold blank lines.
bool _insideFormula(List<String> lines) =>
    r'$$'.allMatches(lines.join('\n')).length.isOdd;

/// The bracket that closes the one before [from], on the same line.
int? _bracket(String text, int from) {
  var depth = 0;
  for (var i = from; i < text.length; i++) {
    switch (text[i]) {
      case '\n':
        return null;
      case '[':
        depth++;
      case ']':
        if (depth-- == 0) return i;
    }
  }
  return null;
}

/// Where [marker] closes on the same line, ignoring any inside a formula.
int? _closing(String text, int from, String marker) {
  for (var i = from; i < text.length; i++) {
    if (tutorFormula.matchAsPrefix(text, i) case final match?) {
      i = match.end - 1;
      continue;
    }
    if (text[i] == '\n') return null;
    if (i > from &&
        text.startsWith(marker, i) &&
        !_space.hasMatch(text[i - 1])) {
      return i;
    }
  }
  return null;
}

List<_Run> _runs(
  String text, {
  required bool open,
  _Look look = _plain,
  int depth = 0,
}) {
  if (depth >= 6) return [(text: text, look: look)];
  final runs = <_Run>[];
  var from = 0;
  void flush(int to) {
    if (to > from) runs.add((text: text.substring(from, to), look: look));
  }

  /// Everything before a held back tail, without the line break leading to it.
  List<_Run> hold(int at) {
    while (at > from && text[at - 1] == '\n') {
      at--;
    }
    flush(at);
    return runs;
  }

  var i = 0;
  while (i < text.length) {
    final char = text[i];
    if (char == r'\') {
      i += 2;
      continue;
    }
    if (char == r'$') {
      if (tutorFormula.matchAsPrefix(text, i) case final match?) {
        i = match.end;
        continue;
      }
      if (open && _partialFormula.matchAsPrefix(text, i) != null) {
        return hold(i);
      }
    }

    // The start of the styled words, their end and the end of the markup.
    int? start;
    int? end;
    var after = 0;
    var inner = look;
    if ((char == '*' || char == '=') &&
        (i == 0 || !_latin.hasMatch(text[i - 1]))) {
      final marker = char * 2;
      if (open && (i + 1 == text.length || text.substring(i) == marker)) {
        return hold(i);
      }
      if (text.startsWith(marker, i) &&
          i + 2 < text.length &&
          !_space.hasMatch(text[i + 2])) {
        start = i + 2;
        end = _closing(text, start, marker);
        after = 2;
        inner = char == '*'
            ? (strong: true, tone: look.tone)
            : (strong: look.strong, tone: _Tone.term);
      }
    } else if (char == ':') {
      if (_tag.matchAsPrefix(text, i) case final match?) {
        start = match.end;
        end = _bracket(text, start);
        after = 1;
        inner = (strong: look.strong, tone: _Tone.values.byName(match[1]!));
      } else if (open &&
          text.length - i <= _button.length &&
          _tags.any((tag) => tag.startsWith(text.substring(i)))) {
        return hold(i);
      }
    }

    if (start != null && end != null) {
      flush(i);
      runs.addAll(
        _runs(
          text.substring(start, end),
          open: false,
          look: inner,
          depth: depth + 1,
        ),
      );
      i = from = end + after;
    } else if (start != null && open && !text.contains('\n', start)) {
      // A fact tag occupies one inline box. Wait for its full width so
      // characters cannot nudge the text on every token.
      if (inner.tone == _Tone.pill) return hold(i);
      // Style the words as they arrive, so closing the markup moves nothing.
      flush(i);
      var tail = text.substring(start);
      if (after == 2 && tail.endsWith(char)) {
        tail = tail.substring(0, tail.length - 1);
      }
      return runs
        ..addAll(_runs(tail, open: true, look: inner, depth: depth + 1));
    } else {
      // Step over an unmatched pair whole, so its second half opens nothing.
      i = start != null && after == 2 ? start : i + 1;
    }
  }
  flush(text.length);
  return runs;
}

// Timing its arrival.

/// Units `start` to `end` of a block, which begin to arrive at second `at`.
///
/// The units are characters in prose, buttons in replies, and one for details.
typedef _Phrase = ({int start, int end, double at});

class _Track {
  /// How many units have been planned. Units outside [phrases] are in place.
  int length = 0;
  List<_Phrase> phrases = [];
}

/// When each part of a message arrives, on a clock its owner moves.
///
/// Only units beyond the ones already planned get a time, so text that has
/// begun to show never starts over.
class _Reveal extends ChangeNotifier {
  static const _fade = .46;
  static const _inkCurve = Cubic(.28, .12, .26, 1);
  static const _strokeDelay = .2;
  static const _stroke = .5;
  static const _whole = _strokeDelay + _stroke;

  final _tracks = <String, _Track>{};
  double _now = 0;
  double _end = 0;

  double get now => _now;
  set now(double value) {
    _now = value;
    notifyListeners();
  }

  bool get done => _now >= _end;

  /// The phrases of the block at [path] that are not fully in place.
  List<_Phrase> unfinished(String path) => [
    for (final phrase in _tracks[path]?.phrases ?? const <_Phrase>[])
      if (phrase.at + _whole > _now) phrase,
  ];

  /// How far the words of [phrase] have arrived, from 0 to 1.
  double words(_Phrase phrase) =>
      _inkCurve.transform(((_now - phrase.at) / _fade).clamp(0, 1));

  /// How far a highlight under [phrase] is drawn. It follows the words.
  double stroke(_Phrase phrase) => Curves.easeInOutCubic.transform(
    ((_now - phrase.at - _strokeDelay) / _stroke).clamp(0, 1),
  );

  double unit(String path, int index) {
    for (final phrase in _tracks[path]?.phrases ?? const <_Phrase>[]) {
      if (index >= phrase.start && index < phrase.end) return words(phrase);
    }
    return 1;
  }

  void plan(
    List<_Block> blocks, {
    required bool open,
    required bool actions,
    required bool settled,
  }) {
    _lane('', blocks, open: open, actions: actions, settled: settled);
    _end = 0;
    for (final track in _tracks.values) {
      for (final phrase in track.phrases) {
        _end = math.max(_end, phrase.at + _whole);
      }
    }
  }

  // Unfold visible panel contents into the same clock as the surrounding
  // prose. Collapsed details get a separate lane and never delay a reply.
  Iterable<({String key, _Block block, bool open})> _sequence(
    String path,
    List<_Block> blocks,
    bool open,
  ) sync* {
    for (final (index, block) in blocks.indexed) {
      final key = '$path$index';
      final last = open && index == blocks.length - 1;
      yield (key: key, block: block, open: last);
      if (block is _Panel && block.kind != _PanelKind.more) {
        yield* _sequence('$key.', block.body, last);
      }
    }
  }

  /// Plans [blocks] one after another. The body of details keeps its own
  /// pace, so hidden text never holds up what follows.
  void _lane(
    String path,
    List<_Block> blocks, {
    required bool open,
    required bool actions,
    required bool settled,
  }) {
    final pending =
        <({_Track track, List<int> ends, _Block block, bool growing})>[];
    var last = double.negativeInfinity;
    var count = 0;
    for (final item in _sequence(path, blocks, open)) {
      final block = item.block;
      if (block is _Replies && !actions) continue;
      final track = _tracks.putIfAbsent(item.key, _Track.new);
      final text = block is _Prose ? _plainText(block.runs) : '';
      final length = switch (block) {
        _Prose() => text.length,
        _Replies(:final labels) => labels.length,
        _Panel() => 1,
      };
      if (block is _Panel && block.kind == _PanelKind.more) {
        _lane(
          '${item.key}.',
          block.body,
          open: item.open,
          actions: actions,
          settled: settled,
        );
      }
      if (settled) {
        track
          ..length = length
          ..phrases = [];
        continue;
      }
      // What has not begun is planned again together with what is new.
      for (final phrase in track.phrases) {
        if (phrase.at > _now) {
          track.length = math.min(track.length, phrase.start);
        }
      }
      track.length = math.min(track.length, length);
      track.phrases = [
        for (final phrase in track.phrases)
          if (phrase.at <= _now &&
              phrase.at + _whole > _now &&
              phrase.start < length)
            (
              start: phrase.start,
              end: math.min(phrase.end, length),
              at: phrase.at,
            ),
      ];
      for (final phrase in track.phrases) {
        last = math.max(last, phrase.at);
      }
      final ends = block is _Prose
          ? _phraseEnds(text, track.length)
          : [for (var i = track.length; i < length; i++) i + 1];
      if (ends.isEmpty) continue;
      count += ends.length;
      pending.add((track: track, ends: ends, block: block, growing: item.open));
    }
    if (pending.isEmpty) return;

    // A long message flows faster instead of keeping the reader waiting.
    final step = (1.4 / count).clamp(.012, .078);
    var at = math.max(_now, last + step);
    for (final (index, (:track, :ends, :block, :growing)) in pending.indexed) {
      if (index > 0) at += step;
      if (block is _Replies) at = math.max(at, last + .3);
      for (final end in ends) {
        // The word being streamed waits a moment to arrive whole.
        if (open &&
            index == pending.length - 1 &&
            end == ends.last &&
            growing &&
            block is _Prose &&
            _wordy.hasMatch(_plainText(block.runs)[end - 1])) {
          at = math.max(at, _now + .24);
        }
        track.phrases.add((start: track.length, end: end, at: at));
        track.length = end;
        last = at;
        at += step;
      }
    }
  }
}

/// The text of [runs] as laid out, where a formula takes one character.
String _plainText(List<_Run> runs) => [
  for (final run in runs)
    run.look.tone == _Tone.pill
        ? '\ufffc'
        : run.text.contains(r'$')
        ? tutorSpan(run.text, const TextStyle()).toPlainText()
        : run.text,
].join();

final _word = RegExp(r'\s*\S+\s*');
final _pause = RegExp(r'[,.;:!?\u2026]\s*$');

/// Where the phrases of a few words in [text] end, starting at [from].
/// The last word stands alone, as it may still be growing.
List<int> _phraseEnds(String text, int from) {
  const long = 14;
  final ends = <int>[];
  var start = from;
  for (final word in _word.allMatches(text, from)) {
    final growing =
        word.end == text.length && _wordy.hasMatch(text[word.end - 1]);
    if (growing && word.start > start) {
      ends.add(start = word.start);
    }
    // Scripts without spaces, and very long words, are divided by length.
    while (word.end - start > long * 2) {
      var end = start + long;
      if ((text.codeUnitAt(end) & 0xfc00) == 0xdc00) end++;
      ends.add(start = end);
    }
    if (word.end - start >= 9 || _pause.hasMatch(word[0]!)) {
      ends.add(start = word.end);
    }
  }
  if (start < text.length) ends.add(text.length);
  return ends;
}

// Showing it.

/// Lavender accents and indigo surfaces that sit in the evening sky.
///
/// Surfaces are translucent so they take on the scene behind them.
class _Dusk {
  const _Dusk(this.study);
  final Study study;
  bool get _dark => study.dark;

  Color get accent => study.lavender;

  /// By day a pale veil: thin violet over the peach sky would turn brown.
  Color get _surface =>
      _dark ? const Color(0xff41387a) : const Color(0xfff6f1ff);
  Color get body => Color.lerp(study.ink, study.muted, .24)!;
  Color get term => _dark ? const Color(0xffffd379) : const Color(0xff864308);
  Color get control => _surface.withValues(alpha: _dark ? .58 : .84);
  Color get edge => accent.withValues(alpha: _dark ? .34 : .38);
  Color get quietEdge => accent.withValues(alpha: _dark ? .17 : .22);

  /// The fill of details: none until they [open].
  Color details(double open) =>
      _surface.withValues(alpha: (_dark ? .44 : .8) * open);

  Color? overlay(Set<WidgetState> states) =>
      states.contains(WidgetState.pressed)
      ? accent.withValues(alpha: .18)
      : states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.focused)
      ? accent.withValues(alpha: .1)
      : null;
}

/// The space between two neighbouring blocks. What belongs together sits
/// closer than what starts something new.
double _gap(_Block above, _Block below) => switch ((above, below)) {
  (_Prose(marker: != null), _Prose(marker: != null)) => 7,
  (_, _Prose(level: > 0)) => 26,
  (_Prose(level: > 0), _) => 10,
  (_, _Replies()) => 16,
  // A paragraph that is strong throughout is the question to answer.
  (_, _Prose(:final runs)) when runs.every((run) => run.look.strong) => 22,
  _ => 14,
};

class _Blocks extends StatelessWidget {
  const _Blocks(
    this.blocks, {
    required this.size,
    required this.actions,
    required this.send,
    required this.reveal,
    this.path = '',
    this.aside = false,
  });
  final _Reveal reveal;

  final bool aside;

  /// Where [blocks] sit in the message, as [reveal] knows them.
  final String path;
  final List<_Block> blocks;
  final double size;
  final bool actions;
  final ValueChanged<String>? send;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final reading = DefaultTextStyle.of(context).style.copyWith(
      color: aside ? study.muted : _Dusk(study).body,
      fontSize: size,
      height: 1.48,
    );
    final children = <Widget>[];
    _Block? above;
    // Blocks only ever get added at the end, so an index keeps details open
    // while the rest of the message arrives.
    for (final (index, block) in blocks.indexed) {
      if (block is _Replies && !actions) continue;
      if (above != null) children.add(SizedBox(height: _gap(above, block)));
      above = block;
      children.add(
        KeyedSubtree(
          key: ValueKey(index),
          child: switch (block) {
            _Prose(:final runs, marker: final marker?) => _MarkedLine(
              marker: marker,
              color: study.lavender,
              reveal: reveal,
              path: '$path$index',
              child: _Words(runs, reading, reveal: reveal, path: '$path$index'),
            ),
            _Prose(:final runs, level: 0) => _Words(
              runs,
              reading,
              reveal: reveal,
              path: '$path$index',
            ),
            _Prose(:final runs, :final level) => Semantics(
              header: true,
              child: _Words(
                runs,
                study.title(
                  size +
                      (level == 1
                          ? 13
                          : level == 2
                          ? 4
                          : 2),
                ),
                reveal: reveal,
                path: '$path$index',
              ),
            ),
            _Replies(:final labels) => _ReplyButtons(
              labels,
              send,
              reveal: reveal,
              path: '$path$index',
            ),
            _Panel() => _panel(block, study, reading, '$path$index'),
          },
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _panel(_Panel panel, Study study, TextStyle reading, String key) {
    final dusk = _Dusk(study);
    final card = panel.kind == _PanelKind.card;
    final title = _Words(
      panel.title,
      reading.copyWith(
        color: card ? study.lavender : study.ink,
        fontSize: size - (card ? 3 : 2),
        height: 1.3,
        fontWeight: FontWeight.w600,
      ),
      reveal: reveal,
      path: null,
    );
    final body = _Blocks(
      panel.body,
      size: card ? size : size - 2,
      aside: panel.kind == _PanelKind.aside,
      actions: actions,
      send: send,
      reveal: reveal,
      path: '$key.',
    );
    return _Arriving(
      reveal: reveal,
      path: key,
      child: switch (panel.kind) {
        _PanelKind.more => _Details(title: title, body: body),
        _PanelKind.aside => Padding(
          padding: const EdgeInsets.only(left: 2),
          child: body,
        ),
        _PanelKind.card => Container(
          padding: const EdgeInsets.fromLTRB(21, 17, 21, 20),
          decoration: BoxDecoration(
            color: dusk.details(.75),
            border: Border.all(color: dusk.edge),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (panel.title.isNotEmpty) ...[
                Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 17,
                      color: dusk.term,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Semantics(header: true, child: title)),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              body,
            ],
          ),
        ),
      },
    );
  }
}

class _MarkedLine extends StatelessWidget {
  const _MarkedLine({
    required this.marker,
    required this.color,
    required this.reveal,
    required this.path,
    required this.child,
  });
  final String marker, path;
  final Color color;
  final _Reveal reveal;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Arriving(
        reveal: reveal,
        path: path,
        child: Padding(
          padding: const EdgeInsets.only(right: 10, top: 3),
          child: switch (marker) {
            '>' => Icon(Icons.format_quote_rounded, size: 23, color: color),
            '-' => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 5),
              child: Icon(Icons.circle, size: 7, color: color),
            ),
            _ => Text(
              marker,
              style: TextStyle(
                fontFamily: Study.hand,
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          },
        ),
      ),
      Expanded(child: child),
    ],
  );
}

class _Words extends StatelessWidget {
  const _Words(
    this.runs,
    this.style, {
    required this.reveal,
    required this.path,
  });
  final _Reveal reveal;

  /// The block in [reveal] these words are, or null if they do not arrive.
  final String? path;
  final List<_Run> runs;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final spans = [
      for (final run in runs)
        if (run.look.tone == _Tone.pill)
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: study.lavender.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  run.text,
                  style: style.copyWith(
                    color: study.lavender,
                    fontSize: style.fontSize! * .82,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          )
        else
          tutorSpan(run.text, _style(study, run.look)),
    ];
    final text = Text.rich(TextSpan(style: style, children: spans));
    final terms = <TextRange>[];
    var at = 0;
    for (final (index, span) in spans.indexed) {
      final end = at + span.toPlainText().length;
      if (runs[index].look.tone == _Tone.term) {
        terms.add(TextRange(start: at, end: end));
      }
      at = end;
    }
    return _Ink(
      reveal: reveal,
      path: path,
      terms: terms,
      color: _Dusk(study).term.withValues(alpha: .86),
      child: text,
    );
  }

  TextStyle _style(Study study, _Look look) {
    final base = look.strong
        ? style.copyWith(color: study.ink, fontWeight: FontWeight.w700)
        : style;
    return switch (look.tone) {
      _Tone.plain => base,
      _Tone.term => base.copyWith(
        color: _Dusk(study).term,
        fontWeight: look.strong ? null : FontWeight.w600,
      ),
      _Tone.mint => base.copyWith(
        color: study.dark ? const Color(0xffb3dccf) : study.accent,
      ),
      _Tone.coral => base.copyWith(
        color: study.dark ? const Color(0xfff5b9ad) : const Color(0xffa63d2f),
      ),
      _Tone.sky => base.copyWith(
        color: study.dark ? const Color(0xffbbdafa) : const Color(0xff245d89),
      ),
      _Tone.hand => base.copyWith(
        fontFamily: Study.hand,
        color: _Dusk(study).term,
        fontWeight: FontWeight.w500,
      ),
      _Tone.kick => base.copyWith(
        fontSize: style.fontSize! * .8,
        fontWeight: FontWeight.w600,
        color: study.lavender,
        height: 1.25,
      ),
      _Tone.pill => base,
      _Tone.soft => base.copyWith(color: study.muted),
    };
  }
}

/// Paints the paragraph in [child] as far as [reveal] has brought it, with a
/// tapered pen stroke below [terms]. It follows the text across line breaks.
class _Ink extends SingleChildRenderObjectWidget {
  const _Ink({
    required this.reveal,
    required this.path,
    required this.terms,
    required this.color,
    required Widget super.child,
  });
  final _Reveal reveal;
  final String? path;
  final List<TextRange> terms;
  final Color color;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderInk(reveal, path, terms, color);

  @override
  void updateRenderObject(BuildContext context, _RenderInk renderObject) =>
      renderObject
        ..path = path
        ..terms = terms
        ..color = color
        ..markNeedsPaint();
}

class _RenderInk extends RenderProxyBox {
  _RenderInk(this.reveal, this.path, this.terms, this.color);

  /// Lives as long as the message, so it never changes.
  final _Reveal reveal;
  String? path;
  List<TextRange> terms;
  Color color;

  /// Whether the last paint showed something still on its way.
  bool _arriving = false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    reveal.addListener(_moved);
  }

  @override
  void detach() {
    reveal.removeListener(_moved);
    super.detach();
  }

  void _moved() {
    if (_arriving) markNeedsPaint();
  }

  RenderParagraph? _paragraph(RenderObject? from) {
    if (from is RenderParagraph?) return from;
    RenderParagraph? found;
    from.visitChildren((child) => found ??= _paragraph(child));
    return found;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paragraph = _paragraph(child);
    final path = this.path;
    final phrases = path == null ? const <_Phrase>[] : reveal.unfinished(path);
    _arriving = phrases.isNotEmpty;
    if (paragraph == null) return super.paint(context, offset);
    _paintStrokes(context.canvas, offset, paragraph, phrases);

    final entering = [
      for (final phrase in phrases)
        if (reveal.words(phrase) case final shown when shown < 1)
          (
            phrase: phrase,
            shown: shown,
            areas: [
              for (final area in _areas(paragraph, phrase)) area.shift(offset),
            ],
          ),
    ];
    if (entering.isEmpty) return super.paint(context, offset);

    // The text is painted once for what is in place and once for each phrase
    // on its way. Formulas can own layers, which allow only one painting.
    final text = _TextContext(context, paintBounds.shift(offset));
    final canvas = context.canvas;
    canvas.save();
    for (final phrase in entering) {
      for (final area in phrase.areas) {
        canvas.clipRect(area, clipOp: ui.ClipOp.difference, doAntiAlias: false);
      }
    }
    paragraph.paint(text, offset);
    canvas.restore();
    final formulas = [...text.held];
    for (final (:shown, :areas, phrase: _) in entering) {
      if (shown == 0) continue;
      for (final area in areas) {
        canvas
          ..save()
          ..translate(0, _rise * (1 - shown))
          ..clipRect(area, doAntiAlias: false)
          ..saveLayer(area, Paint()..color = Color.fromRGBO(0, 0, 0, shown));
        paragraph.paint(text, offset);
        canvas
          ..restore()
          ..restore();
      }
    }

    final plain = paragraph.text.toPlainText();
    var at = -1;
    for (final (:child, offset: place) in formulas) {
      at = plain.indexOf('\ufffc', at + 1);
      var shown = 1.0;
      for (final (:phrase, shown: now, areas: _) in entering) {
        if (at >= phrase.start && at < phrase.end) shown = now;
      }
      if (shown == 0) continue;
      if (shown == 1) {
        context.paintChild(child, place);
      } else {
        context.pushOpacity(
          Offset(0, _rise * (1 - shown)),
          (shown * 255).round(),
          (context, shift) => context.paintChild(child, place + shift),
        );
      }
    }
  }

  static const _rise = 1.5;

  /// The part of each line that [phrase] covers. At the edges of the
  /// paragraph it reaches further, as glyphs can lean out of their line.
  List<Rect> _areas(RenderParagraph paragraph, _Phrase phrase) {
    const lean = 12.0;
    List<Rect> lines(int start, int end) {
      final lines = <Rect>[];
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
        boxHeightStyle: ui.BoxHeightStyle.max,
      )) {
        final rect = box.toRect();
        if (lines.isNotEmpty && (lines.last.top - rect.top).abs() < 1) {
          lines.last = lines.last.expandToInclude(rect);
        } else {
          lines.add(rect);
        }
      }
      return lines;
    }

    final own = lines(phrase.start, phrase.end);
    if (own.isEmpty) return own;
    bool shares(Rect line, List<Rect> others) =>
        others.any((other) => (other.top - line.top).abs() < 1);
    final before = phrase.start == 0
        ? const <Rect>[]
        : lines(phrase.start - 1, phrase.start);
    final after = lines(phrase.end, phrase.end + 1);
    return [
      for (final line in own)
        Rect.fromLTRB(
          line.left - (shares(line, before) ? 0 : lean),
          line.top - (line.top < 1 ? lean : 0),
          line.right + (shares(line, after) ? 0 : lean),
          line.bottom + (line.bottom > paragraph.size.height - 1 ? lean : 0),
        ),
    ];
  }

  void _paintStrokes(
    Canvas canvas,
    Offset offset,
    RenderParagraph paragraph,
    List<_Phrase> phrases,
  ) {
    double width(int start, int end) => paragraph
        .getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: end),
        )
        .fold(0, (sum, box) => sum + box.right - box.left);

    final paint = Paint()..color = color;
    for (final term in terms) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: term.start, extentOffset: term.end),
      );
      var left = width(term.start, term.end);
      // One stroke, shorter by what each phrase under it still has to draw.
      for (final phrase in phrases) {
        final start = math.max(term.start, phrase.start);
        final end = math.min(term.end, phrase.end);
        if (start < end) {
          left -= width(start, end) * (1 - reveal.stroke(phrase));
        }
      }
      for (final box in boxes) {
        if (left <= .01) break;
        final full = box.toRect();
        final drawn = math.min(left, full.width);
        left -= full.width;
        if (full.width <= 0) continue;
        // Reveal a fixed curve. Its tip travels across the word without
        // stretching or bending the part already drawn.
        final w = full.width;
        final unit = (full.height / 23).clamp(.8, 2.4);
        final bend = math.min(1.0, w / (48 * unit));
        final pen = Path()
          ..moveTo(0, 3.2 * bend)
          ..cubicTo(.17 * w, -.8 * bend, .81 * w, -2.5 * bend, w, .75 * bend)
          ..cubicTo(.74 * w, .08 * bend, .34 * w, 1.1 * bend, 0, 3.2 * bend)
          ..close();
        canvas.save();
        canvas.translate(
          offset.dx + full.left,
          offset.dy + full.bottom - 1.6 * unit,
        );
        canvas.scale(1, unit);
        final start = box.direction == TextDirection.ltr ? 0.0 : w - drawn;
        canvas.clipRect(Rect.fromLTWH(start, -4, drawn, 9));
        canvas.drawPath(pen, paint);
        canvas.restore();
      }
    }
  }
}

/// Paints a paragraph onto [_target] but holds back the widgets inside it.
class _TextContext extends PaintingContext {
  _TextContext(this._target, Rect bounds) : super(ContainerLayer(), bounds);
  final PaintingContext _target;
  final held = <({RenderObject child, Offset offset})>[];

  @override
  Canvas get canvas => _target.canvas;

  @override
  void paintChild(RenderObject child, Offset offset) =>
      held.add((child: child, offset: offset));
}

/// Eases [child] in when [reveal] reaches it. Assistive technology can read
/// it from the start; a pointer can only press it once it can be seen.
class _Arriving extends StatelessWidget {
  const _Arriving({
    required this.reveal,
    required this.path,
    this.index = 0,
    required this.child,
  });
  final _Reveal reveal;
  final String path;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: reveal,
    builder: (_, child) {
      final shown = reveal.unit(path, index);
      return IgnorePointer(
        ignoring: shown < .3,
        child: Opacity(
          opacity: shown,
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, 3 * (1 - shown)),
            child: child,
          ),
        ),
      );
    },
    child: child,
  );
}

class _ReplyButtons extends StatelessWidget {
  const _ReplyButtons(
    this.labels,
    this.send, {
    required this.reveal,
    required this.path,
  });
  final _Reveal reveal;
  final String path;
  final List<String> labels;
  final ValueChanged<String>? send;

  @override
  Widget build(BuildContext context) {
    final study = Study.of(context);
    final dusk = _Dusk(study);
    final send = this.send;
    final still = MediaQuery.disableAnimationsOf(context);
    final style =
        OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          foregroundColor: study.ink,
          disabledForegroundColor: study.muted.withValues(alpha: .7),
          backgroundColor: dusk.control,
          disabledBackgroundColor: dusk.details(0),
          enabledMouseCursor: SystemMouseCursors.click,
          animationDuration: still
              ? Duration.zero
              : const Duration(milliseconds: 180),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: Study.reading,
            fontSize: 17,
            height: 1.25,
            fontWeight: FontWeight.w600,
          ),
        ).copyWith(
          overlayColor: WidgetStateProperty.resolveWith(dusk.overlay),
          side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? BorderSide(color: dusk.quietEdge)
                : states.contains(WidgetState.focused)
                ? BorderSide(color: dusk.accent, width: 2)
                : BorderSide(
                    color: states.contains(WidgetState.hovered)
                        ? dusk.accent.withValues(alpha: .7)
                        : dusk.edge,
                  ),
          ),
        );
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final (index, label) in labels.indexed)
          _Arriving(
            reveal: reveal,
            path: path,
            index: index,
            child: OutlinedButton(
              style: style,
              onPressed: send == null ? null : () => send(label),
              child: Text(label),
            ),
          ),
      ],
    );
  }
}

class _Details extends StatefulWidget {
  const _Details({required this.title, required this.body});
  final Widget title;
  final Widget body;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  late final eased = CurvedAnimation(parent: motion, curve: Curves.easeInOut);
  bool open = false;
  bool focused = false;

  @override
  void dispose() {
    eased.dispose();
    motion.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => open = !open);
    if (MediaQuery.disableAnimationsOf(context)) {
      motion.value = open ? 1 : 0;
    } else if (open) {
      motion.forward();
    } else {
      motion.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dusk = _Dusk(Study.of(context));
    return AnimatedBuilder(
      animation: eased,
      builder: (_, content) => Material(
        color: dusk.details(eased.value),
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: dusk.quietEdge.withValues(
              alpha: dusk.quietEdge.a * eased.value,
            ),
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        // The fill already moves with the opening.
        animationDuration: Duration.zero,
        child: content,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedBuilder(
            animation: eased,
            // Closed, the label lines up with the words around it.
            builder: (_, label) => Transform.translate(
              offset: Offset(16 * eased.value - 8, 0),
              child: label,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: MergeSemantics(
                child: Semantics(
                  button: true,
                  expanded: open,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _toggle,
                    onFocusChange: (now) => setState(() => focused = now),
                    mouseCursor: SystemMouseCursors.click,
                    overlayColor: WidgetStateProperty.resolveWith(dusk.overlay),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      foregroundDecoration: focused
                          ? BoxDecoration(
                              border: Border.all(color: dusk.accent, width: 2),
                              borderRadius: BorderRadius.circular(12),
                            )
                          : null,
                      padding: const EdgeInsets.fromLTRB(8, 11, 10, 11),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: widget.title),
                          const SizedBox(width: 6),
                          RotationTransition(
                            turns: Tween<double>(
                              begin: 0,
                              end: .5,
                            ).animate(eased),
                            child: Icon(
                              Icons.expand_more_rounded,
                              color: dusk.accent,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: motion,
            // Closed details leave the focus order and the semantics tree.
            builder: (_, body) =>
                motion.isDismissed ? const SizedBox.shrink() : body!,
            child: SizeTransition(
              sizeFactor: eased,
              alignment: Alignment.topCenter,
              child: FadeTransition(
                opacity: eased,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                  child: widget.body,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
