import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../engine.dart';
import 'desk.dart';
import 'strokes.dart';

/// The sheet the learner draws on. Ink is stored in these units, so it keeps
/// its place at any screen size.
const sheetWidth = 1000.0, sheetHeight = 680.0;

/// The machine at one end of a line. A line may also end on nothing.
typedef Ends = ({String? from, String? to});

/// Whether a stroke closes on itself like a drawn circle.
bool isLoop(List<Offset> ink) {
  if (ink.length < 6) return false;
  final bounds = boundsOf(ink);
  return math.min(bounds.width, bounds.height) > 36 &&
      (ink.first - ink.last).distance <
          .38 * (bounds.width + bounds.height) / 2;
}

({Offset centre, double width, double height}) boundsOf(List<Offset> ink) {
  var left = double.infinity, top = double.infinity;
  var right = -double.infinity, bottom = -double.infinity;
  for (final p in ink) {
    left = math.min(left, p.dx);
    right = math.max(right, p.dx);
    top = math.min(top, p.dy);
    bottom = math.max(bottom, p.dy);
  }
  return (
    centre: Offset((left + right) / 2, (top + bottom) / 2),
    width: right - left,
    height: bottom - top,
  );
}

/// Machines on the shortest way from one to the other, in order. Lines carry
/// traffic both ways. Null when no unbroken line leads there.
List<String>? shortestRoute(List<Ends> links, String from, String to) {
  final before = <String, String?>{from: null};
  final queue = [from];
  for (var i = 0; i < queue.length; i++) {
    final here = queue[i];
    if (here == to) {
      final route = <String>[];
      for (String? at = to; at != null; at = before[at]) {
        route.insert(0, at);
      }
      return route;
    }
    for (final link in links) {
      for (final (a, b) in [(link.from, link.to), (link.to, link.from)]) {
        if (a == here && b != null && !before.containsKey(b)) {
          before[b] = here;
          queue.add(b);
        }
      }
    }
  }
  return null;
}

final Definitions networkDefinitions = {
  // Which marks are on the sheet, so a claim about the drawing as a whole
  // notices a new one.
  'sheet@1': {},
  'ink@1': {},
  'machine@1': {},
  'link@1': {},
  // Follows the names the learner gives the machines.
  'goal@1': {
    'text': (read) =>
        '“${read('from')}” reaches “${read('to')}” only through '
        '“${read('through')}”.',
  },
  'route@1': {
    'path': (read) {
      final links = [
        for (final link in read('links') as List)
          (from: _end((link as Map)['from']), to: _end(link['to'])),
      ];
      return shortestRoute(links, '${read('from')}', '${read('to')}') ??
          const <String>[];
    },
    // A sketch without a way through is a finding, not a broken reading.
    'hops': (read) => switch ((read('path') as List).length) {
      0 => 'No unbroken line leads there',
      final stops => Quantity(stops - 1, 'hops'),
    },
  },
};

String? _end(Object? id) => id == '' ? null : id as String?;

/// A machine as drawn: its loop, moved by [at] since.
class Machine {
  Machine(this.id, Part part)
    : name = part.inputs['name']! as String,
      ink = unpackPoints(part.inputs['ink']),
      moved = unpackPoints(part.inputs['moved']).single;

  final String id, name;
  final List<Offset> ink;
  final Offset moved;

  late final _bounds = boundsOf(ink);
  Offset get centre => _bounds.centre + moved;
  double get radius => (_bounds.width + _bounds.height) / 4;
}

/// A line as drawn. Loose ends keep their own place on the sheet.
class Link {
  Link(this.id, Part part)
    : ink = unpackPoints(part.inputs['ink']),
      loose = unpackPoints(part.inputs['loose']),
      ends = (from: _target(part, 'from'), to: _target(part, 'to'));

  final String id;
  final List<Offset> ink, loose;
  final Ends ends;

  static String? _target(Part part, String name) => switch (part.inputs[name]) {
    Ref(:final part) => part,
    _ => null,
  };

  /// The drawn line, turned and stretched to where its ends are now.
  List<Offset> placed(Map<String, Machine> machines) {
    final a = machines[ends.from], b = machines[ends.to];
    final from = a?.centre ?? loose.first, to = b?.centre ?? loose.last;
    final way = to - from;
    final along = way.distance < 1 ? Offset.zero : way / way.distance;
    final start = from + along * (a?.radius ?? 0);
    final end = to - along * (b?.radius ?? 0);
    final drawn = ink.last - ink.first, wanted = end - start;
    final length = drawn.distanceSquared;
    if (length < 1) return [start, end];
    final cos = (wanted.dx * drawn.dx + wanted.dy * drawn.dy) / length;
    final sin = (wanted.dy * drawn.dx - wanted.dx * drawn.dy) / length;
    return [
      for (final p in ink)
        start +
            Offset(
              (p - ink.first).dx * cos - (p - ink.first).dy * sin,
              (p - ink.first).dx * sin + (p - ink.first).dy * cos,
            ),
    ];
  }
}

/// The network activity's meaning: reading a sketch and keeping every line.
class NetworkLesson {
  NetworkLesson()
    : desk = LessonDesk(networkDefinitions, {
        'sheet': Part('sheet@1', {'marks': const []}),
      });

  final LessonDesk desk;

  static const roles = ['Laptop', 'Web server', 'Database'];

  Map<String, Part> get _parts => desk.session.parts;

  /// Strokes nobody has given a meaning yet.
  Map<String, List<Offset>> get ink => {
    for (final MapEntry(key: id, value: part) in _parts.entries)
      if (part.kind == 'ink@1') id: unpackPoints(part.inputs['points']),
  };
  Map<String, Machine> get machines => {
    for (final MapEntry(key: id, value: part) in _parts.entries)
      if (part.kind == 'machine@1') id: Machine(id, part),
  };
  List<Link> get links => [
    for (final MapEntry(key: id, value: part) in _parts.entries)
      if (part.kind == 'link@1') Link(id, part),
  ];

  bool get hasMachines => _parts.values.any((p) => p.kind == 'machine@1');
  bool get empty => (_parts['sheet']!.inputs['marks']! as List).isEmpty;
  String nameOf(String id) => desk.text(id, 'name');

  List<String>? get route => switch (desk.read('route', 'path')) {
    final List path when path.isNotEmpty => path.cast<String>(),
    _ => null,
  };
  String? get from => _place('from');
  String? get to => _place('to');
  String? _place(String name) =>
      desk.has('route') ? desk.text('route', name) : null;

  // Parts as they are stored.

  static Part _inkPart(List<Offset> points) =>
      Part('ink@1', {'points': packPoints(points)});

  static Part _machinePart(
    String id,
    String name,
    List<Offset> ink, [
    Offset moved = Offset.zero,
  ]) => Part('machine@1', {
    'id': id,
    'name': name,
    'ink': packPoints(ink),
    'moved': packPoints([moved]),
  });

  static Part _linkPart(List<Offset> ink, Ends ends, [List<Offset>? loose]) =>
      Part('link@1', {
        'from': ends.from == null ? '' : Ref(ends.from!, 'id'),
        'to': ends.to == null ? '' : Ref(ends.to!, 'id'),
        'ink': packPoints(ink),
        'loose': packPoints(loose ?? [ink.first, ink.last]),
      });

  /// Applies an edit to marks and brings the sheet and the route along, so
  /// all three change together.
  Map<String, Part?> _withSheet(
    Map<String, Part?> patch, {
    String? from,
    String? to,
  }) {
    final next = {..._parts, ...patch}..removeWhere((_, part) => part == null);
    Iterable<String> ofKind(String kind) =>
        next.keys.where((id) => next[id]!.kind == kind);
    final machines = ofKind('machine@1').toList();
    String? keep(String? id, String? other) =>
        machines.contains(id) ? id : other;
    final start = keep(from ?? this.from, machines.firstOrNull);
    final goal = keep(
      to ?? this.to,
      machines.length > 2 ? machines[2] : machines.lastOrNull,
    );
    return {
      ...patch,
      'sheet': Part('sheet@1', {
        'marks': [
          for (final kind in const ['ink@1', 'machine@1', 'link@1'])
            ...ofKind(kind),
        ],
      }),
      if (start != null && goal != null)
        'route': Part('route@1', {
          'from': start,
          'to': goal,
          'links': [
            for (final id in ofKind('link@1'))
              {'from': next[id]!.inputs['from'], 'to': next[id]!.inputs['to']},
          ],
        })
      else if (_parts.containsKey('route'))
        'route': null,
    };
  }

  /// The machine a line's end was drawn at, if it reaches one.
  static String? _reached(Offset end, Map<String, Machine> machines) {
    String? nearest;
    var best = double.infinity;
    for (final machine in machines.values) {
      final distance = (machine.centre - end).distance;
      if (distance < machine.radius * 1.35 + 14 && distance < best) {
        best = distance;
        nearest = machine.id;
      }
    }
    return nearest;
  }

  Map<String, Part> _read(Map<String, List<Offset>> strokes) {
    final read = <String, Part>{};
    final known = machines;
    for (final MapEntry(key: id, value: ink) in strokes.entries) {
      if (!isLoop(ink)) continue;
      final used = {for (final machine in known.values) machine.name};
      final name =
          roles.where((role) => !used.contains(role)).firstOrNull ??
          'Machine ${known.length + 1}';
      known[id] = Machine(id, read[id] = _machinePart(id, name, ink));
    }
    for (final MapEntry(key: id, value: ink) in strokes.entries) {
      if (isLoop(ink)) continue;
      final from = _reached(ink.first, known);
      final to = _reached(ink.last, known);
      // Both ends on one machine is a stray mark, not a connection.
      read[id] = _linkPart(ink, (from: from, to: from == to ? null : to));
    }
    return read;
  }

  Map<String, Part?> _drawing(String id, List<Offset> points) =>
      _withSheet(hasMachines ? _read({id: points}) : {id: _inkPart(points)});

  void previewStroke(String id, List<Offset> points) =>
      desk.preview({id: _inkPart(points)});

  /// Keeps a stroke. Once the sketch has a meaning, a new one joins it.
  void endStroke(String id, List<Offset> points) {
    if (points.length < 2 ||
        boundsOf(points).width + boundsOf(points).height < 24) {
      return desk.endGesture(cancel: true);
    }
    // Without the stroke itself, so it is read against the committed sheet.
    desk
      ..preview({})
      ..preview(_drawing(id, points))
      ..endGesture();
  }

  /// A quick sketch to try, with the laptop joined straight to the database.
  void drawExample() {
    List<Offset> circle(double x, double y, double r) => [
      for (var i = 0; i <= 30; i++)
        Offset(
          x + (r + 3 * math.sin(i * .9)) * math.cos(i / 30 * 6.36 - 1.4),
          y + (r * .94 + 2 * math.cos(i * .7)) * math.sin(i / 30 * 6.36 - 1.4),
        ),
    ];
    List<Offset> line(Offset a, Offset b, double bend) => [
      for (var i = 0; i <= 14; i++)
        Offset.lerp(a, b, i / 14)! +
            Offset(0, bend * math.sin(i / 14 * math.pi)),
    ];
    final strokes = [
      circle(170, 400, 74),
      circle(500, 160, 80),
      circle(825, 390, 76),
      line(const Offset(222, 340), const Offset(436, 214), -14),
      line(const Offset(566, 214), const Offset(770, 330), 12),
      line(const Offset(250, 420), const Offset(746, 412), 34),
    ];
    desk.edit(
      _withSheet({
        for (final stroke in strokes) desk.fresh('mark'): _inkPart(stroke),
      }),
    );
  }

  void clearSheet() => desk.edit({
    for (final id in {...ink.keys, ...machines.keys, ...links.map((l) => l.id)})
      id: null,
    for (final id in const ['route', 'goal'])
      if (desk.has(id)) id: null,
    'sheet': Part('sheet@1', {'marks': const []}),
  });

  void previewMove(Machine machine, Offset by) => desk.preview({
    machine.id: _machinePart(
      machine.id,
      machine.name,
      machine.ink,
      machine.moved + by,
    ),
  });

  /// Shows [link] with one end pulled to [at].
  void previewEnd(Link link, {required bool start, required Offset at}) =>
      desk.preview(_pulled(link, start: start, at: at, machine: null));

  /// Joins the pulled end to the machine under it, or leaves it loose.
  void dropEnd(Link link, {required bool start, required Offset at}) {
    final other = start ? link.ends.to : link.ends.from;
    final machine = _reached(at, machines);
    desk
      ..preview(
        _withSheet(
          _pulled(
            link,
            start: start,
            at: at,
            machine: machine == other ? null : machine,
          ),
        ),
      )
      ..endGesture();
  }

  Map<String, Part> _pulled(
    Link link, {
    required bool start,
    required Offset at,
    required String? machine,
  }) => {
    link.id: _linkPart(
      link.ink,
      (
        from: start ? machine : link.ends.from,
        to: start ? link.ends.to : machine,
      ),
      [start ? at : link.loose.first, start ? link.loose.last : at],
    ),
  };

  void rename(Machine machine, String name) {
    if (name.trim().isEmpty) return;
    desk.edit({
      machine.id: _machinePart(
        machine.id,
        name.trim(),
        machine.ink,
        machine.moved,
      ),
    });
  }

  /// Takes a machine away. Its lines stay, ending on nothing.
  void removeMachine(Machine machine) => desk.edit(_withoutMachine(machine));

  Map<String, Part?> _withoutMachine(Machine machine) {
    final all = machines;
    return _withSheet({
      machine.id: null,
      // A rule about a machine that is gone cannot be tested any more.
      if (_parts['goal']?.inputs.values.contains(Ref(machine.id, 'name')) ??
          false)
        'goal': null,
      for (final link in links)
        if (link.ends.from == machine.id || link.ends.to == machine.id)
          link.id: _linkPart(
            link.ink,
            (
              from: link.ends.from == machine.id ? null : link.ends.from,
              to: link.ends.to == machine.id ? null : link.ends.to,
            ),
            [link.placed(all).first, link.placed(all).last],
          ),
    });
  }

  /// Commit before releasing a waiting tutor reply. Its claims about the
  /// original drawing must be checked against the edited sheet.
  void endErase(String? id) {
    if (id == null) return desk.endGesture(cancel: true);
    final machine = machines[id];
    desk
      ..preview(
        machine == null ? _withSheet({id: null}) : _withoutMachine(machine),
      )
      ..endGesture();
  }

  void removeLink(Link link) => desk.edit(_withSheet({link.id: null}));

  /// Joins the two chosen machines without drawing.
  void join(String a, String b) {
    final all = machines;
    desk.edit(
      _withSheet({
        desk.fresh('mark'): _linkPart(
          [all[a]!.centre, all[b]!.centre],
          (from: a, to: b),
        ),
      }),
    );
  }

  void travel({String? from, String? to}) =>
      desk.edit(_withSheet({}, from: from, to: to));

  void askToRead() {
    final marks = ink;
    final loops = marks.values.where(isLoop).length;
    final sheet = {const Ref('sheet', 'marks')};
    final read = _withSheet(_read(marks));
    if (loops == 0) {
      return desk.ask('Label machines', [
        TutorStep(
          words: 'Which mark is a machine? Close its circle.',
          claims: sheet,
        ),
      ]);
    }
    final loose = read.values
        .where((p) => p?.kind == 'link@1')
        .where((p) => p!.inputs['from'] == '' || p.inputs['to'] == '')
        .length;
    final rolesRead = [
      for (final MapEntry(key: id, value: part) in read.entries)
        if (part?.kind == 'machine@1') id,
    ];
    desk.ask('Label machines', [
      TutorStep(
        words: loose > 0
            ? 'Where should the loose lines go?'
            : loops > 2
            ? 'Which way will the packet go?'
            : 'Tap a machine to change its name.',
        patch: read,
        claims: sheet,
      ),
      if (loops > 2)
        TutorStep(
          words:
              'Send a packet to test the rule below. Tap a machine to rename it.',
          bindings: {...rolesRead},
          patch: {
            'goal': Part('goal@1', {
              'from': Ref(rolesRead[0], 'name'),
              'through': Ref(rolesRead[1], 'name'),
              'to': Ref(rolesRead[2], 'name'),
            }),
          },
        ),
    ]);
  }

  /// A packet takes the shortest route, but the rule applies to *all* routes.
  /// Remove the middle machine in a copy to test whether it can be bypassed.
  ({String title, String detail, bool solved}) report({List<String>? backup}) {
    final path = route;
    final start = from!, end = to!;
    final origin = nameOf(start), destination = nameOf(end);
    if (path == null) {
      return (
        title: 'The packet stopped short.',
        detail:
            'Trace the links from $origin. Where does the path to $destination break?',
        solved: false,
      );
    }
    if (start == end) {
      return (
        title: 'The packet is already there.',
        detail: 'Choose a different destination to test a link.',
        solved: false,
      );
    }
    final rule = _parts['goal'];
    if (rule == null ||
        rule.inputs['from'] != Ref(start, 'name') ||
        rule.inputs['to'] != Ref(end, 'name')) {
      return (
        title: 'The packet reached $destination.',
        detail:
            'It travelled through ${path.length - 1} ${path.length == 2 ? 'link' : 'links'}. Try sending it between another pair.',
        solved: false,
      );
    }
    final via = (rule.inputs['through']! as Ref).part;
    final middle = nameOf(via);
    final alternate = shortestRoute(
      [
        for (final link in links)
          if (link.ends.from != via && link.ends.to != via) link.ends,
      ],
      start,
      end,
    );
    if (backup != null) {
      if (alternate == null) {
        return (
          title: '$middle is still essential.',
          detail:
              'If that machine went offline, where else could the packet travel?',
          solved: false,
        );
      }
      final edges = {for (final link in links) link.ends};
      final original = Iterable.generate(backup.length - 1).every(
        (i) =>
            edges.contains((from: backup[i], to: backup[i + 1])) ||
            edges.contains((from: backup[i + 1], to: backup[i])),
      );
      return original
          ? (
              title: 'Your backup works.',
              detail:
                  'Even without $middle, the packet can get from $origin to $destination.',
              solved: true,
            )
          : (
              title: 'The original route changed.',
              detail:
                  'Restore the first route through $middle while keeping the new one open.',
              solved: false,
            );
    }
    if (alternate != null) {
      return (
        title: path.contains(via)
            ? 'This packet went through $middle.'
            : 'The packet skipped “$middle”.',
        detail: path.contains(via)
            ? 'Another path still goes around it. Which connection makes that possible?'
            : 'Which link could you remove so every packet has to go through it?',
        solved: false,
      );
    }
    return (
      title: 'Every route now goes through $middle.',
      detail: 'You kept $destination reachable and made $middle essential.',
      solved: true,
    );
  }

  void askForHint({bool backup = false}) {
    final path = route;
    final claims = {
      const Ref('route', 'path'),
      const Ref('route', 'from'),
      for (final id in path ?? [from!]) Ref(id, 'name'),
    };
    final names = [
      for (final id in path ?? const <String>[]) '“${nameOf(id)}”',
    ];
    desk.ask('Give me a hint', [
      TutorStep(
        words: backup && from != to
            ? 'Cover the middle machine with your hand. Can you still trace a route between the other two machines?'
            : switch (names.length) {
                1 => 'Choose two different machines to test a route.',
                0 =>
                  'Follow the lines from “${nameOf(from!)}”. Where do you have to '
                      'stop?',
                2 =>
                  'Which first steps could the packet take from ${names.first}?',
                _ => 'What happens if ${names[1]} switches off?',
              },
        claims: claims,
      ),
    ]);
  }
}
