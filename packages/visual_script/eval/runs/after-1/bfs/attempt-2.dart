import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Breadth first search from A',
  steps: ['Visit A', 'Visit B', 'Visit C', 'Visit D', 'Visit E', 'Visit F', 'Visit G'],
  inputs: [],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  const order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
  const edges = [
    ['A', 'B'],
    ['A', 'C'],
    ['B', 'D'],
    ['B', 'E'],
    ['C', 'F'],
    ['E', 'G'],
  ];
  // Queue contents after each visit, in standard BFS order.
  const queues = [
    ['B', 'C'],
    ['C', 'D', 'E'],
    ['D', 'E', 'F'],
    ['E', 'F'],
    ['F', 'G'],
    ['G'],
    <String>[],
  ];
  // Spaced about 3 units apart so no two nodes overlap.
  final spots = {
    'A': P(3, 0),
    'B': P(1.5, 3),
    'C': P(4.5, 3),
    'D': P(0, 6),
    'E': P(3, 6),
    'F': P(6, 6),
    'G': P(3, 9),
  };
  const captions = [
    'Visit A. Its neighbours B and C join the back of the queue.',
    'Visit B, the front of the queue. Its new neighbours D and E join the queue.',
    'Visit C. Its new neighbour F joins the queue; A is already visited.',
    'Visit D. Its only neighbour B is already visited, so the queue only shrinks.',
    'Visit E. Its new neighbour G joins the queue; B is already visited.',
    'Visit F. Its neighbour C is already visited, so nothing joins the queue.',
    'Visit G. The queue is now empty, so the search is finished.',
  ];

  final current = order[s];
  final visited = order.sublist(0, s + 1);
  final queue = queues[s];

  String toneOf(String n) {
    if (n == current) return 'accent';
    if (visited.contains(n)) return 'good';
    if (queue.contains(n)) return 'main';
    return 'muted';
  }

  final graph = Diagram(
    things: [
      for (final n in order)
        Node(n, n, at: spots[n]!, tone: toneOf(n), shape: 'round'),
    ],
    links: [
      for (final e in edges)
        Link(
          e[0],
          e[1],
          style: 'line',
          tone: (e[0] == current || e[1] == current) ? 'accent' : 'muted',
        ),
    ],
  );

  final queueView = Diagram(
    things: queue.isEmpty
        ? [Node('q_none', 'empty', at: P(0, 0), tone: 'muted')]
        : [
            for (var i = 0; i < queue.length; i++)
              Node('q_${queue[i]}', queue[i], at: P(i * 2.5, 0), tone: 'main'),
          ],
    links: [],
  );

  return Scene(
    caption: captions[s],
    parts: [graph, queueView],
    values: [
      Value('Visited', visited.join(' ')),
      Value('Queue', queue.isEmpty ? 'empty' : queue.join(' ')),
      Value('Progress', '${s + 1} of 7'),
    ],
  );
}