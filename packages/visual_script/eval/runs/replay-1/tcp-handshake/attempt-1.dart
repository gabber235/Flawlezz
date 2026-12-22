import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three way handshake',
  steps: [
    'Laptop sends SYN',
    'Server replies SYN-ACK',
    'Laptop sends ACK',
    'Connection is open',
  ],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;

  final captions = [
    'The laptop sends a SYN segment with its starting sequence number, asking to open a connection.',
    'The server answers with SYN-ACK: it acknowledges the SYN and sends its own starting sequence number.',
    'The laptop sends an ACK acknowledging the server\'s SYN. The handshake is complete.',
    'Both sides have sent and received their sequence numbers, so the connection is open for data.',
  ];

  final laptopTone = ['accent', 'main', 'accent', 'good'][s];
  final serverTone = ['main', 'accent', 'main', 'good'][s];

  final laptopState = ['SYN_SENT', 'SYN_SENT', 'ESTABLISHED', 'ESTABLISHED'][s];
  final serverState = ['LISTEN', 'SYN_RCVD', 'SYN_RCVD', 'ESTABLISHED'][s];
  final messages = [1, 2, 3, 3][s];

  return Scene(
    caption: captions[s],
    parts: [
      Diagram(
        things: [
          Prop('laptop', 'laptop', label: 'Laptop', at: P(0, 1), tone: laptopTone),
          Prop('server', 'server', label: 'Server', at: P(4, 1), tone: serverTone),
        ],
        links: s < 3
            ? [
                Link('laptop', 'server', bend: 0.25, tone: 'muted'),
                Link('server', 'laptop', bend: 0.25, tone: 'muted'),
              ]
            : [
                Link('laptop', 'server', style: 'both', tone: 'good', label: 'open'),
              ],
        tokens: [
          if (s == 0)
            Token('msg', 'laptop', 'server', label: 'SYN', tone: 'accent'),
          if (s == 1)
            Token('msg', 'server', 'laptop', label: 'SYNACK', tone: 'accent'),
          if (s == 2)
            Token('msg', 'laptop', 'server', label: 'ACK', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Laptop', laptopState),
      Value('Server', serverState),
      Value('Messages', messages),
    ],
  );
}