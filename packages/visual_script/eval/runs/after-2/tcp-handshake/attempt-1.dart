import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three-way handshake',
  steps: ['Start', 'SYN', 'SYN-ACK', 'ACK', 'Open'],
  look: 'studio',
);

Scene frame(Frame f) {
  final open = f.step == 4;
  final captions = [
    'The laptop and the server start with no connection between them.',
    'The laptop sends a SYN message to ask the server to open a connection.',
    'The server replies with SYN-ACK: it accepts and asks for the laptop\'s confirmation.',
    'The laptop sends an ACK message to confirm. Both sides now agree.',
    'The connection is open, and data can flow in both directions.',
  ];
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('laptop', 'laptop',
              label: 'Laptop', at: P(0, 1), tone: open ? 'good' : 'main'),
          Prop('server', 'server',
              label: 'Server', at: P(3, 1), tone: open ? 'good' : 'main'),
        ],
        links: [
          Link('laptop', 'server',
              label: open ? 'open' : '',
              style: open ? 'double' : 'dashed',
              tone: open ? 'good' : 'muted'),
        ],
        tokens: [
          if (f.step == 1)
            Token('syn', 'laptop', 'server', at: 0.5, label: 'SYN', tone: 'accent'),
          if (f.step == 2)
            Token('synack', 'server', 'laptop', at: 0.5, label: 'SYN-ACK', tone: 'accent'),
          if (f.step == 3)
            Token('ack', 'laptop', 'server', at: 0.5, label: 'ACK', tone: 'accent'),
        ],
      ),
    ],
    values: [Value('Connection', open ? 'OPEN' : 'CLOSED')],
  );
}