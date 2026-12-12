import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three-way handshake',
  steps: ['SYN', 'SYN-ACK', 'ACK', 'Open'],
  look: 'studio',
);

Scene frame(Frame f) {
  final step = f.step;
  final open = step == 3;
  final captions = [
    'The laptop sends a SYN to ask the server to open a connection.',
    'The server replies with SYN-ACK: it accepts and asks the laptop to confirm.',
    'The laptop sends an ACK. Both sides now agree on the connection.',
    'The connection is open, and data can flow in both directions.',
  ];
  final laptopState = ['SYN_SENT', 'SYN_SENT', 'ESTABLISHED', 'ESTABLISHED'][step];
  final serverState = ['LISTEN', 'SYN_RCVD', 'SYN_RCVD', 'ESTABLISHED'][step];

  return Scene(
    caption: captions[step],
    parts: [
      Diagram(
        things: [
          Prop('pc', 'laptop', label: 'Laptop', at: P(0, 1), tone: open ? 'good' : 'main'),
          Prop('srv', 'server', label: 'Server', at: P(3, 1), tone: open ? 'good' : 'main'),
        ],
        links: [
          Link(
            'pc',
            'srv',
            label: open ? 'open' : '',
            style: open ? 'both' : 'line',
            tone: open ? 'good' : 'muted',
          ),
        ],
        tokens: [
          if (step == 0) Token('syn', 'pc', 'srv', label: 'SYN', tone: 'accent'),
          if (step == 1) Token('synack', 'srv', 'pc', label: 'SYN-ACK', tone: 'accent'),
          if (step == 2) Token('ack', 'pc', 'srv', label: 'ACK', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Laptop', laptopState),
      Value('Server', serverState),
    ],
  );
}