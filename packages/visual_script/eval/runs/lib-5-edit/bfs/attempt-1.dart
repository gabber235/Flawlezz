import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Breadth first search on a graph',
  steps: ['The graph', 'Visit A', 'Visit B', 'Visit C', 'Visit D', 'Visit E', 'Visit F', 'Visit G'],
  look: 'studio',
);

Scene frame(Frame f) {
  const order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
  const queues = <List<String>>[[], ['B', 'C'], ['C', 'D'], ['D', 'E'], ['E', 'F'], ['F', 'G'], ['G'], []];
  final pos = <String, P>{
    'A': P(0, 1), 'B': P(1, 0), 'C': P(1, 2), 'D': P(2, 1),
    'E': P(3, 2), 'F': P(3, 0), 'G': P(4, 1),
  };
  const edges = [['A', 'B'], ['A', 'C'], ['B', 'D'], ['C', 'D'], ['C', 'E'], ['D', 'F'], ['E', 'G']];
  final s = f.step;
  final current = s == 0 ? '' : order[s - 1];
  final done = order.take(s).toSet();
  final queue = queues[s];

  String tone(String id) => id == current
      ? 'accent'
      : queue.contains(id)
          ? 'other'
          : done.contains(id)
              ? 'good'
              : 'main';

  return Scene(
    caption: [
      'Breadth first search explores a graph from A. It keeps a queue of nodes waiting to be visited, first in, first out.',
      'A goes into the queue first. Visiting A queues its neighbours B and C.',
      'B is taken from the front. Its neighbour A is already visited, so only D is queued.',
      'C is visited next. Its new neighbour E joins the back of the queue.',
      'D is visited. Its new neighbour F is queued; B and C were already done.',
      'E is visited and queues G, its only unvisited neighbour.',
      'F is visited. Its neighbour D is already done, so nothing new is queued.',
      'G is visited last. The queue is empty, so every node has been visited.',
    ][s],
    parts: [
      Diagram(
        things: [
          for (final id in order) Node(id, id, at: pos[id]!, tone: tone(id), shape: 'round'),
        ],
        links: [
          for (final e in edges) Link(e[0], e[1], style: 'line'),
        ],
      ),
    ],
    values: [
      Value('Queue', queue.isEmpty ? 'empty' : queue.join(', ')),
      Value('Visited', s),
    ],
  );
}