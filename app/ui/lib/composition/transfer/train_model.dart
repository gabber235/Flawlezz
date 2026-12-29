import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../engine.dart';
import 'desk.dart';
import 'strokes.dart';

enum Viewpoint {
  platform('the platform'),
  train('the train');

  const Viewpoint(this.place);
  final String place;

  static Viewpoint named(String name) => name == train.name ? train : platform;
}

/// A ball let go inside a moving carriage, without air resistance. Distances
/// are metres from the release point, times are seconds after release.
class Fall {
  const Fall({
    required this.speed,
    required this.braking,
    this.height = dropHeight,
  });

  static const gravity = 9.81, dropHeight = 1.8;

  final double speed, braking, height;

  double get duration => math.sqrt(2 * height / gravity);
  double forward(double t) => speed * t;
  double down(double t) => .5 * gravity * t * t;

  /// How far the carriage has come. It stays put once it has stopped.
  double carriage(double t) {
    final moving = braking > 0 ? math.min(t, speed / braking) : t;
    return speed * moving - .5 * braking * moving * moving;
  }

  double carriageSpeed(double t) => math.max(0, speed - braking * t);

  Offset ball(double t, Viewpoint from) =>
      Offset(forward(t) - (from == Viewpoint.train ? carriage(t) : 0), down(t));

  bool sameSetup(Fall other) =>
      speed == other.speed && braking == other.braking;
}

Fall _fall(Read read) => Fall(
  speed: amount(read('speed'), 'm/s'),
  braking: amount(read('braking'), 'm/s²'),
);

double _at(Read read) => amount(read('at'), 's');

final Definitions trainDefinitions = {
  'train@1': {},
  'brake@1': {},
  'view@1': {},
  'setup@1': {},
  'sketch@1': {},
  'dots@1': {},
  'plumb@1': {},
  'fall@1': _landing,
  'moment@1': {
    ..._landing,
    'forward': (read) => Quantity(_fall(read).forward(_at(read)), 'm'),
    'carriage': (read) => Quantity(_fall(read).carriage(_at(read)), 'm'),
    'down': (read) => Quantity(_fall(read).down(_at(read)), 'm'),
  },
};

/// What a whole drop comes to, for today's setup or a pinned one.
final Map<String, Object Function(Read)> _landing = {
  'landing': (read) {
    final fall = _fall(read);
    return Quantity(fall.forward(fall.duration), 'm');
  },
  'stretch': (read) {
    final fall = _fall(read);
    return Quantity(fall.carriage(fall.duration), 'm');
  },
  'ahead': (read) {
    final fall = _fall(read);
    return Quantity(fall.ball(fall.duration, Viewpoint.train).dx, 'm');
  },
};

Map<String, Part> trainParts() => {
  'train': Part('train@1', {'speed': Quantity(5, 'm/s')}),
  'brake': Part('brake@1', {'rate': Quantity(0, 'm/s²')}),
  'view': Part('view@1', {'from': Viewpoint.platform.name}),
  'ball': Part('fall@1', {
    'speed': Ref('train', 'speed'),
    'braking': Ref('brake', 'rate'),
  }),
};

/// The train activity's meaning: what a drop, a pin and a question change.
class TrainLesson {
  TrainLesson({this.ferry = false})
    : desk = LessonDesk(trainDefinitions, {
        ...trainParts(),
        if (ferry) 'train': Part('train@1', {'speed': Quantity(3, 'm/s')}),
      });
  final bool ferry;
  String place(Viewpoint view) => !ferry
      ? view.place
      : view == Viewpoint.platform
      ? 'the shore'
      : 'the ferry';
  final LessonDesk desk;

  static const brakeRate = 3.0, topSpeed = 8.0;

  Fall get fall => Fall(
    speed: desk.number('train', 'speed'),
    braking: desk.number('brake', 'rate'),
  );
  Viewpoint get view => Viewpoint.named(desk.text('view', 'from'));
  bool get braking => fall.braking > 0;

  static String sketchId(Viewpoint view) => 'sketch-${view.name}';

  /// The learner's prediction from [view], in metres from release.
  List<Offset> sketch(Viewpoint view) =>
      unpackPoints(desk.session.parts[sketchId(view)]?.inputs['points']);

  Part prediction(List<Offset> points) => Part('sketch@1', {
    'points': packPoints(points),
    'speed': Quantity(fall.speed, 'm/s'),
    'braking': Quantity(fall.braking, 'm/s²'),
  });

  bool earlierSketch(Viewpoint view) {
    final id = sketchId(view);
    return desk.has(id) &&
        desk.read(id, 'speed') is Quantity &&
        !_setup(id).sameSetup(fall);
  }

  Fall _setup(String id) => Fall(
    speed: desk.number(id, 'speed'),
    braking: desk.number(id, 'braking'),
  );

  Iterable<String> get _trials => desk.session.parts.entries
      .where((part) => part.value.kind == 'setup@1')
      .map((part) => part.key);

  /// The latest drop made with another setup, for comparison.
  Fall? get earlier {
    final now = fall;
    Fall? found;
    for (final id in _trials) {
      if (_setup(id) case final trial when !trial.sameSetup(now)) {
        found = trial;
      }
    }
    return found;
  }

  /// Keeps today's setup as a drop that later edits cannot rewrite.
  String keepTrial() {
    final now = fall;
    for (final id in _trials) {
      if (_setup(id).sameSetup(now)) return id;
    }
    final id = desk.fresh('trial');
    desk.edit({
      id: Part('setup@1', {
        'speed': Quantity(now.speed, 'm/s'),
        'braking': Quantity(now.braking, 'm/s²'),
      }),
    }, undoable: false);
    return id;
  }

  /// The pinned drop, with the prediction as it was drawn then.
  ({Fall fall, double at, Viewpoint view, List<Offset> sketch})? get pin =>
      !desk.has('pin')
      ? null
      : (
          fall: _setup('pin'),
          at: desk.number('pin', 'at'),
          view: Viewpoint.named(desk.text('pin', 'from')),
          sketch: unpackPoints(desk.session.parts['pin']!.inputs['sketch']),
        );

  void pinAt(double t) {
    if (desk.session.dragging) return;
    final trial = keepTrial();
    desk.edit({
      'pin': Part('moment@1', {
        'speed': Ref(trial, 'speed'),
        'braking': Ref(trial, 'braking'),
        'at': Quantity(t, 's'),
        'from': view.name,
        'sketch': packPoints(sketch(view)),
      }),
    });
  }

  void watchFrom(Viewpoint next) => desk.edit({
    'view': Part('view@1', {'from': next.name}),
  });

  Part speedPart(double speed) =>
      Part('train@1', {'speed': Quantity(speed, 'm/s')});
  Part brakePart(bool on) =>
      Part('brake@1', {'rate': Quantity(on ? brakeRate : 0, 'm/s²')});

  void brake(bool on) => desk.edit({'brake': brakePart(on)});

  /// Starts from the pinned setup again as a new edit, so it can be undone.
  void reusePin() {
    final pinned = pin!;
    desk.edit({
      'train': speedPart(pinned.fall.speed),
      'brake': brakePart(pinned.fall.braking > 0),
      'view': Part('view@1', {'from': pinned.view.name}),
    });
  }

  static Part get _dots => Part('dots@1', {'every': Quantity(.1, 's')});

  void askAboutBrakes() {
    keepTrial();
    final on = !braking;
    desk.ask(on ? 'What if it brakes?' : 'Keep it steady', [
      TutorStep(
        words: on
            ? 'Now the train brakes as the ball is let go.'
            : 'The train holds its speed again.',
        patch: {'brake': brakePart(on)},
      ),
      TutorStep(
        words:
            'The mint mark was under the ball at release. Where will the ball '
            'land?',
        patch: {'plumb': Part('plumb@1', {})},
      ),
    ]);
  }

  /// Asks about the drop on screen, which is the pinned one while [pinned].
  void askAboutCurve({bool pinned = false}) {
    final shown = pinned ? pin!.fall : fall;
    final source = pinned ? 'pin' : 'ball';
    desk.ask('Why does it bend?', [
      TutorStep(
        words: 'The dots mark equal times. Which gaps are growing?',
        patch: {'dots': _dots},
        bindings: {source},
      ),
      TutorStep(
        words:
            '${pinned ? 'In the pinned drop' : 'Today'}, at '
            '${shown.speed.toStringAsFixed(1)} m/s, it lands '
            '${shown.forward(shown.duration).toStringAsFixed(2)} m along the '
            '${ferry ? 'shore' : 'platform'}. What sets that distance?',
        claims: {Ref(source, 'landing')},
      ),
    ]);
  }

  void askAboutPin() {
    final (:fall, :at, :view, sketch: _) = pin!;
    final spot = fall.ball(at, view);
    final sideways = spot.dx < .005
        ? 'right below the hand'
        : '${spot.dx.toStringAsFixed(2)} m forward';
    desk.ask('What happens here?', [
      TutorStep(
        words:
            'From ${place(view)} at ${at.toStringAsFixed(2)} s, it’s $sideways '
            'and ${spot.dy.toStringAsFixed(2)} m down.',
        patch: {'dots': _dots},
        claims: {
          const Ref('pin', 'forward'),
          const Ref('pin', 'carriage'),
          const Ref('pin', 'down'),
          const Ref('pin', 'from'),
        },
      ),
      TutorStep(
        words: spot.dx < .005
            ? 'What would someone on ${place(Viewpoint.platform)} say?'
            : 'Halfway to there, which distance was also half as big?',
        claims: {const Ref('pin', 'at')},
      ),
    ]);
  }
}
