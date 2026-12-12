import 'package:visual/visual.dart';

const edges = <List<String>>[
  ['A', 'B'], ['A', 'C'], ['B', 'D'], ['B', 'E'],
  ['C', 'E'], ['D', 'F'], ['E', 'G'],
];

class Snap {
  final String current;
  final List<String> queue;
  final Set<String> visited;
  final List<String> added;
  Snap(this.current, this.queue, this.visited, this.added);
}

List<String> neighbours(String n) => [
      for (final e in edges)
        if (e[0] == n) e[1] else if (e[1] == n) e[0],
    ];

List<Snap> simulate() {
  final queue = <String>['A'];
  final visited = <String>{'A'};
  final out = <Snap>[];
  while (queue.isNotEmpty) {
    final cur = queue.removeAt(0);
    final added = <String>[];
    for (final n in neighbours(cur)) {
      if (visited.add(n)) {
        queue.add(n);
        added.add(n);
      }
    }
    out.add(Snap(cur, List.of(queue), Set.of(visited), added));
  }
  return out;
}

Visual visual() => Visual(
      title: 'Breadth first search from A',
      steps: [for (final s in simulate()) 'Visit ${s.current}'],
      inputs: <Input>[],
      look: 'studio',
    );

Scene frame(Frame f) {
  final s = simulate()[f.step];
  final done = s.visited
      .difference(s.queue.toSet())
      .difference({s.current});

  String tone(String n) {
    if (n == s.current) return 'accent';
    if (s.queue.contains(n)) return 'other';
    if (done.contains(n)) return 'good';
    return 'muted';
  }

  final places = <String, P>{
    'A': P(2, 0), 'B': P(1, 1), 'C': P(3, 1), 'D': P(0, 2),
    'E': P(2, 2), 'F': P(0, 3), 'G': P(2, 3),
  };

  final graph = Diagram(
    things: <Thing>[
      for (final n in places.keys)
        Node(n, n, at: places[n]!, tone: tone(n)),
    ],
    links: <Link>[for (final e in edges) Link(e[0], e[1])],
    tokens: <Token>[],
  );

  final queueThings = s.queue.isEmpty
      ? <Thing>[Node('none', 'empty', tone: 'muted')]
      : <Thing>[for (final q in s.queue) Node('Q$q', q, tone: 'other')];
  final queue = Diagram(
    things: queueThings,
    links: <Link>[],
    tokens: <Token>[],
    layout: 'row',
  );

  final caption = s.added.isEmpty
      ? 'Dequeue ${s.current}. All its neighbours are already visited.'
      : 'Dequeue ${s.current}. Add ${s.added.join(', ')} to the back of the queue.';

  final visitedText = (s.visited.toList()..sort()).join(' ');

  return Scene(
    caption: caption,
    parts: [graph, queue],
    values: [
      Value('Queue', s.queue.isEmpty ? 'empty' : s.queue.join(' ')),
      Value('Visited', visitedText),
    ],
  );
}