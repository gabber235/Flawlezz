import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three-way handshake',
  steps: ['SYN', 'SYN-ACK', 'ACK', 'Connection open'],
);

Scene frame(Frame f) {
  final s = f.step;
  final caption = [
    'The laptop sends a SYN with its starting sequence number.',
    'The server replies with SYN-ACK: it acknowledges the SYN and sends its own SYN.',
    'The laptop sends an ACK to acknowledge the server\'s SYN.',
    'Both sides have agreed on sequence numbers, so the connection is open.',
  ][s];
  final laptopState = ['SYN SENT', 'SYN SENT', 'ESTABLISHED', 'ESTABLISHED'][s];
  final serverState = ['LISTEN', 'SYN RECEIVED', 'SYN RECEIVED', 'ESTABLISHED'][s];
  final open = s == 3;

  return Scene(
    caption: caption,
    parts: [
      Diagram(
        things: [
          Prop('laptop', 'laptop', label: 'Laptop', at: P(0, 1),
              tone: open ? 'good' : 'main'),
          Prop('server', 'server', label: 'Server', at: P(2, 1),
              tone: open ? 'good' : 'main'),
        ],
        links: [
          Link('laptop', 'server', label: open ? 'open' : '',
              style: 'line', tone: open ? 'good' : 'muted'),
        ],
        tokens: [
          if (s == 0) Token('syn', 'laptop', 'server', label: 'SYN', tone: 'accent'),
          if (s == 1) Token('synack', 'server', 'laptop', label: 'SYN-ACK', tone: 'accent'),
          if (s == 2) Token('ack', 'laptop', 'server', label: 'ACK', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Laptop', laptopState),
      Value('Server', serverState),
    ],
  );
}