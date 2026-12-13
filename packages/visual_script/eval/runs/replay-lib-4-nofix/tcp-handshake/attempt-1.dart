import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'TCP three way handshake',
  steps: ['SYN', 'SYN-ACK', 'ACK', 'Open'],
  look: 'studio',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  final captions = [
    'The laptop sends a SYN packet to ask the server to open a connection.',
    'The server replies with SYN-ACK, accepting and asking for the laptop to confirm.',
    'The laptop sends an ACK, confirming the server\'s sequence number.',
    'Both sides have agreed. The connection is open and data can flow.',
  ];
  final msgs = ['SYN', 'SYN-ACK', 'ACK'];
  final from = ['laptop', 'server', 'laptop'];
  final to = ['server', 'laptop', 'server'];
  final open = f.step == 3;
  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: [
          Prop('laptop', 'laptop', label: 'Laptop', at: P(0, 1.5), size: 2, tone: open ? 'good' : 'main'),
          Prop('server', 'server', label: 'Server', at: P(5, 1.5), size: 2, tone: open ? 'good' : 'main'),
          if (f.step == 3)
            Node('open', 'Connection open', at: P(2.5, 3.2), shape: 'pill', tone: 'good'),
        ],
        links: [
          Link('laptop', 'server', label: 'connection', style: 'line', tone: open ? 'good' : 'muted'),
        ],
        tokens: [
          if (f.step < 3)
            Token('msg', from[f.step], to[f.step], label: msgs[f.step], tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Step', '${f.step + 1} of 4'),
      Value('State', open ? 'ESTABLISHED' : 'Opening'),
    ],
  );
}