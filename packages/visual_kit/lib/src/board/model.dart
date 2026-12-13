// The data a tutor program returns to describe a visual. Pure Dart, no
// Flutter: the same classes are bridged to interpreted tutor code, so they
// hold only plain values. The kit lays them out, labels them, animates them
// between steps and draws them (see board_scene.dart).
//
// Positions in a Diagram or Sketch are in the part's own units; the kit fits
// them to the stage, so nothing can end up off screen.

/// A point. In a Diagram or Sketch, y grows downwards; in a Chart, y is the
/// value on the y axis and grows upwards.
class P {
  P(num x, num y) : x = x.toDouble(), y = y.toDouble();
  final double x, y;
  @override
  String toString() => 'P($x, $y)';
}

/// The colour roles of a visual. A tone carries meaning, never decoration.
const tones = {'main', 'accent', 'good', 'bad', 'other', 'muted'};

/// The backdrops a visual can play on.
const looks = {
  'sky',
  'field',
  'studio',
  'space',
  'sea',
  'body',
  'lab',
  'city',
  'map',
  'stars',
};

/// Everything known before the first frame: the title, the step names and
/// the values the learner can change.
class Visual {
  Visual({
    required this.title,
    this.steps = const [],
    this.inputs = const [],
    this.look = 'studio',
  });
  final String title;

  /// One short name per step, shown in the step bar. Empty for a still figure.
  final List<String> steps;
  final List<Input> inputs;
  final String look;
}

/// A number the learner can change, by grabbing a thing bound to it or with
/// a slider when no thing is.
class Input {
  Input(
    this.id,
    this.label,
    num value, {
    num min = 0,
    num max = 10,
    num step = 0,
    this.unit = '',
  }) : value = value.toDouble(),
       min = min.toDouble(),
       max = max.toDouble(),
       step = step.toDouble();
  final String id, label, unit;
  final double value, min, max, step;
}

/// What `frame` gets: the step to draw and the current input values.
class Frame {
  Frame(this.step, this.values);
  final int step;
  final Map<String, double> values;

  double number(String id) {
    final v = values[id];
    if (v == null) {
      throw ArgumentError(
        "f.number('$id'): no input has id '$id'. Inputs: "
        "${values.isEmpty ? 'none' : values.keys.map((k) => "'$k'").join(', ')}",
      );
    }
    return v;
  }

  int integer(String id) => number(id).round();
}

/// One step of the visual.
class Scene {
  Scene({required this.caption, this.parts = const [], this.values = const []});

  /// One or two plain sentences about what this step shows.
  final String caption;

  /// What to draw. Several parts sit side by side.
  final List<Part> parts;

  /// Live numbers shown beside the parts.
  final List<Value> values;
}

/// A live number or short text with its label, for example "Window 8 packets".
class Value {
  Value(this.label, this.value, {this.unit = '', this.tone = 'main'});
  final String label;

  /// A number or a short text.
  final Object value;
  final String unit, tone;
}

/// Something drawn in a scene. Parts never overlap: the kit gives each its
/// own region of the stage.
sealed class Part {}

// Diagram -------------------------------------------------------------------

/// Things joined by links, with tokens moving along links and groups drawn
/// around things.
///
/// Leave `at` out on every thing and the kit places them from the links:
/// [layout] 'right' (a flow, left to right), 'down' (a tree or hierarchy,
/// top to bottom), 'ring' (a cycle) or 'row' (in the order given).
class Diagram extends Part {
  Diagram({
    this.things = const [],
    this.links = const [],
    this.tokens = const [],
    this.groups = const [],
    this.layout = 'right',
  });
  final List<Thing> things;
  final List<Link> links;
  final List<Token> tokens;
  final List<Group> groups;
  final String layout;
}

const layouts = {'right', 'down', 'ring', 'row'};

/// A thing in a diagram.
sealed class Thing {
  Thing(this.id, this.label, this.at, this.tone, this.grab);
  final String id, label, tone;
  final P? at;

  /// The input the learner changes by dragging this thing. The kit works out
  /// where the thing goes for each value, so dragging follows any path.
  final String? grab;
}

/// A labelled box or circle: a step in a flow, a node in a graph, a cell of
/// an array, a word in a sentence.
class Node extends Thing {
  Node(
    String id,
    String label, {
    P? at,
    this.sub = '',
    this.shape = 'box',
    String tone = 'main',
    String? grab,
  }) : super(id, label, at, tone, grab);

  /// A smaller second line, for example a value or a state.
  final String sub;

  /// 'box', 'round' (a circle) or 'pill'.
  final String shape;
}

const nodeShapes = {'box', 'round', 'pill'};

/// An illustrated object, for example a laptop, a server or the sun.
class Prop extends Thing {
  Prop(
    String id,
    this.kind, {
    String label = '',
    P? at,
    num size = 1,
    String tone = 'main',
    String? grab,
  }) : size = size.toDouble(),
       super(id, label, at, tone, grab);
  final String kind;

  /// 1 is the normal size; 0.5 to 3.
  final double size;
}

/// A drawn subject from the shared library (a heart, a volcano, a router
/// rack): [name] is the library entry's id. Its parts can be pointed out
/// with [spots], its parameters set with [params], and links attach to its
/// parts and anchors as `'id.anchor'`.
class Subject extends Thing {
  Subject(
    String id,
    this.name, {
    String label = '',
    P? at,
    num? size,
    String tone = 'main',
    String? grab,
    this.spots = const [],
    this.params = const [],
  }) : size = size?.toDouble(),
       super(id, label, at, tone, grab);
  final String name;

  /// 1 is the size of a normal prop; 0.5 to 4. Left out, the kit sizes it:
  /// the diagram's hero (its biggest or first subject) is drawn big, other
  /// subjects small.
  final double? size;
  final List<Spot> spots;
  final List<Param> params;
}

/// A part of a [Subject] pointed out: it lights up in [tone] and, with a
/// [label], gets a label with a line to it.
class Spot {
  Spot(this.part, {this.label = '', this.tone = 'accent'});
  final String part, label, tone;
}

/// A value for a [Subject]'s parameter (a valve's opening, a level).
class Param {
  Param(this.name, num value) : value = value.toDouble();
  final String name;
  final double value;
}

/// The kinds of [Prop] the kit can draw.
const propKinds = {
  'laptop',
  'phone',
  'server',
  'router',
  'database',
  'document',
  'person',
  'house',
  'factory',
  'tree',
  'mountain',
  'cloud',
  'sun',
  'moon',
  'flask',
  'bulb',
  'gear',
  'coin',
  'pin',
  'flag',
  'clock',
  'ball',
  'box',
  'car',
  'ship',
  'heart',
  'drop',
  'leaf',
  'battery',
  'magnet',
  'note',
  'star',
  // Illustrated subjects, drawn to be the hero of a scene.
  'cell',
  'nucleus',
  'mitochondrion',
  'golgi',
  'lungs',
  'brain',
  'flame',
  'beaker',
  'cannon',
  'speaker',
  'piano',
  'resistor',
  'switch',
  'globe',
  'planet',
  'rocket',
  'fish',
  'camel',
  'castle',
  'book',
  'scroll',
  'stall',
  'train',
  'terminal',
  'chip',
};

/// An atom of a molecule: a ball with its element symbol. Join atoms with
/// links of style 'bond' (or 'double', 'triple').
class Atom extends Thing {
  Atom(String id, this.element, {P? at, String tone = '', String? grab})
    : super(id, '', at, tone, grab);
  final String element;
}

/// A soft rounded region: a cell, an organ, a country, a pool. [w] and [h]
/// are in the diagram's units. Things placed inside it sit on top.
class Blob extends Thing {
  Blob(
    String id, {
    String label = '',
    P? at,
    num w = 2,
    num h = 1.4,
    String tone = 'main',
    String? grab,
  }) : w = w.toDouble(),
       h = h.toDouble(),
       super(id, label, at, tone, grab);
  final double w, h;
}

/// A line between two things.
class Link {
  Link(
    this.from,
    this.to, {
    this.label = '',
    this.style = 'arrow',
    this.tone = 'muted',
    num bend = 0,
  }) : bend = bend.toDouble();
  final String from, to, label, style, tone;

  /// Curves the link: 0 is straight, 1 a strong curve to the left.
  final double bend;
}

const linkStyles = {
  'arrow',
  'line',
  'dashed',
  'both',
  'bond',
  'double',
  'triple',
};

/// Something travelling along the link between [from] and [to]: a packet,
/// a signal, an electron. [at] runs from 0 (at [from]) to 1 (at [to]);
/// leave it out to make the token loop along the link by itself.
class Token {
  Token(
    this.id,
    this.from,
    this.to, {
    num? at,
    this.label = '',
    this.tone = 'accent',
  }) : at = at?.toDouble();
  final String id, from, to, label, tone;
  final double? at;
}

/// A frame drawn around [around] things, with its label at the top: a
/// subnet, a syllable block, a phase of a process.
class Group {
  Group(
    this.id, {
    this.label = '',
    this.around = const [],
    this.tone = 'muted',
  });
  final String id, label, tone;
  final List<String> around;
}

// Chart ---------------------------------------------------------------------

/// Axes with lines, dots and arrows on them: a function, a path through the
/// air, supply and demand.
class Chart extends Part {
  Chart({
    required this.x,
    required this.y,
    this.lines = const [],
    this.dots = const [],
    this.arrows = const [],
    this.ground = false,
  });
  final Axis x, y;
  final List<Line> lines;
  final List<Dot> dots;
  final List<Arrow> arrows;

  /// Draws the x axis as the ground, for things that fly or roll.
  final bool ground;
}

class Axis {
  Axis(this.label, num min, num max, {this.unit = ''})
    : min = min.toDouble(),
      max = max.toDouble();
  final String label, unit;
  final double min, max;
}

/// A line through points on a chart. With [fill], the points close into a
/// shaded shape: a square on a side, the area under a curve, a region.
class Line {
  Line(
    this.id,
    this.points, {
    this.label = '',
    this.tone = 'main',
    this.dashed = false,
    this.fill = false,
  });
  final String id, label, tone;
  final List<P> points;
  final bool dashed, fill;
}

/// A point on a chart: a ball, an equilibrium, a sample.
class Dot {
  Dot(this.id, this.at, {this.label = '', this.tone = 'accent', this.grab});
  final String id, label, tone;
  final P at;
  final String? grab;
}

/// An arrow on a chart from [from] to [to]: a velocity, a force, a shift.
/// With [grab], the learner drags its tip.
class Arrow {
  Arrow(
    this.id,
    this.from,
    this.to, {
    this.label = '',
    this.tone = 'accent',
    this.grab,
  });
  final String id, label, tone;
  final P from, to;
  final String? grab;
}

// Timeline ------------------------------------------------------------------

/// Events and spans along a time line, for example years.
class Timeline extends Part {
  Timeline({
    required num from,
    required num to,
    this.events = const [],
    this.spans = const [],
    num? now,
    this.unit = '',
  }) : from = from.toDouble(),
       to = to.toDouble(),
       now = now?.toDouble();
  final double from, to;
  final List<Event> events;
  final List<Span> spans;

  /// Draws a marker at this time.
  final double? now;
  final String unit;
}

class Event {
  Event(this.id, num at, this.label, {this.tone = 'main'}) : at = at.toDouble();
  final String id, label, tone;
  final double at;
}

class Span {
  Span(this.id, num from, num to, this.label, {this.tone = 'other'})
    : from = from.toDouble(),
      to = to.toDouble();
  final String id, label, tone;
  final double from, to;
}

// Bars ----------------------------------------------------------------------

/// Bars standing side by side. Bars keep their place by id, so reordering
/// them makes them slide: sorting, ranking, a histogram.
class Bars extends Part {
  Bars(this.bars, {num? max, this.unit = '', this.title = ''})
    : max = max?.toDouble();
  final List<Bar> bars;

  /// The top of the scale. Give it so the scale does not jump between steps.
  final double? max;
  final String unit, title;
}

class Bar {
  Bar(this.id, num value, {this.label = '', this.tone = 'main'})
    : value = value.toDouble();
  final String id, label, tone;
  final double value;
}

// Sketch --------------------------------------------------------------------

/// Free drawing with shapes and text at coordinates in a 160 by 100 box
/// (y grows downwards). The fallback when no other part fits.
class Sketch extends Part {
  Sketch(this.shapes);
  final List<Shape> shapes;
}

sealed class Shape {
  Shape(this.id, this.tone, this.grab);
  final String id, tone;
  final String? grab;
}

class Circle extends Shape {
  Circle(
    String id,
    this.at,
    num r, {
    String tone = 'main',
    this.fill = true,
    String? grab,
  }) : r = r.toDouble(),
       super(id, tone, grab);
  final P at;
  final double r;
  final bool fill;
}

class Rect extends Shape {
  Rect(
    String id,
    this.at,
    num w,
    num h, {
    String tone = 'main',
    this.fill = true,
    String? grab,
  }) : w = w.toDouble(),
       h = h.toDouble(),
       super(id, tone, grab);

  /// The top left corner.
  final P at;
  final double w, h;
  final bool fill;
}

class Seg extends Shape {
  Seg(
    String id,
    this.from,
    this.to, {
    String tone = 'main',
    this.arrow = false,
    this.dashed = false,
    String? grab,
  }) : super(id, tone, grab);
  final P from, to;
  final bool arrow, dashed;
}

class Poly extends Shape {
  Poly(
    String id,
    this.points, {
    String tone = 'main',
    this.closed = false,
    this.fill = false,
  }) : super(id, tone, null);
  final List<P> points;
  final bool closed, fill;
}

class Label extends Shape {
  Label(String id, this.at, this.text, {String tone = 'main', this.big = false})
    : super(id, tone, null);

  /// The centre of the text.
  final P at;
  final String text;
  final bool big;
}
