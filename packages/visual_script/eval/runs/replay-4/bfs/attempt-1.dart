import 'package:visual/visual.dart';

const order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];

final pos = <String, P>{
  'A': P(2, 0),
  'B': P(1, 1),
  'C': P(3, 1),
  'D': P(0, 2),
  'E': P(2, 2),
  'F': P(4, 2),
  'G': P(2, 3),
};

// Queue contents after each step.
final queues = <List<String>>[
  ['B', 'C'],
  ['C', 'D', 'E'],
  ['D', 'E', 'F'],
  ['E', 'F'],
  ['F', 'G'],
  ['G'],
  <String>[],
];

final captions = <String>[
  'Take A from the queue and mark it visited. Its neighbours B and C join the back of the queue.',
  'Take B. Its unvisited neighbours D and E join the queue.',
  'Take C. Its unvisited neighbour F joins the queue.',
  'Take D. It has no unvisited neighbours, so nothing is added.',
  'Take E. Its unvisited neighbour G joins the queue.',
  'Take F. Its neighbours are already visited, so nothing is added.',
  'Take G. The queue is empty, so the search is finished.',
];

Visual visual() => Visual(
      title: 'Breadth first search from A',
      steps: [for (final n in order) 'Visit $n'],
      look: 'studio',
    );

Scene frame(Frame f) {
  final i = f.step;
  final current = order[i];
  final queue = queues[i];
  final visited = order.sublist(0, i + 1);

  String toneOf(String n) {
    if (n == current) return 'accent';
    if (visited.contains(n)) return 'good';
    if (queue.contains(n)) return 'other';
    return 'muted';
  }

  return Scene(
    caption: captions[i],
    parts: [
      Diagram(
        things: <Thing>[
          for (final n in order) Node(n, n, at: pos[n]!, tone: toneOf(n)),
        ],
        links: [
          Link('A', 'B', style: 'line'),
          Link('A', 'C', style: 'line'),
          Link('B', 'D', style: 'line'),
          Link('B', 'E', style: 'line'),
          Link('C', 'F', style: 'line'),
          Link('E', 'G', style: 'line'),
        ],
      ),
    ],
    values: [
      Value('Queue', queue.isEmpty ? 'empty' : queue.join(', ')),
      Value('Visited', visited.join(', ')),
    ],
  );
}