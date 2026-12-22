import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three way handshake',
  steps: [
    'Client sends SYN',
    'Server replies SYN-ACK',
    'Client sends ACK',
    'Connection is open',
  ],
  look: 'city',
);

Scene frame(Frame f) {
  final captions = [
    'The laptop sends a SYN segment to ask the server to start a connection.',
    'The server answers with SYN-ACK: it accepts and asks for the laptop to confirm.',
    'The laptop sends an ACK, confirming the server\'s sequence number.',
    'Both sides have sent and acknowledged, so the connection is open for data.',
  ];
  final from = [
    ['laptop', 'server'],
    ['server', 'laptop'],
    ['laptop', 'server'],
  ];
  final labels = ['SYN', 'SYN-ACK', 'ACK'];
  final open = f.step == 3;
  final states = ['SYN sent', 'SYN-ACK received', 'ACK sent', 'ESTABLISHED'];

  final tokens = <Token>[];
  if (!open) {
    tokens.add(Token('msg', from[f.step][0], from[f.step][1],
        label: labels[f.step], tone: 'accent'));
  }

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('laptop', 'laptop', label: 'Laptop', at: P(0, 1), size: 2,
              tone: f.step == 0 || f.step == 2 ? 'accent' : 'main'),
          Prop('server', 'server', label: 'Server', at: P(4, 1), size: 2,
              tone: f.step == 1 ? 'accent' : 'main'),
        ],
        links: [
          Link('laptop', 'server', label: 'TCP',
              style: open ? 'both' : 'line',
              tone: open ? 'good' : 'muted'),
        ],
        tokens: tokens,
      ),
    ],
    values: [Value('State', states[f.step])],
  );
}