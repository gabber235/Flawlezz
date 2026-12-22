import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three way handshake',
  steps: ['Client sends SYN', 'Server replies SYN-ACK', 'Client sends ACK', 'Connection open'],
  look: 'city',
);

Scene frame(Frame f) {
  final labels = ['SYN', 'SYN-ACK', 'ACK', ''];
  final captions = [
    'The laptop sends a SYN segment with its starting sequence number.',
    'The server acknowledges it and sends its own SYN-ACK back.',
    'The laptop acknowledges the server with an ACK. Both sides are ready.',
    'Both sides have agreed on sequence numbers, so the connection is open for data.',
  ];
  final states = ['SYN SENT', 'SYN RECEIVED', 'ESTABLISHED', 'ESTABLISHED'];
  final fromServer = f.step == 1;

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('laptop', 'laptop', label: 'Laptop', at: P(0, 1), size: 2,
              tone: f.step == 3 ? 'good' : (fromServer ? 'main' : 'accent')),
          Prop('server', 'server', label: 'Server', at: P(5, 1), size: 2,
              tone: f.step == 3 ? 'good' : (fromServer ? 'accent' : 'main')),
        ],
        links: [
          Link('laptop', 'server', label: 'TCP', style: 'line',
              tone: f.step == 3 ? 'good' : 'muted'),
        ],
        tokens: [
          if (f.step < 3)
            Token('msg', fromServer ? 'server' : 'laptop', fromServer ? 'laptop' : 'server',
                label: labels[f.step], tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('State', states[f.step]),
      Value('Message', f.step < 3 ? labels[f.step] : 'none'),
    ],
  );
}