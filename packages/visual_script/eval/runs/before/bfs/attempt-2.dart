import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Breadth-first search',
  steps: [
    'Visit A',
    'Visit B',
    'Visit C',
    'Visit D',
    'Visit E',
    'Visit F',
    'Visit G',
  ],
  inputs: [],
);

final Map<String, P> pos = {
  'A': P(80, 10),
  'B': P(50, 32),
  'C': P(110, 32),
  'D': P(30, 54),
  'E': P(95, 54),
  'F': P(130, 54),
  'G': P(30, 76),
};

// Name labels sit beside each node, clear of nodes and edges,
// so they are drawn on the plain background.
final Map<String, P> nameAt = {
  'A': P(93, 4),
  'B': P(41, 26),
  'C': P(121, 26),
  'D': P(21, 48),
  'E': P(86, 48),
  'F': P(141, 48),
  'G': P(40, 84),
};

// Undirected edges of the graph.
final List<List<String>> edges = [
  ['A', 'B'],
  ['A', 'C'],
  ['B', 'D'],
  ['C', 'E'],
  ['C', 'F'],
  ['D', 'G'],
];

final List<String> names = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];

// Node removed from the front of the queue at each step.
final List<String> order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];

// Queue contents after each visit.
final List<List<String>> queues = [
  ['B', 'C'],
  ['C', 'D'],
  ['D', 'E', 'F'],
  ['E', 'F', 'G'],
  ['F', 'G'],
  ['G'],
  [],
];

// Newly discovered neighbours at each step.
final List<List<String>> discovered = [
  ['B', 'C'],
  ['D'],
  ['E', 'F'],
  ['G'],
  [],
  [],
  [],
];

final List<String> captions = [
  'Take A from the queue and mark it visited. Its unvisited neighbours B and C join the back of the queue.',
  'Take B from the front. Its neighbour A is already visited, so only D is added.',
  'Take C. Its new neighbours E and F join the queue behind D.',
  'Take D. Its only new neighbour G joins the queue.',
  'Take E. Its neighbour C is already visited, so nothing is added.',
  'Take F. Its neighbour C is already visited, so nothing is added.',
  'Take G. The queue is now empty, so every reachable node has been visited.',
];

Scene frame(Frame f) {
  final s = f.step;
  final current = order[s];
  final visited = order.sublist(0, s + 1);
  final queue = queues[s];
  final found = discovered[s];

  String nodeTone(String n) {
    if (n == current) return 'accent';
    if (visited.contains(n)) return 'good';
    return 'muted';
  }

  return Scene(
    caption: captions[s],
    parts: [
      Sketch([
        // Edges first so nodes sit on top of them.
        for (final e in edges)
          Seg(
            'e${e[0]}${e[1]}',
            pos[e[0]]!,
            pos[e[1]]!,
            tone: ((e[0] == current && found.contains(e[1])) ||
                    (e[1] == current && found.contains(e[0])))
                ? 'accent'
                : 'muted',
          ),
        // Nodes.
        for (final n in names)
          Circle('n$n', pos[n]!, 6, tone: nodeTone(n), fill: true),
        // Node names, placed beside the nodes.
        for (final n in names)
          Label('t$n', nameAt[n]!, n, tone: 'main'),
        // Queue row. Outlined boxes keep the text on the plain background.
        Label('queueTitle', P(24, 91), 'Queue'),
        for (var i = 0; i < queue.length; i++) ...[
          Rect(
            'Q${queue[i]}',
            P(50 + i * 20, 86),
            16,
            12,
            tone: 'other',
            fill: false,
          ),
          Label(
            'QL${queue[i]}',
            P(58 + i * 20, 92),
            queue[i],
            tone: 'main',
          ),
        ],
      ]),
    ],
    values: [
      Value('Visited', '${s + 1} of 7'),
      Value('Queue', queue.isEmpty ? '(empty)' : queue.join(' ')),
    ],
  );
}