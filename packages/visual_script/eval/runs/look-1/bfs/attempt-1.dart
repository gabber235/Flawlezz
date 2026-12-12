import 'package:visual/visual.dart';

final pos = <String, P>{
  'A': P(2, 0),
  'B': P(1, 1.5),
  'C': P(3, 1.5),
  'D': P(0.5, 3),
  'E': P(2, 3),
  'F': P(3.5, 3),
  'G': P(2, 4.5),
};

const edges = [
  ['A', 'B'],
  ['A', 'C'],
  ['B', 'D'],
  ['B', 'E'],
  ['C', 'F'],
  ['E', 'G'],
];

Visual visual() => Visual(
  title: 'Breadth first search',
  steps: [
    'Visit A',
    'Visit B',
    'Visit C',
    'Visit D',
    'Visit E',
    'Visit F',
    'Visit G',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final visit = ['A', 'B', 'C', 'D', 'E', 'F', 'G'][s];
  final visited = <List<String>>[
    ['A'],
    ['A', 'B'],
    ['A', 'B', 'C'],
    ['A', 'B', 'C', 'D'],
    ['A', 'B', 'C', 'D', 'E'],
    ['A', 'B', 'C', 'D', 'E', 'F'],
    ['A', 'B', 'C', 'D', 'E', 'F', 'G'],
  ][s];
  final queue = <List<String>>[
    ['B', 'C'],
    ['C', 'D', 'E'],
    ['D', 'E', 'F'],
    ['E', 'F'],
    ['F', 'G'],
    ['G'],
    <String>[],
  ][s];
  final captions = [
    'Visit A first. Its neighbours B and C join the back of the queue.',
    'Take B from the front. Its unvisited neighbours D and E join the queue.',
    'Take C. Its new neighbour F joins the queue.',
    'Take D. Its only neighbour B is already visited, so nothing joins.',
    'Take E. Its new neighbour G joins the queue.',
    'Take F. It has no unvisited neighbours.',
    'Take G. The queue is empty, so the search is finished.',
  ];

  String tone(String n) => n == visit
      ? 'accent'
      : visited.contains(n)
          ? 'good'
          : queue.contains(n)
              ? 'other'
              : 'muted';

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: <Thing>[
          for (final e in pos.entries)
            Node(e.key, e.key, at: e.value, tone: tone(e.key), shape: 'round'),
        ],
        links: <Link>[
          for (final l in edges) Link(l[0], l[1], style: 'line'),
        ],
      ),
    ],
    values: [
      Value('Queue', queue.isEmpty ? 'empty' : queue.join(', ')),
      Value('Visited', visited.join(', ')),
    ],
  );
}