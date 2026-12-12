import 'package:visual/visual.dart';

// Node positions (x, y) inside the 160 x 100 sketch box.
const _xy = <String, (double, double)>{
  'A': (80, 12),
  'B': (45, 34),
  'C': (115, 34),
  'D': (20, 56),
  'E': (60, 56),
  'F': (115, 56),
  'G': (60, 78),
};

// Undirected edges of the graph.
const _edges = [
  ['A', 'B'],
  ['A', 'C'],
  ['B', 'D'],
  ['B', 'E'],
  ['C', 'F'],
  ['E', 'G'],
];

// Order in which nodes are dequeued (visited), one per step after the start.
const _order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];

// Queue contents after each step (index 0 is the start).
const _queues = <List<String>>[
  ['A'],
  ['B', 'C'],
  ['C', 'D', 'E'],
  ['D', 'E', 'F'],
  ['E', 'F'],
  ['F', 'G'],
  ['G'],
  <String>[],
];

// Number of nodes marked as discovered (queued at least once) after each step.
const _discovered = [1, 3, 5, 6, 6, 7, 7, 7];

const _captions = [
  'Start with A in the queue. A is marked visited as soon as it is queued.',
  'Visit A. Its unvisited neighbours B and C join the back of the queue.',
  'Visit B, the front of the queue. Its new neighbours D and E join the back.',
  'Visit C. Its only new neighbour F joins the back; A is already visited.',
  'Visit D. Its neighbours B and F are already visited, so nothing is added.',
  'Visit E. Its new neighbour G joins the back of the queue.',
  'Visit F. Its neighbours C and D are already visited, so nothing is added.',
  'Visit G, the last node. The queue is empty, so the search is finished.',
];

const _steps = [
  'Start',
  'Visit A',
  'Visit B',
  'Visit C',
  'Visit D',
  'Visit E',
  'Visit F',
  'Visit G',
];

Visual visual() => Visual(
  title: 'Breadth first search from A',
  steps: _steps,
);

Scene frame(Frame f) {
  final s = f.step;
  final current = s == 0 ? null : _order[s - 1];
  final discSet = _order.take(_discovered[s]).toSet();
  final queue = _queues[s];

  String toneOf(String n) {
    if (n == current) return 'accent';
    if (!discSet.contains(n)) return 'muted';
    if (queue.contains(n)) return 'other';
    return 'good';
  }

  final shapes = <Shape>[];

  // Edges first, so nodes are drawn on top of them.
  for (final e in _edges) {
    final (ax, ay) = _xy[e[0]]!;
    final (bx, by) = _xy[e[1]]!;
    shapes.add(Seg('e${e[0]}${e[1]}', P(ax, ay), P(bx, by), tone: 'muted'));
  }

  // Nodes and their names. Names sit clear of the node circle and edges.
  for (final n in _xy.keys) {
    final (x, y) = _xy[n]!;
    shapes.add(Circle('n$n', P(x, y), 6, tone: toneOf(n)));
    shapes.add(Label('t$n', P(x + 13, y), n, tone: 'main'));
  }

  // Queue drawn along the bottom.
  shapes.add(Label('qlab', P(22, 91), 'Queue', tone: 'main'));
  if (queue.isEmpty) {
    shapes.add(Label('empty', P(90, 91), 'empty', tone: 'muted'));
  }
  for (var i = 0; i < queue.length; i++) {
    shapes.add(Rect('qb$i', P(44.0 + i * 20, 86), 14, 10, tone: 'other'));
    shapes.add(Label('ql$i', P(51.0 + i * 20, 91), queue[i], tone: 'main'));
  }

  return Scene(
    caption: _captions[s],
    parts: [Sketch(shapes)],
    values: [
      Value('Current', current ?? '-'),
      Value('Visited', s),
      Value('Queue', queue.length),
    ],
  );
}