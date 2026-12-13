// The sample lesson every main screen direction shows: a projectile motion
// lesson, part way through, in the tutor's plain adult voice.

/// Who a turn in the chat belongs to.
enum Who { tutor, learner, visual }

/// One turn in the chat.
class Turn {
  const Turn.tutor(this.text) : who = Who.tutor, spoken = false;
  const Turn.learner(this.text, {this.spoken = false}) : who = Who.learner;

  /// The visual card; [text] is the line that tells the learner what to do with it.
  const Turn.visual(this.text) : who = Who.visual, spoken = false;

  final Who who;
  final String text;

  /// Whether the learner said it rather than typed it.
  final bool spoken;
}

const lessonTitle = 'Projectile motion';

/// The parts of the lesson, in order.
const lessonParts = [
  'Where we left off',
  'Why 45° goes furthest',
  'Paired angles',
  'A quick check',
  'Air resistance',
];

/// The part the lesson is in now (an index into [lessonParts]).
const currentPart = 3;

const turns = <Turn>[
  Turn.tutor(
    'Last session ended with a ball thrown at 30° and 24 m/s. It landed '
    '51 m away. Today’s question: which angle sends it furthest on flat '
    'ground, and why?',
  ),
  Turn.learner('45 degrees, I think. Not sure why though.', spoken: true),
  Turn.tutor(
    '45° is right. The reason is a trade. The launch speed splits into an '
    'across part and an up part: across carries the ball forward, up decides '
    'how long it stays in the air. Range is 2 × across × up ÷ g, so the '
    'furthest throw has the largest product.',
  ),
  Turn.visual('Drag the gold arrow. Tilt aims it, length sets the speed.'),
  Turn.tutor('Set the arrow to 35°, then to 55°, and compare where they land.'),
  Turn.learner('Both land at about 55 m. Same spot.'),
  Turn.tutor(
    'Correct. 35° and 55° add up to 90°, so they swap the across and up '
    'parts and the product stays the same. At 45° the two parts are equal, '
    'which makes the product as large as it can be.',
  ),
  Turn.tutor('A quick check: at 24 m/s, roughly how far does a 15° throw go?'),
];

/// What the learner is saying while the spotlight direction listens.
const liveDictation = 'About 29 metres, so half the 45° range';
