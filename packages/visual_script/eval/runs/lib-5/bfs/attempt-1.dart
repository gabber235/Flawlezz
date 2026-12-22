import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Breadth first search on a graph',
  steps: ['Start at A', 'Visit B', 'Visit C', 'Visit D', 'Visit E', 'Visit F', 'Visit G'],
  look: 'studio',
);

Scene frame(Frame f) {
  const order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
  const queues = <List<String>>[
    ['B', 'C'],
    ['C', 'D', 'E'],
    ['D', 'E', 'F'],
    ['E', 'F'],
    ['F', 'G'],
    ['G'],
    [],
  ];
  final pos = <String, P>{
    'A': P(3, 0),
    'B': P(1.5, 1.5),
    'C': P(4.5, 1.5),
    'D': P(0.5, 3),
    'E': P(2.5, 3),
    'F': P(5.5, 3),
    'G': P(2.5, 4.5),
  };

  String toneOf(String n) {
    if (n == order[f.step]) return 'accent';
    if (order.indexOf(n) < f.step) return 'good';
    if (queues[f.step].contains(n)) return 'other';
    return 'muted';
  }

  final caption = [
    'Breadth first search starts at A. Its neighbours B and C join the queue.',
    'B is taken from the front of the queue. Its new neighbours D and E join the back.',
    'C is visited. Its neighbour F joins the queue behind E.',
    'D is visited. It has no unvisited neighbours, so the queue only shrinks.',
    'E is visited. Its neighbour G joins the queue.',
    'F is visited. It has no new neighbours.',
    'G is visited. The queue is empty, so every node has been visited.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          for (final n in order)
            Node(n, n, at: pos[n]!, shape: 'round', tone: toneOf(n)),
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
      Value('Visited', order.sublist(0, f.step + 1).join(' ')),
      Value('Queue', queues[f.step].isEmpty ? 'empty' : queues[f.step].join(' ')),
    ],
  );
}