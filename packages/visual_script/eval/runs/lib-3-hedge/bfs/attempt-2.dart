import 'package:visual/visual.dart';

// A 7-node graph drawn as nodes and links. The maze-grid subject is a grid
// maze, not a graph, so it is not used here.

Visual visual() => Visual(
  title: 'Breadth first search',
  steps: [
    'Start with A',
    'Dequeue A',
    'Dequeue B',
    'Dequeue C',
    'Dequeue D',
    'Dequeue E',
    'Dequeue F',
    'Dequeue G',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final current = ['', 'A', 'B', 'C', 'D', 'E', 'F', 'G'][s];
  final queue = [
    ['A'],
    ['B', 'C'],
    ['C', 'D', 'E'],
    ['D', 'E', 'F'],
    ['E', 'F'],
    ['F', 'G'],
    ['G'],
    <String>[],
  ][s];
  final seen = [
    ['A'],
    ['A', 'B', 'C'],
    ['A', 'B', 'C', 'D', 'E'],
    ['A', 'B', 'C', 'D', 'E', 'F'],
    ['A', 'B', 'C', 'D', 'E', 'F'],
    ['A', 'B', 'C', 'D', 'E', 'F', 'G'],
    ['A', 'B', 'C', 'D', 'E', 'F', 'G'],
    ['A', 'B', 'C', 'D', 'E', 'F', 'G'],
  ][s];

  final pos = <String, P>{
    'A': P(2, 0),
    'B': P(1, 1.2),
    'C': P(3, 1.2),
    'D': P(0, 2.4),
    'E': P(2, 2.4),
    'F': P(4, 2.4),
    'G': P(2, 3.6),
  };

  String toneOf(String n) {
    if (n == current) return 'accent';
    if (queue.contains(n)) return 'other';
    if (seen.contains(n)) return 'good';
    return 'muted';
  }

  final things = <Thing>[
    for (final n in pos.keys)
      Node(n, n, at: pos[n]!, tone: toneOf(n), shape: 'round'),
    for (var i = 0; i < queue.length; i++)
      Node('q$i', queue[i], at: P(1.0 + i * 1.5, 5.2), tone: 'other', shape: 'box'),
  ];

  final links = <Link>[
    Link('A', 'B', tone: 'muted'),
    Link('A', 'C', tone: 'muted'),
    Link('B', 'D', tone: 'muted'),
    Link('B', 'E', tone: 'muted'),
    Link('C', 'F', tone: 'muted'),
    Link('E', 'G', tone: 'muted'),
  ];

  return Scene(
    caption: [
      'Start by putting A in the queue and marking it seen.',
      'Take A off the front. Its neighbours B and C are unseen, so they join the back of the queue.',
      'Take B off the front. Its neighbours D and E are new, so they join the queue.',
      'Take C off. Its neighbour F is new and joins the queue.',
      'Take D off. Its only neighbour B is already seen, so nothing joins.',
      'Take E off. Its neighbour G is new and joins the queue.',
      'Take F off. Its neighbours are all seen already.',
      'Take G off. The queue is empty, so every node has been visited.',
    ][s],
    parts: [Diagram(things: things, links: links)],
    values: [
      Value('Queue', queue.isEmpty ? 'empty' : queue.join(' ')),
      Value('Seen', seen.length),
    ],
  );
}