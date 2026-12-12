// Example boards: visuals written as data, the way a tutor program writes
// them. Used by the tests and the Widgetbook catalogue.

import '../board.dart' as b;
import '../src/board/props_rich.dart';

/// A packet crossing a small network: props, labelled links, a token.
b.Board networkBoard() => b.Board(
  b.Visual(
    title: 'A packet crosses the network',
    steps: ['Send', 'Route', 'Arrive'],
    inputs: [b.Input('load', 'Load', 3, min: 1, max: 8, unit: 'packets')],
    look: 'field',
  ),
  (f) => b.Scene(
    caption: [
      'The laptop sends a packet to the first router.',
      'The routers pass it along the shortest path.',
      'The server receives the packet and answers.',
    ][f.step],
    parts: [
      b.Diagram(
        things: [
          b.Prop('laptop', 'laptop', label: 'Laptop', at: b.P(0, 1)),
          b.Prop('r1', 'router', label: 'Router A', at: b.P(1.4, 0.3)),
          b.Prop('r2', 'router', label: 'Router B', at: b.P(1.4, 1.7)),
          b.Prop('server', 'server', label: 'Server', at: b.P(2.8, 1)),
        ],
        links: [
          b.Link('laptop', 'r1', label: '4 ms'),
          b.Link('laptop', 'r2', label: '9 ms'),
          b.Link('r1', 'server', label: '3 ms'),
          b.Link('r2', 'server', label: '2 ms'),
        ],
        tokens: [
          if (f.step == 0) b.Token('p', 'laptop', 'r1', at: .5, label: '1'),
          if (f.step == 1) b.Token('p', 'r1', 'server', at: .5, label: '1'),
          if (f.step == 2) b.Token('p', 'r1', 'server', at: 1, label: '1'),
        ],
      ),
    ],
    values: [
      b.Value('Delay', [4, 7, 7][f.step], unit: 'ms'),
    ],
  ),
);

/// Supply and demand: a chart with a grabbable equilibrium.
b.Board supplyBoard() => b.Board(
  b.Visual(
    title: 'Supply and demand',
    steps: ['Market', 'Demand rises'],
    inputs: [b.Input('shift', 'Demand shift', 0, min: 0, max: 30)],
  ),
  (f) {
    final s = f.step == 0 ? 0.0 : f.number('shift');
    return b.Scene(
      caption: 'Where the curves cross, buyers and sellers agree on a price.',
      parts: [
        b.Chart(
          x: b.Axis('Quantity', 0, 100),
          y: b.Axis('Price', 0, 100, unit: 'euro'),
          lines: [
            b.Line(
              'supply',
              [b.P(10, 10), b.P(90, 90)],
              label: 'Supply',
              tone: 'good',
            ),
            b.Line(
              'demand',
              [b.P(10, 90 + s * .5), b.P(90 + s * .5, 10)],
              label: 'Demand',
              tone: 'bad',
            ),
          ],
          dots: [
            b.Dot(
              'eq',
              b.P(50 + s * .25, 50 + s * .25),
              label: 'Equilibrium',
              grab: 'shift',
            ),
          ],
        ),
      ],
    );
  },
);

/// Every prop the kit draws, as a catalogue.
/// The illustrated subjects alone, larger, so their drawing can be judged.
b.Board richPropsBoard() {
  final kinds = richPropBoxes.keys.toList();
  return b.Board(
    b.Visual(title: 'Illustrated subjects', look: 'studio'),
    (f) => b.Scene(
      caption: 'The illustrated subjects a scene can be built around.',
      parts: [
        b.Diagram(
          things: [
            for (final (i, k) in kinds.indexed)
              b.Prop(k, k, label: k, at: b.P(i % 7, i ~/ 7 * 1.2)),
          ],
        ),
      ],
    ),
  );
}

/// The everyday objects; the illustrated subjects have [richPropsBoard].
b.Board propsBoard() {
  final kinds = [
    for (final k in b.propKinds)
      if (!richPropBoxes.containsKey(k) || k == 'heart') k,
  ];
  return b.Board(
    b.Visual(title: 'Every prop'),
    (f) => b.Scene(
      caption: 'Every illustrated prop the kit draws.',
      parts: [
        b.Diagram(
          things: [
            for (final (i, k) in kinds.indexed)
              b.Prop(k, k, label: k, at: b.P(i % 8, i ~/ 8 * 1.15)),
          ],
        ),
      ],
    ),
  );
}
