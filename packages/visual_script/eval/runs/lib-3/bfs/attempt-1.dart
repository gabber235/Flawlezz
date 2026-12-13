import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Breadth first search',
  steps: ['Start at A', 'Visit A', 'Visit B', 'Visit C', 'Visit D', 'Visit E', 'Visit F', 'Visit G'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;
  final names = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
  final pos = <String, P>{
    'A': P(1, 0), 'B': P(0, 1), 'C': P(2, 1), 'D': P(0, 2),
    'E': P(2, 2), 'F': P(3, 1), 'G': P(1, 3),
  };
  final edges = [['A', 'B'], ['A', 'C'], ['B', 'D'], ['C', 'E'], ['C', 'F'], ['D', 'G'], ['E', 'G']];
  final queues = [['A'], ['B', 'C'], ['C', 'D'], ['D', 'E', 'F'], ['E', 'F', 'G'], ['F', 'G'], ['G'], <String>[]];
  final seen = [<String>[], ['A'], ['A', 'B'], ['A', 'B', 'C'], ['A', 'B', 'C', 'D'], ['A', 'B', 'C', 'D', 'E'], ['A', 'B', 'C', 'D', 'E', 'F'], names];
  final explored = [0.0, 0.2, 0.35, 0.5, 0.65, 0.8, 0.9, 1.0][s];
  final cur = s == 0 ? null : names[s - 1];
  final queue = queues[s];
  final visited = seen[s];

  String toneOf(String n) {
    if (n == cur) return 'accent';
    if (visited.contains(n)) return 'good';
    if (queue.contains(n)) return 'other';
    return 'muted';
  }

  return Scene(
    caption: [
      'Put the start node A in the queue. Nothing is visited yet.',
      'Take A from the front of the queue and visit it. Its neighbours B and C join the back.',
      'Visit B. Its unseen neighbour D joins the back of the queue.',
      'Visit C. Its unseen neighbours E and F join the queue.',
      'Visit D. G joins the queue; B is already visited.',
      'Visit E. G is already queued, so nothing new joins.',
      'Visit F. It has no unseen neighbours.',
      'The queue is empty, so every node has been visited.',
    ][s],
    parts: [
      Diagram(
        things: [
          for (final n in names) Node(n, n, at: pos[n]!, shape: 'round', tone: toneOf(n)),
        ],
        links: [for (final e in edges) Link(e[0], e[1], style: 'line')],
      ),
      Diagram(
        things: [
          Subject('m', 'maze-grid', at: P(0, 0), size: 3.6, label: 'Explores in rings',
            spots: [Spot('entrance', label: 'Start')],
            params: [Param('explored', explored), Param('path', 0.0)]),
        ],
      ),
    ],
    values: [
      Value('Queue', queue.isEmpty ? '(empty)' : queue.join(', ')),
      Value('Visited', visited.isEmpty ? 'none' : visited.join(', ')),
    ],
  );
}