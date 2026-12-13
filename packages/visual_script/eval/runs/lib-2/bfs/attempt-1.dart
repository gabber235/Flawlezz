import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Breadth first search',
  steps: ['Visit A', 'Visit B', 'Visit C', 'Visit D', 'Visit E', 'Visit F', 'Visit G'],
  look: 'studio',
);

final order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
final queues = <List<String>>[
  ['B', 'C'],
  ['C', 'D', 'E'],
  ['D', 'E', 'F'],
  ['E', 'F'],
  ['F', 'G'],
  ['G'],
  <String>[],
];
final edges = <List<String>>[
  ['A', 'B'], ['A', 'C'], ['B', 'D'], ['B', 'E'], ['C', 'F'], ['E', 'G'],
];
final pos = <String, P>{
  'A': P(3, 0.5),
  'B': P(1.5, 2),
  'C': P(4.5, 2),
  'D': P(0.5, 3.5),
  'E': P(2.5, 3.5),
  'F': P(5.5, 3.5),
  'G': P(2.5, 5),
};
final captions = [
  'Take A from the front of the queue and mark it visited. Its neighbours B and C join the back.',
  'Take B next. Its unvisited neighbours D and E join the back of the queue.',
  'Take C next. Its unvisited neighbour F joins the back of the queue.',
  'Take D next. Its only neighbour B is already visited, so nothing joins the queue.',
  'Take E next. Its unvisited neighbour G joins the back of the queue.',
  'Take F next. Its neighbour C is already visited, so nothing joins the queue.',
  'Take G last. The queue is empty, so every node has been visited.',
];

Scene frame(Frame f) {
  final s = f.step;
  final current = order[s];
  final visited = order.sublist(0, s + 1);
  final queue = queues[s];

  String toneOf(String n) {
    if (n == current) return 'accent';
    if (visited.contains(n)) return 'good';
    if (queue.contains(n)) return 'other';
    return 'muted';
  }

  final things = <Thing>[
    for (final n in order) Node(n, n, at: pos[n]!, tone: toneOf(n)),
    for (var i = 0; i < queue.length; i++)
      Node('q$i', queue[i], at: P(0.5 + i * 1.5, 6.8), tone: 'other'),
  ];
  final links = <Link>[
    for (final e in edges) Link(e[0], e[1], tone: 'muted'),
  ];

  return Scene(
    caption: captions[s],
    parts: [Diagram(things: things, links: links)],
    values: [
      Value('Visited', visited.join(', ')),
      Value('Queue', queue.isEmpty ? 'empty' : queue.join(', ')),
    ],
  );
}