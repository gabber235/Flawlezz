import 'package:visual/visual.dart';

const order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
const edges = [['A', 'B'], ['A', 'C'], ['B', 'D'], ['B', 'E'], ['C', 'F'], ['E', 'G']];
final pos = <String, P>{
  'A': P(2, 0),
  'B': P(1, 1),
  'C': P(3, 1),
  'D': P(0, 2),
  'E': P(2, 2),
  'F': P(4, 2),
  'G': P(2, 3),
};

// Queue contents, visited nodes, and the node dequeued at each step.
final queues = <List<String>>[
  ['A'], ['B', 'C'], ['C', 'D', 'E'], ['D', 'E', 'F'],
  ['E', 'F'], ['F', 'G'], ['G'], [],
];
final seen = <List<String>>[
  ['A'], ['A', 'B', 'C'], ['A', 'B', 'C', 'D', 'E'], ['A', 'B', 'C', 'D', 'E', 'F'],
  ['A', 'B', 'C', 'D', 'E', 'F'], order, order, order,
];
const current = ['', 'A', 'B', 'C', 'D', 'E', 'F', 'G'];

const captions = [
  'Start by queuing the first node, A, and marking it visited.',
  'Dequeue A. Its neighbours B and C are queued and marked visited.',
  'Dequeue B. Its unvisited neighbours D and E are queued.',
  'Dequeue C. Its unvisited neighbour F is queued.',
  'Dequeue D. It has no unvisited neighbours, so nothing is added.',
  'Dequeue E. Its unvisited neighbour G is queued.',
  'Dequeue F. Its neighbours are already visited.',
  'Dequeue G. The queue is empty, so the search is complete.',
];

Visual visual() => Visual(
  title: 'Breadth first search',
  steps: [
    'Start at A',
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
  final q = queues[s];
  final v = seen[s];

  String tone(String n) {
    if (n == current[s]) return 'accent';
    if (q.contains(n)) return 'other';
    if (v.contains(n)) return 'good';
    return 'muted';
  }

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          for (final n in order) Node(n, n, at: pos[n]!, tone: tone(n)),
        ],
        links: [
          for (final e in edges) Link(e[0], e[1], style: 'line'),
        ],
      ),
      Diagram(
        things: q.isEmpty
            ? [Node('empty', 'empty', tone: 'muted')]
            : [for (final n in q) Node('Q$n', n, tone: 'other')],
        layout: 'row',
      ),
    ],
    values: [
      Value('Queue', q.isEmpty ? 'empty' : q.join(', ')),
      Value('Visited', v.join(', ')),
    ],
  );
}