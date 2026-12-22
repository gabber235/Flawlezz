import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Breadth first search',
  steps: ['Visit A', 'Visit B', 'Visit C', 'Visit D', 'Visit E', 'Visit F', 'Visit G'],
  look: 'studio',
);

Scene frame(Frame f) {
  const order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
  final queues = <List<String>>[
    ['B', 'C'],
    ['C', 'D'],
    ['D', 'E'],
    ['E', 'F'],
    ['F'],
    ['G'],
    <String>[],
  ];
  final k = f.step;
  final queue = queues[k];
  return Scene(
    caption: [
      'Start at A. It is visited first, and its neighbours B and C join the queue.',
      'B is next in line. Its new neighbour D joins the back of the queue.',
      'C is visited. Its neighbour E joins; A is already seen, so it is skipped.',
      'D is visited. F joins the queue; B is already seen.',
      'E is visited. Its neighbour F is already queued, so nothing new is added.',
      'F is visited. G joins the queue.',
      'G is visited. The queue is empty, so every reachable node has been seen.',
    ][k],
    parts: [
      Diagram(
        things: [
          Subject(
            'm',
            'maze-grid',
            at: P(0, 1),
            size: 3.2,
            spots: [Spot('entrance', label: 'Start A', tone: 'accent')],
            params: [Param('explored', (k + 1) / 7)],
          ),
          for (var i = 0; i < 7; i++)
            Node(
              'v${order[i]}',
              order[i],
              at: P(4 + i * 0.9, 0.5),
              shape: 'round',
              tone: i == k ? 'accent' : (i < k ? 'good' : 'muted'),
            ),
          for (var i = 0; i < queue.length; i++)
            Node(
              'q${queue[i]}',
              queue[i],
              sub: 'queue',
              at: P(4 + i * 0.9, 2.5),
              shape: 'round',
              tone: 'other',
            ),
        ],
      ),
    ],
    values: [
      Value('Visited', '${k + 1} of 7'),
      Value('Queue', queue.isEmpty ? 'empty' : queue.join(' ')),
    ],
  );
}