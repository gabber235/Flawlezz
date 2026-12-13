import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Breadth first search',
  steps: ['Start at A', 'Visit A', 'Visit B', 'Visit C', 'Visit D', 'Visit E', 'Visit F', 'Visit G'],
  look: 'studio',
);

Scene frame(Frame f) {
  final order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
  final queues = [
    ['A'], ['B', 'C'], ['C', 'D', 'E'], ['D', 'E', 'F'],
    ['E', 'F'], ['F', 'G'], ['G'], <String>[],
  ];
  final pos = {
    'A': P(3, 0), 'B': P(1.5, 1.5), 'C': P(4.5, 1.5), 'D': P(0.5, 3),
    'E': P(2.5, 3), 'F': P(5.5, 3), 'G': P(4, 4.5),
  };
  final edges = [
    ['A', 'B'], ['A', 'C'], ['B', 'D'], ['B', 'E'], ['C', 'F'], ['E', 'G'], ['F', 'G'],
  ];
  final q = queues[f.step];

  String toneOf(int i, String n) {
    if (f.step >= 1 && i == f.step - 1) return 'accent';
    if (i < f.step - 1) return 'good';
    if (q.contains(n)) return 'other';
    return 'muted';
  }

  return Scene(
    caption: [
      'Breadth first search starts by putting A in the queue.',
      'A is taken from the queue. Its neighbours B and C join the back of the queue.',
      'B is visited next. Its neighbours D and E join the queue.',
      'C is visited. Its neighbour F joins the queue.',
      'D is visited. It has no new neighbours.',
      'E is visited. Its neighbour G joins the queue.',
      'F is visited. Its neighbour G is already queued.',
      'G is visited. The queue is empty, so the search is done.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          for (var i = 0; i < order.length; i++)
            Node(order[i], order[i], at: pos[order[i]]!, shape: 'round', tone: toneOf(i, order[i])),
        ],
        links: [for (final e in edges) Link(e[0], e[1], style: 'line')],
      ),
    ],
    values: [
      Value('Visited', f.step == 0 ? 'none' : order.take(f.step).join(', ')),
      Value('Queue', q.isEmpty ? 'empty' : q.join(', ')),
    ],
  );
}