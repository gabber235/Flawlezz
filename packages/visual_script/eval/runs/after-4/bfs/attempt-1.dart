import 'package:visual/visual.dart';

const order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];

final Map<String, P> pos = {
  'A': P(2, 0),
  'B': P(1, 1),
  'C': P(3, 1),
  'D': P(0, 2),
  'E': P(2, 2),
  'F': P(4, 2),
  'G': P(2, 3),
};

const edges = [
  ['A', 'B'],
  ['A', 'C'],
  ['B', 'D'],
  ['B', 'E'],
  ['C', 'F'],
  ['E', 'G'],
];

// Queue contents after each step has visited its node.
const queueAfter = [
  ['B', 'C'],
  ['C', 'D', 'E'],
  ['D', 'E', 'F'],
  ['E', 'F'],
  ['F', 'G'],
  ['G'],
  <String>[],
];

Visual visual() => Visual(
  title: 'Breadth first search from A',
  steps: [
    'Visit A',
    'Visit B',
    'Visit C',
    'Visit D',
    'Visit E',
    'Visit F',
    'Visit G',
  ],
);

Scene frame(Frame f) {
  final i = f.step;
  final current = order[i];
  final visited = order.take(i + 1).toList();
  final queue = queueAfter[i];

  String toneOf(String id) {
    if (id == current) return 'accent';
    if (visited.contains(id)) return 'good';
    if (queue.contains(id)) return 'other';
    return 'muted';
  }

  return Scene(
    caption: [
      'Start at A. Mark A visited and queue its neighbours B and C.',
      'Dequeue B. Visit it and queue its new neighbours D and E.',
      'Dequeue C. Visit it and queue its new neighbour F.',
      'Dequeue D. Its only neighbour B is already visited.',
      'Dequeue E. Visit it and queue its new neighbour G.',
      'Dequeue F. Its neighbour C is already visited.',
      'Dequeue G. The queue is empty, so the search ends.',
    ][i],
    parts: [
      Diagram(
        things: [
          for (final id in order)
            Node(id, id, at: pos[id]!, tone: toneOf(id), shape: 'round'),
        ],
        links: [
          for (final e in edges) Link(e[0], e[1], style: 'line'),
        ],
      ),
    ],
    values: [
      Value('Queue', queue.isEmpty ? '(empty)' : queue.join(' ')),
      Value('Visited', visited.join(' ')),
    ],
  );
}