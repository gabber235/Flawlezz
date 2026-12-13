import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Breadth first search',
  steps: ['Start', 'Visit A', 'Visit B', 'Visit C', 'Visit D', 'Visit E', 'Visit F', 'Visit G'],
  look: 'studio',
);

Scene frame(Frame f) {
  const order = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
  final pos = {
    'A': P(3, 0), 'B': P(1.5, 1.5), 'C': P(4.5, 1.5), 'D': P(0.5, 3),
    'E': P(2.5, 3), 'F': P(5.5, 3), 'G': P(2.5, 4.5),
  };
  final queues = [
    ['A'], ['B', 'C'], ['C', 'D', 'E'], ['D', 'E', 'F'],
    ['E', 'F'], ['F', 'G'], ['G'], <String>[],
  ];
  final captions = [
    'Breadth first search starts with A in the queue.',
    'Take A from the front, mark it visited, and queue its neighbours B and C.',
    'Take B, mark it visited, and queue its unvisited neighbours D and E.',
    'Take C, mark it visited, and queue its unvisited neighbour F.',
    'Take D. Its only neighbour B is already visited, so nothing new is queued.',
    'Take E, mark it visited, and queue G. Its neighbour B is already visited.',
    'Take F. Its neighbour C is already visited, so nothing new is queued.',
    'Take G. The queue is empty, so the search is finished.',
  ];
  final s = f.step;
  final current = s == 0 ? '' : order[s - 1];
  final visited = order.take(s).toList();

  String toneOf(String id) {
    if (id == current) return 'accent';
    if (visited.contains(id)) return 'good';
    if (queues[s].contains(id)) return 'other';
    return 'main';
  }

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [for (final id in order) Node(id, id, at: pos[id]!, tone: toneOf(id))],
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
      Value('Queue', queues[s].isEmpty ? 'empty' : queues[s].join(' ')),
      Value('Visited', visited.isEmpty ? 'none' : visited.join(' ')),
    ],
  );
}