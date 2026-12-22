import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Letters into syllable blocks',
  steps: [
    '한: letters',
    'Combine 한',
    '한 block',
    '글: letters',
    'Combine 글',
    '글 block',
  ],
);

const _han = ['ㅎ', 'ㅏ', 'ㄴ'];
const _geul = ['ㄱ', 'ㅡ', 'ㄹ'];
const _hanIds = ['h_c', 'h_v', 'h_f'];
const _geulIds = ['g_c', 'g_v', 'g_f'];

// Positions inside the 60 x 60 block whose top left corner is P(20, 15).
final _hanBlock = [P(36, 33), P(66, 42), P(50, 64)];
final _geulBlock = [P(36, 30), P(52, 42), P(50, 62)];

// Row positions when the letters are written separately.
final _row = [P(30, 45), P(60, 45), P(90, 45)];

const _captions = [
  'The letters ㅎ, ㅏ and ㄴ are written one after another.',
  'Each letter moves into the square: ㅎ top left, ㅏ on the right, ㄴ at the bottom.',
  'Together the three letters form one syllable block: 한.',
  'The letters ㄱ, ㅡ and ㄹ are written one after another.',
  'Each letter moves into the square: ㄱ top left, ㅡ in the middle, ㄹ at the bottom.',
  'Together the three letters form one syllable block: 글.',
];

List<Shape> _letters(List<String> ids, List<String> text, List<P> at, String tone) {
  final out = <Shape>[];
  for (var i = 0; i < 3; i++) {
    out.add(Label(ids[i], at[i], text[i], tone: tone, big: true));
  }
  return out;
}

Scene frame(Frame f) {
  final s = f.step;
  final geul = s >= 3;
  final local = s % 3;
  final ids = geul ? _geulIds : _hanIds;
  final text = geul ? _geul : _han;
  final block = geul ? _geulBlock : _hanBlock;
  final syllable = geul ? '글' : '한';
  final shapes = <Shape>[];

  if (local == 0) {
    shapes.addAll(_letters(ids, text, _row, 'main'));
  } else if (local == 1) {
    shapes.add(Rect('block', P(20, 15), 60, 60, tone: 'muted', fill: false));
    shapes.addAll(_letters(ids, text, block, 'accent'));
  } else {
    shapes.add(Rect('block', P(20, 15), 60, 60, tone: 'good', fill: false));
    shapes.addAll(_letters(ids, text, block, 'main'));
    shapes.add(Label('syl', P(125, 45), syllable, tone: 'good', big: true));
  }

  return Scene(caption: _captions[s], parts: [Sketch(shapes)]);
}