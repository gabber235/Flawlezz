import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three-way handshake',
  steps: ['Before', 'SYN', 'SYN-ACK', 'ACK', 'Open'],
  look: 'city',
);

Scene frame(Frame f) {
  final s = f.step;
  final captions = [
    'The laptop and the server start with no connection between them.',
    'The laptop sends a SYN segment to ask the server to open a connection.',
    'The server replies with SYN-ACK: it accepts and asks the laptop to confirm.',
    'The laptop sends ACK to confirm. Both sides now agree on the connection.',
    'The connection is open, and data can flow in both directions.',
  ];
  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Prop('laptop', 'laptop', label: 'Laptop', at: P(0, 2), size: 2,
              tone: s == 1 || s == 3 ? 'accent' : 'main'),
          Prop('server', 'server', label: 'Server', at: P(5, 2), size: 2,
              tone: s == 2 ? 'accent' : 'main'),
        ],
        links: [
          Link('laptop', 'server',
              label: s == 4 ? 'open' : '',
              style: s == 4 ? 'both' : 'dashed',
              tone: s == 4 ? 'good' : 'muted'),
        ],
        tokens: <Token>[
          if (s == 1) Token('syn', 'laptop', 'server', label: 'SYN', tone: 'accent'),
          if (s == 2) Token('synack', 'server', 'laptop', label: 'SYN-ACK', tone: 'accent'),
          if (s == 3) Token('ack', 'laptop', 'server', label: 'ACK', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Connection', ['closed', 'opening', 'opening', 'opening', 'open'][s]),
      Value('Messages sent', [0, 1, 2, 3, 3][s]),
    ],
  );
}